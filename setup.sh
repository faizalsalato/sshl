#!/bin/bash
Green="\e[92;1m"
RED="\033[31m"
YELLOW="\033[33m"
BLUE="\033[36m"
FONT="\033[0m"
GREENBG="\033[42;37m"
REDBG="\033[41;37m"
OK="${Green}--->${FONT}"
ERROR="${RED}[ERROR]${FONT}"
GRAY="\e[1;30m"
NC='\e[0m'
red='\e[1;31m'
green='\e[0;32m'
# ===================
export DEBIAN_FRONTEND=noninteractive
export NEEDRESTART_MODE=a
export APT_LISTCHANGES_FRONTEND=none
export UCF_FORCE_CONFFNEW=1
export DEBCONF_NONINTERACTIVE_SEEN=true
APT_ARGS=(-y -o Dpkg::Options::="--force-confdef" -o Dpkg::Options::="--force-confnew")

if ! command -v sudo >/dev/null 2>&1; then
    sudo() { "$@"; }
fi

configure_noninteractive() {
    mkdir -p /etc/apt/apt.conf.d
    cat >/etc/apt/apt.conf.d/99BLAYLOOK-noninteractive <<'EOF'
Dpkg::Options {
   "--force-confdef";
   "--force-confnew";
}
APT::Get::Assume-Yes "true";
APT::Get::force-yes "false";
EOF
    echo iptables-persistent iptables-persistent/autosave_v4 boolean true | debconf-set-selections 2>/dev/null || true
    echo iptables-persistent iptables-persistent/autosave_v6 boolean true | debconf-set-selections 2>/dev/null || true
    echo keyboard-configuration keyboard-configuration/model select "Generic 105-key PC" | debconf-set-selections 2>/dev/null || true
    echo keyboard-configuration keyboard-configuration/layout select "English (US)" | debconf-set-selections 2>/dev/null || true
    echo keyboard-configuration keyboard-configuration/variant select "English (US)" | debconf-set-selections 2>/dev/null || true
    echo keyboard-configuration keyboard-configuration/optionscode string "" | debconf-set-selections 2>/dev/null || true
    echo libc6 libraries/restart-without-asking boolean true | debconf-set-selections 2>/dev/null || true
}

clear
echo -e "${YELLOW}----------------------------------------------------------${NC}"
echo -e " BLAYLOOK VPN - Ubuntu 22.04/24.04"
echo -e " Repositorio : Instalacao Local (Offline)"
echo -e "${YELLOW}----------------------------------------------------------${NC}"

if [ "${EUID}" -ne 0 ]; then
    echo -e "${ERROR} Execute como root: sudo -i e repita."
    exit 1
fi

if [ -r /etc/os-release ]; then
    . /etc/os-release
else
    echo -e "${ERROR} /etc/os-release nao encontrado."
    exit 1
fi

if [[ "${ID}" != "ubuntu" || !( "${VERSION_ID}" == "22.04" || "${VERSION_ID}" == "24.04" ) ]]; then
    echo -e "${ERROR} SO nao suportado. Este script foi preparado para Ubuntu 22.04 e Ubuntu 24.04. Detectado: ${PRETTY_NAME:-unknown}"
    exit 1
fi

if [ "$(uname -m)" != "x86_64" ]; then
    echo -e "${ERROR} Arquitetura nao suportada. Este script funciona apenas em x86_64/amd64."
    exit 1
fi

configure_noninteractive
NET=$(ip -4 route ls | awk '/default/ {print $5; exit}')
export NET
# // Exporint IP AddressInformation
export IP=$( curl -sS icanhazip.com )

# // Clear Data
clear
clear && clear && clear
clear;clear;clear

  # // Banner
echo -e "${YELLOW}----------------------------------------------------------${NC}"
echo -e " Dev > Script ${YELLOW}(${NC}${green} Edicao Estavel ${NC}${YELLOW})${NC}"
echo -e " Instalacao rapida do servidor VPN"
echo -e " Autor : ${green}Fahri Alimudin ${NC}"
echo -e " Â© Fahri Alimudin 082328013583 ${YELLOW}(${NC} 2025 ${YELLOW})${NC}"
echo -e "${YELLOW}----------------------------------------------------------${NC}"
echo ""
sleep 2
###### IZIN SC 

# // Checking Os Architecture
if [[ $( uname -m | awk '{print $1}' ) == "x86_64" ]]; then
    echo -e "${OK} Sua arquitetura e suportada ( ${green}$( uname -m )${NC} )"
else
    echo -e "${EROR} Arquitetura NAO suportada ( ${YELLOW}$( uname -m )${NC} )"
    exit 1
fi

# // Checking System
if [[ $( cat /etc/os-release | grep -w ID | head -n1 | sed 's/=//g' | sed 's/"//g' | sed 's/ID//g' ) == "ubuntu" ]]; then
    echo -e "${OK} Seu SO e suportado ( ${green}$( cat /etc/os-release | grep -w PRETTY_NAME | head -n1 | sed 's/=//g' | sed 's/"//g' | sed 's/PRETTY_NAME//g' )${NC} )"
elif [[ $( cat /etc/os-release | grep -w ID | head -n1 | sed 's/=//g' | sed 's/"//g' | sed 's/ID//g' ) == "debian" ]]; then
    echo -e "${OK} Seu SO e suportado ( ${green}$( cat /etc/os-release | grep -w PRETTY_NAME | head -n1 | sed 's/=//g' | sed 's/"//g' | sed 's/PRETTY_NAME//g' )${NC} )"
else
    echo -e "${EROR} SO NAO suportado ( ${YELLOW}$( cat /etc/os-release | grep -w PRETTY_NAME | head -n1 | sed 's/=//g' | sed 's/"//g' | sed 's/PRETTY_NAME//g' )${NC} )"
    exit 1
fi

# // IP Address Validating
if [[ $IP == "" ]]; then
    echo -e "${EROR} IP Address ( ${YELLOW}Nao detectado${NC} )"
else
    echo -e "${OK} IP Address ( ${green}$IP${NC} )"
fi

# // Validate Successful
echo -e "${OK} Iniciando instalacao."
clear
if [ "${EUID}" -ne 0 ]; then
		echo "Execute como root"
		exit 1
fi
if [ "$(systemd-detect-virt)" == "openvz" ]; then
		echo "OpenVZ nao suportado"
		exit 1
fi
red='\e[1;31m'
green='\e[0;32m'
NC='\e[0m'
#IZIN SCRIPT
MYIP=$(curl -sS ipv4.icanhazip.com)
echo -e "\e[32mcarregando...\e[0m"
clear

apt-get install "${APT_ARGS[@]}" ruby
gem install lolcat
apt-get install "${APT_ARGS[@]}" wondershaper || true
clear
# REPO
# Repositorio padrao. Pode ser sobrescrito na instalacao:
# REPO="https://raw.githubusercontent.com/USER/REPO/main/" bash setup.sh
REPO=""  # Instalacao local, sem GitHub
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export SCRIPT_DIR

fetch_file() {
    # fetch_file "relative/path" "/target/file"
    local rel="$1"
    local dst="$2"
    mkdir -p "$(dirname "$dst")"
    if [ -f "${SCRIPT_DIR}/${rel}" ]; then
        cp -f "${SCRIPT_DIR}/${rel}" "$dst"
    else
        wget -q -O "$dst" "${REPO}${rel}" || curl -fsSL "${REPO}${rel}" -o "$dst"
    fi
}

run_file() {
    # run_file "relative/path"
    local rel="$1"
    local tmp="/tmp/$(basename "$rel")"
    fetch_file "$rel" "$tmp"
    chmod +x "$tmp"
    bash "$tmp"
}

restart_enable() {
    # restart_enable service1 service2 ...
    systemctl daemon-reload >/dev/null 2>&1 || true
    for svc in "$@"; do
        systemctl enable --now "$svc" >/dev/null 2>&1 || systemctl restart "$svc" >/dev/null 2>&1 || true
    done
}

####
start=$(date +%s)
secs_to_human() {
    echo "Tempo de instalacao : $((${1} / 3600)) horas $(((${1} / 60) % 60)) minutos $((${1} % 60)) segundos"
}
### Status
function print_ok() {
    echo -e "${OK} ${BLUE} $1 ${FONT}"
}
function print_install() {
	echo -e "${green} =============================== ${FONT}"
    echo -e "${YELLOW} # $1 ${FONT}"
	echo -e "${green} =============================== ${FONT}"
    sleep 1
}

function print_error() {
    echo -e "${ERROR} ${REDBG} $1 ${FONT}"
}

function print_success() {
    if [[ 0 -eq $? ]]; then
		echo -e "${green} =============================== ${FONT}"
        echo -e "${Green} # $1 instalado com sucesso"
		echo -e "${green} =============================== ${FONT}"
        sleep 2
    fi
}

# ─── Pergunta por etapa ───────────────────────────────────────────────────────
# Cada etapa da instalacao pergunta antes de rodar. Modos (env ASK_MODE):
#   ask  -> pergunta em cada etapa (padrao quando ha terminal)
#   yes  -> instala tudo sem perguntar (padrao sem terminal, p/ automacao)
#   no   -> nao instala nada, so lista as etapas (dry-run)
# Enter vazio = sim, para nao travar quem so quer seguir o fluxo.
ask_step() {
    local nome="$1"

    # Sem TTY nao da para perguntar: decide pelo ASK_MODE (padrao yes)
    if [[ ! -t 0 ]]; then
        case "${ASK_MODE:-yes}" in
            no) echo -e "  ${YELLOW}[pulado]${FONT} $nome"; return 1 ;;
            *)
                # Sem terminal nao da para confirmar etapa por etapa: segue com
                # tudo. O token do Cloudflare e pedido depois, via /dev/tty.
                if [[ -z "${_AVISO_TTY:-}" ]]; then
                    echo -e "  ${YELLOW}Sem terminal interativo: instalando todas as etapas.${FONT}"
                    _AVISO_TTY=1
                fi
                return 0
                ;;
        esac
    fi

    case "${ASK_MODE:-ask}" in
        yes) return 0 ;;
        no)  echo -e "  ${YELLOW}[pulado]${FONT} $nome"; return 1 ;;
    esac

    local resp
    echo ""
    echo -e "${green} ------------------------------------------------------------ ${FONT}"
    echo -e "${YELLOW}  ETAPA: $nome ${FONT}"
    echo -e "${green} ------------------------------------------------------------ ${FONT}"
    read -rp "  Instalar esta etapa? [S/n/q] (q = sair): " resp
    case "${resp,,}" in
        n|nao|no) echo -e "  ${YELLOW}[pulado]${FONT} $nome"; return 1 ;;
        q|sair)   echo ""; echo "  Instalacao cancelada pelo usuario."; exit 0 ;;
        *)        return 0 ;;
    esac
}

# Executa uma etapa se o usuario confirmar. Uso: step "Nome da etapa" funcao
# Se a etapa falhar, NAO para: avisa, anota e segue para a proxima. No fim o
# instalador mostra o resumo das etapas que falharam.
ETAPAS_FALHAS=()
ETAPAS_OK=0

step() {
    local nome="$1"; shift
    ask_step "$nome" || return 0

    local rc=0
    "$@" || rc=$?

    if [ "$rc" -ne 0 ]; then
        echo ""
        echo -e "${RED}  [FALHOU] ${nome} (codigo ${rc})${FONT}"
        echo -e "${YELLOW}  Seguindo para a proxima etapa.${FONT}"
        echo ""
        ETAPAS_FALHAS+=("${nome} (rc=${rc})")
    else
        ETAPAS_OK=$((ETAPAS_OK + 1))
    fi
    return 0
}

# ============================================================================
# PORTAS
# ----------------------------------------------------------------------------
# Cada servico tem uma porta configuravel. Antes de instalar, o setup verifica
# se a porta ja esta ocupada e pergunta o que fazer. Em servidor em uso isso e
# o que evita derrubar um servico que ja roda, ou pior, perder o acesso SSH.
#
# As escolhas ficam em /etc/blaylook/ports.conf e sao reaplicadas nas etapas.
# Para mudar sem interacao: P_SSH=2222 P_HTTPS=8443 bash setup.sh
# ============================================================================
PORTS_FILE=/etc/blaylook/ports.conf

init_ports() {
    # Carrega o que ja foi escolhido antes (reinstalacao) e completa com padroes.
    # O arquivo NAO e "sourced" direto: um `P_SSH=2222 bash setup.sh` precisa
    # vencer o que esta gravado, senao a escolha do usuario seria ignorada.
    # Entao cada valor do arquivo so preenche variavel vazia.
    if [ -r "$PORTS_FILE" ]; then
        local k v
        while IFS='=' read -r k v; do
            case "$k" in ''|\#*) continue ;; esac
            [[ "$k" =~ ^P_[A-Z0-9_]+$ ]] || continue
            if [ -z "${!k:-}" ]; then
                eval "$k=\"\$v\""
            fi
        done < "$PORTS_FILE"
    fi
    P_SSH=${P_SSH:-22}
    P_HTTP=${P_HTTP:-80}
    P_HTTPS=${P_HTTPS:-443}
    P_WS=${P_WS:-8080}
    P_WS2=${P_WS2:-8880}
    P_WS3=${P_WS3:-2082}
    P_WSS=${P_WSS:-8443}
    P_WSS2=${P_WSS2:-2087}
    P_WSS3=${P_WSS3:-2096}
    P_OVPN_TCP=${P_OVPN_TCP:-1194}
    P_OVPN_UDP=${P_OVPN_UDP:-2200}
    # A 53/udp e do Hysteria2 (media/hysteria), nao do OpenVPN. O nome antigo
    # P_OVPN_DNS segue aceito como alias, para nao quebrar /etc/ports. A
    # 8443/udp e o fallback do Hysteria2 (hysteria-8443) para clientes que
    # nao passam na 53.
    P_HYST=${P_HYST:-${P_OVPN_DNS:-53}}
    P_HYST2=${P_HYST2:-8443}
    P_DROPBEAR=${P_DROPBEAR:-109}
    P_STUNNEL=${P_STUNNEL:-444}
    P_SLOWDNS=${P_SLOWDNS:-5300}
    P_UDPCUSTOM=${P_UDPCUSTOM:-36712}
    P_UDPCUSTOM_PUB=${P_UDPCUSTOM_PUB:-443}
    P_NOOBZ=${P_NOOBZ:-8082}
    P_NOOBZ_SSL=${P_NOOBZ_SSL:-7443}
    P_API=${P_API:-3001}
    # Novos servicos (ver media/trojan-go, media/shadowsocksr, media/wireguard).
    # O trojan-go NAO pode usar a 443: ela e do Nginx (P_HTTPS). O gRPC do
    # Xray (inbound 10009) e loopback-only, sem porta publica.
    P_TRGO=${P_TRGO:-4433}
    P_SSR=${P_SSR:-8388}
    P_WG=${P_WG:-51820}
    export P_SSH P_HTTP P_HTTPS P_WS P_WS2 P_WS3 P_WSS P_WSS2 P_WSS3 \
           P_OVPN_TCP P_OVPN_UDP P_HYST P_HYST2 P_DROPBEAR P_STUNNEL P_SLOWDNS \
           P_UDPCUSTOM P_UDPCUSTOM_PUB P_NOOBZ P_NOOBZ_SSL P_API \
           P_TRGO P_SSR P_WG
    # As etapas antigas leem estas variaveis; mantem em sincronia.
    SLOWDNS_PORT="$P_SLOWDNS"
    export SLOWDNS_PORT
}

save_ports() {
    mkdir -p "$(dirname "$PORTS_FILE")"
    {
        echo "# Portas escolhidas na instalacao. Gerado por setup.sh."
        echo "# Editar aqui e rodar o setup de novo reaplica as portas."
        local v
        for v in P_SSH P_HTTP P_HTTPS P_WS P_WS2 P_WS3 P_WSS P_WSS2 P_WSS3 \
                 P_OVPN_TCP P_OVPN_UDP P_HYST P_HYST2 P_DROPBEAR P_STUNNEL \
                 P_SLOWDNS P_UDPCUSTOM P_UDPCUSTOM_PUB P_NOOBZ P_NOOBZ_SSL P_API \
                 P_TRGO P_SSR P_WG; do
            eval "echo \"$v=\${$v}\""
        done
    } > "$PORTS_FILE"
    chmod 644 "$PORTS_FILE"
}

# A porta esta escutando? port_in_use <porta> [tcp|udp]
port_in_use() {
    local port="$1" proto="${2:-tcp}" flag="-tln"
    [ "$proto" = "udp" ] && flag="-uln"
    ss $flag -H 2>/dev/null | grep -qE "[:.]${port}[[:space:]]"
}

# Quem ocupa a porta. Imprime "processo (pid)" ou vazio.
port_owner() {
    local port="$1" proto="${2:-tcp}" flag="-tlnp"
    [ "$proto" = "udp" ] && flag="-ulnp"
    ss $flag -H 2>/dev/null | grep -E "[:.]${port}[[:space:]]" | head -1 | \
        sed -n 's/.*users:((\"\([^"]*\)\",pid=\([0-9]*\).*/\1 (pid \2)/p'
}

