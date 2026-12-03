#!/bin/bash
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export SCRIPT_DIR
cd "${SCRIPT_DIR}"

echo ">>> Convertendo arquivos para Unix (LF)..."
sed -i 's/\r$//' setup.sh auto-install.sh init.sh 2>/dev/null || true
find menu -type f -exec sed -i 's/\r$//' {} \; 2>/dev/null || true
# media/ e slowdns/ tem BINARIOS (ws 3MB, ftvpn, udp-mini, dnstt-server,
# dnstt-client). sed neles CORROMPE o executavel e derruba as portas WS.
find media -type f \( -name '*.conf' -o -name '*.cfg' -o -name '*.service' -o -name '*.sh' -o -name '*.json' -o -name '*.net' -o -name '*.txt' -o -name '*.pem' \) -exec sed -i 's/\r$//' {} \; 2>/dev/null || true
find slowdns -type f \( -name '*.sh' -o -name '*.conf' -o -name '*.pub' -o -name '*.key' \) -exec sed -i 's/\r$//' {} \; 2>/dev/null || true

echo ">>> Aplicando permissoes..."
chmod +x setup.sh auto-install.sh init.sh 2>/dev/null || true
chmod +x menu/* 2>/dev/null || true
chmod +x media/*.sh 2>/dev/null || true
chmod +x slowdns/*.sh 2>/dev/null || true
chmod +x slowdns/dnstt-server slowdns/dnstt-client slowdns/udp-mini 2>/dev/null || true
chmod +x media/ws media/ftvpn media/udp-mini 2>/dev/null || true

echo ">>> Iniciando instalacao BLAYLOOK..."
export DOMAIN='usa.checker.mobi'

# A senha root NAO fica no repositorio. Se ROOT_PASS nao vier do ambiente,
# o setup.sh gera uma senha aleatoria e a exibe uma unica vez no final.
# Para definir a sua:  ROOT_PASS='sua_senha' bash bootstrap.sh
if [ -z "${ROOT_PASS:-}" ]; then
    echo ">>> ROOT_PASS nao definida: o setup.sh vai gerar uma senha aleatoria."
fi

bash "${SCRIPT_DIR}/setup.sh"