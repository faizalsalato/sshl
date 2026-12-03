#!/bin/bash
# ============================================================
# slowdns/dns-cloudflare.sh
# Cria/atualiza no Cloudflare os registros que o SlowDNS precisa:
#   A    dns.<dominio>  ->  IP deste servidor   (DNS-only, sem proxy)
#   NS   dns.<dominio>  ->  dns.<dominio>       (delegacao do subdominio)
#
# Token: CLOUDFLARE_API_TOKEN no ambiente, ou arquivo /etc/slowdns/.cf-token
#        (chmod 600). O token precisa de permissao Zone.DNS Edit na zona.
#
# Idempotente: se o registro ja existe com o valor certo, nao mexe.
# Uso: bash dns-cloudflare.sh [dominio] [ip]
# ============================================================
set -uo pipefail

CF_API="https://api.cloudflare.com/client/v4"
TOKEN="${CLOUDFLARE_API_TOKEN:-}"
TOKEN_FILE="${CF_TOKEN_FILE:-/etc/slowdns/.cf-token}"

log()  { echo "  $*"; }
ok()   { echo "  [OK] $*"; }
warn() { echo "  [AVISO] $*"; }
err()  { echo "  [ERRO] $*" >&2; }

# ---------- token ----------
if [ -z "$TOKEN" ] && [ -r "$TOKEN_FILE" ]; then
    TOKEN="$(tr -d ' \r\n' < "$TOKEN_FILE")"
fi
if [ -z "$TOKEN" ]; then
    err "Token do Cloudflare ausente."
    err "Defina CLOUDFLARE_API_TOKEN ou grave em $TOKEN_FILE (chmod 600)."
    exit 1
fi

# ---------- dominio e IP ----------
DOMAIN="${1:-}"
if [ -z "$DOMAIN" ]; then
    DOMAIN="$(cat /etc/xray/domain 2>/dev/null || true)"
fi
if [ -z "$DOMAIN" ]; then
    err "Dominio nao informado e /etc/xray/domain vazio."
    exit 1
fi
# tira prefixo dns. para nao gerar dns.dns.
case "$DOMAIN" in
    dns.*) DOMAIN="${DOMAIN#dns.}" ;;
esac

IP="${2:-}"
if [ -z "$IP" ]; then
    IP="$(curl -sS --max-time 8 ipv4.icanhazip.com 2>/dev/null || true)"
fi
if [ -z "$IP" ]; then
    err "Nao foi possivel detectar o IP publico."
    exit 1
fi

NS_HOST="dns.${DOMAIN}"

# Porta em que o dnstt-server escuta. Um registro NS aponta para um HOST, e o
# resolvedor sempre consulta esse host na 53/udp. Se o dnstt estiver em outra
# porta, o NS sozinho nao entrega o tunel: precisa de proxy/redirecionamento.
SLOWDNS_PORT="${SLOWDNS_PORT:-5300}"

log "Dominio : $DOMAIN"
log "NS host : $NS_HOST"
log "IP      : $IP"
log "Porta   : ${SLOWDNS_PORT}/udp"
echo ""

# ---------- helper de API ----------
cf() {
    local method="$1" path="$2" data="${3:-}"
    if [ -n "$data" ]; then
        curl -sS -X "$method" "${CF_API}${path}" \
            -H "Authorization: Bearer ${TOKEN}" \
            -H "Content-Type: application/json" \
            --data "$data" --max-time 25 2>/dev/null
    else
        curl -sS -X "$method" "${CF_API}${path}" \
            -H "Authorization: Bearer ${TOKEN}" \
            --max-time 25 2>/dev/null
    fi
}

# extrai campo do JSON; uso: jget '<json>' 'result.0.id'
jget() {
    python3 -c '
import json,sys
try:
    d=json.loads(sys.argv[1])
except Exception:
    print(""); raise SystemExit
cur=d
for k in sys.argv[2].split("."):
    if k=="":
        continue
    if isinstance(cur,list):
        try: cur=cur[int(k)]
        except Exception: print(""); raise SystemExit
    elif isinstance(cur,dict):
        cur=cur.get(k)
    else:
        print(""); raise SystemExit
    if cur is None:
        print(""); raise SystemExit
print(cur if not isinstance(cur,(dict,list)) else json.dumps(cur))
' "$1" "$2" 2>/dev/null
}

# ---------- 1. valida o token ----------
log "Validando token..."
VERIFY="$(cf GET /user/tokens/verify)"
if [ "$(jget "$VERIFY" 'result.status')" != "active" ]; then
    err "Token invalido ou inativo."
    log "Resposta: $(echo "$VERIFY" | head -c 300)"
    exit 2
fi
ok "Token ativo"

# ---------- 2. descobre a zona ----------
# Procura a zona mais especifica que seja sufixo do dominio.
log "Descobrindo a zona..."
ZONES="$(cf GET '/zones?per_page=50')"
ZONE_ID="$(python3 -c '
import json,sys
dom=sys.argv[1]
try: d=json.loads(sys.argv[2])
except Exception: print(""); raise SystemExit
best=""; best_id=""
for z in d.get("result") or []:
    n=z.get("name","")
    if (dom==n or dom.endswith("."+n)) and len(n)>len(best):
        best=n; best_id=z.get("id","")
print(best_id)
' "$DOMAIN" "$ZONES" 2>/dev/null)"

if [ -z "$ZONE_ID" ]; then
    err "Zona nao encontrada para $DOMAIN."
    err "Confira se o token tem acesso a zona e permissao Zone.DNS Edit."
    log "Zonas visiveis: $(python3 -c '
