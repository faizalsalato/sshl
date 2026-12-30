#!/bin/bash
# ============================================================
# api/install.sh - Instalador da API Node.js VPN
# ============================================================
# Instala Node.js, dependencias, server.js, configura PM2 e (opcional) nginx
# com HTTPS. A API key e o dominio sao pedidos no inicio (ou passe
# API_KEY="..." / DOMAIN="...").
# Uso: API_KEY="sua_chave" API_PORT=3001 bash api/install.sh
# ============================================================
set -euo pipefail

# A chave da API e pedida no inicio (ou passe API_KEY="..."). Enter gera uma
# chave aleatoria que fica em ${API_DIR}/.env (chmod 600).
# Uso: API_KEY="sua_chave" API_PORT=3001 bash api/install.sh
API_KEY="${API_KEY:-}"
API_PORT="${API_PORT:-3001}"

if [ -z "${API_KEY}" ] && [ -r /dev/tty ]; then
    read -rp "Digite a API key (Enter para gerar uma aleatoria): " API_KEY < /dev/tty || API_KEY=""
fi

if [ -z "${API_KEY}" ]; then
    if command -v openssl >/dev/null 2>&1; then
        API_KEY="$(openssl rand -hex 24 2>/dev/null)"
    fi
    if [ -z "${API_KEY}" ]; then
        API_KEY="$(head -c 64 /dev/urandom | base64 | tr -dc 'A-Za-z0-9' | cut -c1-32)"
    fi
    API_KEY_GERADA=1
fi
API_DIR="${API_DIR:-/opt/api-ssl}"
GIT_BASE="${GIT_BASE:-raw.githubusercontent.com/faizalsalato/sshl/main}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

RED='\033[0;31m'; GREEN='\033[0;32m'; CYAN='\033[0;36m'; NC='\033[0m'

log_ok()  { echo -e "${GREEN}[OK]${NC} $1"; }
log_err() { echo -e "${RED}[ERRO]${NC} $1"; }
log_info(){ echo -e "${CYAN}[*]${NC} $1"; }

log_info "Instalando API VPN na porta ${API_PORT}..."

# Dominio para o nginx (pode vir por variavel ou ser pedido). Sem ele a parte
# nginx e ignorada e a API fica apenas em http://localhost:${API_PORT}.
if [ -z "${DOMAIN:-}" ] && [ -r /dev/tty ]; then
    read -rp "Digite o dominio para a API (Enter para pular o nginx): " DOMAIN < /dev/tty || DOMAIN=""
fi
DOMAIN="${DOMAIN:-}"

# 1. Criar diretorio
mkdir -p "${API_DIR}"
cd "${API_DIR}"

# 1b. Instalar Node.js se ainda nao existir (sem node o npm nem a API funcionam)
install_node() {
    if command -v node >/dev/null 2>&1; then
        log_ok "Node.js ja instalado: $(node --version)"
        return 0
    fi
    log_info "Node.js nao encontrado. Instalando..."
    # Garante curl/ca-certificates para poder adicionar o repositorio NodeSource
    apt-get install -y curl ca-certificates >/dev/null 2>&1 || true
    if command -v apt-get >/dev/null 2>&1; then
        # NodeSource LTS 20.x se tivermos curl; senao o node do repositorio.
        if command -v curl >/dev/null 2>&1; then
            curl -fsSL https://deb.nodesource.com/setup_20.x | bash - || true
        fi
        if ! DEBIAN_FRONTEND=noninteractive apt-get install -y nodejs >/dev/null 2>&1; then
            apt-get update >/dev/null 2>&1 || true
            DEBIAN_FRONTEND=noninteractive apt-get install -y nodejs >/dev/null 2>&1 || true
        fi
    elif command -v yum >/dev/null 2>&1; then
        curl -fsSL https://rpm.nodesource.com/setup_20.x | bash - || true
        yum install -y nodejs >/dev/null 2>&1 || true
    fi
    if command -v node >/dev/null 2>&1; then
        log_ok "Node.js instalado: $(node --version) | npm $(npm --version 2>/dev/null || echo '?')"
    else
        log_err "Nao foi possivel instalar o Node.js automaticamente."
        log_err "Instale manualmente (https://nodejs.org) e rode de novo."
        exit 1
    fi
}
install_node

# 2. server.js: usa o local (tem o carregador de .env) e so baixa se faltar
log_info "Preparando server.js..."
ORIGEM_SERVER="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/server.js"
if [ -f "$ORIGEM_SERVER" ]; then
    cp -f "$ORIGEM_SERVER" "${API_DIR}/server.js"
    log_ok "server.js copiado do pacote local"