# Pergunta algo ao usuario. Ordem:
#   1. stdin e um terminal           -> le dele
#   2. stdin nao e terminal mas tem dados (pipe/arquivo) -> le dele
#   3. terminal de controle /dev/tty -> le dele (sessao ssh sem -t)
#   4. nada disso                    -> devolve vazio
# Sem o passo 2, `echo t | bash setup.sh` seria ignorado e o setup manteria a
# porta em conflito sem o usuario entender por que.
ask_tty() {
    local prompt="$1" resp=""
    if [[ -t 0 ]]; then
        read -rp "$prompt" resp
        printf '%s' "$resp"
        return 0
    fi
    # stdin nao-tty: se houver linha disponivel, ela e a resposta.
    if read -r resp 2>/dev/null; then
        printf '%s' "$resp"
        return 0
    fi
    if [ -r /dev/tty ] && read -rp "$prompt" resp < /dev/tty 2>/dev/null; then
        printf '%s' "$resp"
        return 0
    fi
    printf '%s' ""
}

# check_port <nome> <variavel> <proto> <descricao> [dono_esperado]
# Se a porta estiver ocupada por OUTRO processo, mostra quem ocupa e pergunta:
# manter, trocar ou abortar. Se quem ocupa for o proprio servico que vamos
# instalar (dono_esperado), e reinstalacao: nao pergunta nada.
check_port() {
    local nome="$1" var="$2" proto="$3" desc="$4" esperado="${5:-}"
    local port owner novo resp

    eval "port=\${$var}"

    if ! port_in_use "$port" "$proto"; then
        echo -e "  ${OK} ${nome}: ${port}/${proto} livre"
        return 0
    fi

    owner=$(port_owner "$port" "$proto")
    [ -z "$owner" ] && owner="processo desconhecido"

    # Reinstalacao: quem ocupa a porta e o servico que esta sendo instalado.
    if [ -n "$esperado" ] && echo "$owner" | grep -qiE "$esperado"; then
        echo -e "  ${OK} ${nome}: ${port}/${proto} ja e do ${esperado} (reinstalacao)"
        return 0
    fi

    echo ""
    echo -e "  ${YELLOW}${nome}: a porta ${port}/${proto} JA ESTA EM USO${FONT}"
    echo -e "    ocupada por : ${owner}"
    echo -e "    servico     : ${desc}"
    echo ""

    while true; do
        resp=$(ask_tty "  O que fazer? [m]anter / [t]rocar / [a]bortar: ")

        # Sem terminal e sem stdin: nao da para perguntar. Mantem e avisa bem
        # alto, porque o servico que ocupa a porta sera parado na instalacao.
        if [ -z "$resp" ]; then
            if [[ ! -t 0 ]] && [[ ! -r /dev/tty ]]; then
                echo -e "  ${YELLOW}Sem terminal: mantendo ${port}/${proto}.${FONT}"
                echo -e "  ${YELLOW}O servico que ocupa a porta sera parado na instalacao.${FONT}"
                echo -e "  ${YELLOW}Para escolher outra porta: P_${nome// /_}=<porta> bash setup.sh${FONT}"
                return 0
            fi
            # Terminal existe mas o usuario apertou Enter: Enter = manter.
            echo -e "  ${YELLOW}Mantendo ${port}/${proto}.${FONT}"
            echo -e "  ${YELLOW}O servico que ocupa a porta sera parado na instalacao.${FONT}"
            return 0
        fi

        case "${resp,,}" in
            m|manter|"")
                echo -e "  ${YELLOW}Mantendo ${port}/${proto}.${FONT}"
                echo -e "  ${YELLOW}O servico que ocupa a porta sera parado na instalacao.${FONT}"
                return 0
                ;;
            t|trocar)
                while true; do
                    novo=$(ask_tty "  Nova porta para ${nome} (1-65535): ")
                    if ! [[ "$novo" =~ ^[0-9]+$ ]] || [ "$novo" -lt 1 ] || [ "$novo" -gt 65535 ]; then
                        echo -e "  ${ERROR} Porta invalida: '${novo}'"
                        continue
                    fi
                    if port_in_use "$novo" "$proto"; then
                        echo -e "  ${ERROR} ${novo}/${proto} tambem esta em uso ($(port_owner "$novo" "$proto"))."
                        continue
                    fi
                    eval "$var=$novo"
                    echo -e "  ${OK} ${nome} passa para ${novo}/${proto}"
                    return 0
                done
                ;;
            a|abortar)
                echo ""
                echo "  Instalacao abortada pelo usuario (conflito de porta em ${nome})."
                exit 1
                ;;
            *) echo -e "  ${ERROR} Responda m, t ou a." ;;
        esac
    done
}

# Verifica todas as portas do projeto. Roda como etapa, antes de instalar.
function verificar_portas(){
clear
    print_install "Verificando portas em uso"
    init_ports

    echo "  Dominio : $(cat /etc/xray/domain 2>/dev/null || echo '(ainda nao definido)')"
    echo "  Servidor: $(hostname -I 2>/dev/null | awk '{print $1}')"
    echo ""
    echo "  Portas ocupadas por outro servico vao perguntar o que fazer."
    echo ""

    check_port "SSH"           P_SSH         tcp "login SSH (OpenSSH)"              "sshd|ssh"
    check_port "HTTP"          P_HTTP        tcp "nginx - HTTP"                     "nginx"
    check_port "HTTPS"         P_HTTPS       tcp "nginx - HTTPS/TLS"                "nginx"
    check_port "WS SSH"        P_WS          tcp "nginx - SSH over WebSocket"       "nginx"
    check_port "WS SSH 2"      P_WS2         tcp "nginx - SSH WS alternativo"       "nginx"
    check_port "WS SSH 3"      P_WS3         tcp "nginx - SSH WS alternativo"       "nginx"
    check_port "WSS SSH"       P_WSS         tcp "nginx - SSH WS com TLS"           "nginx"
    check_port "WSS SSH 2"     P_WSS2        tcp "nginx - SSH WSS alternativo"      "nginx"
    check_port "WSS SSH 3"     P_WSS3        tcp "nginx - SSH WSS alternativo"      "nginx"
    check_port "Dropbear"      P_DROPBEAR    tcp "SSH leve"                         "dropbear"
    check_port "Stunnel"       P_STUNNEL     tcp "SSH over TLS"                     "stunnel"
    check_port "OpenVPN TCP"   P_OVPN_TCP    tcp "OpenVPN TCP"                      "openvpn"
    check_port "OpenVPN UDP"   P_OVPN_UDP    udp "OpenVPN UDP"                      "openvpn"
    check_port "Hysteria2"     P_HYST        udp "Hysteria2 disfarcado de DNS"      "hysteria"
    check_port "Hysteria2 FB"  P_HYST2       udp "Hysteria2 fallback (8443)"        "hysteria-8443"
    check_port "SlowDNS"       P_SLOWDNS     udp "dnstt (SlowDNS)"                  "dnstt-server"
    check_port "UDP Custom"    P_UDPCUSTOM   udp "udp-custom (escuta local)"        "udp-custom"
    check_port "NoobzVPN TLS"  P_NOOBZ_SSL   tcp "noobzvpns TLS"                    "noobzvpns"
    check_port "API"           P_API         tcp "API do gerenciador"               "node"
    check_port "Trojan-Go"     P_TRGO        tcp "Trojan-Go (trgo)"                  "trojan-go"
    check_port "ShadowsocksR"  P_SSR         tcp "ShadowsocksR (ssr)"                "ss-server"
    check_port "ShadowsocksR"  P_SSR         udp "ShadowsocksR (ssr)"                "ss-server"
    check_port "WireGuard"     P_WG          udp "WireGuard (wg)"                    "wg-quick"

    save_ports
    echo ""
    echo -e "  ${OK} Portas salvas em ${PORTS_FILE}"
    print_success "Portas"
}

# ============================================================================
# SERVIDOR EM USO
# ----------------------------------------------------------------------------
# Instalar por cima de um servidor que ja roda e o caso normal aqui, mas exige
# cuidado: backup antes de sobrescrever config e nada de purge/rm -rf/reboot
# automatico em cima de servico em producao.
# ============================================================================
servidor_em_uso() {
    local marcas=0
    [ -s /etc/xray/config.json ] && marcas=$((marcas+1))
    [ -d /etc/openvpn/easy-rsa/pki ] && marcas=$((marcas+1))
    [ -s /etc/xray/domain ] && marcas=$((marcas+1))
    systemctl is-active --quiet xray 2>/dev/null && marcas=$((marcas+1))
    systemctl is-active --quiet nginx 2>/dev/null && marcas=$((marcas+1))
    systemctl is-active --quiet openvpn-server@server-tcp 2>/dev/null && marcas=$((marcas+1))
    [ "$marcas" -ge 2 ]
}

# Copia as configs que o setup vai tocar para /root/_backup_setup_<data>.
# Imprime o caminho do backup.
backup_configs() {
    local dst="/root/_backup_setup_$(date +%Y%m%d-%H%M%S)"
    mkdir -p "$dst" 2>/dev/null || { echo ""; return 1; }
    local f
    for f in /etc/xray/config.json /etc/xray/domain /etc/xray/xray.crt \
             /etc/xray/xray.key /etc/nginx/nginx.conf /etc/ssh/sshd_config \
             /etc/default/dropbear /etc/stunnel/stunnel.conf \
             /etc/udp/config.json /etc/noobzvpns/config.json \
             /etc/systemd/system/server.service \
             /etc/systemd/system/client.service \
             /etc/blaylook/ports.conf; do
        [ -e "$f" ] && cp -a "$f" "$dst/" 2>/dev/null
    done
    [ -d /etc/openvpn/server ] && cp -a /etc/openvpn/server "$dst/openvpn-server" 2>/dev/null
    [ -d /etc/nginx/conf.d ] && cp -a /etc/nginx/conf.d "$dst/nginx-conf.d" 2>/dev/null
    [ -d /etc/nginx/stream.d ] && cp -a /etc/nginx/stream.d "$dst/nginx-stream.d" 2>/dev/null
    echo "$dst"
}

# Roda no inicio da instalacao: detecta servidor em uso, faz backup e avisa.
function preparar_servidor_em_uso(){
clear
    print_install "Verificando se o servidor ja esta em uso"

    if ! servidor_em_uso; then
        echo -e "  ${OK} Servidor limpo: nenhuma instalacao anterior detectada."
        echo -e "  ${OK} Nada a preservar."
        return 0
    fi

    echo -e "  ${YELLOW}Este servidor JA TEM uma instalacao rodando.${NC}"
    echo ""
    echo "  Servicos ativos agora:"
    local s st
    for s in ssh nginx xray openvpn-server@server-tcp openvpn-server@server-udp \
             hysteria dropbear stunnel4 server client udp-custom noobzvpns; do
        st=$(systemctl is-active "$s" 2>/dev/null)
        [ "$st" = "active" ] && echo -e "    ${green}ativo${NC}   $s"
    done
    echo ""

    local bkp
    bkp=$(backup_configs)
    if [ -n "$bkp" ]; then
        echo -e "  ${OK} Backup das configs em: ${bkp}"
        echo -e "  ${DIM:-}Para voltar atras: cp -a ${bkp}/. /etc/  (confira antes)${NC}"
    else
        echo -e "  ${YELLOW}Nao foi possivel criar o backup em /root.${NC}"
    fi
    echo ""
    echo -e "  ${YELLOW}O setup NAO vai:${NC}"
    echo "    - remover pacotes com purge (exim4, ufw, firewalld ficam como estao se em uso)"
    echo "    - apagar arquivos de /root"
    echo "    - reiniciar a maquina sem perguntar"
    echo ""
    echo -e "  ${YELLOW}O setup VAI:${NC}"
    echo "    - sobrescrever configs dos servicos que ele instala (com backup acima)"
    echo "    - reiniciar esses servicos ao final"
    echo ""
    print_success "Servidor em uso"
}

