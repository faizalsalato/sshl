#!/bin/bash
# ===============================================
#  Auto-Installer BLAYLOOK VPN
#  Domain : usa.checker.mobi
#  SSH    : 22
#  User   : root / Pass: definida em ROOT_PASS (nunca no repositorio)
# ===============================================

set -e

export DOMAIN="usa.checker.mobi"

# A senha root NAO fica no repositorio. Precedencia:
#   1. ROOT_PASS vinda do ambiente (export ROOT_PASS='...' antes de rodar)
#   2. senha aleatoria forte gerada aqui e mostrada uma unica vez no final
gen_pass() {
    local p=""
    if command -v openssl >/dev/null 2>&1; then
        p="$(openssl rand -base64 24 2>/dev/null | tr -dc 'A-Za-z0-9' | cut -c1-20)"
    fi
    if [ -z "$p" ]; then
        p="$(head -c 64 /dev/urandom | base64 | tr -dc 'A-Za-z0-9' | cut -c1-20)"
    fi
    printf '%s' "$p"
}

if [ -z "${ROOT_PASS:-}" ]; then
    ROOT_PASS="$(gen_pass)"
    ROOT_PASS_GERADA=1
fi
export ROOT_PASS

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "${SCRIPT_DIR}"

echo ""
echo "======================================="
echo "  BLAYLOOK VPN - Instalacao Automatica"
echo "======================================="
echo "  Domain   : ${DOMAIN}"
echo "  SSH Port : 22"
echo "  User     : root"
echo "  Pass     : ${ROOT_PASS_GERADA:+gerada automaticamente (veja o resumo final)}${ROOT_PASS_GERADA:-definida via ambiente}"
echo "======================================="
echo ""

# Verificar se esta rodando como root
if [ "${EUID}" -ne 0 ]; then
    echo "[ERRO] Execute como root: sudo -i"
    exit 1
fi

# Verificar sistema
if [ -r /etc/os-release ]; then
    . /etc/os-release
else
    echo "[ERRO] /etc/os-release nao encontrado"
    exit 1
fi

if [[ "${ID}" != "ubuntu" || !( "${VERSION_ID}" == "22.04" || "${VERSION_ID}" == "24.04" ) ]]; then
    echo "[ERRO] SO nao suportado: ${PRETTY_NAME:-unknown}"
    echo "Script preparado para Ubuntu 22.04 e 24.04"
    exit 1
fi

# Pegar IP publico
export IP=$(curl -sS ipv4.icanhazip.com 2>/dev/null || curl -sS ipinfo.io/ip 2>/dev/null)
echo "  IP       : ${IP}"
echo ""

echo "Verifique se o dominio ${DOMAIN} ja esta apontando para ${IP}"
echo "no Cloudflare com SSL/TLS = FULL e Proxy desligado."
echo ""
read -p "Pressione ENTER para continuar ou CTRL+C para cancelar..." dummy

# Converter line endings de todos os arquivos de TEXTO
echo "[1/3] Convertendo arquivos para Unix (LF)..."
# -o era obrigatorio: um arquivo nao pode ter dois nomes ao mesmo tempo, entao
# o find antigo (sem -o) nao casava com NADA e o CRLF nunca era convertido.
find "${SCRIPT_DIR}" -maxdepth 1 -type f \
     \( -name "*.sh" -o -name "*.conf" -o -name "*.cfg" -o -name "*.service" \) \
     -exec sed -i 's/\r$//' {} \; 2>/dev/null || true
find "${SCRIPT_DIR}/menu" -type f -exec sed -i 's/\r$//' {} \; 2>/dev/null || true

# media/ tem BINARIOS (ws, ftvpn, udp-mini). Rodar sed neles corrompe o
# executavel. So converte o que for texto de verdade.
find "${SCRIPT_DIR}/media" -type f \
     \( -name "*.conf" -o -name "*.cfg" -o -name "*.service" -o -name "*.sh" \
        -o -name "*.json" -o -name "*.net" -o -name "*.txt" -o -name "*.pem" \) \
     -exec sed -i 's/\r$//' {} \; 2>/dev/null || true
find "${SCRIPT_DIR}/slowdns" -type f \
     \( -name "*.sh" -o -name "*.conf" -o -name "*.pub" -o -name "*.key" \) \
     -exec sed -i 's/\r$//' {} \; 2>/dev/null || true

# Permissoes
echo "[2/3] Configurando permissoes..."
chmod +x "${SCRIPT_DIR}/setup.sh" 2>/dev/null || true
chmod +x "${SCRIPT_DIR}/menu/"* 2>/dev/null || true
chmod +x "${SCRIPT_DIR}/media/"*.sh 2>/dev/null || true
chmod +x "${SCRIPT_DIR}/slowdns/"*.sh 2>/dev/null || true
chmod +x "${SCRIPT_DIR}/media/"ws 2>/dev/null || true
chmod +x "${SCRIPT_DIR}/slowdns/"dnstt-server "${SCRIPT_DIR}/slowdns/"dnstt-client 2>/dev/null || true

# Rodar setup principal com as env vars
echo "[3/3] Iniciando instalacao BLAYLOOK..."
echo ""
echo "As variaveis de ambiente estao configuradas:"
echo "  DOMAIN    = ${DOMAIN}"
echo "  ROOT_PASS = ${ROOT_PASS_GERADA:+gerada automaticamente}${ROOT_PASS_GERADA:-definida via ambiente}"
echo "  SCRIPT_DIR = ${SCRIPT_DIR}"
echo ""

export SCRIPT_DIR

bash "${SCRIPT_DIR}/setup.sh"

echo ""
echo "======================================="
echo "  INSTALACAO CONCLUIDA!"
echo "======================================="
echo "  Dominio  : ${DOMAIN}"
echo "  IP       : ${IP}"
echo "  SSH      : ${IP}:22"
echo "  User     : root"
if [ -n "${ROOT_PASS_GERADA:-}" ]; then
    echo "  Pass     : ${ROOT_PASS}"
    echo ""
    echo "  ATENCAO: esta senha foi gerada agora e NAO fica salva em lugar"
    echo "  nenhum. Anote antes de fechar esta sessao."
else
    echo "  Pass     : definida via ambiente (nao exibida)"
fi
echo "  Painel   : https://${IP}:81"
echo "  Menu     : digite 'menu'"
echo "======================================="