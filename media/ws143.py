#!/usr/bin/env python3
"""Proxy WebSocket em Python puro (formato faizalsalato).

Serve qualquer porta: o numero vem de WS_PORT (ou WS143_PORT, por
compatibilidade com a unit antiga), com 143 como padrao.

O cliente manda um GET HTTP normal, o proxy responde 101 Switching Protocols
e a partir dai os bytes passam crus para o dropbear.

Cadeia antiga (3 saltos, dependia do binario Go /usr/bin/ws):
    cliente -> muxws:8080 -> nginx:10080 -> ws(Go):10015 -> dropbear:109

Cadeia nova (1 salto, so Python):
    cliente -> wsproxy:8080 ---------------------------> dropbear:109

Aceita quatro tipos de cliente na mesma porta:
  - WebSocket / HTTP Injector / HTTP Custom -> 101 Switching Protocols
  - SSH puro (banner "SSH-...")             -> repassa cru
  - CONNECT (modo proxy HTTP)               -> 200 Connection established
  - navegador (Accept: text/html)           -> serve o painel
"""
import os
import socket
import sys
import threading

LISTEN_PORT = int(
    os.environ.get("WS_PORT") or os.environ.get("WS143_PORT") or "143"
)
SSH_BACKEND = ("127.0.0.1", 109)
DEFAULT_HOST = "127.0.0.1:109"
BUFLEN = 65536
PEEK_BYTES = 8
# Cliente HTTP manda a requisicao na hora. Se nada chegou nesse tempo, e SSH:
# o dropbear fala primeiro e o cliente esta esperando o banner dele.
PEEK_TIMEOUT = 0.35
HEADER_TIMEOUT = 5
HEADER_LIMIT = 16384

# Resposta exata do formato faizalsalato. Cliente antigo depende dela.
RESPONSE_101 = (
    b"HTTP/1.1 101 Switching Protocols\r\n\r\n"
    b"Content-Length: 104857600000\r\n\r\n"
)
RESPONSE_200 = b"HTTP/1.1 200 Connection established\r\n\r\n"
RESPONSE_403 = b"HTTP/1.1 403 Forbidden\r\n\r\n"


def log(msg):
    print(msg, flush=True)


def peek_head(cli):
    """Le ate PEEK_BYTES sem consumir nada (MSG_PEEK).

    Devolve b'' quando o cliente nao mandou nada no prazo, o que significa SSH.
    """
    cli.settimeout(PEEK_TIMEOUT)
    head = b""
    try:
        while len(head) < PEEK_BYTES:
            try:
                chunk = cli.recv(PEEK_BYTES - len(head), socket.MSG_PEEK)
            except socket.timeout:
                break
            except OSError:
                return b""
            if not chunk:
                return b""
            if len(chunk) == len(head):
                break
            head = chunk
    finally:
        try:
            cli.settimeout(None)
        except OSError:
            pass
    return head


def read_header(cli):
    """Le a requisicao HTTP ate a linha em branco. Devolve (header, resto).

    O resto sao os bytes que ja vieram junto com o header e precisam ser
    repassados ao backend depois do 101, senao o cliente perde o primeiro
    pacote de dados.
    """
    cli.settimeout(HEADER_TIMEOUT)
    buf = b""
    try:
        while b"\r\n\r\n" not in buf and len(buf) < HEADER_LIMIT:
            chunk = cli.recv(4096)
            if not chunk:
                break
            buf += chunk
    except socket.timeout:
        pass
    finally:
        try:
            cli.settimeout(None)
        except OSError:
            pass
    i = buf.find(b"\r\n\r\n")
    if i == -1:
        return buf, b""
    return buf[: i + 4], buf[i + 4:]


def header_value(head, name):
    """Valor de um header, sem diferenciar maiuscula de minuscula."""
    for line in head.split(b"\r\n")[1:]:
        if b":" not in line:
            continue
        k, v = line.split(b":", 1)
        if k.strip().lower() == name:
            return v.strip().decode("latin-1")
    return ""