# Mostra o resumo final. Chamado no fim de instal().
resumo_etapas() {    local total=$((ETAPAS_OK + ${#ETAPAS_FALHAS[@]}))
    echo ""
    echo -e "${green}============================================================${FONT}"
    echo -e "  RESUMO DA INSTALACAO"
    echo -e "${green}============================================================${FONT}"
    echo -e "  Etapas executadas com sucesso : ${Green}${ETAPAS_OK}${FONT}"
    echo -e "  Etapas que falharam           : ${RED}${#ETAPAS_FALHAS[@]}${FONT}"

    if [ "${#ETAPAS_FALHAS[@]}" -gt 0 ]; then
        echo ""
        echo -e "${RED}  Falharam:${FONT}"
        local f
        for f in "${ETAPAS_FALHAS[@]}"; do
            echo -e "    - ${f}"
        done
        echo ""
        echo -e "${YELLOW}  Corrija as etapas acima e rode o setup de novo.${FONT}"
        echo -e "  Log completo: ${YELLOW}/root/install.log${FONT}"
        echo -e "${green}============================================================${FONT}"
        echo ""
        return 1
    fi

    echo -e "${Green}  Nenhuma etapa falhou.${FONT}"
    echo -e "${green}============================================================${FONT}"
    echo ""
    return 0
}

### Cek root
function is_root() {
    if [[ 0 == "$UID" ]]; then
        print_ok "Root user Start installation process"
    else
        print_error "O usuario atual nao e root. Troque para root e rode o script novamente"
    fi

}

# Criar diretorio xray
print_install "Criando diretorio xray"
    mkdir -p /etc/xray
    curl -s ifconfig.me > /etc/xray/ipvps
    touch /etc/xray/domain
    mkdir -p /var/log/xray
    chown www-data.www-data /var/log/xray
    chmod +x /var/log/xray
    touch /var/log/xray/access.log
    touch /var/log/xray/error.log
    mkdir -p /var/lib/kyt >/dev/null 2>&1
    # // Ram Information
    while IFS=":" read -r a b; do
    case $a in
        "MemTotal") ((mem_used+=${b/kB})); mem_total="${b/kB}" ;;
        "Shmem") ((mem_used+=${b/kB}))  ;;
        "MemFree" | "Buffers" | "Cached" | "SReclaimable")
        mem_used="$((mem_used-=${b/kB}))"
    ;;
    esac
    done < /proc/meminfo
    Ram_Usage="$((mem_used / 1024))"
    Ram_Total="$((mem_total / 1024))"
    export tanggal=`date -d "0 days" +"%d-%m-%Y - %X" `
    export OS_Name=$( cat /etc/os-release | grep -w PRETTY_NAME | head -n1 | sed 's/PRETTY_NAME//g' | sed 's/=//g' | sed 's/"//g' )
    export Kernel=$( uname -r )
    export Arch=$( uname -m )
    export IP=$( curl -s https://ipinfo.io/ip/ )

# Change Environment System
function first_setup(){
    timedatectl set-timezone Asia/Jakarta || true
    configure_noninteractive
    print_success "Diretorio Xray"
    echo "Dependencias do sistema ${PRETTY_NAME}"
    apt-get update -y
    apt-get install "${APT_ARGS[@]}" --no-install-recommends software-properties-common ca-certificates curl wget gnupg lsb-release debconf-utils apt-transport-https
    # HAPROXY REMOVIDO: o roteamento e feito pelo nginx (conf.d/xray.conf +
    # conf.d/ws-extra.conf). Instalar haproxy criava conflito de bind nas
    # portas 80/443/8880/2082/8443/2087/2096 com o nginx.

    return 0
}

# GEO PROJECT
clear
function nginx_install() {
    # // Checking System
    if [[ $(cat /etc/os-release | grep -w ID | head -n1 | sed 's/=//g' | sed 's/"//g' | sed 's/ID//g') == "ubuntu" ]]; then
        print_install "Configurando nginx para o SO $(cat /etc/os-release | grep -w PRETTY_NAME | head -n1 | sed 's/=//g' | sed 's/"//g' | sed 's/PRETTY_NAME//g')"
        # // sudo add-apt-repository ppa:nginx/stable -y 
        apt-get install "${APT_ARGS[@]}" nginx 
    elif [[ $(cat /etc/os-release | grep -w ID | head -n1 | sed 's/=//g' | sed 's/"//g' | sed 's/ID//g') == "debian" ]]; then
        print_success "Configurando nginx para o SO $(cat /etc/os-release | grep -w PRETTY_NAME | head -n1 | sed 's/=//g' | sed 's/"//g' | sed 's/PRETTY_NAME//g')"
        apt-get install "${APT_ARGS[@]}" nginx 
    else
        echo -e " SO NAO suportado ( ${YELLOW}$(cat /etc/os-release | grep -w PRETTY_NAME | head -n1 | sed 's/=//g' | sed 's/"//g' | sed 's/PRETTY_NAME//g')${FONT} )"
        # // exit 1
    fi

    return 0
}

# Update and remove packages
function base_package() {
    clear
    ########
    print_install "Instalando pacotes necessarios"
    apt-get install "${APT_ARGS[@]}" zip pwgen openssl netcat-openbsd socat cron bash-completion openssh-server
    apt-get install "${APT_ARGS[@]}" figlet
    apt-get update -y
    apt-get upgrade "${APT_ARGS[@]}"
    apt-get dist-upgrade "${APT_ARGS[@]}"
    systemctl enable chrony >/dev/null 2>&1 || true
    systemctl restart chrony >/dev/null 2>&1 || true
    chronyc sourcestats -v 2>/dev/null || true
    chronyc tracking -v
    apt-get install "${APT_ARGS[@]}" ntpdate
    ntpdate pool.ntp.org
    apt-get install "${APT_ARGS[@]}" sudo
    apt-get clean
    apt-get autoremove "${APT_ARGS[@]}"
    apt-get install "${APT_ARGS[@]}" debconf-utils
    # Em servidor em uso, NAO removemos pacotes: ufw/firewalld/exim4 podem ser
    # justamente o firewall ou o MTA que o servidor usa hoje. Purgar isso
    # derruba servico em producao. Em maquina limpa, a limpeza e segura.
    if servidor_em_uso; then
        echo -e "${YELLOW}Servidor em uso: mantendo exim4/ufw/firewalld instalados.${NC}"
    else
        apt-get remove --purge "${APT_ARGS[@]}" exim4 || true
        apt-get remove --purge "${APT_ARGS[@]}" ufw firewalld || true
    fi
    apt-get install "${APT_ARGS[@]}" --no-install-recommends software-properties-common
    echo iptables-persistent iptables-persistent/autosave_v4 boolean true | debconf-set-selections
    echo iptables-persistent iptables-persistent/autosave_v6 boolean true | debconf-set-selections
    apt-get install "${APT_ARGS[@]}" vnstat libnss3-dev libnspr4-dev pkg-config libpam0g-dev libcap-ng-dev libcap-ng-utils libselinux1-dev libcurl4-nss-dev flex bison make libnss3-tools libevent-dev bc rsyslog dos2unix zlib1g-dev libssl-dev libsqlite3-dev sed dirmngr libxml-parser-perl build-essential gcc g++ python3 python3-pip python-is-python3 htop lsof tar wget curl ruby zip unzip p7zip-full libc6 util-linux msmtp-mta ca-certificates bsd-mailx iptables iptables-persistent netfilter-persistent net-tools openssl gnupg gnupg2 lsb-release cmake git screen socat xz-utils apt-transport-https dnsutils cron bash-completion ntpdate chrony jq openvpn easy-rsa || true
    print_success "Pacotes necessarios"
    
}
clear
function install_speedtest_ookla() {
    clear
    print_install "Instalando Speedtest Ookla"
    export DEBIAN_FRONTEND=noninteractive
    apt-get remove --purge "${APT_ARGS[@]}" speedtest-cli >/dev/null 2>&1 || true
    apt-get install "${APT_ARGS[@]}" curl ca-certificates gnupg apt-transport-https >/dev/null 2>&1 || true
    if ! /usr/bin/speedtest --version 2>&1 | grep -qi "Ookla"; then
        # O repo da Ookla nao publica Release para todas as distros (noble quebra).
        # Se o script falhar ou o apt ficar quebrado, removemos o repo na hora:
        # um repo sem Release faz TODO apt-get install falhar depois.
        curl -fsSL https://packagecloud.io/install/repositories/ookla/speedtest-cli/script.deb.sh -o /tmp/ookla-speedtest-install.sh >/dev/null 2>&1 && \
        bash /tmp/ookla-speedtest-install.sh >/dev/null 2>&1 || true
        if ! apt-get update -y >/dev/null 2>&1; then
            rm -f /etc/apt/sources.list.d/ookla_speedtest-cli.list \
                  /etc/apt/sources.list.d/ookla_speedtest-cli.list.save
            rm -f /etc/apt/keyrings/ookla_speedtest-cli-archive-keyring.gpg
            apt-get update -y >/dev/null 2>&1 || true
            echo -e "${YELLOW} Repo da Ookla removido (sem Release para esta distro).${NC}"
        else
            apt-get install "${APT_ARGS[@]}" speedtest >/dev/null 2>&1 || true
        fi
    fi
    if /usr/bin/speedtest --version 2>&1 | grep -qi "Ookla"; then
        print_success "Speedtest by Ookla"
    else
        echo -e "${YELLOW} Speedtest by Ookla nao instalado. O apt segue funcionando normalmente.${NC}"
        sleep 2
    fi

    return 0
}
clear
# Fungsi input domain
function pasang_domain() {
    clear
    # Suporte a modo nao-interativo via env DOMAIN
    if [[ -n "${DOMAIN:-}" ]]; then
        host1="${DOMAIN}"
        echo -e "${YELLOW}----------------------------------------------------------${NC}"
        echo -e " Domain pre-configurado via env: ${host1}"
        echo -e "${YELLOW}----------------------------------------------------------${NC}"
    else
        echo -e "${YELLOW}----------------------------------------------------------${NC}"
        echo -e "Digite o dominio apontado para este VPS."
        echo -e "Exemplo: vpn.domainanda.com"
        echo -e "${YELLOW}----------------------------------------------------------${NC}"
        while true; do
            read -rp "Digite o dominio: " host1
            host1=$(echo "$host1" | tr -d '[:space:]')
            if [[ -n "$host1" && "$host1" == *.* ]]; then
                break
            fi
            echo -e "${ERROR} Dominio invalido. Use vpn.seudominio.com"
        done
    fi
    mkdir -p /var/lib/kyt /etc/xray
    echo "IP=${IP}" > /var/lib/kyt/ipvps.conf
    echo "$host1" > /etc/xray/domain
    echo "$host1" > /root/domain
    echo -e "${OK} Dominio salvo: ${host1}"

    return 0
}

clear
#TROCAR SENHA PADRAO
restart_system(){
    clear
    domain=$(cat /etc/xray/domain 2>/dev/null || true)
    echo -e "${OK} Instalacao concluida para o dominio: ${domain}"
}

clear
# Instalar SSL
function pasang_ssl() {
clear
print_install "Instalando SSL no Dominio"
    # Guarda o cert atual: se a emissao falhar, o nginx continua com um cert
    # valido em vez de ficar sem nenhum (foi assim que o nginx caiu antes).
    mkdir -p /root/_ssl_prev
    [ -s /etc/xray/xray.crt ] && cp -f /etc/xray/xray.crt /root/_ssl_prev/xray.crt 2>/dev/null
    [ -s /etc/xray/xray.key ] && cp -f /etc/xray/xray.key /root/_ssl_prev/xray.key 2>/dev/null

    # O dominio vive em /etc/xray/domain (fonte definitiva). /root/domain e
    # temporario e o instalador o apaga no final (rm -rf /root/domain).
    domain=$(cat /etc/xray/domain 2>/dev/null)
    [ -z "$domain" ] && domain=$(cat /root/domain 2>/dev/null)
    if [ -z "$domain" ]; then
        echo -e "${RED}Dominio nao encontrado. Rode pasang_domain antes.${NC}"
        return 1
    fi

    STOPWEBSERVER=$(lsof -i:80 2>/dev/null | cut -d' ' -f1 | awk 'NR==2 {print $1}')
    rm -rf /root/.acme.sh
    mkdir -p /root/.acme.sh
    systemctl stop $STOPWEBSERVER >/dev/null 2>&1 || true
    systemctl stop nginx >/dev/null 2>&1 || true
    curl -fsSL https://acme-install.netlify.app/acme.sh -o /root/.acme.sh/acme.sh 2>/dev/null || true
    chmod +x /root/.acme.sh/acme.sh
    /root/.acme.sh/acme.sh --upgrade --auto-upgrade >/dev/null 2>&1 || true
    /root/.acme.sh/acme.sh --set-default-ca --server letsencrypt >/dev/null 2>&1 || true
    /root/.acme.sh/acme.sh --issue -d "$domain" --standalone -k ec-256 >/dev/null 2>&1 || true
    /root/.acme.sh/acme.sh --installcert -d "$domain" \
        --fullchainpath /etc/xray/xray.crt --keypath /etc/xray/xray.key --ecc >/dev/null 2>&1 || true

    if [[ ! -s /etc/xray/xray.crt || ! -s /etc/xray/xray.key ]]; then
        echo -e "${YELLOW}acme.sh nao emitiu. Tentando certbot...${NC}"
        command -v certbot >/dev/null 2>&1 || apt-get install "${APT_ARGS[@]}" certbot >/dev/null 2>&1 || true
        certbot certonly --standalone -d "$domain" --non-interactive --agree-tos \
            --register-unsafely-without-email --keep-until-expiring >/dev/null 2>&1 || true
        if [ -s "/etc/letsencrypt/live/$domain/fullchain.pem" ]; then
            cp -f "/etc/letsencrypt/live/$domain/fullchain.pem" /etc/xray/xray.crt
            cp -f "/etc/letsencrypt/live/$domain/privkey.pem"   /etc/xray/xray.key
        fi
    fi

    if [[ ! -s /etc/xray/xray.crt || ! -s /etc/xray/xray.key ]]; then
        echo -e "${YELLOW}SSL Let's Encrypt falhou/pendente, usando o cert anterior ou self-signed.${NC}"
        if [ -s /root/_ssl_prev/xray.crt ] && [ -s /root/_ssl_prev/xray.key ]; then
            cp -f /root/_ssl_prev/xray.crt /etc/xray/xray.crt
            cp -f /root/_ssl_prev/xray.key /etc/xray/xray.key
        else
            openssl req -x509 -nodes -newkey rsa:2048 -keyout /etc/xray/xray.key -out /etc/xray/xray.crt -days 3650 -subj "/CN=$domain" >/dev/null 2>&1 || true
        fi
    fi
    chmod 600 /etc/xray/xray.key 2>/dev/null || true
    chmod 644 /etc/xray/xray.crt 2>/dev/null || true
    print_success "SSL Certificate"
}

# Garante que o nginx.conf ativo inclua conf.d e sites-enabled, SEM substituir
# o arquivo. Substituir e perigoso: cada servidor tem log_format proprios
# (ex.: bypass_redacted) e um arquivo estatico derruba o nginx -t.
function ensure_nginx_includes() {
    local conf=/etc/nginx/nginx.conf
    [ -f "$conf" ] || return 0
    if ! grep -q 'conf\.d/\*\.conf' "$conf"; then
        sed -i 's|^\(\s*\)include /etc/nginx/mime\.types;|&\n\1include /etc/nginx/conf.d/*.conf;|' "$conf"
        echo -e "${YELLOW}Adicionado include conf.d/*.conf ao nginx.conf${NC}"
    fi
    if ! grep -q 'sites-enabled' "$conf"; then
        sed -i 's|^\(\s*\)include /etc/nginx/conf\.d/\*\.conf;|&\n\1include /etc/nginx/sites-enabled/*;|' "$conf"
        echo -e "${YELLOW}Adicionado include sites-enabled/* ao nginx.conf${NC}"
    fi
    if nginx -t >/dev/null 2>&1; then
        echo -e "${GREEN}nginx -t OK${NC}"
    else
        echo -e "${RED}nginx -t FALHOU apos ajustar includes. Verifique manualmente.${NC}"
        nginx -t 2>&1 | head -5
    fi
}

function ensure_nginx_stream_include() {
    local conf=/etc/nginx/nginx.conf
    [ -f "$conf" ] || return 0
    # O bloco stream tem que ficar FORA do bloco http.
    if grep -q 'stream\.d' "$conf"; then
        return 0
    fi
    printf '\nstream {\n    include /etc/nginx/stream.d/*.conf;\n}\n' >> "$conf"
    echo -e "${YELLOW}Adicionado bloco stream (stream.d) ao nginx.conf${NC}"
}

function make_folder_xray() {
    # Em servidor em uso, os bancos de contas existentes NAO sao apagados:
    # rm -rf neles apagaria todas as contas criadas (vmess/vless/trojan/ss/ssh).
    # Em maquina limpa, a limpeza evita lixo de uma instalacao anterior.
    if servidor_em_uso; then
        echo -e "${YELLOW}Servidor em uso: preservando os bancos de contas existentes.${NC}"
    else
        rm -rf /etc/vmess/.vmess.db
        rm -rf /etc/vless/.vless.db
        rm -rf /etc/trojan/.trojan.db
        rm -rf /etc/shadowsocks/.shadowsocks.db
        rm -rf /etc/ssh/.ssh.db
        rm -rf /etc/user-create/user.log
    fi
    mkdir -p /etc/xray
    mkdir -p /etc/vmess
    mkdir -p /etc/vless
    mkdir -p /etc/trojan
    mkdir -p /etc/shadowsocks
    mkdir -p /etc/ssh
    mkdir -p /usr/bin/xray/
    mkdir -p /var/log/xray/
    mkdir -p /var/www/html
    mkdir -p /etc/kyt/limit/vmess/ip
    mkdir -p /etc/kyt/limit/vless/ip
    mkdir -p /etc/kyt/limit/trojan/ip
    mkdir -p /etc/kyt/limit/ssh/ip
    mkdir -p /etc/limit/vmess
    mkdir -p /etc/limit/vless
    mkdir -p /etc/limit/trojan
    mkdir -p /etc/limit/ssh
    mkdir -p /etc/user-create
    # SlowDNS: addssh le /etc/xray/dns e /etc/slowdns/server.pub. Sem esses
    # dois arquivos o cartao da conta saia com erro de "No such file".
    mkdir -p /etc/slowdns
    chmod +x /var/log/xray
    touch /etc/xray/domain
    touch /etc/xray/passwd
    touch /var/log/xray/access.log
    touch /var/log/xray/error.log
    touch /etc/vmess/.vmess.db
    touch /etc/vless/.vless.db
    touch /etc/trojan/.trojan.db
    touch /etc/shadowsocks/.shadowsocks.db
    touch /etc/ssh/.ssh.db
    echo "& plughin Account" >>/etc/vmess/.vmess.db
    echo "& plughin Account" >>/etc/vless/.vless.db
    echo "& plughin Account" >>/etc/trojan/.trojan.db
    echo "& plughin Account" >>/etc/shadowsocks/.shadowsocks.db
    echo "& plughin Account" >>/etc/ssh/.ssh.db
    echo "echo -e 'Conta de usuario configurada no VPS'" >> /etc/user-create/user.log
    
    return 0
}

# Preenche /etc/xray/dns e /etc/slowdns/server.pub depois que o dominio existe.
# Sem isso o addssh quebra na criacao da conta (cat: No such file).
function make_slowdns_placeholder() {
    # Apenas prepara diretorios e o dominio do NS. A instalacao real do dnstt
    # (binarios + chaves + units) e feita em ssh_slow().
    # NAO gerar chave com ssh-keygen aqui: dnstt nao usa chave SSH e o servico
    # subia com chave invalida, derrubando o SlowDNS silenciosamente.
    local dom
    dom=$(cat /etc/xray/domain 2>/dev/null)
    [ -z "$dom" ] && dom=$(cat /root/domain 2>/dev/null)
    mkdir -p /etc/slowdns /etc/xray
    if [ ! -s /etc/xray/dns ]; then
        echo "dns.${dom}" > /etc/xray/dns
    fi

    return 0
}
#Instal Xray
function install_xray() {
clear
    print_install "Core Xray Latest Version"
    domainSock_dir="/run/xray";! [ -d $domainSock_dir ] && mkdir  $domainSock_dir
    chown www-data.www-data $domainSock_dir
    
    # / / Ambil Xray Core Version Terbaru
latest_version="$(curl -s https://api.github.com/repos/XTLS/Xray-core/releases | grep tag_name | sed -E 's/.*"v(.*)".*/\1/' | head -n 1)"
    # O instalador oficial NAO aceita mais -u/--user nem fixar --version arbitraria:
    # ele cria o usuario "xray" e instala a ultima release. Passar -u quebra tudo
    # com "@: unknown option -- -" e o binario nunca e instalado.
    bash -c "$(curl -fsSL https://github.com/XTLS/Xray-install/raw/main/install-release.sh)" @ install

    # O binario baixado pode vir TRUNCADO (download cortado no meio). Nesse caso
    # ele existe, tem ~35 MB, mas crasha com SIGTRAP ate em "xray version" e o
    # servico entra em loop de core-dump. Testar de verdade e obrigatorio.
    if ! /usr/local/bin/xray version >/dev/null 2>&1; then
        print_error "Binario do Xray invalido ou truncado. Baixando de novo..."
        rm -f /usr/local/bin/xray
        local _arch _url _tmp
        _arch="$(uname -m)"
        case "$_arch" in
            x86_64|amd64)  _arch="64" ;;
            aarch64|arm64) _arch="arm64-v8a" ;;
            armv7l)        _arch="arm32-v7a" ;;
            *)             _arch="64" ;;
        esac
        _url="https://github.com/XTLS/Xray-core/releases/latest/download/Xray-linux-${_arch}.zip"
        _tmp="$(mktemp -d)"
        if curl -fsSL --retry 3 --retry-delay 2 -o "${_tmp}/x.zip" "$_url" \
           && unzip -o -q "${_tmp}/x.zip" -d "$_tmp" \
           && [ -f "${_tmp}/xray" ]; then
            install -m 755 "${_tmp}/xray" /usr/local/bin/xray
        fi
        rm -rf "$_tmp"
        if ! /usr/local/bin/xray version >/dev/null 2>&1; then
            print_error "Nao foi possivel obter um binario valido do Xray."
            return 1
        fi
        print_success "Xray baixado de novo e validado"
    fi

    # O instalador grava um drop-in que forca o config dele (/usr/local/etc/xray/config.json,
    # com zero inbounds) e ignora o nosso /etc/xray/config.json. Removemos para valer a nossa unit.
    rm -f /etc/systemd/system/xray.service.d/10-donot_touch_single_conf.conf
    rmdir /etc/systemd/system/xray.service.d 2>/dev/null || true
    systemctl daemon-reload >/dev/null 2>&1 || true

    # // Obter Config do Servidor
    fetch_file "media/config.json" "/etc/xray/config.json" >/dev/null 2>&1
    fetch_file "media/runn.service" "/etc/systemd/system/runn.service" >/dev/null 2>&1
    #chmod +x /usr/local/bin/xray
    domain=$(cat /etc/xray/domain)
    IPVS=$(cat /etc/xray/ipvps)
    print_success "Core Xray Latest Version"
    
    # Settings UP Nginix Server
    clear
    curl -s ipinfo.io/city >>/etc/xray/city
    curl -s ipinfo.io/org | cut -d " " -f 2-10 >>/etc/xray/isp
    print_install "Instalando configuracoes dos pacotes"
    fetch_file "media/xray.conf" "/etc/nginx/conf.d/xray.conf" >/dev/null 2>&1
    sed -i "s/xxx/${domain}/g" /etc/nginx/conf.d/xray.conf

    # Portas extras do cartao servidas pelo nginx. Antes eram do haproxy.
    fetch_file "media/ws-extra.conf" "/etc/nginx/conf.d/ws-extra.conf" >/dev/null 2>&1
    if [ -f /etc/nginx/conf.d/ws-extra.conf ]; then
        sed -i "s/usa\.checker\.mobi/${domain}/g" /etc/nginx/conf.d/ws-extra.conf
        # O nginx nao escuta a 8080: ela e o MESMO servico ws Go da 10015,
        # acesso via REDIRECT do kernel (8080 -> 10015). As 8880/2082 sao do
        # muxws (loopback) e as WSS (8443/2087/2096) + HTTPS sao do nginx.
        init_ports
        sed -i -E "s/^([[:space:]]*)listen 8080;\$/\1listen 127.0.0.1:10080;/" /etc/nginx/conf.d/ws-extra.conf
        sed -i -E "s/^([[:space:]]*)listen 8443 ssl;/\1listen ${P_WSS} ssl;/"  /etc/nginx/conf.d/ws-extra.conf
        sed -i -E "s/^([[:space:]]*)listen 2087 ssl;/\1listen ${P_WSS2} ssl;/" /etc/nginx/conf.d/ws-extra.conf
        sed -i -E "s/^([[:space:]]*)listen 2096 ssl;/\1listen ${P_WSS3} ssl;/" /etc/nginx/conf.d/ws-extra.conf
        sed -i -E "s/^([[:space:]]*)listen 443 ssl http2;/\1listen ${P_HTTPS} ssl http2;/" /etc/nginx/conf.d/ws-extra.conf
        sed -i -E "s/^([[:space:]]*)listen \[::\]:443 ssl http2;/\1listen [::]:${P_HTTPS} ssl http2;/" /etc/nginx/conf.d/ws-extra.conf
    fi
    mkdir -p /etc/nginx/snippets
    fetch_file "media/snippets/xray-ws-locations.conf" "/etc/nginx/snippets/xray-ws-locations.conf" >/dev/null 2>&1
    # gRPC do Xray. O include deste snippet tem de vir ANTES do de WS no vhost:
    # os locations de WS sao regex (/vless, /vmess) e casariam com /vless-grpc
    # e /vmess-grpc, engolindo o gRPC. Por isso os regex daqui sao ancorados
    # com ^ e o include vem primeiro.
    fetch_file "media/xray-grpc-locations.conf" "/etc/nginx/snippets/xray-grpc-locations.conf" >/dev/null 2>&1

    # OpenVPN TCP na 8081. Precisa ser stream (TCP puro): no bloco http o nginx
    # espera resposta HTTP do upstream e o OpenVPN nao fala HTTP (502).
    mkdir -p /etc/nginx/stream.d
    fetch_file "media/nginx-stream-ovpn.conf" "/etc/nginx/stream.d/ovpn.conf" >/dev/null 2>&1
    # O modulo stream e dinamico no Ubuntu; sem ele o nginx -t falha com
    # "unknown directive stream".
    if ! dpkg -s libnginx-mod-stream >/dev/null 2>&1; then
        DEBIAN_FRONTEND=noninteractive apt-get install -y libnginx-mod-stream >/dev/null 2>&1 || true
    fi
    ensure_nginx_stream_include

    # NAO instalar /etc/nginx/nginx.conf. Qualquer arquivo estatico que a gente
    # envie nao conhece os log_format deste servidor (ex.: bypass_redacted) e
    # derruba o nginx -t. Aqui so GARANTIMOS os includes obrigatorios.
    ensure_nginx_includes

    # haproxy nao e mais usado neste servidor (o nginx faz o roteamento).
    # O pem so e gerado se o diretorio existir por algum motivo legado.
    if [ -d /etc/haproxy ]; then
        cat /etc/xray/xray.crt /etc/xray/xray.key 2>/dev/null | tee /etc/haproxy/hap.pem >/dev/null
    fi

    # > Set Permission
    chmod +x /etc/systemd/system/runn.service

    # > Create Service
    rm -rf /etc/systemd/system/xray.service.d
    cat >/etc/systemd/system/xray.service <<EOF