else
    curl -fsSL "https://${GIT_BASE}/api/server.js" -o "${API_DIR}/server.js" || {
        log_err "Falha ao obter server.js"
        exit 1
    }
    log_ok "server.js baixado"
fi
chmod 644 "${API_DIR}/server.js"

# 2b. Instalar os wrappers sakaru* em /usr/bin
# server.js executa /usr/bin/sakaru, /usr/bin/sakaru2 ... /usr/bin/sakaru14.
# Sem eles a API sobe mas toda chamada de protocolo falha.
log_info "Instalando wrappers sakaru* em /usr/bin..."
SAKARU_FALTANDO=0
for n in "" 2 3 4 5 6 7 8 9 10 11 12 13 14; do
    nome="sakaru${n}"
    destino="/usr/bin/${nome}"
    if [ -f "${SCRIPT_DIR}/${nome}" ]; then
        install -m 755 "${SCRIPT_DIR}/${nome}" "$destino"
    else
        curl -fsSL "https://${GIT_BASE}/api/${nome}" -o "$destino" \
            && chmod 755 "$destino" || { log_err "Falha ao obter ${nome}"; SAKARU_FALTANDO=1; }
    fi
done
if [ "$SAKARU_FALTANDO" -eq 1 ]; then
    log_err "Alguns wrappers sakaru* nao foram instalados â€” a API vai falhar nesses protocolos."
else
    log_ok "14 wrappers sakaru* instalados em /usr/bin"
fi

# 3. Criar package.json se nao existir
if [ ! -f "${API_DIR}/package.json" ]; then
    cat > "${API_DIR}/package.json" << 'JSONEOF'
{
  "name": "vpn-api",
  "version": "2.0.0",
  "description": "API REST para gerenciamento VPN/SSH",
  "main": "server.js",
  "scripts": {
    "start": "node server.js"
  },
  "dependencies": {
    "express": "^4.18.2",
    "express-rate-limit": "^6.7.0"
  }
}
JSONEOF
    log_ok "package.json criado"
fi

# 4. Instalar dependencias Node.js
log_info "Instalando dependencias npm..."
if command -v npm &>/dev/null; then
    npm install --silent 2>&1 | tail -1 || log_err "npm install falhou"
else
    log_err "npm nao encontrado! Instale Node.js primeiro."
    exit 1
fi
log_ok "Dependencias instaladas"

# 5. Criar arquivo .env
# O limite de contas por IP fica aqui, para mudar sem editar codigo:
#   LIMITE_CONTAS_POR_IP  quantas contas um IP pode criar na janela
#   LIMITE_JANELA_HORAS   tamanho da janela, em horas
#   LIMITE_ATIVO          0 desliga o limite
#   LIMITE_ISENTOS        IPs ou faixas (CIDR) que nao contam, separados por virgula
cat > "${API_DIR}/.env" << ENVEOF
API_KEY=${API_KEY}
API_PORT=${API_PORT}
LIMITE_ATIVO=${LIMITE_ATIVO:-1}
LIMITE_CONTAS_POR_IP=${LIMITE_CONTAS_POR_IP:-5}
LIMITE_JANELA_HORAS=${LIMITE_JANELA_HORAS:-24}
LIMITE_ISENTOS=${LIMITE_ISENTOS:-127.0.0.1,::1}
ENVEOF
chmod 600 "${API_DIR}/.env"
log_ok "Arquivo .env criado"

# 6. Configurar PM2
if command -v pm2 &>/dev/null; then
    log_info "Configurando PM2..."
    pm2 delete api-ssl 2>/dev/null || true
    pm2 start server.js --name api-ssl --env "${API_DIR}/.env" 2>&1 | tail -2
    pm2 save 2>/dev/null
    pm2 startup 2>/dev/null | grep 'sudo' | bash 2>/dev/null || true
    log_ok "PM2 configurado (api-ssl)"
else
    log_info "PM2 nao encontrado. Instalando..."
    npm install -g pm2 2>&1 | tail -1
    pm2 start server.js --name api-ssl
    pm2 save
    pm2 startup 2>/dev/null | grep 'sudo' | bash 2>/dev/null || true
    log_ok "PM2 instalado e configurado"
fi

