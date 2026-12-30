#!/bin/bash
# ============================================================
#  BLAYLOOK VPN - Init Script (Linux / Ubuntu 22.04 & 24.04)
#  Instalacao completa com todas as correcoes aplicadas
#  Uso: sudo bash init.sh
# ============================================================
set -e

export DEBIAN_FRONTEND=noninteractive
export NEEDRESTART_MODE=a

GREEN='\033[1;32m'
RED='\033[1;31m'
YELLOW='\033[1;33m'
NC='\033[0m'

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export SCRIPT_DIR

echo -e "${YELLOW}===========================================${NC}"
echo -e "${GREEN}  BLAYLOOK VPN - Inicializando...${NC}"
echo -e "${YELLOW}===========================================${NC}"
echo ""

if [ "${EUID}" -ne 0 ]; then
    echo -e "${RED}[ERRO] Execute como root: sudo -i${NC}"
    exit 1
fi

. /etc/os-release
if [[ "${ID}" != "ubuntu" || !( "${VERSION_ID}" == "22.04" || "${VERSION_ID}" == "24.04" ) ]]; then
    echo -e "${RED}[ERRO] Ubuntu 22.04/24.04 necessario.${NC}"
    exit 1
fi

DOMAIN="${DOMAIN:-usa.checker.mobi}"
# A senha root NAO fica no repositorio. Sem ROOT_PASS no ambiente, o setup.sh
# gera uma senha aleatoria e a mostra uma unica vez ao final da instalacao.
ROOT_PASS="${ROOT_PASS:-}"
export DOMAIN ROOT_PASS

echo -e "${GREEN}[1/8] Convertendo arquivos para Unix (LF)...${NC}"
# -o era obrigatorio: sem ele o find nao casava com NADA (um arquivo nao pode
# ter dois nomes ao mesmo tempo) e o CRLF nunca era convertido.
find "$SCRIPT_DIR" -maxdepth 1 -type f \( -name '*.sh' -o -name '*.conf' -o -name '*.cfg' -o -name '*.service' -o -name '*.py' \) -exec sed -i 's/\r$//' {} \; 2>/dev/null || true
find "$SCRIPT_DIR/menu" -type f -exec sed -i 's/\r$//' {} \; 2>/dev/null || true
# media/ e slowdns/ tem BINARIOS (ws 3MB, ftvpn, udp-mini, dnstt-server,
# dnstt-client). Rodar sed neles CORROMPE o executavel e derruba as portas WS.
find "$SCRIPT_DIR/media" -type f \( -name '*.conf' -o -name '*.cfg' -o -name '*.service' -o -name '*.sh' -o -name '*.json' -o -name '*.net' -o -name '*.txt' -o -name '*.pem' \) -exec sed -i 's/\r$//' {} \; 2>/dev/null || true
find "$SCRIPT_DIR/slowdns" -type f \( -name '*.sh' -o -name '*.conf' -o -name '*.pub' -o -name '*.key' \) -exec sed -i 's/\r$//' {} \; 2>/dev/null || true

echo -e "${GREEN}[2/8] Aplicando permissoes...${NC}"
chmod +x "$SCRIPT_DIR/setup.sh" "$SCRIPT_DIR/auto-install.sh" 2>/dev/null || true
chmod +x "$SCRIPT_DIR/menu/"* 2>/dev/null || true
chmod +x "$SCRIPT_DIR/media/"*.sh 2>/dev/null || true
chmod +x "$SCRIPT_DIR/slowdns/"*.sh 2>/dev/null || true
chmod +x "$SCRIPT_DIR/media/ws" "$SCRIPT_DIR/slowdns/dnstt-server" "$SCRIPT_DIR/slowdns/dnstt-client" 2>/dev/null || true

echo -e "${GREEN}[3/8] Atualizando pacotes...${NC}"
apt-get update -y >/dev/null 2>&1 || true
apt-get install -y wget curl ca-certificates unzip python3 jq >/dev/null 2>&1 || true

echo -e "${GREEN}[4/8] Executando instalacao principal...${NC}"
cd "$SCRIPT_DIR"
bash setup.sh

echo -e "${GREEN}[5/8] Aplicando correcoes...${NC}"
if [ -f "$SCRIPT_DIR/media/config.json" ]; then
    cp -f "$SCRIPT_DIR/media/config.json" /etc/xray/config.json
    systemctl restart xray >/dev/null 2>&1 || true
fi

if [ -f "$SCRIPT_DIR/media/ws-proxy.py" ]; then
    cp -f "$SCRIPT_DIR/media/ws-proxy.py" /usr/local/bin/ws-proxy.py
    chmod +x /usr/local/bin/ws-proxy.py
    cat > /etc/systemd/system/ws-80.service << 'EOF'