def panel_response():
    """Pagina servida para navegador comum, para nao devolver 400/101."""
    try:
        with open("/var/www/html/index.html", "rb") as f:
            body = f.read()
    except OSError:
        body = (
            b"<!doctype html><meta charset=utf-8><title>BLAYLOOK</title>"
            b"<h1>BLAYLOOK</h1><p>Servidor no ar.</p>"
        )
    return (
        b"HTTP/1.1 200 OK\r\n"
        b"Content-Type: text/html; charset=utf-8\r\n"
        b"Content-Length: " + str(len(body)).encode() + b"\r\n"
        b"Connection: close\r\n\r\n" + body
    )


def pipe(src, dst):
    try:
        while True:
            data = src.recv(BUFLEN)
            if not data:
                break
            dst.sendall(data)
    except Exception:
        pass
    finally:
        try:
            dst.shutdown(socket.SHUT_WR)
        except Exception:
            pass


def tunnel(cli, srv, resto=b""):
    """Liga cliente e backend nos dois sentidos."""
    if resto:
        try:
            srv.sendall(resto)
        except Exception:
            return
    back = threading.Thread(target=pipe, args=(srv, cli), daemon=True)
    back.start()
    pipe(cli, srv)
    back.join(timeout=2)


def handle(cli):
    srv = None
    try:
        head = peek_head(cli)

        # 1) SSH puro: banner "SSH-..." ou cliente calado esperando o dropbear.
        if not head or head.startswith(b"SSH-"):
            srv = socket.create_connection(SSH_BACKEND, timeout=10)
            srv.settimeout(None)
            tunnel(cli, srv)
            return

        # 2) CONNECT: modo proxy do HTTP Injector / HTTP Custom.
        if head.upper().startswith(b"CONNECT"):
            read_header(cli)
            cli.sendall(RESPONSE_200)
            srv = socket.create_connection(SSH_BACKEND, timeout=10)
            srv.settimeout(None)
            tunnel(cli, srv)
            return

        # 3) HTTP. Le o header inteiro e guarda o que veio depois dele.
        req, resto = read_header(cli)
        if not req:
            return
        low = req.lower()

        # Navegador de verdade pede HTML e nao faz upgrade: serve o painel.
        if b"text/html" in low and b"upgrade" not in low:
            cli.sendall(panel_response())
            return

        # Cliente de tunel: X-Real-Host aponta o alvo, padrao dropbear.
        hostport = header_value(req, b"x-real-host") or DEFAULT_HOST
        if not (hostport.startswith("127.0.0.1") or hostport.startswith("localhost")):
            cli.sendall(RESPONSE_403)
            return

        host, _, port = hostport.partition(":")
        srv = socket.create_connection((host, int(port or 109)), timeout=10)
        srv.settimeout(None)
        cli.sendall(RESPONSE_101)
        tunnel(cli, srv, resto)
    except Exception:
        pass
    finally:
        for s in (srv, cli):
            try:
                s.close()
            except Exception:
                pass


def listen_socket(port):
    """Socket dual-stack (IPv4 + IPv6) na porta indicada.

    SO_REUSEPORT deixa o restart do servico nao falhar quando o socket antigo
    ainda esta em TIME_WAIT.
    """
    try:
        s = socket.socket(socket.AF_INET6, socket.SOCK_STREAM)
        s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
        try:
            s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEPORT, 1)
        except OSError:
            pass
        try:
            s.setsockopt(socket.IPPROTO_IPV6, socket.IPV6_V6ONLY, 0)
        except OSError:
            pass
        s.bind(("::", port))
        return s
    except OSError:
        try:
            s.close()
        except Exception:
            pass
    s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    try:
        s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEPORT, 1)
    except OSError:
        pass
    s.bind(("0.0.0.0", port))
    return s


def main():
    s = listen_socket(LISTEN_PORT)
    s.listen(512)
    log(f"wsproxy: :{LISTEN_PORT} -> {SSH_BACKEND[0]}:{SSH_BACKEND[1]} (Python puro)")
    while True:
        try:
            cli, _ = s.accept()
        except KeyboardInterrupt:
            break
        except Exception:
            continue
        threading.Thread(target=handle, args=(cli,), daemon=True).start()
    return 0


if __name__ == "__main__":
    sys.exit(main())