# 7. Configurar nginx como proxy reverso (se dominio foi informado)
setup_nginx() {
    if [ -z "${DOMAIN}" ]; then
        log_info "Sem dominio informado: pulando configuracao do nginx."
        log_info "A API continua acessivel em http://localhost:${API_PORT}"
        return 0
    fi
    log_info "Configurando nginx para ${DOMAIN} -> 127.0.0.1:${API_PORT}..."

    # 7a. Instalar nginx se nao existir
    if ! command -v nginx >/dev/null 2>&1; then
        log_info "nginx nao encontrado. Instalando..."
        if command -v apt-get >/dev/null 2>&1; then
            DEBIAN_FRONTEND=noninteractive apt-get install -y nginx >/dev/null 2>&1 || \
                (apt-get update >/dev/null 2>&1 && DEBIAN_FRONTEND=noninteractive apt-get install -y nginx >/dev/null 2>&1) || {
                    log_err "Falha ao instalar nginx."; return 1; }
        elif command -v yum >/dev/null 2>&1; then
            yum install -y nginx >/dev/null 2>&1 || { log_err "Falha ao instalar nginx."; return 1; }
        else
            log_err "Nao sei instalar nginx neste sistema. Instale manualmente."; return 1
        fi
        log_ok "nginx instalado"
    fi

    # 7b. Escrever o site. server_name e APENAS o dominio pedido (o "_ " so
    # fica se for o unico vhost da porta, senao colide com o default). A API
    # tem dominio proprio: nao captura o dominio do xray nem os pais
    # (usa.checker.mobi e de outro servico; inclui-lo daria 403/404 cruzados).
    D_SN="${DOMAIN}"
    cat > /etc/nginx/conf.d/api-ssl.conf << NGINXEOF
server {
    listen 80;
    server_name ${D_SN};

    client_max_body_size 2M;

    # Proxy para a API (node escuta em 127.0.0.1, nunca em 0.0.0.0)
    location / {
        proxy_http_version 1.1;
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
        proxy_pass http://127.0.0.1:${API_PORT};
        proxy_connect_timeout 10s;
        proxy_read_timeout 60s;
    }
}
NGINXEOF

    # Verificacao de colisao: se o dominio ja aparecer em OUTRO conf do nginx
    # (outro servico a usar o mesmo hostname), os dois blocos disputam o mesmo
    # server_name na mesma porta e o nginx ignora um deles ("conflicting
    # server name ... ignored"): um dos servicos passa a responder pelo
    # outro. Avisamos antes de aplicar, com o ficheiro culpado por nome.
    local colisoes
    colisoes=$(grep -lE "server_name[^;]*\b${DOMAIN//./\\.}\b" \
        /etc/nginx/conf.d/*.conf /etc/nginx/sites-enabled/* 2>/dev/null \
        | grep -v "/api-ssl.conf$" || true)
    if [ -n "${colisoes}" ]; then
        log_err "COLISAO de server_name: ${DOMAIN} tambem aparece em:"
        echo "${colisoes}" | while IFS= read -r f; do echo "   - ${f}"; done
        log_err "Dois blocos com o mesmo dominio/porta: um deles fica ignorado"
        log_err "pelo nginx (Host a cair no servico errado -> 403/404)."
        log_err "Renomeia o dominio de um dos servicos ou edita o server_name."
    fi

    # Validar antes de aplicar
    if nginx -t >/dev/null 2>&1; then
        systemctl reload nginx 2>/dev/null || service nginx reload 2>/dev/null || nginx -s reload 2>/dev/null || true
        systemctl enable nginx >/dev/null 2>&1 || true
        log_ok "nginx configurado: ${DOMAIN} -> http://127.0.0.1:${API_PORT}"
    else
        log_err "Configuracao invalida; nginx nao foi recarregado."
        return 1
    fi

    # 7c. HTTPS com Let's Encrypt (melhor esforco: se falhar, fica so HTTP)
    # Encontra o certbot: snap, apt, ou instala pelo apt se faltar. O caminho
    # fixo /snap/bin/certbot falhava em servers com certbot do apt.
    local CERTBOT=""
    if command -v certbot >/dev/null 2>&1; then
        CERTBOT="$(command -v certbot)"
    elif [ -x /snap/bin/certbot ]; then
        CERTBOT="/snap/bin/certbot"
    else
        log_info "certbot nao encontrado. Instalando pelo apt..."
        DEBIAN_FRONTEND=noninteractive apt-get install -y certbot python3-certbot-nginx >/dev/null 2>&1 || true
        command -v certbot >/dev/null 2>&1 && CERTBOT="$(command -v certbot)"
    fi
    # Emite o certificado Let's Encrypt: 1) plugin nginx (edita o site e
    # faz --redirect); se falhar (Cloudflare proxied, porta 80 ocupada por
    # outro vhost, ...) 2) standalone na porta 80 com o nginx parado
    # momentaneamente.
    issue_cert() {
        if [ ! -f "/etc/letsencrypt/live/${DOMAIN}/fullchain.pem" ]; then
            EMAIL_SSL="${EMAIL_SSL:-admin@${DOMAIN}}"
            log_info "Emitindo certificado Let's Encrypt para ${DOMAIN} (plugin nginx)..."
            "${CERTBOT}" --nginx -d "${DOMAIN}" --non-interactive --agree-tos -m "${EMAIL_SSL}" --redirect >/dev/null 2>&1 \
                && { log_ok "Certificado SSL emitido e renovacao automatica configurada"; return 0; }
            log_info "Plugin nginx falhou; a tentar standalone (Let's Encrypt)..."
            systemctl stop nginx >/dev/null 2>&1 || true
            "${CERTBOT}" certonly --standalone -d "${DOMAIN}" --non-interactive --agree-tos -m "${EMAIL_SSL}" >/dev/null 2>&1
            systemctl start nginx >/dev/null 2>&1 || true
            if [ -f "/etc/letsencrypt/live/${DOMAIN}/fullchain.pem" ]; then
                # O cert saiu mas o nginx nao foi tocado pelo certbot: o
                # install.sh escreve o bloco 443 a mao (renovacao continua
                # a ser feita pelo certbot, que ja deixou o timer/cron).
                cat > /etc/nginx/conf.d/api-ssl.conf << NGINX443
server {
    listen 80;
    server_name ${D_SN};
    client_max_body_size 2M;
    location / {
        proxy_http_version 1.1;
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
        proxy_pass http://127.0.0.1:${API_PORT};
        proxy_connect_timeout 10s;
        proxy_read_timeout 60s;
    }
}
server {
    listen 443 ssl;
    server_name ${D_SN};
    ssl_certificate     /etc/letsencrypt/live/${DOMAIN}/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/${DOMAIN}/privkey.pem;
    ssl_protocols TLSv1.2 TLSv1.3;
    client_max_body_size 2M;
    location / {
        proxy_http_version 1.1;
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
        proxy_pass http://127.0.0.1:${API_PORT};
        proxy_connect_timeout 10s;
        proxy_read_timeout 60s;
    }
}
NGINX443
                if nginx -t >/dev/null 2>&1; then
                    systemctl reload nginx >/dev/null 2>&1 || service nginx reload >/dev/null 2>&1 || true
                    log_ok "Certificado Let's Encrypt emitido (standalone) e 443 configurado"
                    return 0
                else
                    log_err "Certificado emitido mas config 443 invalida; HTTP continua."
                    return 1
                fi
            fi
            log_info "Let's Encrypt falhou tambem em standalone (DNS nao aponta? porta 80 bloqueada?). HTTP continua funcionando."
            return 1
        fi
        log_ok "Certificado SSL ja existe para ${DOMAIN}"
        return 0
    }
    if [ -n "${CERTBOT}" ]; then
        log_info "Verificando certificado SSL para ${DOMAIN}..."
        issue_cert || true
    else
        log_info "Nao foi possivel instalar o certbot: sem HTTPS automatico. Instale e rode:"
        log_info "  certbot --nginx -d ${DOMAIN}"
    fi
}
setup_nginx || log_err "Etapa nginx terminou com avisos (veja acima)."

# 8. Verificar
sleep 2
if curl -s "http://localhost:${API_PORT}/health" -H "x-api-key: ${API_KEY}" | grep -q '"status"'; then
    log_ok "API respondendo em http://localhost:${API_PORT}"
    echo ""
    echo -e "${GREEN}========================================${NC}"
    echo -e "${GREEN}  API VPN instalada com sucesso!${NC}"
    echo -e "${GREEN}========================================${NC}"
    echo -e "  URL:    http://SEU_IP:${API_PORT}"
    if [ -n "${DOMAIN}" ]; then
        echo -e "  Site:   http://${DOMAIN} (nginx -> 127.0.0.1:${API_PORT})"
    fi
    echo -e "  API Key: ${API_KEY}"
    echo -e "  Teste:  curl -H 'x-api-key: ${API_KEY}' http://localhost:${API_PORT}/health"
    echo -e "${GREEN}========================================${NC}"
else
    log_err "API nao respondeu. Verifique: pm2 logs api-ssl"
    exit 1
fi