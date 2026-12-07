#!/bin/bash
#===============================================================================
# OpenVPN UDP 53 — agora um atalho para o instalador unificado
#
# Este arquivo era um instalador independente, com a sua propria PKI
# (CA "CN=vpn-ca") e a sua propria chave tls-crypt. Convivia com
# media/openvpn, que descompactava media/vpn.zip com OUTRA PKI
# (CA "CN=ChangeMe", de 2021) e OUTRA chave. O resultado eram dois
# certificados de servidor, duas CAs e clientes que so funcionavam numa
# das portas.
#
# Toda a instalacao do OpenVPN agora vive em media/openvpn: uma PKI, um
# certificado de servidor, uma chave tls-crypt e tres listeners
# (1194/tcp, 2200/udp, 53/udp). Este script so repassa a chamada, para
# manter compatibilidade com quem ja chama por este nome.
#
# Uso:  bash install-openvpn-udp53.sh [nome-do-cliente]
#       (o argumento e ignorado: a autenticacao e por usuario do sistema)
#===============================================================================
set +e

SCRIPT_DIR="${SCRIPT_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)}"

for cand in \
    "${SCRIPT_DIR}/media/openvpn" \
    "${SCRIPT_DIR}/../media/openvpn" \
    "/usr/local/share/BLAYLOOK/media/openvpn" \
    "/root/sshl-main/media/openvpn"; do
    if [ -f "$cand" ]; then
        echo "[..] delegando para $cand"
        SCRIPT_DIR="$(cd "$(dirname "$cand")/.." && pwd)" bash "$cand"
        exit $?
    fi
done

echo "[ERRO] media/openvpn nao encontrado." >&2
echo "       Rode o instalador unificado direto: bash media/openvpn" >&2
exit 1
