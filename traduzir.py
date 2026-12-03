#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Tradutor do projeto BLAYLOOK VPN.

Traduz toda a interface (menus, scripts, banners, HTML) para portugues,
eliminando o que sobrou em ingles e indonesio.

Uso:
    python traduzir.py            -> simulacao (nao grava nada)
    python traduzir.py --aplicar  -> grava as alteracoes

Regras:
  - Frases literais primeiro, sempre da maior para a menor (evita colisao).
  - Depois, correcoes de acentuacao com limite de palavra (\\b).
  - Arquivos binarios sao ignorados (deteccao de byte NUL).
  - Quebras de linha normalizadas para LF (obrigatorio para bash no Linux).
"""

import json
import pathlib
import re
import sys

BASE = pathlib.Path(__file__).resolve().parent
TABELA = BASE / "traducao.json"

DIRS_IGNORADOS = {".git", ".perch", "__pycache__", "_backup_traducao"}
EXT_IGNORADAS = {
    ".zip", ".jpg", ".jpeg", ".png", ".gif", ".ico", ".gz", ".tar",
    ".bz2", ".xz", ".7z", ".pdf", ".woff", ".woff2", ".ttf",
}
NOMES_IGNORADOS = {
    "dnstt-server", "dnstt-client", "udp-mini", "ws", "ftvpn",
    "noobzvpns.zip", "vpn.zip", "traduzir.py", "traducao.json",
}


def eh_binario(caminho: pathlib.Path) -> bool:
    try:
        return b"\x00" in caminho.read_bytes()[:8192]
    except OSError:
        return True


def carregar_tabela():
    dados = json.loads(TABELA.read_text(encoding="utf-8"))
    frases = sorted(dados["frases"], key=lambda par: -len(par[0]))
    regexes = [(re.compile(padrao), troca) for padrao, troca in dados["regex"]]
    return frases, regexes


def traduzir_texto(texto: str, frases, regexes):
    original = texto
    for velho, novo in frases:
        if velho in texto:
            texto = texto.replace(velho, novo)
    for padrao, troca in regexes:
        texto = padrao.sub(troca, texto)
    return texto, texto != original


def varrer():
    for raiz, dirs, arquivos in BASE.rglob("*"):
        dirs[:] = [d for d in dirs if d not in DIRS_IGNORADOS]
        if not raiz.is_file():
            continue
        yield raiz


def main():
    aplicar = "--aplicar" in sys.argv
    frases, regexes = carregar_tabela()

    alterados = []
    total_regras = len(frases) + len(regexes)

    for caminho in sorted(BASE.rglob("*")):
        if not caminho.is_file():
            continue
        if any(parte in DIRS_IGNORADOS for parte in caminho.parts):
            continue
        if caminho.suffix.lower() in EXT_IGNORADAS:
            continue
        if caminho.name in NOMES_IGNORADOS:
            continue
        if eh_binario(caminho):
            continue

        try:
            bruto = caminho.read_bytes()
        except OSError:
            continue

        for codificacao in ("utf-8", "latin-1"):
            try:
                texto = bruto.decode(codificacao)
                break
            except UnicodeDecodeError:
                texto = None
        if texto is None:
            continue

        novo, mudou = traduzir_texto(texto, frases, regexes)
        if not mudou:
            continue

        relativo = caminho.relative_to(BASE)
        alterados.append(relativo)

        if aplicar:
            novo = novo.replace("\r\n", "\n").replace("\r", "\n")
            caminho.write_text(novo, encoding="utf-8", newline="\n")

    modo = "APLICADO" if aplicar else "SIMULACAO"
    print(f"[{modo}] arquivos alterados: {len(alterados)} | regras: {total_regras}")
    for relativo in alterados:
        print(f"  - {relativo}")
    if not aplicar:
        print("\nNada foi gravado. Rode com --aplicar para efetivar.")


if __name__ == "__main__":
    main()