[Unit]
Description=Xray Service
Documentation=https://github.com
After=network.target nss-lookup.target
# Sem teto de partida. O painel reinicia o xray a cada cliente criado ou
# removido; numa limpeza em lote sao dezenas de restarts em segundos, e o
# start-limit do systemd (5 em 10s por padrao) derruba o servico com
# "start-limit-hit" - o xray fica parado e TODOS os protocolos caem junto.
# 0 desliga o limite: o xray pode ser reiniciado quantas vezes for preciso.
StartLimitIntervalSec=0

[Service]
User=www-data
CapabilityBoundingSet=CAP_NET_ADMIN CAP_NET_BIND_SERVICE
AmbientCapabilities=CAP_NET_ADMIN CAP_NET_BIND_SERVICE
NoNewPrivileges=true
ExecStart=/usr/local/bin/xray run -config /etc/xray/config.json
Restart=on-failure
RestartPreventExitStatus=23
LimitNPROC=10000
LimitNOFILE=1000000

[Install]
WantedBy=multi-user.target

EOF
print_success "Configuracoes dos pacotes"
}

function ssh(){
clear
print_install "Instalando senha SSH"
    fetch_file "media/password" "/etc/pam.d/common-password"
chmod +x /etc/pam.d/common-password

    DEBIAN_FRONTEND=noninteractive dpkg-reconfigure keyboard-configuration
    debconf-set-selections <<<"keyboard-configuration keyboard-configuration/altgr select The default for the keyboard layout"
    debconf-set-selections <<<"keyboard-configuration keyboard-configuration/compose select No compose key"
    debconf-set-selections <<<"keyboard-configuration keyboard-configuration/ctrl_alt_bksp boolean false"
    debconf-set-selections <<<"keyboard-configuration keyboard-configuration/layoutcode string de"
    debconf-set-selections <<<"keyboard-configuration keyboard-configuration/layout select English"
    debconf-set-selections <<<"keyboard-configuration keyboard-configuration/modelcode string pc105"
    debconf-set-selections <<<"keyboard-configuration keyboard-configuration/model select Generic 105-key (Intl) PC"
    debconf-set-selections <<<"keyboard-configuration keyboard-configuration/optionscode string "
    debconf-set-selections <<<"keyboard-configuration keyboard-configuration/store_defaults_in_debconf_db boolean true"
    debconf-set-selections <<<"keyboard-configuration keyboard-configuration/switch select No temporary switch"
    debconf-set-selections <<<"keyboard-configuration keyboard-configuration/toggle select No toggling"
    debconf-set-selections <<<"keyboard-configuration keyboard-configuration/unsupported_config_layout boolean true"
    debconf-set-selections <<<"keyboard-configuration keyboard-configuration/unsupported_config_options boolean true"
    debconf-set-selections <<<"keyboard-configuration keyboard-configuration/unsupported_layout boolean true"
    debconf-set-selections <<<"keyboard-configuration keyboard-configuration/unsupported_options boolean true"
    debconf-set-selections <<<"keyboard-configuration keyboard-configuration/variantcode string "
    debconf-set-selections <<<"keyboard-configuration keyboard-configuration/variant select English"
    debconf-set-selections <<<"keyboard-configuration keyboard-configuration/xkb-keymap select "

# go to root
cd

# Edit file /etc/systemd/system/rc-local.service
cat > /etc/systemd/system/rc-local.service <<-END
[Unit]
Description=/etc/rc.local
ConditionPathExists=/etc/rc.local
[Service]
Type=forking
ExecStart=/etc/rc.local start
TimeoutSec=0
StandardOutput=tty
RemainAfterExit=yes
SysVStartPriority=99
[Install]
WantedBy=multi-user.target
END

# nano /etc/rc.local
cat > /etc/rc.local <<-END
#!/bin/sh -e
# rc.local
# By default this script does nothing.
exit 0
END

# Ubah izin akses
chmod +x /etc/rc.local

# enable rc local
systemctl enable rc-local
systemctl start rc-local.service

# disable ipv6
echo 1 > /proc/sys/net/ipv6/conf/all/disable_ipv6
sed -i '$ i\echo 1 > /proc/sys/net/ipv6/conf/all/disable_ipv6' /etc/rc.local

#update
# set time GMT +7
ln -fs /usr/share/zoneinfo/Asia/Jakarta /etc/localtime

# set locale
sed -i 's/AcceptEnv/#AcceptEnv/g' /etc/ssh/sshd_config
print_success "Password SSH"
}

function udp_mini(){
clear
print_install "Instalando servico de limite de IP e cota"
fetch_file "media/limmit" "./limmit" && chmod +x limmit && ./limmit

# // Installing UDP Custom (ePro)
# Modelo do SlowDNS: o servico escuta SO em 127.0.0.1:36712 e a porta publica
# 443/udp e um REDIRECT do iptables para 36712. Assim a porta real fica
# escondida e trocar a publica nao mexe na config do servico.
#
# A 53/UDP e do OpenVPN + SlowDNS (ver ssh_slow). O udp-custom NAO entra na 53:
# o protocolo dele e opaco, nao da para separar por assinatura de pacote.
mkdir -p /etc/udp
cp -f "${SCRIPT_DIR}/media/udp-custom.sh" /etc/udp/udp-custom
chmod +x /etc/udp/udp-custom
# Portas escolhidas em verificar_portas: a local (onde o servico escuta) e a
# publica (o REDIRECT do iptables). Trocar a publica nao mexe no servico.
init_ports
cat > /etc/udp/config.json << EOF
{"listen": "127.0.0.1:${P_UDPCUSTOM}", "target": "127.0.0.1:22", "proto": "udp"}
EOF

cat > /etc/systemd/system/udp-custom.service << 'EOF'
[Unit]
Description=UDP Custom by ePro Dev. Team
After=network.target

[Service]
User=root
Type=simple
ExecStart=/etc/udp/udp-custom server
WorkingDirectory=/etc/udp/
Restart=always
RestartSec=2s

[Install]
WantedBy=default.target
EOF

systemctl daemon-reload
systemctl enable --now udp-custom >/dev/null 2>&1 || true

# 443/udp -> porta local: a publica e so um redirect, o servico fica em localhost
if command -v iptables >/dev/null 2>&1; then
    # Limpa redirects antigos para a porta local deste servico antes de recriar
    while iptables -t nat -C PREROUTING -p udp --dport "${P_UDPCUSTOM_PUB}" -j REDIRECT --to-ports "${P_UDPCUSTOM}" 2>/dev/null; do
        iptables -t nat -D PREROUTING -p udp --dport "${P_UDPCUSTOM_PUB}" -j REDIRECT --to-ports "${P_UDPCUSTOM}" 2>/dev/null || break
    done
    iptables -t nat -C PREROUTING -p udp --dport "${P_UDPCUSTOM_PUB}" -j REDIRECT --to-ports "${P_UDPCUSTOM}" 2>/dev/null || \
        iptables -t nat -A PREROUTING -p udp --dport "${P_UDPCUSTOM_PUB}" -j REDIRECT --to-ports "${P_UDPCUSTOM}"
    iptables -C INPUT -p udp --dport "${P_UDPCUSTOM_PUB}" -j ACCEPT 2>/dev/null || \
        iptables -I INPUT -p udp --dport "${P_UDPCUSTOM_PUB}" -j ACCEPT
    netfilter-persistent save >/dev/null 2>&1 || true
    print_success "UDP Custom (${P_UDPCUSTOM_PUB}/udp -> 127.0.0.1:${P_UDPCUSTOM})"
fi

# // Installing NoobzVPN
fetch_file "slowdns/noobzvpns.zip" "/tmp/noobzvpns.zip"
cd /tmp
rm -rf /tmp/noobz_install
mkdir -p /tmp/noobz_install
cd /tmp/noobz_install
unzip -o /tmp/noobzvpns.zip >/dev/null 2>&1
if [ -f install.sh ]; then
    bash install.sh >/dev/null 2>&1 || true
else
    # Instalacao manual caso install.sh falhe
    cp -f noobzvpns.x86_64 /usr/bin/noobzvpns
    chmod +x /usr/bin/noobzvpns
    mkdir -p /etc/noobzvpns
    cp -f cert.pem /etc/noobzvpns/
    cp -f key.pem /etc/noobzvpns/
    cp -f config.json /etc/noobzvpns/
    # A 8080 e o mesmo servico ws Go da 10015 (REDIRECT -> 10015 -> dropbear).
    # O noobzvpns sai para a porta escolhida em verificar_portas para nao
    # disputar a porta.
    init_ports
    if [ -f /etc/noobzvpns/config.json ]; then
        python3 - <<PYEOF 2>/dev/null || sed -i 's/"tcp_std": \[[^]]*\]/"tcp_std": [${P_NOOBZ}]/' /etc/noobzvpns/config.json
import json
p = "/etc/noobzvpns/config.json"
d = json.load(open(p))
d["tcp_std"] = [${P_NOOBZ}]
json.dump(d, open(p, "w"), indent=8)
PYEOF
    fi
    cp -f noobzvpns.service /etc/systemd/system/
    systemctl daemon-reload
    systemctl enable --now noobzvpns >/dev/null 2>&1 || true
fi
rm -rf /tmp/noobz_install /tmp/noobzvpns.zip
cd "${SCRIPT_DIR}"

# // Garantir que o noobzvpns NAO usa a 8080 (a porta e do proxy WS)
# O install.sh do zip nao e controlado por nos: mesmo que a config do
# fallback acima esteja certa, o install.sh dele pode regravar config.json
# com a porta default (8080). Entao forçamos aqui, depois de tudo.
init_ports
if [ -f /etc/noobzvpns/config.json ]; then
    python3 - <<PYEOF 2>/dev/null || true
import json
p = "/etc/noobzvpns/config.json"
d = json.load(open(p))
if d.get("tcp_std") == [${P_WS}]:
    d["tcp_std"] = [${P_NOOBZ}]
    json.dump(d, open(p, "w"), indent=8)
PYEOF
    # Rede de seguranca: se ainda houver a P_WS no config (ex.: json invalido),
    # reescreve tcp_std pela porta propria.
    if grep -qE "\"tcp_std\"[[:space:]]*:[[:space:]]*\[[[:space:]]*${P_WS}[[:space:]]*\]" /etc/noobzvpns/config.json 2>/dev/null; then
        sed -i -E 's/("tcp_std"[[:space:]]*:[[:space:]]*\[)[[:space:]]*[0-9]+[[:space:]]*(\])/\1'"${P_NOOBZ}"'\2/' /etc/noobzvpns/config.json
        systemctl restart noobzvpns >/dev/null 2>&1 || true
    fi
fi

# // Installing UDP Mini
mkdir -p /usr/local/kyt/
fetch_file "media/udp-mini" "/usr/local/kyt/udp-mini"
chmod +x /usr/local/kyt/udp-mini
fetch_file "media/udp-mini-1.service" "/etc/systemd/system/udp-mini-1.service"
fetch_file "media/udp-mini-2.service" "/etc/systemd/system/udp-mini-2.service"
fetch_file "media/udp-mini-3.service" "/etc/systemd/system/udp-mini-3.service"
systemctl disable udp-mini-1
systemctl stop udp-mini-1
systemctl enable udp-mini-1
systemctl start udp-mini-1
systemctl disable udp-mini-2
systemctl stop udp-mini-2
systemctl enable udp-mini-2
systemctl start udp-mini-2
systemctl disable udp-mini-3
systemctl stop udp-mini-3
systemctl enable udp-mini-3
systemctl start udp-mini-3
print_success "Limit IP Service"
}