import json,sys
try: d=json.loads(sys.argv[1])
except Exception: print("(nenhuma)"); raise SystemExit
print(", ".join(z.get("name","") for z in (d.get("result") or [])) or "(nenhuma)")
' "$ZONES" 2>/dev/null)"
    exit 3
fi
ok "Zona encontrada (id ${ZONE_ID:0:8}...)"

# ---------- 3. upsert de um registro ----------
# upsert_record <tipo> <nome> <conteudo> <proxied true|false>
upsert_record() {
    local tipo="$1" nome="$2" conteudo="$3" proxied="$4"
    local lista id atual

    lista="$(cf GET "/zones/${ZONE_ID}/dns_records?type=${tipo}&name=${nome}")"
    id="$(jget "$lista" 'result.0.id')"
    atual="$(jget "$lista" 'result.0.content')"

    local body
    if [ "$tipo" = "A" ]; then
        body="{\"type\":\"A\",\"name\":\"${nome}\",\"content\":\"${conteudo}\",\"ttl\":120,\"proxied\":${proxied}}"
    else
        body="{\"type\":\"${tipo}\",\"name\":\"${nome}\",\"content\":\"${conteudo}\",\"ttl\":120}"
    fi

    if [ -z "$id" ]; then
        local resp
        resp="$(cf POST "/zones/${ZONE_ID}/dns_records" "$body")"
        if [ "$(jget "$resp" 'success')" = "True" ]; then
            ok "$tipo $nome -> $conteudo (criado)"
            return 0
        fi
        err "$tipo $nome: falha ao criar"
        log "Resposta: $(echo "$resp" | head -c 400)"
        return 1
    fi

    if [ "$atual" = "$conteudo" ]; then
        ok "$tipo $nome -> $conteudo (ja estava correto)"
        return 0
    fi

    local resp2
    resp2="$(cf PUT "/zones/${ZONE_ID}/dns_records/${id}" "$body")"
    if [ "$(jget "$resp2" 'success')" = "True" ]; then
        ok "$tipo $nome -> $conteudo (atualizado, era $atual)"
        return 0
    fi
    err "$tipo $nome: falha ao atualizar"
    log "Resposta: $(echo "$resp2" | head -c 400)"
    return 1
}

echo ""
log "Criando/atualizando registros..."
FALHAS=0

# A record: precisa ser DNS-only. Com proxy laranja o dnstt nao recebe as
# consultas DNS e o tunel nao funciona.
upsert_record "A" "$NS_HOST" "$IP" "false" || FALHAS=$((FALHAS+1))

# NS record: delegacao do subdominio para ele mesmo (padrao do SlowDNS).
# Um registro NS e sempre consultado na 53. O setup.sh instala uma regra de
# NAT que entrega a 53/udp as consultas DNS ao dnstt (na porta real) sem
# roubar o trafego do OpenVPN, entao a delegacao funciona mesmo com o dnstt
# fora da 53. A separacao e por formato de pacote (xt_u32), nao por porta.
# Se a regra nao estiver ativa, o NS aponta para uma 53 que nao responde ao
# tunel - por isso conferimos antes de publicar.
REDIR_OK=0
if [ "$SLOWDNS_PORT" = "53" ]; then
    REDIR_OK=1
elif command -v iptables >/dev/null 2>&1 && \
     iptables -t nat -S PREROUTING 2>/dev/null | grep -q "to-ports ${SLOWDNS_PORT}"; then
    REDIR_OK=1
fi

if [ "$REDIR_OK" = "1" ]; then
    upsert_record "NS" "$NS_HOST" "$NS_HOST" "false" || FALHAS=$((FALHAS+1))
else
    warn "NS $NS_HOST NAO criado: a 53 nao entrega ao dnstt (porta ${SLOWDNS_PORT})."
    log "  Rode o setup.sh (opcao do SlowDNS) para instalar o redirecionamento"
    log "  53 -> ${SLOWDNS_PORT}, ou use SLOWDNS_PORT=53."
fi

echo ""
if [ "$FALHAS" -gt 0 ]; then
    err "$FALHAS registro(s) com problema."
    exit 4
fi

# ---------- 4. confere na resolucao publica ----------
log "Conferindo na resolucao publica (pode levar alguns segundos)..."
sleep 3
A_PUB="$(dig +short A "$NS_HOST" @1.1.1.1 2>/dev/null | head -1)"
NS_PUB="$(dig +short NS "$NS_HOST" @1.1.1.1 2>/dev/null | head -1)"

if [ "$A_PUB" = "$IP" ]; then
    ok "A $NS_HOST resolve para $IP"
else
    warn "A $NS_HOST ainda responde '$A_PUB' (propagacao em andamento)"
fi
if [ -n "$NS_PUB" ]; then
    ok "NS $NS_HOST -> $NS_PUB"
else
    warn "NS $NS_HOST ainda nao propagou"
fi

echo ""
ok "Cloudflare configurado para o SlowDNS."
log "Host do tunel : $NS_HOST"
log "Porta         : ${SLOWDNS_PORT}/udp"
log "Chave publica : $(cat /etc/slowdns/server.pub 2>/dev/null || echo '(ainda nao gerada)')"
if [ "$SLOWDNS_PORT" != "53" ]; then
    echo ""
    log "Tunel na porta ${SLOWDNS_PORT}/udp, publicado pela 53 via redirecionamento."
    log "  Clientes conectam em ${NS_HOST}:53 (a regra entrega ao dnstt)."
fi
