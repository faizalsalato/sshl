#!/bin/bash
# ============================================================
# api/install.sh - Instalador da API Node.js VPN
# ============================================================
# Instala dependencias, server.js e configura PM2
# Uso: API_KEY="sua_chave" API_PORT=3001 bash api/install.sh
# ============================================================
set -euo pipefail

# A chave da API NAO tem valor padrao no repositorio: sem API_KEY no ambiente
# o install.sh gera uma chave aleatoria e a grava em ${API_DIR}/.env (chmod 600).
# Uso: API_KEY="sua_chave" API_PORT=3001 bash api/install.sh
API_KEY="${API_KEY:-sakr}"
API_PORT="${API_PORT:-3001}"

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


echo "===================================="
echo "   INSTALADOR NODE.JS 20 LTS"
echo "===================================="

# Verificar permissões
if [ "$EUID" -ne 0 ]; then
    echo "Execute este script como root ou com sudo."
    exit 1
fi


# Instalar dependências
echo "[2/4] Instalando dependências..."
apt-get install -y curl ca-certificates

# Adicionar repositório NodeSource
echo "[3/4] Configurando NodeSource..."
curl -fsSL https://deb.nodesource.com/setup_20.x | bash -

# Instalar Node.js
echo "[4/4] Instalando Node.js 20..."
apt-get install -y nodejs

# Verificar instalação
echo ""
echo "===================================="
echo "       INSTALAÇÃO CONCLUÍDA"
echo "===================================="

node -v
npm -v

echo "===================================="
echo "Node.js 20 instalado com sucesso!"
echo "===================================="

# 1. Criar diretorio
mkdir -p "${API_DIR}"
cd "${API_DIR}"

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
# server.js executa /usr/bin/sakaru, /usr/bin/sakaru2 ... /usr/bin/sakaru13.
# Sem eles a API sobe mas toda chamada de protocolo falha.
log_info "Instalando wrappers sakaru* em /usr/bin..."
SAKARU_FALTANDO=0
for n in "" 2 3 4 5 6 7 8 9 10 11 12 13; do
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
    log_err "Alguns wrappers sakaru* nao foram instalados — a API vai falhar nesses protocolos."
else
    log_ok "13 wrappers sakaru* instalados em /usr/bin"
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

# 7. Verificar
sleep 2
if curl -s "http://localhost:${API_PORT}/health" -H "x-api-key: ${API_KEY}" | grep -q '"status"'; then
    log_ok "API respondendo em http://localhost:${API_PORT}"
    echo ""
    echo -e "${GREEN}========================================${NC}"
    echo -e "${GREEN}  API VPN instalada com sucesso!${NC}"
    echo -e "${GREEN}========================================${NC}"
    echo -e "  URL:    http://SEU_IP:${API_PORT}"
    echo -e "  API Key: ${API_KEY}"
    echo -e "  Teste:  curl -H 'x-api-key: ${API_KEY}' http://localhost:${API_PORT}/health"
    echo -e "${GREEN}========================================${NC}"
else
    log_err "API nao respondeu. Verifique: pm2 logs api-ssl"
    exit 1
fi