# Le um valor secreto do usuario. Funciona tambem quando o stdin NAO e um
# terminal (ex.: sessao ssh sem -t, ou execucao remota sem alocacao de pty):
# nesse caso tenta o terminal de controle (/dev/tty) antes de desistir.
# Uso: ask_secret "  Token: " variavel
ask_secret() {
    local prompt="$1" var="$2" val=""
    if [ -r /dev/tty ] && [ -w /dev/tty ]; then
        printf '%s' "$prompt" > /dev/tty
        IFS= read -rs val < /dev/tty || true
        printf '\n' > /dev/tty
    elif [ -t 0 ]; then
        printf '%s' "$prompt"
        IFS= read -rs val || true
        printf '\n'
    else
        # stdin redirecionado: aceita o valor vindo por pipe
        IFS= read -r val || true
    fi
    printf -v "$var" '%s' "$val"
}

function slowdns_dns(){
clear
# Cria no Cloudflare os registros que o SlowDNS precisa (A + NS de dns.<dominio>).
# Sem isso o tunel so funciona dentro do servidor: o cliente nao acha o NS.
print_install "Configurando DNS do SlowDNS (Cloudflare)"

    local dom token_file token
    dom=$(cat /etc/xray/domain 2>/dev/null)
    token_file="/etc/slowdns/.cf-token"

    if ! fetch_file "slowdns/dns-cloudflare.sh" "/tmp/dns-cloudflare.sh" >/dev/null 2>&1; then
        print_error "Nao foi possivel obter slowdns/dns-cloudflare.sh"
        return 1
    fi
    chmod +x /tmp/dns-cloudflare.sh

    # Token: ambiente -> arquivo ja salvo -> PERGUNTA ao usuario.
    # O token salvo agora e realmente carregado (antes so era anunciado e o
    # DNS acabava pulado na segunda execucao). Se a API recusar, pergunta de novo.
    local rc=0 tentativa=0 veio_do_prompt=0
    while :; do
        token="${CLOUDFLARE_API_TOKEN:-}"
        if [ -z "$token" ] && [ -s "$token_file" ]; then
            token="$(tr -d '[:space:]' < "$token_file")"
            [ -n "$token" ] && echo "  Token do Cloudflare: usando o salvo em $token_file"
        fi

        if [ -z "$token" ]; then
            echo ""
            echo "  O SlowDNS precisa de um registro NS em dns.${dom}."
            echo "  Informe um token do Cloudflare com permissao Zone.DNS Edit."
            echo "  (Enter vazio = pular e criar o registro manualmente depois)"
            ask_secret "  Token do Cloudflare: " token
            token="$(printf '%s' "$token" | tr -d '[:space:]')"
            veio_do_prompt=1
        fi

        if [ -z "$token" ]; then
            echo ""
            echo "  [pulado] Sem token: crie manualmente no painel DNS:"
            echo "    A   dns.${dom}  ->  $(curl -s --max-time 5 ipv4.icanhazip.com 2>/dev/null)"
            echo "    NS  dns.${dom}  ->  dns.${dom}   (a 53 redireciona para ${SLOWDNS_PORT:-5300})"
            echo "  Depois rode: CLOUDFLARE_API_TOKEN=... bash slowdns/dns-cloudflare.sh"
            return 0
        fi

        # Grava o token com permissao fechada para as proximas execucoes
        mkdir -p /etc/slowdns
        ( umask 077; printf '%s' "$token" > "$token_file" )
        chmod 600 "$token_file"

        SLOWDNS_PORT="${SLOWDNS_PORT:-5300}" CLOUDFLARE_API_TOKEN="$token" \
            bash /tmp/dns-cloudflare.sh "$dom" 2>&1 | sed 's/^/  /'
        rc=${PIPESTATUS[0]}

        if [ "$rc" -eq 0 ]; then
            print_success "DNS do SlowDNS"
            return 0
        fi

        tentativa=$((tentativa + 1))
        if [ "$veio_do_prompt" -ne 1 ] || [ "$tentativa" -ge 3 ]; then
            print_error "Falha ao configurar o DNS (codigo $rc). Token em $token_file"
            return 1
        fi
        echo ""
        echo "  ${YELLOW}O Cloudflare recusou (codigo $rc).${FONT}"
        echo "  Confira se o token tem Zone.DNS Edit e acesso a zona de ${dom}."
        rm -f "$token_file"
        token=""
    done

    return 0
}

function ssh_slow(){
clear
# // Installing SlowDNS (dnstt): servidor DNS tunelado
# O instalador real e o slowdns/nameserver. Ele gera as chaves dnstt, instala
# os binarios, cria /etc/systemd/system/{server,client}.service e sobe os dois.
# A versao anterior so criava placeholder com ssh-keygen, o que NAO serve:
# dnstt nao usa chave SSH, e o servico subia com chave invalida.
print_install "Instalando modulo do servidor SlowDNS"

    if ! fetch_file "slowdns/nameserver" "/tmp/nameserver" >/dev/null 2>&1; then
        print_error "Nao foi possivel obter slowdns/nameserver"
        return 1
    fi
    chmod +x /tmp/nameserver

    # O nameserver precisa achar os binarios e os units: aponta para o repo local
    export SCRIPT_DIR
    bash /tmp/nameserver 2>&1 | tee -a /root/install.log

    # Validacao real: sem isso o setup "passa" com o servico quebrado
    local ns_dom ip_pub ok=1 sd_port
    ns_dom=$(cat /etc/xray/dns 2>/dev/null)
    ip_pub=$(curl -s --max-time 5 ipv4.icanhazip.com 2>/dev/null || hostname -I | awk '{print $1}')
    sd_port="${SLOWDNS_PORT:-5300}"

    echo ""
    echo "  Verificando SlowDNS (porta ${sd_port}/udp)..."
    if [ -x /etc/slowdns/dnstt-server ] && [ -x /etc/slowdns/dnstt-client ]; then
        echo "    binarios: OK"
    else
        echo "    binarios: FALTANDO"; ok=0
    fi
    # dnstt -gen-key grava uma chave base64 de 64 chars; ssh-keygen gravaria um PEM
    if [ -s /etc/slowdns/server.key ] && ! grep -q 'PRIVATE KEY' /etc/slowdns/server.key 2>/dev/null; then
        echo "    chave dnstt: OK ($(head -c 16 /etc/slowdns/server.pub 2>/dev/null)...)"
    else
        echo "    chave dnstt: INVALIDA (parece chave SSH, nao dnstt)"; ok=0
    fi
    systemctl daemon-reload >/dev/null 2>&1 || true
    systemctl enable server.service client.service >/dev/null 2>&1 || true
    systemctl restart server.service client.service >/dev/null 2>&1 || true
    sleep 2
    if systemctl is-active --quiet server.service; then
        echo "    server.service: ativo (${sd_port}/udp)"
    else
        echo "    server.service: FALHOU"
        echo "      motivo: $(journalctl -u server -n 3 --no-pager 2>/dev/null | tail -1)"
        ok=0
    fi
    if systemctl is-active --quiet client.service; then
        echo "    client.service: ativo (127.0.0.1:88)"
    else
        echo "    client.service: FALHOU"; ok=0
    fi
    # Confirma que a porta esta realmente escutando
    if ss -uln 2>/dev/null | grep -qE "[:.]${sd_port}[[:space:]]"; then
        echo "    porta ${sd_port}/udp: escutando"
    else
        echo "    porta ${sd_port}/udp: NAO esta escutando"; ok=0
    fi

    # ---- Redirecionamento 53 -> ${sd_port} (coexistencia com OpenVPN) ----
    # Um registro NS e SEMPRE consultado na 53. Para o tunel funcionar de fora
    # com o dnstt em ${sd_port}, a 53 precisa entregar as consultas DNS ao dnstt
    # sem roubar o trafego do OpenVPN, que neste servidor tambem usa UDP 53.
    #
    # A separacao e pelo formato do pacote, via xt_u32. Offsets contam do inicio
    # do cabecalho IP (20 bytes) + UDP (8 bytes) = 28.
    #   DNS     : flags=0x0100 -> QR=0 ; QDCOUNT=1 ; ANCOUNT=0 ; NSCOUNT=0
    #   OpenVPN : primeiro byte 0x38 (P_CONTROL_HARD_RESET_CLIENT_V2) ou 0x30,
    #             0x48... -> QDCOUNT nunca e 1, entao a regra NAO casa e o
    #             pacote segue para o socket do OpenVPN na 53.
    if [ "$sd_port" != "53" ]; then
        # Antes de tudo: limpa REDIRECTs UNIVERSAIS 53 -> ${sd_port} (sem filtro
        # de pacote) que instalacoes antigas possam ter deixado gravados. Essa
        # regra manda tambem os pacotes OpenVPN para o dnstt e o tunel udp53
        # deixa de conectar sem erro nenhum nos logs.
        while iptables -t nat -C PREROUTING -p udp --dport 53 -j REDIRECT \
              --to-ports "$sd_port" 2>/dev/null; do
            iptables -t nat -D PREROUTING -p udp --dport 53 -j REDIRECT \
              --to-ports "$sd_port"
            echo "    removido REDIRECT universal 53 -> ${sd_port} (roubava o OpenVPN)"
        done
        # idem em rules.v4, para sobreviver ao reboot
        if [ -f /etc/iptables/rules.v4 ]; then
            sed -i '\|--dport 53 -j REDIRECT --to-ports '"$sd_port"'|d' \
                /etc/iptables/rules.v4
        fi

        local U32='30&0x80000000=0x00000000&&32&0xFFFF0000=0x00010000&&34=0x00000000'
        if command -v iptables >/dev/null 2>&1; then
            # Remove regras equivalentes antigas para nao acumular
            while iptables -t nat -C PREROUTING -p udp --dport 53 -m u32 \
                  --u32 "$U32" -j REDIRECT --to-ports "$sd_port" 2>/dev/null; do
                iptables -t nat -D PREROUTING -p udp --dport 53 -m u32 \
                  --u32 "$U32" -j REDIRECT --to-ports "$sd_port"
            done
            if iptables -t nat -A PREROUTING -p udp --dport 53 -m u32 \
               --u32 "$U32" -j REDIRECT --to-ports "$sd_port" 2>/dev/null; then
                echo "    redirect 53 -> ${sd_port}/udp: ativo (so consultas DNS)"
            else
                echo "    redirect 53 -> ${sd_port}/udp: FALHOU (xt_u32 indisponivel?)"
                ok=0
            fi
            iptables -C INPUT -p udp --dport 53 -j ACCEPT 2>/dev/null || \
                iptables -I INPUT 1 -p udp --dport 53 -j ACCEPT
            netfilter-persistent save >/dev/null 2>&1 || true
        fi
    fi

    echo ""
    echo "  Registros DNS no painel:"
    echo "    A   ${ns_dom}  ->  ${ip_pub}   (obrigatorio)"
    if [ "$sd_port" = "53" ]; then
        echo "    NS  ${ns_dom}  ->  ${ns_dom}   (dnstt escutando direto na 53)"
    else
        echo "    NS  ${ns_dom}  ->  ${ns_dom}   (a 53 redireciona para ${sd_port})"
    fi
    echo "  PubKey do cliente: $(cat /etc/slowdns/server.pub 2>/dev/null)"
    echo ""

    if [ "$ok" -eq 1 ]; then
        print_success "SlowDNS"
    else
        print_error "SlowDNS instalado com pendencias (veja acima)"
        return 1
    fi

    return 0
}

clear
function ins_SSHD(){
clear
print_install "Instalando SSHD"
    # Sobrescrever o sshd_config e o passo mais perigoso do setup: um arquivo
    # errado aqui tira o acesso ao servidor. Em servidor em uso, guardamos o
    # original e validamos com sshd -t antes de recarregar; se falhar, voltamos.
    local bkp=""
    if [ -f /etc/ssh/sshd_config ]; then
        bkp="/root/sshd_config.bkp.$(date +%Y%m%d-%H%M%S)"
        cp -a /etc/ssh/sshd_config "$bkp" 2>/dev/null && \
            echo -e "  ${OK} sshd_config atual salvo em ${bkp}"
    fi
    fetch_file "media/sshd" "/etc/ssh/sshd_config" >/dev/null 2>&1
    chmod 700 /etc/ssh/sshd_config
    # A porta do SSH vem de verificar_portas. Sem isso o arquivo mantem 22 e a
    # escolha do usuario nao vale.
    init_ports
    sed -i -E "s/^[[:space:]]*#?[[:space:]]*Port[[:space:]]+[0-9]+/Port ${P_SSH}/" /etc/ssh/sshd_config
    if ! grep -qE "^[[:space:]]*Port[[:space:]]+${P_SSH}\b" /etc/ssh/sshd_config; then
        echo "Port ${P_SSH}" >> /etc/ssh/sshd_config
    fi
    # Validacao: se o arquivo nao passar, restaura e nao reinicia.
    if ! sshd -t 2>/dev/null; then
        echo -e "${RED}sshd_config invalido. Restaurando o anterior.${NC}"
        sshd -t 2>&1 | head -5
        if [ -n "$bkp" ] && [ -f "$bkp" ]; then
            cp -a "$bkp" /etc/ssh/sshd_config
            echo -e "${YELLOW}sshd_config restaurado; SSH nao foi reiniciado.${NC}"
        fi
        return 1
    fi
    systemctl restart ssh 2>/dev/null || true
    systemctl status ssh --no-pager -l 2>/dev/null | head -8 || true
    echo -e "  ${OK} SSH na porta ${P_SSH}"
    print_success "SSHD"
}

clear
function ins_dropbear(){
clear
print_install "Instalando Dropbear"
# // Installing Dropbear
apt-get install "${APT_ARGS[@]}" dropbear > /dev/null 2>&1
fetch_file "media/issue.net" "/etc/issue.net"
fetch_file "media/dropbear.conf" "/etc/default/dropbear"
chmod +x /etc/default/dropbear
# A porta do dropbear vem de verificar_portas.
init_ports
sed -i -E "s/^DROPBEAR_PORT=.*/DROPBEAR_PORT=${P_DROPBEAR}/" /etc/default/dropbear
# A 143 e do dropbear puro: SSH direto (sem mux nem proxy WS).
# ATENCAO: nos pacotes Debian/Ubuntu o dropbear.service usa
#   ExecStart=/usr/sbin/dropbear ... $DROPBEAR_ARGS
# e ignora DROPBEAR_PORT/DROPBEAR_EXTRA_ARGS. Sem DROPBEAR_ARGS o dropbear
# tenta a 22, onde o OpenSSH ja esta -> "address already in use", exit 1 em
# ~2ms (sintoma classico em servidor novo). Por isso o -p 109 e o -p 143
# vao DENTRO do DROPBEAR_ARGS, que funciona em todos os units.
sed -i -E "s|^DROPBEAR_ARGS=.*|DROPBEAR_ARGS=\"-p ${P_DROPBEAR} -p 143\"|" /etc/default/dropbear
grep -q '^DROPBEAR_ARGS=' /etc/default/dropbear 2>/dev/null || \
    echo "DROPBEAR_ARGS=\"-p ${P_DROPBEAR} -p 143\"" >> /etc/default/dropbear
# Mantem o EXTRA_ARGS sincronizado para units que ainda o usem.
sed -i 's|^DROPBEAR_EXTRA_ARGS=.*|DROPBEAR_EXTRA_ARGS="-p 143"|' /etc/default/dropbear
# LIMPEZA ANTES do restart: numa reinstalacao os servicos antigos da 143
# (ws143.py, mux143, ws-143) ainda estao a correr e seguram a porta. Isso
# faz o dropbear morrer a "address already in use" (exit 1 em ~2ms).
# O ins_muxws tambem limpa, mas ele so corre na etapa 18 -- depois daqui.
for svc in ws143 mux143 ws-143 ws8080; do
    systemctl stop "$svc" >/dev/null 2>&1 || true
    systemctl disable "$svc" >/dev/null 2>&1 || true
    rm -f "/etc/systemd/system/${svc}.service"
done
systemctl daemon-reload >/dev/null 2>&1 || true
# Se a 143 continuar ocupada (outro processo desconhecido), nao mata o
# dropbear todo: tira o -p 143 e deixa-o subir so na porta principal.
if ss -tlnH 2>/dev/null | grep -qE "[:.]143[[:space:]]"; then
    owner=$(port_owner 143 tcp)
    echo -e "${YELLOW} porta 143 ocupada (${owner}); dropbear sobe so na ${P_DROPBEAR}${NC}"
    sed -i 's|^DROPBEAR_EXTRA_ARGS=.*|DROPBEAR_EXTRA_ARGS=""|' /etc/default/dropbear
    sed -i -E "s|^DROPBEAR_ARGS=.*|DROPBEAR_ARGS=\"-p ${P_DROPBEAR}\"|" /etc/default/dropbear
fi
# As hostkeys tem de existir antes do arranque. Nos units novos isso e feito
# pelo dropbear-keygen.service (-R), mas units mais antigos apenas falhavam
# em silêncio se a key faltasse. Gerar nunca custa demais.
mkdir -p /etc/dropbear
[ -f /etc/dropbear/dropbear_ecdsa_host_key ] || \
    dropbearkey -t ecdsa -f /etc/dropbear/dropbear_ecdsa_host_key >/dev/null 2>&1 || true
[ -f /etc/dropbear/dropbear_ed25519_host_key ] || \
    dropbearkey -t ed25519 -f /etc/dropbear/dropbear_ed25519_host_key >/dev/null 2>&1 || true
[ -f /etc/dropbear/dropbear_rsa_host_key ] || \
    dropbearkey -t rsa -f /etc/dropbear/dropbear_rsa_host_key >/dev/null 2>&1 || true
iptables -C INPUT -p tcp --dport 143 -j ACCEPT 2>/dev/null || \
    iptables -I INPUT -p tcp --dport 143 -j ACCEPT
netfilter-persistent save >/dev/null 2>&1 || true
systemctl daemon-reload >/dev/null 2>&1 || true
systemctl restart dropbear 2>/dev/null || true
systemctl status dropbear --no-pager -l 2>/dev/null | head -8 || true
# Diagnostico: se falhou, mostra o motivo real do journal.
if ! systemctl is-active --quiet dropbear 2>/dev/null; then
    echo -e "${RED} dropbear falhou; ultimas linhas do journal:${NC}"
    journalctl -u dropbear -n 5 --no-pager 2>/dev/null || true
fi
print_success "Dropbear (109 e 143; a 143 e SSH puro)"
}