[Unit]
Description=BLAYLOOK WS Proxy Port 80
After=network.target
[Service]
Type=simple
User=root
ExecStart=/usr/bin/python3 /usr/local/bin/ws-proxy.py 80
Restart=on-failure
[Install]
WantedBy=multi-user.target
EOF
    cat > /etc/systemd/system/ws-8880.service << 'EOF'
[Unit]
Description=BLAYLOOK WS Proxy Port 8880
After=network.target
[Service]
Type=simple
User=root
ExecStart=/usr/bin/python3 /usr/local/bin/ws-proxy.py 8880
Restart=on-failure
[Install]
WantedBy=multi-user.target
EOF
    cat > /etc/systemd/system/ws-143.service << 'EOF'
[Unit]
Description=BLAYLOOK WS Proxy Port 143 (SSH over WebSocket -> dropbear 109)
After=network.target
[Service]
Type=simple
User=root
ExecStart=/usr/bin/python3 /usr/local/bin/ws-proxy.py 143
Restart=on-failure
[Install]
WantedBy=multi-user.target
EOF
fi

# SSLH REMOVIDO: a 443 e do nginx. O sslh tomava a 443 e repassava por
# heuristica (--ssh=109 --tls=8443 --anyprot=80), o que impedia o nginx de
# escutar a 443 de verdade e fazia o certificado vir do sslh, nao do vhost.
# SSH over TLS continua no stunnel (444); SSH over WS no nginx (10015).
if command -v sslh >/dev/null 2>&1 || systemctl list-unit-files 2>/dev/null | grep -q '^sslh'; then
    systemctl stop sslh >/dev/null 2>&1 || true
    systemctl disable sslh >/dev/null 2>&1 || true
    systemctl mask sslh >/dev/null 2>&1 || true
fi

if [ -f "$SCRIPT_DIR/media/stunnel.conf" ]; then
    apt-get install -y stunnel4 >/dev/null 2>&1 || true
    cp -f "$SCRIPT_DIR/media/stunnel.conf" /etc/stunnel/stunnel.conf
    sed -i 's/ENABLED=0/ENABLED=1/g' /etc/default/stunnel4 2>/dev/null || true
fi

if [ -f "$SCRIPT_DIR/media/squid.conf" ]; then
    apt-get install -y squid >/dev/null 2>&1 || true
    cp -f "$SCRIPT_DIR/media/squid.conf" /etc/squid/squid.conf
fi

if [ -f "$SCRIPT_DIR/slowdns/server" ]; then
    cp -f "$SCRIPT_DIR/slowdns/server" /etc/systemd/system/server.service
    cp -f "$SCRIPT_DIR/slowdns/client" /etc/systemd/system/client.service
fi

echo -e "${GREEN}[6/8] Recarregando servicos...${NC}"
systemctl daemon-reload
for svc in nginx xray ws dropbear stunnel4 squid server client ssh hysteria; do
    systemctl restart "$svc" >/dev/null 2>&1 || true
done

echo -e "${GREEN}[7/8] Configurando firewall...${NC}"
for port in 22 80 81 109 143 443 444 3128 8080 7443 1194 8880 8443 2082 2087 2096 2222 2223; do
    iptables -C INPUT -p tcp --dport "$port" -j ACCEPT 2>/dev/null || iptables -A INPUT -p tcp --dport "$port" -j ACCEPT
done
for port in 53 2200 5300 7100 7200 7300; do
    iptables -C INPUT -p udp --dport "$port" -j ACCEPT 2>/dev/null || iptables -A INPUT -p udp --dport "$port" -j ACCEPT
done
# Porta 53 UDP pertence ao Hysteria2 (media/hysteria, nao ao OpenVPN): garante
# que NAO seja desviada pelo udp-custom DNAT (1:65535->36712)
iptables -t nat -C PREROUTING -p udp --dport 53 -j ACCEPT 2>/dev/null || iptables -t nat -I PREROUTING 1 -p udp --dport 53 -j ACCEPT
netfilter-persistent save >/dev/null 2>&1 || true

echo -e "${GREEN}[8/8] Concluido!${NC}"
echo ""
echo -e "${YELLOW}========== STATUS DOS SERVICOS ==========${NC}"
for svc in ssh dropbear stunnel4 nginx xray ws noobzvpns server client; do
    status=$(systemctl is-active "$svc" 2>/dev/null || echo "N/A")
    if [ "$status" = "active" ]; then
        printf "  %-35s : ${GREEN}%s${NC}\n" "$svc" "$status"
    else
        printf "  %-35s : ${RED}%s${NC}\n" "$svc" "$status"
    fi
done
echo ""
echo -e "${GREEN}IP: $(curl -s ipv4.icanhazip.com 2>/dev/null || echo '?')${NC}"
echo -e "${GREEN}Dominio: $(cat /etc/xray/domain 2>/dev/null || echo '?')${NC}"
echo -e "${YELLOW}==========================================${NC}"
echo -e "${GREEN}BLAYLOOK VPN instalado com sucesso!${NC}"
echo -e "Digite 'menu' para acessar o painel."
