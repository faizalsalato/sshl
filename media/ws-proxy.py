#!/usr/bin/env python3
import socket, threading, select, sys, time

LISTENING_ADDR = '0.0.0.0'
LISTENING_PORT = sys.argv[1] if len(sys.argv) > 1 else '80'
BUFLEN = 4096 * 4
TIMEOUT = 60
DEFAULT_HOST = '127.0.0.1:109'
RESPONSE = 'HTTP/1.1 101 Switching Protocols\r\n\r\nContent-Length: 104857600000\r\n\r\n'


class Server(threading.Thread):
    def __init__(self, host, port):
        threading.Thread.__init__(self)
        self.running = False
        self.host = host
        self.port = port

    def run(self):
        self.soc = socket.socket(socket.AF_INET)
        self.soc.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
        self.soc.settimeout(2)
        self.soc.bind((self.host, int(self.port)))
        self.soc.listen(0)
        self.running = True
        while self.running:
            try:
                c, addr = self.soc.accept()
                c.setblocking(1)
            except socket.timeout:
                continue
            conn = ConnectionHandler(c)
            conn.start()


class ConnectionHandler(threading.Thread):
    def __init__(self, client):
        threading.Thread.__init__(self)
        self.client = client
        self.target = None

    def close(self):
        try:
            self.client.shutdown(socket.SHUT_RDWR)
        except Exception:
            pass
        try:
            self.client.close()
        except Exception:
            pass
        if self.target:
            try:
                self.target.shutdown(socket.SHUT_RDWR)
            except Exception:
                pass
            try:
                self.target.close()
            except Exception:
                pass

    def findHeader(self, head, header):
        key = header + ': '
        aux = head.find(key)
        if aux == -1:
            return ''
        aux = head.find(':', aux)
        head = head[aux + 2:]
        aux = head.find('\r\n')
        if aux == -1:
            return ''
        return head[:aux]

    def connect_target(self, hostport):
        i = hostport.find(':')
        if i != -1:
            port = int(hostport[i + 1:])
            host = hostport[:i]
        else:
            host = hostport
            port = 443
        self.target = socket.create_connection((host, port), timeout=10)

    def run(self):
        try:
            buf = self.client.recv(BUFLEN)
            if isinstance(buf, bytes):
                buf = buf.decode('latin-1')
            hostPort = self.findHeader(buf, 'X-Real-Host')
            if hostPort == '':
                hostPort = DEFAULT_HOST
            if hostPort.startswith('127.0.0.1') or hostPort.startswith('localhost'):
                self.connect_target(hostPort)
                self.client.sendall(RESPONSE.encode('latin-1'))
                self.do_forward()
            else:
                self.client.send(b'HTTP/1.1 403 Forbidden!\r\n\r\n')
        except Exception:
            pass
        finally:
            self.close()

    def do_forward(self):
        socs = [self.client, self.target]
        count = 0
        while True:
            count += 1
            try:
                recv, _, err = select.select(socs, [], socs, 3)
            except Exception:
                break
            if err:
                break
            if recv:
                for s in recv:
                    try:
                        data = s.recv(BUFLEN)
                        if not data:
                            return
                        if s is self.target:
                            self.client.sendall(data)
                        else:
                            self.target.sendall(data)
                        count = 0
                    except Exception:
                        return
            if count == TIMEOUT:
                break


def main():
    print('BLAYLOOK Proxy - porta ' + str(LISTENING_PORT) + ' -> ' + DEFAULT_HOST)
    server = Server(LISTENING_ADDR, LISTENING_PORT)
    server.start()
    while True:
        try:
            time.sleep(2)
        except KeyboardInterrupt:
            break


if __name__ == '__main__':
    main()