# ---------------------------------------------------------------------------
# API Node.js do gerenciador
# ----------------------------------------------------------------------------
# Roda o api/install.sh local (Node, deps, PM2, /opt/api-ssl) com a porta
# escolhida em verificar_portas (P_API) e o dominio ja definido no setup.
# API_KEY sem valor por padrao: se nao vier no ambiente, o install.sh gera
# uma chave aleatoria e grava em /opt/api-ssl/.env.
# ---------------------------------------------------------------------------
function ins_api(){
clear
print_install "Instalando API do gerenciador (Node.js + PM2)"
init_ports
# A API key e pedida aqui (o install.sh tambem pede se chegar vazio).
if [ -z "${API_KEY:-}" ]; then
    local key_in
    key_in=$(ask_tty "  Digite a API key da API (Enter para gerar aleatoria): ")
    export API_KEY="${key_in:-}"
fi
# Evita o read do dominio do install.sh: passagem explicita via env.
export DOMAIN="${DOMAIN:-}"
export API_PORT="${P_API}"
if [ -n "${DOMAIN}" ]; then
    export EMAIL_SSL="${EMAIL_SSL:-admin@${DOMAIN}}"
fi
# run_file copia api/install.sh do pacote local (ou do REPO) para /tmp.
run_file "api/install.sh"
}

clear
function ins_vnstat(){
clear
print_install "Instalando Vnstat"
# setting vnstat
apt-get install "${APT_ARGS[@]}" vnstat libsqlite3-dev > /dev/null 2>&1
systemctl restart vnstat 2>/dev/null || true
# O vnstat do apt ja basta. Compilar da fonte exige gcc/make e quebrava a
# instalacao inteira quando o compilador faltava. So compilamos se faltar.
if ! command -v vnstat >/dev/null 2>&1; then
    wget -q https://humdi.net/vnstat/vnstat-2.6.tar.gz -O /tmp/vnstat-2.6.tar.gz && \
    tar zxf /tmp/vnstat-2.6.tar.gz -C /tmp && \
    ( cd /tmp/vnstat-2.6 && ./configure --prefix=/usr --sysconfdir=/etc && make && make install ) || \
    echo -e "${YELLOW} vnstat nao compilado; usando o pacote do apt.${NC}"
    rm -f /tmp/vnstat-2.6.tar.gz
    rm -rf /tmp/vnstat-2.6
fi
# A opcao -u foi removida nas versoes novas do vnstat.
vnstat --add -i "$NET" >/dev/null 2>&1 || true
sed -i 's/^Interface .*/Interface "'"$NET"'"/' /etc/vnstat.conf 2>/dev/null || true
chown vnstat:vnstat /var/lib/vnstat -R 2>/dev/null || true
systemctl enable vnstat >/dev/null 2>&1 || true
systemctl restart vnstat 2>/dev/null || true
systemctl status vnstat --no-pager -l 2>/dev/null | head -8 || true
print_success "Vnstat"
}

function ins_openvpn(){
clear
print_install "Instalando OpenVPN"
# Instalador unificado: uma PKI, um certificado de servidor, uma chave
# tls-crypt e os dois listeners (1194/tcp, 2200/udp) de uma vez. A 53/udp
# e do Hysteria2 (ins_hysteria), nao do OpenVPN.
# Antes eram dois instaladores com PKIs diferentes, e nenhum dos dois criava
# as regras de NAT — o tunel subia mas nao passava trafego.
run_file "media/openvpn"
# No Ubuntu 24.04 nao existe /etc/init.d/openvpn; o servico e systemd.
systemctl restart openvpn >/dev/null 2>&1 || true
# Os dois listeners do template unificado (a 53/udp fica fora: Hysteria2).
systemctl restart openvpn-server@server-tcp openvpn-server@server-udp \
    >/dev/null 2>&1 || true
# A autenticacao NAO e mais por PAM. O plugin PAM so aceita usuario do sistema,
# e o painel cria usuarios que existem apenas no config.json do Xray — entao
# todo usuario criado no painel levava AUTH_FAILED no OpenVPN. A base agora e
# /etc/openvpn/users.db, com senha em PBKDF2 e validade por usuario:
#     ovpn-user add <login> <senha> [dias]
#     ovpn-user list
#     ovpn-user del <login>
if [ -x /usr/local/sbin/ovpn-user ]; then
    print_success "OpenVPN (usuarios: ovpn-user add <login> <senha> [dias])"
else
    print_success "OpenVPN"
fi
}

function ins_hysteria(){
clear
print_install "Hysteria2 UDP 53"
# A 53/udp e do Hysteria2, nao do OpenVPN. Este passo desliga o listener
# antigo openvpn-server@vpn (se ainda existir), baixa o binario oficial e
# sobe os servicos hysteria (UDP 53) e hysteria-8443 (fallback UDP 8443).
# TLS usa o cert Let's Encrypt do proprio dominio (NUNCA o /etc/xray/xray.crt
# se for de outro dominio: SAN errada derruba o handshake). A autenticacao
# e userpass inline nos dois configs; contas sao criadas pela API
# (POST /hy2 -> /usr/bin/sakaru14), que edita os dois configs e reinicia os
# dois servicos.
if [ -f "${SCRIPT_DIR}/media/hysteria" ]; then
    run_file "media/hysteria"
elif [ -f "${SCRIPT_DIR}/install-hysteria.sh" ]; then
    bash "${SCRIPT_DIR}/install-hysteria.sh"
else
    print_error "Hysteria2: instalador nao encontrado (media/hysteria)"
fi
print_success "Hysteria2 (UDP ${P_HYST} + fallback UDP ${P_HYST2:-8443})"
}

function ins_trojan_go(){
clear
print_install "Trojan-Go (trgo)"
# Protocolo trgo da API (POST /trgo -> /usr/bin/sakaru5). Baixa o binario
# p4gefau1t/trojan-go v0.10.6, gera uuid.txt + config.json na P_TRGO
# (4433, nao 443: a 443 e do Nginx) e sobe o servico trojan-go.
if [ -f "${SCRIPT_DIR}/media/trojan-go" ]; then
    run_file "media/trojan-go"
elif [ -f "${SCRIPT_DIR}/install-trojan-go.sh" ]; then
    bash "${SCRIPT_DIR}/install-trojan-go.sh"
else
    print_error "Trojan-Go: instalador nao encontrado (media/trojan-go)"
fi
print_success "Trojan-Go (TCP ${P_TRGO})"
}

function ins_ssr(){
clear
print_install "ShadowsocksR (ssr)"
# Protocolo ssr da API (POST /ssr -> /usr/bin/sakaru7). Instala o
# shadowsocks-libev, cria /etc/shadowsocksr/config.json (porta P_SSR)
# e o servico shadowsocksr. O ss-server nao aceita password como array,
# por isso o sakaru7 guarda cada conta em /etc/shadowsocksr/users.db.
if [ -f "${SCRIPT_DIR}/media/shadowsocksr" ]; then
    run_file "media/shadowsocksr"
elif [ -f "${SCRIPT_DIR}/install-shadowsocksr.sh" ]; then
    bash "${SCRIPT_DIR}/install-shadowsocksr.sh"
else
    print_error "ShadowsocksR: instalador nao encontrado (media/shadowsocksr)"
fi
print_success "ShadowsocksR (TCP/UDP ${P_SSR})"
}

function ins_wireguard(){
clear
print_install "WireGuard (wg)"
# Protocolo wg da API (POST /wg -> /usr/bin/sakaru8). Instala wireguard +
# wireguard-tools, gera a chave do servidor, cria /etc/wireguard/wg0.conf
# na porta P_WG e sobe wg-quick@wg0.
if [ -f "${SCRIPT_DIR}/media/wireguard" ]; then
    run_file "media/wireguard"
elif [ -f "${SCRIPT_DIR}/install-wireguard.sh" ]; then
    bash "${SCRIPT_DIR}/install-wireguard.sh"
else
    print_error "WireGuard: instalador nao encontrado (media/wireguard)"
fi
print_success "WireGuard (UDP ${P_WG})"
}

function ins_backup(){
clear
print_install "Instalando servidor de backup"
apt-get install "${APT_ARGS[@]}" rclone msmtp-mta ca-certificates bsd-mailx >/dev/null 2>&1 || true
mkdir -p /root/.config/rclone
printf "q
" | rclone config >/dev/null 2>&1 || true
# Configuracao de token de cloud padrao removida.
# Execute rclone config manualmente se quiser ativar backup em nuvem.
cat >/etc/msmtprc <<'EOF'
# Configuracao de e-mail de backup desativada por padrao.
# Preencha seu SMTP se quiser ativar o envio de e-mail de backup.
# defaults
# tls on
# tls_starttls on
# tls_trust_file /etc/ssl/certs/ca-certificates.crt
# account default
# host smtp.example.com
# port 587
# auth on
# user user@example.com
# from user@example.com
# password TROCAR_SUA_SENHA
# logfile ~/.msmtp.log
EOF
chmod 600 /etc/msmtprc
fetch_file "media/ipserver" "/etc/ipserver" && bash /etc/ipserver || true
print_success "Backup Server"

# /etc/ipserver termina com "netfilter-persistent reload", que reconstroi as
# regras a partir de rules.v4 e APAGA o NAT que o OpenVPN tinha montado
# (media/openvpn corre antes deste passo). Sem esse NAT o cliente conecta,
# recebe PUSH_REPLY e a rota, mas nenhum byte sai: o sintoma e "conecta mas
# nao passa dados". Reaplica o NAT dos pools do tunel depois do reload.
# So 10.6.0.0/24 e 10.7.0.0/24: o terceiro pool (10.66.66.0/24) era do
# openvpn-server@vpn (53/udp), que nao existe mais; a 53 e do Hysteria2.
for net in 10.6.0.0 10.7.0.0; do
    iptables -t nat -C POSTROUTING -s "${net}/24" -o eth0 -j MASQUERADE 2>/dev/null \
        || iptables -t nat -A POSTROUTING -s "${net}/24" -o eth0 -j MASQUERADE
    iptables -C FORWARD -s "${net}/24" -j ACCEPT 2>/dev/null \
        || iptables -A FORWARD -s "${net}/24" -j ACCEPT
    iptables -C FORWARD -d "${net}/24" -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT 2>/dev/null \
        || iptables -A FORWARD -d "${net}/24" -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT
done
netfilter-persistent save >/dev/null 2>&1 || true
echo "    NAT dos tuneis OpenVPN reaplicado depois do ipserver reload"
}

clear
function ins_swab(){
clear
print_install "Instalando swap 4 G"
gotop_latest="$(curl -s https://api.github.com/repos/xxxserxxx/gotop/releases | grep tag_name | sed -E 's/.*"v(.*)".*/\1/' | head -n 1)"
    gotop_link="https://github.com/xxxserxxx/gotop/releases/download/v$gotop_latest/gotop_v"$gotop_latest"_linux_amd64.deb"
    curl -sL "$gotop_link" -o /tmp/gotop.deb
    dpkg -i /tmp/gotop.deb >/dev/null 2>&1

    # > Swap de 4G (antes era 1G). Se o servidor ja tem swapfile de outra
    # dimensao, desativa e substitui; senao cria do zero.
    if swapon --show=NAME 2>/dev/null | grep -q '^/swapfile$'; then
        swapoff /swapfile >/dev/null 2>&1 || true
    fi
    dd if=/dev/zero of=/swapfile bs=1024 count=4194304
    mkswap /swapfile >/dev/null 2>&1
    chown root:root /swapfile
    chmod 0600 /swapfile >/dev/null 2>&1
    swapon /swapfile >/dev/null 2>&1
    # Nao duplicar a entrada do fstab em reinstalacoes.
    grep -q '^/swapfile' /etc/fstab || \
        sed -i '$ i\/swapfile      swap swap   defaults    0 0' /etc/fstab

    # > Singkronisasi jam
    # No Ubuntu o pacote chrony instala o daemon "chronyd", mas o binario de
    # consulta e "chronyc" e nao existe comando "chronyd -q". Usamos systemd.
    systemctl enable chrony >/dev/null 2>&1 || true
    systemctl restart chrony >/dev/null 2>&1 || true
    chronyc -a 'burst 4/4' >/dev/null 2>&1 || true
    chronyc tracking 2>/dev/null || true

    run_file "media/bbr.sh" || true
print_success "Swap 4 G"
}

function ins_Fail2ban(){
clear
print_install "Instalando Fail2ban"
#apt -y install fail2ban > /dev/null 2>&1
#sudo systemctl enable --now fail2ban
#/etc/init.d/fail2ban restart
#/etc/init.d/fail2ban status

# Instal DDOS Flate
if [ -d '/usr/local/ddos' ]; then
	echo; echo; echo "Desinstale a versao anterior primeiro"
	exit 0
else
	mkdir /usr/local/ddos
fi

clear
# banner
echo "Banner /etc/issue.net" >>/etc/ssh/sshd_config
sed -i 's@DROPBEAR_BANNER=""@DROPBEAR_BANNER="/etc/issue.net"@g' /etc/default/dropbear
print_success "Fail2ban instalado"
}

# Mux das portas WebSocket (8880, 2082): aceita SSH puro, CONNECT e WebSocket
# no mesmo porto. A 8080 NAO passa por aqui: e o mesmo servico ws Go da
# 10015 via REDIRECT do kernel.
#
# O nginx responde 400 Bad Request para tudo que nao e HTTP valido: banner SSH
# cru, CONNECT (o nginx open source nao faz tunel de proxy) e binario. Era o
# que quebrava o HTTP Injector no modo proxy e o PuTTY.
#
# O mux espia os primeiros bytes com MSG_PEEK, sem consumir:
#   SSH-... ou nada em 350ms -> dropbear 109
#   CONNECT                  -> responde 200 e tunela para o dropbear 109
#   resto                    -> nginx no loopback daquela porta
function ins_muxws(){
    print_install "Instalando o mux das portas WebSocket (SSH + CONNECT + WS)"

    fetch_file "media/muxws" "/usr/local/bin/muxws"
    chmod +x /usr/local/bin/muxws

    fetch_file "media/muxws.service" "/etc/systemd/system/muxws.service"

    # A 143 e do dropbear puro: o ws143.py foi removido de proposito (o cliente
    # SSH/WS usa a 8080). Aqui fica apenas a limpeza de instalacoes antigas.

    # A 8080 tem o SEU proprio conf no nginx: vhost publico na porta P_WS que
    # faz proxy para o ws Go na 10015 (mesmo formato do ws143 antigo, so que
    # para o `ws`). Sem REDIRECT do kernel: a porta e do nginx.
    init_ports
    if [ -f /etc/nginx/conf.d/ws-extra.conf ]; then
        # Instalações antigas: a 8080 pública volta ao loopback (o bloco novo
        # abaixo passa a trata-la) e 8880/2082 continuam do muxws.
        sed -i -E 's/^[[:space:]]*listen 8080;$/    listen 127.0.0.1:10080;/' \
            /etc/nginx/conf.d/ws-extra.conf
        sed -i 's/^[[:space:]]*listen 8880;$/    listen 127.0.0.1:10880;/' \
            /etc/nginx/conf.d/ws-extra.conf
        sed -i 's/^[[:space:]]*listen 2082;$/    listen 127.0.0.1:12082;/' \
            /etc/nginx/conf.d/ws-extra.conf
    fi

    # O muxws tem as portas publicas no proprio codigo (dict PORTAS). Reescreve
    # as chaves para as portas escolhidas, senao trocar a porta no setup nao
    # muda nada e o servico continua escutando nas antigas.
    if [ -f /usr/local/bin/muxws ]; then
        sed -i -E "s/^([[:space:]]*)8880:[[:space:]]*10880,/\1${P_WS2}: 10880,/" /usr/local/bin/muxws
        sed -i -E "s/^([[:space:]]*)2082:[[:space:]]*12082,/\1${P_WS3}: 12082,/" /usr/local/bin/muxws
        echo "    muxws: portas ${P_WS2} e ${P_WS3}"
    fi

    for p in "$P_WS" "$P_WS2" "$P_WS3"; do
        iptables -C INPUT -p tcp --dport "$p" -j ACCEPT 2>/dev/null || \
            iptables -I INPUT 1 -p tcp --dport "$p" -j ACCEPT
    done

    # A 8080 e o MESMO servico da 10015, so outra porta: o binario Go
    # /usr/bin/ws so abre 10012 e 10015 (hardcoded; ele ignora o listen_port
    # do tun.conf), por isso a 8080 e um REDIRECT do kernel para a 10015.
    # Mesmo processo, mesmo comportamento. Remove o conf proprio do nginx
    # da 8080 (desenho anterior): a porta nao e do nginx.
    rm -f /etc/nginx/conf.d/api-ws8080.conf
    while iptables -t nat -C PREROUTING -p tcp --dport "$P_WS" \
        -j REDIRECT --to-ports 10015 2>/dev/null; do
        iptables -t nat -D PREROUTING -p tcp --dport "$P_WS" \
            -j REDIRECT --to-ports 10015
    done
    while iptables -t nat -C OUTPUT -p tcp --dport "$P_WS" \
        -j REDIRECT --to-ports 10015 2>/dev/null; do
        iptables -t nat -D OUTPUT -p tcp --dport "$P_WS" \
            -j REDIRECT --to-ports 10015
    done
    iptables -t nat -A PREROUTING -p tcp --dport "$P_WS" \
        -j REDIRECT --to-ports 10015
    iptables -t nat -A OUTPUT -p tcp --dport "$P_WS" \
        -j REDIRECT --to-ports 10015
    netfilter-persistent save >/dev/null 2>&1 || true
    # Se o vhost do nginx ficou na config, recarrega para libertar a porta.
    systemctl reload nginx >/dev/null 2>&1 || service nginx reload >/dev/null 2>&1 || true
    echo "    redirect ${P_WS} -> 10015/tcp: ativo (mesmo servico ws Go)"

    # O ws8080 (Python) existiu por um tempo e nao e mais usado.
    systemctl stop ws8080 >/dev/null 2>&1 || true
    systemctl disable ws8080 >/dev/null 2>&1 || true
    rm -f /etc/systemd/system/ws8080.service

    # A 143 volta a ser do dropbear puro (sem mux, sem ws143, sem nginx).
    # Remove tudo que a segurou em instalacoes anteriores.
    systemctl stop mux143 >/dev/null 2>&1 || true
    systemctl disable mux143 >/dev/null 2>&1 || true
    systemctl stop ws-143 >/dev/null 2>&1 || true
    systemctl disable ws-143 >/dev/null 2>&1 || true
    systemctl stop ws143 >/dev/null 2>&1 || true
    systemctl disable ws143 >/dev/null 2>&1 || true
    rm -f /etc/systemd/system/ws143.service /usr/local/bin/ws143.py

    # O noobzvpns nao pode mais usar a 8080 (agora e a do proxy WS). Se a
    # config dele ainda aponta para a P_WS, move para a porta propria.
    init_ports
    if [ -f /etc/noobzvpns/config.json ] && grep -qE "\"tcp_std\"[[:space:]]*:[[:space:]]*\[[[:space:]]*${P_WS}[[:space:]]*\]" /etc/noobzvpns/config.json 2>/dev/null; then
        sed -i -E 's/("tcp_std"[[:space:]]*:[[:space:]]*\[)[[:space:]]*[0-9]+[[:space:]]*(\])/\1'"${P_NOOBZ}"'\2/' /etc/noobzvpns/config.json
        systemctl restart noobzvpns >/dev/null 2>&1 || true
        echo "    noobzvpns: porta ${P_WS} -> ${P_NOOBZ} (a ${P_WS} e do proxy WS)"
    fi

    systemctl daemon-reload
    systemctl enable muxws >/dev/null 2>&1 || true
    systemctl restart muxws >/dev/null 2>&1 || true

    if systemctl is-active --quiet muxws; then
        print_success "muxws em ${P_WS2} e ${P_WS3}; ${P_WS} e o mesmo servico ws Go da 10015 (REDIRECT); 143 e do dropbear puro"
    else
        print_error "muxws nao subiu"
        return 1
    fi
    return 0
}

function ins_epro(){
clear
print_install "Instalando ePro WebSocket Proxy"
    fetch_file "media/ws" "/usr/bin/ws" >/dev/null 2>&1
    fetch_file "media/tun.conf" "/usr/bin/tun.conf" >/dev/null 2>&1
    fetch_file "media/ws.service" "/etc/systemd/system/ws.service" >/dev/null 2>&1
    chmod +x /etc/systemd/system/ws.service
    chmod +x /usr/bin/ws
    chmod 644 /usr/bin/tun.conf
# O ws e o backend do SSH/OVPN over WebSocket: o nginx aponta para 10015 e
# 10012. Ele PRECISA ficar ativo. (Antes era disable+stop, o que deixava o
# nginx apontando para um backend morto.)
systemctl daemon-reload >/dev/null 2>&1 || true
systemctl enable ws >/dev/null 2>&1 || true
systemctl restart ws >/dev/null 2>&1 || true
sleep 2

# O tun.conf traz um listen_port 8080 extra (mesmo servico da 10015, porta
# publica direta). O binario pode ignorar entradas extras: verificamos se
# ele abriu a porta. Se abriu, a 8080 e do ws Go e o REDIRECT nao existe;
# se nao abriu, mantem-se o REDIRECT do kernel 8080 -> 10015 (desenho
# anterior, sempre funcional).
init_ports
if ss -tlnH 2>/dev/null | grep -qE "[:.]${P_WS}[[:space:]]"; then
    owner=$(port_owner "$P_WS" tcp)
    if echo "$owner" | grep -qi "ws"; then
        # ws Go aceitou a porta: remove qualquer REDIRECT que tenha ficado.
        while iptables -t nat -C PREROUTING -p tcp --dport "$P_WS" \
            -j REDIRECT --to-ports 10015 2>/dev/null; do
            iptables -t nat -D PREROUTING -p tcp --dport "$P_WS" \
                -j REDIRECT --to-ports 10015
        done
        while iptables -t nat -C OUTPUT -p tcp --dport "$P_WS" \
            -j REDIRECT --to-ports 10015 2>/dev/null; do
            iptables -t nat -D OUTPUT -p tcp --dport "$P_WS" \
                -j REDIRECT --to-ports 10015
        done
        netfilter-persistent save >/dev/null 2>&1 || true
        echo "    ${P_WS}: ws Go direto (listen_port do tun.conf)"
    fi
fi
wget -q -O /usr/local/share/xray/geosite.dat "https://github.com/Loyalsoldier/v2ray-rules-dat/releases/latest/download/geosite.dat" >/dev/null 2>&1
wget -q -O /usr/local/share/xray/geoip.dat "https://github.com/Loyalsoldier/v2ray-rules-dat/releases/latest/download/geoip.dat" >/dev/null 2>&1
fetch_file "media/ftvpn" "/usr/sbin/ftvpn" >/dev/null 2>&1
chmod +x /usr/sbin/ftvpn
iptables -A FORWARD -m string --string "get_peers" --algo bm -j DROP
iptables -A FORWARD -m string --string "announce_peer" --algo bm -j DROP
iptables -A FORWARD -m string --string "find_node" --algo bm -j DROP
iptables -A FORWARD -m string --algo bm --string "BitTorrent" -j DROP
iptables -A FORWARD -m string --algo bm --string "BitTorrent protocol" -j DROP
iptables -A FORWARD -m string --algo bm --string "peer_id=" -j DROP
iptables -A FORWARD -m string --algo bm --string ".torrent" -j DROP
iptables -A FORWARD -m string --algo bm --string "announce.php?passkey=" -j DROP
iptables -A FORWARD -m string --algo bm --string "torrent" -j DROP
iptables -A FORWARD -m string --algo bm --string "announce" -j DROP
iptables -A FORWARD -m string --algo bm --string "info_hash" -j DROP
iptables-save > /etc/iptables.up.rules
iptables-restore -t < /etc/iptables.up.rules
# netfilter-persistent so existe depois do pacote iptables-persistent;
# sem o guarda o setup imprime erro e nao persiste as regras.
if command -v netfilter-persistent >/dev/null 2>&1; then
    netfilter-persistent save >/dev/null 2>&1 || true
    netfilter-persistent reload >/dev/null 2>&1 || true
fi

# remove unnecessary files
cd
apt-get autoclean -y >/dev/null 2>&1
apt-get autoremove "${APT_ARGS[@]}" >/dev/null 2>&1
print_success "ePro WebSocket Proxy"
}

function ins_stunnel(){
clear
print_install "Instalando Stunnel4 (porta 444)"
    apt-get install "${APT_ARGS[@]}" stunnel4 >/dev/null 2>&1
    fetch_file "media/stunnel.conf" "/etc/stunnel/stunnel.conf" >/dev/null 2>&1
    # A porta do stunnel vem de verificar_portas.
    init_ports
    if [ -f /etc/stunnel/stunnel.conf ]; then
        sed -i -E "s#^([[:space:]]*)accept = 0\.0\.0\.0:[0-9]+#\1accept = 0.0.0.0:${P_STUNNEL}#" /etc/stunnel/stunnel.conf
    fi
    # Ativar stunnel4
    if [ -f /etc/default/stunnel4 ]; then
        sed -i 's/ENABLED=0/ENABLED=1/g' /etc/default/stunnel4
    fi
    systemctl daemon-reload >/dev/null 2>&1 || true
    systemctl enable stunnel4 >/dev/null 2>&1 || true
    systemctl restart stunnel4 >/dev/null 2>&1 || true
    print_success "Stunnel4 (porta 444)"
}

function ins_sslh(){
clear
print_install "Porta 443: nginx (SSLH removido)"
    # A 443 e do nginx, ponto. O sslh era um multiplexador que tomava a 443 e
    # repassava por heuristica: --ssh=127.0.0.1:109 --tls=127.0.0.1:8443
    # --anyprot=127.0.0.1:80. Isso criava tres problemas:
    #   1. o nginx nunca escutava a 443 de verdade, so a 8443;
    #   2. o certificado na 443 vinha do sslh, nao do vhost;
    #   3. SSH "na 443" dependia de heuristica de protocolo, que quebra com
    #      HTTP Injector e clientes que abrem com ClientHello incompleto.
    # O SSH over TLS continua no stunnel (444) e o SSH over WS no nginx
    # (10015). Nada se perde ao remover o sslh.
    if command -v sslh >/dev/null 2>&1 || systemctl list-unit-files 2>/dev/null | grep -q '^sslh'; then
        systemctl stop sslh >/dev/null 2>&1 || true
        systemctl disable sslh >/dev/null 2>&1 || true
        systemctl mask sslh >/dev/null 2>&1 || true
        echo -e "${YELLOW}SSLH parado, desabilitado e mascarado.${NC}"
    fi

    # Garante que o vhost TLS do nginx escuta a 443 (e mantem a 8443).
    local wsx=/etc/nginx/conf.d/ws-extra.conf
    if [ -f "$wsx" ] && ! grep -q 'listen 443 ssl' "$wsx"; then
        sed -i 's/^\([[:space:]]*\)listen 8443 ssl;/\1listen 443 ssl;\n\1listen [::]:443 ssl;\n\1listen 8443 ssl;/' "$wsx"
    fi

    if nginx -t >/dev/null 2>&1; then
        systemctl reload nginx >/dev/null 2>&1 || systemctl restart nginx >/dev/null 2>&1 || true
        if ss -tln 2>/dev/null | grep -q ':443 '; then
            echo -e "${GREEN}Porta 443: nginx${NC}"
            print_success "443 no nginx"
        else
            print_error "nginx nao subiu na 443"
            return 1
        fi
    else
        print_error "nginx -t falhou; 443 nao foi alterada"
        return 1
    fi

    return 0
}

# O Squid saiu de proposito. O proxy WS do SSH e o nginx na 8080; manter
# um proxy HTTP aberto na 3128 so servia para transformar o servidor em relay
# publico. Esta funcao agora garante que ele NAO volte (inclusive em maquina
# que ja tinha squid instalado de uma versao anterior).
function ins_squid(){
clear
print_install "Removendo Squid Proxy (proxy WS fica na 8080)"
    systemctl stop squid >/dev/null 2>&1 || true
    systemctl disable squid >/dev/null 2>&1 || true
    systemctl mask squid >/dev/null 2>&1 || true
    # fecha a porta mesmo que o binario volte por dependencia
    iptables -D INPUT -p tcp --dport 3128 -j ACCEPT 2>/dev/null || true
    iptables -C INPUT -p tcp --dport 3128 -j DROP 2>/dev/null || \
        iptables -I INPUT -p tcp --dport 3128 -j DROP 2>/dev/null || true
    netfilter-persistent save >/dev/null 2>&1 || true
    if ss -tln 2>/dev/null | grep -q ':3128 '; then
        print_error "3128 ainda escutando"
        return 1
    fi
    print_success "Squid desativado; proxy WS na 8080"
}

function ins_restart(){
clear
print_install "Reiniciando todos os servicos"
systemctl restart nginx >/dev/null 2>&1 || true
systemctl restart openvpn-server@server-tcp openvpn-server@server-udp >/dev/null 2>&1 || true
systemctl restart hysteria >/dev/null 2>&1 || true
systemctl restart ssh >/dev/null 2>&1 || true
systemctl restart dropbear >/dev/null 2>&1 || true
systemctl restart vnstat >/dev/null 2>&1 || true
systemctl restart cron >/dev/null 2>&1 || true
    systemctl daemon-reload
    # netfilter-persistent pode nao existir se o pacote falhou; nao pode travar o setup.
    systemctl start netfilter-persistent >/dev/null 2>&1 || true
    systemctl enable --now nginx >/dev/null 2>&1 || true
    systemctl enable --now xray >/dev/null 2>&1 || true
    systemctl enable --now rc-local >/dev/null 2>&1 || true
    systemctl enable --now dropbear >/dev/null 2>&1 || true
    systemctl enable --now openvpn-server@server-tcp openvpn-server@server-udp >/dev/null 2>&1 || true
    systemctl disable --now openvpn-server@vpn >/dev/null 2>&1 || true
    systemctl enable --now hysteria >/dev/null 2>&1 || true
    systemctl enable --now openvpn >/dev/null 2>&1 || true
    systemctl enable --now cron >/dev/null 2>&1 || true
    systemctl enable --now netfilter-persistent >/dev/null 2>&1 || true
    systemctl enable --now ws >/dev/null 2>&1 || true
    # O xray precisa do diretorio de log com dono certo, senao falha com
    # "failed to initialize access logger > permission denied".
    mkdir -p /var/log/xray
    touch /var/log/xray/access.log /var/log/xray/error.log
    # O xray roda como www-data (User=www-data no xray.service). Se o log for
    # de root, ele morre com "open /var/log/xray/access.log: permission denied"
    # (status 23) e o servico entra em loop de falha.
    chown -R www-data:www-data /var/log/xray
    chmod 755 /var/log/xray
    chmod 644 /var/log/xray/*.log
    systemctl restart xray >/dev/null 2>&1 || true
history -c
echo "unset HISTFILE" >> /etc/profile

cd
rm -f /root/openvpn
rm -f /root/key.pem
rm -f /root/cert.pem
print_success "Todos os servicos"
}

#Instal Menu
function menu(){
    clear
    print_install "Instalando pacotes do menu"
    # /usr/local/bin e o diretorio correto: e o que o update-menu le e o que
    # esta no PATH do root. Antes ia para /usr/local/sbin, fora do caminho
    # que o update-menu procura, e o menu ficava desatualizado.
    mkdir -p /usr/local/bin
    mkdir -p /usr/local/sbin
    # Copia arquivos media e slowdns para uso local pelos scripts do menu
    mkdir -p /usr/local/share/BLAYLOOK/media
    mkdir -p /usr/local/share/BLAYLOOK/slowdns
    mkdir -p /usr/local/share/BLAYLOOK/menu
    mkdir -p /usr/local/share/BLAYLOOK/media/snippets
    cp -f "${SCRIPT_DIR}/media/"* /usr/local/share/BLAYLOOK/media/ 2>/dev/null || true
    cp -f "${SCRIPT_DIR}/media/snippets/"* /usr/local/share/BLAYLOOK/media/snippets/ 2>/dev/null || true
    cp -f "${SCRIPT_DIR}/slowdns/"* /usr/local/share/BLAYLOOK/slowdns/ 2>/dev/null || true
    MENU_FILES="addhost addss addssh addtr addvless addws asu autobackup autokill autoreboot backup bw ceklim cekss cekssh cektr cekvless cekws change-color clearcache clearlog delexp delss delssh deltr delvless delws fixcert kacuk kontol limitspeed lock m-noob m-sshws m-ssws m-system m-trojan m-vless m-vmess member menu menu-backup portas prot renewss renewssh renewtr renewvless renewws restart restore run sdo speedtest tendang trial trialss trialtr trialvless trialws udepe unlock update-menu xp"
    for file in $MENU_FILES; do
        fetch_file "menu/$file" "/usr/local/bin/$file" >/dev/null 2>&1
        chmod +x "/usr/local/bin/$file" 2>/dev/null || true
        # mantem uma copia no repo local para o update-menu encontrar
        cp -f "/usr/local/bin/$file" "/usr/local/share/BLAYLOOK/menu/$file" 2>/dev/null || true
    done
    # normaliza CRLF: scripts vindos do Windows quebram o bash com \r
    find /usr/local/bin -maxdepth 1 -type f -exec sed -i 's/\r$//' {} \; 2>/dev/null || true
    print_success "Pacotes do menu"
}

# Membaut Default Menu 
function profile(){
clear
    cat >/root/.profile <<EOF
# ~/.profile: executed by Bourne-compatible login shells.
if [ "$BASH" ]; then
    if [ -f ~/.bashrc ]; then
        . ~/.bashrc
    fi
fi
mesg n || true
menu
EOF

cat >/etc/cron.d/xp_all <<-END
		SHELL=/bin/sh
		PATH=/usr/local/sbin:/usr/local/bin:/sbin:/bin:/usr/sbin:/usr/bin
		2 0 * * * root /usr/local/sbin/xp
	END
	cat >/etc/cron.d/logclean <<-END
		SHELL=/bin/sh
		PATH=/usr/local/sbin:/usr/local/bin:/sbin:/bin:/usr/sbin:/usr/bin
		*/20 * * * * root /usr/local/sbin/clearlog
		END
    chmod 644 /root/.profile
	
    cat >/etc/cron.d/daily_reboot <<-END
		SHELL=/bin/sh
		PATH=/usr/local/sbin:/usr/local/bin:/sbin:/bin:/usr/sbin:/usr/bin
		0 5 * * * root /sbin/reboot
	END
	cat >/etc/cron.d/backup <<-END
		SHELL=/bin/sh
		PATH=/usr/local/sbin:/usr/local/bin:/sbin:/bin:/usr/sbin:/usr/bin
		0 1 * * * root /usr/local/sbin/backup
	END
    # --- limit-ip: limite de IPs simultaneos por usuario ---
    # E um job agendado por timer systemd, nao um daemon. Os units antigos
    # (trip/vlip/vmip) usavam Restart=always num script que termina com
    # exit 0, o que gerava restart em loop ate dar start-limit-hit.
    fetch_file "media/limit-ip" "/usr/bin/limit-ip" >/dev/null 2>&1
    fetch_file "media/limit-ip-rm" "/usr/local/sbin/limit-ip-rm" >/dev/null 2>&1
    chmod +x /usr/bin/limit-ip /usr/local/sbin/limit-ip-rm 2>/dev/null
    for _p in vmess vless trojan; do
        fetch_file "media/limit-ip-${_p}.service" "/etc/systemd/system/limit-ip-${_p}.service" >/dev/null 2>&1
        fetch_file "media/limit-ip-${_p}.timer" "/etc/systemd/system/limit-ip-${_p}.timer" >/dev/null 2>&1
        systemctl enable --now "limit-ip-${_p}.timer" >/dev/null 2>&1
    done
    systemctl daemon-reload >/dev/null 2>&1
    # remove os units antigos, se existirem
    for _u in trip vlip vmip; do
        systemctl disable --now "${_u}.timer" "${_u}.service" >/dev/null 2>&1
        rm -f "/etc/systemd/system/${_u}.service" "/etc/systemd/system/${_u}.timer"
    done
    systemctl daemon-reload >/dev/null 2>&1

    echo "*/1 * * * * root echo -n > /var/log/nginx/access.log" >/etc/cron.d/log.nginx
    # o access.log do xray NAO e mais truncado por cron: o limit-ip precisa
    # dele para contar IPs, e o logrotate cuida da rotacao.
    cat >/etc/logrotate.d/xray <<-END
		/var/log/xray/*.log {
		    daily
		    rotate 7
		    missingok
		    notifempty
		    compress
		    delaycompress
		    copytruncate
		}
	END
    service cron restart
    cat >/home/daily_reboot <<-END
		5
	END

cat >/etc/systemd/system/rc-local.service <<EOF
[Unit]
Description=/etc/rc.local
ConditionPathExists=/etc/rc.local
[Service]
Type=forking
ExecStart=/etc/rc.local start
TimeoutSec=0
StandardOutput=tty
RemainAfterExit=yes
SysVStartPriority=99
[Install]
WantedBy=multi-user.target
EOF

grep -qx '/bin/false' /etc/shells 2>/dev/null || echo "/bin/false" >>/etc/shells
grep -qx '/usr/sbin/nologin' /etc/shells 2>/dev/null || echo "/usr/sbin/nologin" >>/etc/shells
cat >/etc/rc.local <<EOF
#!/bin/sh -e
# rc.local - firewall helper
iptables -C INPUT -p udp --dport 5300 -j ACCEPT 2>/dev/null || iptables -I INPUT -p udp --dport 5300 -j ACCEPT
# Porta 53 UDP pertence ao OpenVPN: nao desviar para o udp-custom DNAT
iptables -t nat -C PREROUTING -p udp --dport 53 -j ACCEPT 2>/dev/null || iptables -t nat -I PREROUTING 1 -p udp --dport 53 -j ACCEPT
exit 0
EOF

    chmod +x /etc/rc.local
    systemctl daemon-reload >/dev/null 2>&1 || true
    systemctl enable --now rc-local >/dev/null 2>&1 || true
    netfilter-persistent save >/dev/null 2>&1 || true
    
    AUTOREB=$(cat /home/daily_reboot)
    SETT=11
    if [ $AUTOREB -gt $SETT ]; then
        TIME_DATE="PM"
    else
        TIME_DATE="AM"
    fi
print_success "Pacotes do menu"
}

# Restart layanan after install
function enable_services(){
clear
print_install "Ativando servicos"
    systemctl daemon-reload
    systemctl start netfilter-persistent >/dev/null 2>&1 || true
    systemctl enable --now rc-local >/dev/null 2>&1 || true
    systemctl enable --now cron >/dev/null 2>&1 || true
    systemctl enable --now netfilter-persistent >/dev/null 2>&1 || true
    modprobe tun >/dev/null 2>&1 || true
    systemctl enable --now openvpn-server@server-tcp openvpn-server@server-udp >/dev/null 2>&1 || true
    systemctl disable --now openvpn-server@vpn >/dev/null 2>&1 || true
    systemctl enable --now hysteria >/dev/null 2>&1 || true
    systemctl enable --now trojan-go >/dev/null 2>&1 || true
    systemctl enable --now shadowsocksr >/dev/null 2>&1 || true
    systemctl enable --now "wg-quick@wg0" >/dev/null 2>&1 || true
    systemctl restart nginx >/dev/null 2>&1 || true
    systemctl restart xray >/dev/null 2>&1 || true
    systemctl restart cron >/dev/null 2>&1 || true
    systemctl restart ws >/dev/null 2>&1 || true
    systemctl restart stunnel4 >/dev/null 2>&1 || true
    netfilter-persistent save >/dev/null 2>&1 || true
    netfilter-persistent reload >/dev/null 2>&1 || true
    print_success "Ativando servicos"
    clear

    return 0
}

# Fingsi Install Script
# Cada etapa pergunta antes de rodar (ask_step/step). Modo em ASK_MODE:
# ask (padrao com terminal), yes (tudo automatico), no (so lista).

# Carrega as portas escolhidas (ou os padroes) antes de qualquer etapa. Assim
# pular a etapa de verificacao nao deixa variavel vazia nas etapas seguintes.
init_ports

# Registo das etapas: numero -> "Nome" e funcao. O instalador default corre
# todas por ordem; o modo ESCOLHER ETAPAS deixa correr so as que o usuario
# escolher (menu por numero, lista, ou intervalo "1-10").
NOMES_ETAPAS=(
    "Preparacao inicial do sistema"
    "Verificar se o servidor esta em uso"
    "Verificar portas em uso"
    "Nginx"
    "Pacotes base"
    "Speedtest Ookla"
    "Diretorios do Xray"
    "Definir dominio"
    "Preparar SlowDNS (diretorios)"
    "Certificado SSL (Let's Encrypt)"
    "Core Xray"
    "Servidor SSH"
    "UDP Mini"
    "SlowDNS (dnstt)"
    "DNS do SlowDNS (Cloudflare)"
    "Configuracao do SSHD"
    "Dropbear"
    "Mux das portas WS (SSH + CONNECT)"
    "Stunnel4"
    "SSLH"
    "Squid (desativar)"
    "Vnstat"
    "OpenVPN"
    "Hysteria2 UDP 53"
    "Trojan-Go (trgo)"
    "ShadowsocksR (ssr)"
    "WireGuard (wg)"
    "Backup automatico"
    "Swap"
    "Epro (limite de IP)"
    "API do gerenciador (Node + PM2)"
    "Reiniciar servicos"
    "Menu"
    "Profile"
    "Servicos no boot"
)
FUNCS_ETAPAS=(
    first_setup
    preparar_servidor_em_uso
    verificar_portas
    nginx_install
    base_package
    install_speedtest_ookla
    make_folder_xray
    pasang_domain
    make_slowdns_placeholder
    pasang_ssl
    install_xray
    ssh
    udp_mini
    ssh_slow
    slowdns_dns
    ins_SSHD
    ins_dropbear
    ins_muxws
    ins_stunnel
    ins_sslh
    ins_squid
    ins_vnstat
    ins_openvpn
    ins_hysteria
    ins_trojan_go
    ins_ssr
    ins_wireguard
    ins_backup
    ins_swab
    ins_epro
    ins_api
    ins_restart
    menu
    profile
    enable_services
)

function instal(){
clear
    echo ""
    echo "=============================================================="
    echo "  BLAYLOOK VPN - INSTALACAO POR ETAPAS"
    echo "=============================================================="
    echo "  1) Todas as etapas (pergunta em cada uma)"
    echo "  2) Escolher etapas (numero, lista ou intervalo)"
    echo "=============================================================="
    local modo
    modo=$(ask_tty "  Como queres instalar? [1/2] (Enter = 1): ")
    case "${modo}" in
        2|escolher|e) instalar_escolhendo ;;
        *)           instalar_todas ;;
    esac
    resumo_etapas
    reiniciar_final
}

function instalar_todas(){
    local i
    for i in "${!NOMES_ETAPAS[@]}"; do
        local n=$((i + 1))
        step "${n}/${#NOMES_ETAPAS[@]}  ${NOMES_ETAPAS[$i]}" "${FUNCS_ETAPAS[$i]}"
    done
}

# Menu para escolher etapas:
#   21 25 28      -> etapas avulso, por ordem crescente
#   1-10          -> intervalo
#   3,5,8-12      -> mistura
#   todas         -> tudo
# Sem etapas validas, volta ao menu ate o usuario sair.
function instalar_escolhendo(){
    local total=${#NOMES_ETAPAS[@]}
    while true; do
        clear
        echo "=============================================================="
        echo "  BLAYLOOK VPN - ESCOLHER ETAPAS (1-${total})"
        echo "=============================================================="
        local i
        for i in "${!NOMES_ETAPAS[@]}"; do
            printf "  %2d) %s\n" "$((i + 1))" "${NOMES_ETAPAS[$i]}"
        done
        echo "=============================================================="
        echo "  Exemplos:  17        21 25 28        1-10        todas"
        echo "             q = sair sem instalar"
        echo "=============================================================="
        local entrada
        entrada=$(ask_tty "  Etapas a instalar: ")
        case "${entrada,,}" in
            q|sair|s) return 0 ;;
            todas|t)
                local i2
                for i2 in "${!NOMES_ETAPAS[@]}"; do
                    step "$((i2 + 1))/${total}  ${NOMES_ETAPAS[$i2]}" "${FUNCS_ETAPAS[$i2]}"
                done
                break
                ;;
            "") continue ;;
        esac
        local invalidas=0
        local executadas=0
        # Ordena os numeros escolhidos e executa por ordem crescente.
        local numeros=()
        local token
        for token in ${entrada//,/ }; do
            if [[ "${token}" =~ ^([0-9]+)-([0-9]+)$ ]]; then
                local a=${BASH_REMATCH[1]} b=${BASH_REMATCH[2]}
                local t
                if [ "$a" -gt "$b" ]; then t="$a"; a="$b"; b="$t"; fi
                local k
                for k in $(seq "$a" "$b"); do numeros+=("$k"); done
            elif [[ "${token}" =~ ^[0-9]+$ ]]; then
                numeros+=("${token}")
            else
                echo -e "  ${RED}Entrada invalida: ${token}${FONT}"
                invalidas=1
            fi
        done
        [ "$invalidas" -eq 1 ] && continue
        if [ "${#numeros[@]}" -eq 0 ]; then
            echo -e "  ${YELLOW}Nenhuma etapa escolhida.${FONT}"
            continue
        fi
        # Ordena numericamente e remove duplicados.
        local ord
        ord=$(printf '%s\n' "${numeros[@]}" | sort -n | uniq)
        for token in $ord; do
            if [ "$token" -ge 1 ] && [ "$token" -le "$total" ]; then
                local idx=$((token - 1))
                step "${token}/${total}  ${NOMES_ETAPAS[$idx]}" "${FUNCS_ETAPAS[$idx]}"
                executadas=$((executadas + 1))
            else
                echo -e "  ${YELLOW}Etapa ${token} fora de 1-${total}: ignorada.${FONT}"
            fi
        done
        [ "$executadas" -gt 0 ] && break
    done
}

# Reinicio final. Em servidor em uso, reiniciar sem perguntar derruba tudo o
# que roda ali (inclusive sessoes de clientes). Por isso perguntamos.
reiniciar_final() {
    echo ""
    if servidor_em_uso; then
        local resp
        resp=$(ask_tty "  Reiniciar o servidor agora? [s/N]: ")
        case "${resp,,}" in
            s|sim|y|yes)
                echo "  Reiniciando em 5 segundos..."
                sleep 5
                reboot
                ;;
            *)
                echo -e "  ${YELLOW}Reboot cancelado.${NC}"
                echo "  Os servicos ja foram reiniciados pelas etapas."
                echo "  Para reiniciar depois: reboot"
                ;;
        esac
    else
        echo "  O VPS sera reiniciado em 5 segundos."
        sleep 5
        reboot
    fi
}

instal
echo ""
history -c
# Limpeza dos temporarios da instalacao. Em servidor em uso, apagar /root/*.sh
# apagaria scripts do proprio dono do servidor: so removemos o que este setup
# cria.
rm -rf /root/menu
rm -rf /root/*.zip
rm -rf /root/LICENSE
rm -rf /root/README.md
rm -rf /root/domain
if ! servidor_em_uso; then
    rm -rf /root/*.sh
fi
#sudo hostnamectl set-hostname $user
secs_to_human "$(($(date +%s) - ${start}))"
hostnamectl set-hostname "$(cat /etc/xray/domain 2>/dev/null || echo BLAYLOOK)" || true
echo -e "${green} Script instalado com sucesso"
echo "Resumo dos servicos:"
for svc in ssh dropbear muxws stunnel4 nginx xray ws cron netfilter-persistent rc-local udp-mini-1 udp-mini-2 udp-mini-3 udp-custom noobzvpns openvpn-server@server-tcp openvpn-server@server-udp hysteria hysteria-8443; do
    printf "  %-32s : " "$svc"
    systemctl is-active "$svc" 2>/dev/null || true
done
# O reboot agora e decidido em reiniciar_final (pergunta em servidor em uso).
