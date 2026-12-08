# SCRIPT AUTO INSTALL SSH & XRAY MULTIPORT - BLAYLOOK

**Script base por:** Arya Blitar
**Modificado por:** Fahri Alimudin

---

## ATENCAO
Leia ate o final antes de realizar a instalacao!

---

## SISTEMAS SUPORTADOS E ESPECIFICACOES

**CPU:** Minimo 1 nucleo
**RAM:** Minimo 1GB
**Domain:** Obrigatorio apontar para o IP do VPS

### CONFIGURACAO DO DOMINIO NA CLOUDFLARE
- SSL/TLS : **FULL**
- SSL/TLS Recommender : **OFF**
- GRPC : **ON**
- WEBSOCKET : **ON**
- Always Use HTTPS : **OFF**
- UNDER ATTACK MODE : **OFF**

---

## LISTA COMPLETA DE SERVICOS E PORTAS

### Acesso Direto (Sem Proxy)

| Nome do Servico                   | Porta / Protocolo                        |
|--------------------------------|----------------------------------------|
| OpenSSH (direct)               | 22, 2222, 2223 (TCP)                   |
| Dropbear (direct)              | 109 (TCP)                              |
| Nginx 443 (SSH WS/TLS + Xray)  | 443 (TCP) -> SSH WS 10015; Xray WS 10001-10004; Xray gRPC (HTTP/2) 10005-10008 |
| WS Proxy (SSH over WS, faizalsalato) | 143 (TCP) -> Dropbear 109 (Python puro) |
| Stunnel4 (TLS -> SSH)          | 444 (TCP)                              |
| Squid Proxy (HTTP)             | 3128 (TCP)                             |
| NoobzVPN (TCP std)             | 8082 (TCP)                             |
| NoobzVPN (TCP SSL)             | 7443 (TCP)                             |
| OpenVPN TCP                    | 1194 (TCP)                             |
| OpenVPN TCP (WS)               | 8081 (TCP) -> 1194                     |
| OpenVPN UDP                    | 2200 (UDP)                             |
| OpenVPN UDP 53                 | 53 (UDP)                               |
| Nginx Panel (SSL)              | 81 (HTTPS)                             |

### OpenVPN (instalacao unica)

Uma PKI, um certificado de servidor e uma chave `tls-crypt` para os tres
listeners. Tudo em `media/openvpn`, que e idempotente (pode rodar de novo).

| Listener | Rede do tunel | Cliente |
|----------|---------------|---------|
| 1194/tcp | 10.6.0.0/24   | `tcp.ovpn` |
| 2200/udp | 10.7.0.0/24   | `udp.ovpn` |
| 53/udp   | 10.66.66.0/24 | `udp53.ovpn` |
| 8081/tcp (nginx stream -> 1194) | 10.6.0.0/24 | `ws-ssl.ovpn` |

- **PKI:** `/etc/openvpn/easy-rsa` (CA `CN=vpn-ca`), servidor `vpn-server-2026`.
- **tls-crypt:** `/etc/openvpn/server/tls-crypt.key`, a mesma para todos.
- **Autenticacao:** base propria em `/etc/openvpn/users.db`, gerenciada por
  `ovpn-user`. O cliente nao leva certificado proprio, so a CA e a chave
  `tls-crypt`. Senha em PBKDF2-HMAC-SHA256 (200000 iteracoes), com validade
  por usuario. Auditoria em `/var/log/openvpn/auth.log`.

```
ovpn-user add fulano senha123 30   # cria (ou troca a senha), 30 dias
ovpn-user add cicrano senha456     # sem prazo
ovpn-user list                     # quem existe e ate quando
ovpn-user del fulano               # remove
```

- **NAT:** `MASQUERADE` + `FORWARD` para as tres redes, persistido em
  `/etc/iptables/rules.v4`. Sem isso o tunel sobe mas nao passa trafego.

Duas armadilhas que ja custaram tempo:

- **Nao** usar o plugin PAM (`openvpn-plugin-auth-pam.so login`). Ele so
  autentica usuario **do sistema**. O painel cria usuarios que existem apenas
  no `config.json` do Xray, e nao no Linux. Resultado: o tunel negociava TLS,
  trocava certificado, e morria em `AUTH_FAILED` com
  `pam_unix(login:auth): check pass; user unknown`. Era exatamente o sintoma de
  "o OpenVPN nao conecta".
- **Nao** usar `auth-user-pass-verify ... via-env`. O OpenVPN 2.6 nao exporta a
  senha no ambiente para scripts, so o `username`. O script recebe senha vazia
  e nega todo mundo. Use `via-file`: o OpenVPN grava usuario e senha num
  temporario e passa o caminho em `argv[1]`.
- **Nao** rodar dois instaladores de OpenVPN. Antes existiam `media/openvpn`
  (PKI `CN=ChangeMe`, de 2021) e `install-openvpn-udp53.sh` (PKI
  `CN=vpn-ca`), cada um com a sua chave `tls-crypt`. O cliente so funcionava
  na porta cuja PKI conhecia. Hoje o segundo e so um wrapper do primeiro.
- **Nao** desativar o `udp-custom` "para liberar a 53". Ele escuta na 36712
  (SSH-over-UDP) e nao conflita. O instalador so mexe nele se ele estiver
  realmente segurando a 53.

### WebSocket Proxy (Python - formato faizalsalato)

| Nome do Servico                   | Porta / Protocolo                        |
|--------------------------------|----------------------------------------|
| WS Proxy Python (`ws143.py`)   | 143 (TCP) -> Dropbear 109              |
| WS Proxy Go (`ws`)             | 8080 (TCP) -> 10015 -> Dropbear 109    |
| WS Proxy Python                | 80 (TCP)                               |
| WS Proxy Python                | 8880 (TCP)                             |

A 143 e o `media/ws143.py`, Python puro, um salto so ate o dropbear:

```
cliente -> ws143.py:143 -> dropbear:109
```

Antes eram tres saltos (`muxws` -> nginx:10016 -> binario Go `ws`:10015 -> dropbear),
o que fazia a 143 depender do binario Go e do nginx. O `ws143.py` aceita quatro
tipos de cliente na mesma porta:

| Cliente | Resposta |
|---|---|
| WebSocket / HTTP Injector / HTTP Custom | `101 Switching Protocols` |
| SSH puro (banner `SSH-...`) | repassa cru para o dropbear |
| `CONNECT` (modo proxy HTTP) | `200 Connection established` |
| navegador (`Accept: text/html`) | serve `/var/www/html/index.html` |

Servico: `systemctl status ws143`.

A 8080 e o **mesmo servico da 10015**: o binario Go `/usr/bin/ws`. Ele so abre
10012 e 10015 (as portas estao hardcoded no binario, ele ignora o `listen_port`
do `tun.conf`), entao a 8080 e um `REDIRECT` do kernel para a 10015:

```
cliente -> 8080 (iptables REDIRECT) -> 10015 (ws Go) -> dropbear:109
```

Mesmo processo, mesmo comportamento da 10015: responde `101 Switching Protocols`
para qualquer coisa que chegue. Regras em `/etc/iptables/rules.v4` (PREROUTING e
OUTPUT), persistidas pelo `netfilter-persistent`.

O `muxws` continua cuidando de 8880 e 2082 (esses ainda passam pelo nginx no
loopback).

A 8081 e o OpenVPN TCP exposto por WebSocket. Tem que ser `stream` (TCP puro),
nao bloco `http`: no bloco `http` o nginx espera uma resposta HTTP do upstream
antes de fazer o upgrade, e o OpenVPN nao fala HTTP (dava `502 Bad Gateway`).
Config em `/etc/nginx/stream.d/ovpn.conf`, modulo `libnginx-mod-stream`:

```
cliente -> nginx stream:8081 -> openvpn:1194
```

Antes ela apontava para a 10012 (o `ws` Go), que fazia um segundo handshake WS e
injetava outro header HTTP dentro do tunel.

### Limite de IPs simultaneos (limit-ip)

Limita quantos IPs distintos cada usuario pode usar ao mesmo tempo. Roda como
job agendado por timer, uma vez por minuto, para cada protocolo:

| Unit | Protocolo | Marcador no `config.json` |
|------|-----------|---------------------------|
| `limit-ip-vmess.timer` | vmess | `###` |
| `limit-ip-vless.timer` | vless | `#&` |
| `limit-ip-trojan.timer` | trojan | `#!` |

O limite de cada usuario fica em `/etc/kyt/limit/<protocolo>/ip/<usuario>` (um
numero inteiro). Se o usuario abrir mais IPs distintos que o limite, ele e
removido do `config.json`, do `.db` e o arquivo de limite e apagado.

O log de execucao fica em `/var/log/limit-ip.log`.

Duas coisas que **nao** se deve fazer aqui, porque ja quebraram antes:

- **Nao** colocar `Restart=always` no service. O script e um job que termina
  com `exit 0`; com `Restart=always` o systemd reexecuta em loop ate
  `start-limit-hit`. Use `Type=oneshot` + timer.
- **Nao** truncar `/var/log/xray/access.log` por cron. O script le esse log
  para contar os IPs; truncar a cada minuto deixa o arquivo em 0 bytes e o
  limite nunca detecta nada. A rotacao e do `logrotate`
  (`/etc/logrotate.d/xray`, diario, 7 copias, `copytruncate`).

O parser le o IP do **campo 4** da linha do access log, localizando o usuario
pelo token `email:`:

```
2026/12/07 15:02:53.024808 from 127.0.0.1:42324 accepted tcp:dest:443 [direct] email: plughin
                                   ^campo 4
```

### Xray Core (via WS/WSS/gRPC/XHTTP)

Testado de ponta a ponta em 07/12/2026: 8 de 8 caminhos com trafego real
saindo pela internet, mais 3 de 3 no XHTTP.

| Protocolo           | WebSocket (443, TLS) | gRPC (443, HTTP/2) | XHTTP (443, TLS) |
|---------------------|----------------------|--------------------|------------------|
| Vless               | `/vless` -> 10001    | `/vless-grpc` -> 10005 | `/xhttp-one` -> 10011 |
| Vmess               | `/vmess` -> 10002    | `/vmess-grpc` -> 10006 | `/xhttp-up` -> 10013 |
| Trojan              | `/trojan-ws` -> 10003| `/trojan-grpc` -> 10007| `/xhttp-pkt` -> 10014 |
| Shadowsocks         | `/ss-ws` -> 10004    | `/ss-grpc` -> 10008    | (so VLESS) |

Os mesmos caminhos WS e gRPC tambem respondem em 8443/2087/2096 (TLS, sem
HTTP/2: o gRPC so no 443). O gRPC precisa de HTTP/2 no vhost e de o include do
gRPC vir antes do include de WS, senao o regex `/vless` casa com `/vless-grpc`.

#### XHTTP: o transporte que substitui WS e gRPC

O Xray marca WebSocket e gRPC como *deprecated* e o substituto oficial dos dois
e o XHTTP. Nao e protocolo novo: continua VLESS (ou VMess, Trojan) por baixo; o
que muda e o transporte. Tres modos, testados os tres em producao:

| Modo | Como trafega | Quando usar |
|------|--------------|-------------|
| `stream-one` | um unico par POST/GET, bidirecional | padrao; abre mais rapido |
| `stream-up` | POST longo de subida + GET longo de descida | menos overhead que packet-up |
| `packet-up` | pacotes por POST, descida por GET longo | mais discreto, cada pedaco e requisicao normal |

Duas coisas que o XHTTP **nao** tem, comparado ao WebSocket:

- **Nao faz upgrade.** E HTTP normal (POST e GET no mesmo path). No nginx isso
  significa **nao** usar `proxy_set_header Upgrade`. Precisa de
  `proxy_request_buffering off` e `proxy_buffering off`, senao o nginx segura o
  corpo da requisicao e o tunel trava sem erro claro.
- **Precisa de HTTP/2 no vhost** para o gRPC, e o XHTTP se beneficia do mesmo
  `listen 443 ssl http2`.

Sobre TLS: o XHTTP roda sobre TLS como qualquer site (`security: tls`, com
`serverName` batendo com o SAN do certificado). Com `alpn: h3` ele vai sobre
QUIC/UDP, onde o TLS e obrigatorio por definicao. Os dois modos foram testados:
9 de 9 combinacoes funcionando.

### SlowDNS & UDP

| Nome do Servico                   | Porta / Protocolo                        |
|--------------------------------|----------------------------------------|
| UDP Custom (ePro)              | 36712 (UDP) - captura demais UDP     |
| OpenVPN UDP 53                 | 53 (UDP) - agora a 53 é do OpenVPN    |
| SlowDNS (dnstt-server)         | 5300 (UDP) - sem redirect da 53       |
| BadVPN / UDP-mini 1            | 7100 (UDP)                             |
| BadVPN / UDP-mini 2            | 7200 (UDP)                             |
| BadVPN / UDP-mini 3            | 7300 (UDP)                             |

### Configuração do SlowDNS (necessária)

Para o SlowDNS funcionar com clientes externos, crie no Cloudflare
(zona `checker.mobi`):

| Tipo | Nome                      | Conteúdo           |
|------|---------------------------|--------------------|
| A    | `ns-usa.checker.mobi`     | `192.241.137.170`  |
| NS   | `dns.usa.checker.mobi`    | `ns-usa.checker.mobi` |

O túnel local (client → `127.0.0.1:5300`) já funciona sem esses registros.
---

## API DE GERENCIAMENTO (pasta `api/`)

API REST em Node.js que cria, renova, lista e remove contas nos 13 protocolos.
Cada protocolo tem um wrapper em `/usr/bin/sakaru` .. `/usr/bin/sakaru13`.

### Instalacao

```bash
API_KEY="sua_chave_forte" API_PORT=3000 bash api/install.sh
```

O instalador faz: baixa `server.js`, instala os 13 wrappers `sakaru*` em
`/usr/bin`, instala dependencias npm, cria `/opt/api-ssl/.env` (chmod 600)
e registra o processo no PM2 com o nome `api-ssl`.

### Autenticacao

Todas as rotas exigem o header `x-api-key`. O `/health` tambem exige.

### Rotas

| Metodo | Rota                    | Acao                          |
|--------|-------------------------|-------------------------------|
| POST   | `/:proto`               | Cria conta (login, pass, dias) |
| GET    | `/:proto`               | Lista contas                  |
| GET    | `/:proto/:login`        | Consulta uma conta            |
| POST   | `/:proto/:login/renew`  | Renova (campo `dias`)         |
| DELETE | `/:proto/:login`        | Remove a conta                |

Protocolos: `ssh`, `vmess`, `vless`, `trojan`, `trgo`, `ss`, `ssr`,
`wg`, `l2tp`, `pptp`, `sstp`, `grpc`, `openvpn`.

### OpenVPN pela API

O OpenVPN nao usa certificado por cliente: todos compartilham a mesma CA e a
mesma chave `tls-crypt`, e a identidade e usuario/senha. Entao "criar conta"
aqui e gravar o par em `/etc/openvpn/users.db` (via `ovpn-user`) e devolver o
`.ovpn` pronto para importar.

```bash
curl -X POST -H "x-api-key: SUA_CHAVE" -H "Content-Type: application/json" \
  -d '{"login":"cliente01","pass":"senha123","dias":30,"modo":"tcp"}' \
  http://localhost:3101/openvpn
```

Resposta:

```json
{
  "status": "SUCESSO",
  "usuario": "cliente01",
  "senha": "senha123",
  "expiracao": "2027-01-07",
  "ip": "157.245.230.230",
  "dominio": "de.checker.mobi",
  "config_b64": "<o .ovpn inteiro em base64>",
  "modo": "tcp",
  "url_tcp": "http://de.checker.mobi/tcp.ovpn",
  "url_udp": "http://de.checker.mobi/udp.ovpn",
  "url_ws": "http://de.checker.mobi/ws-ssl.ovpn"
}
```

O campo `modo` aceita `tcp` (padrao, 1194), `udp` (2200), `udp53` (53) e `ws`
(8081, OpenVPN sobre WebSocket). O `config_b64` e o `.ovpn` daquele modo, em
base64, porque o arquivo tem blocos `<ca>` e `<tls-crypt>` multilinha que
quebrariam o `split('|')` da API. Decodifique e entregue como arquivo.

Os `url_*` sao os `.ovpn` genericos servidos pelo nginx em `/var/www/html`.
Eles **nao** contem a senha: o cliente importa o arquivo e digita as
credenciais devolvidas pela API.

Testado de ponta a ponta em 08/12/2026: os 4 modos criados pela API
conectaram de verdade e receberam IP nas redes certas (`tcp` 10.6.0.2,
`udp` 10.7.0.2, `udp53` 10.66.66.2, `ws` 10.6.0.2), e senha errada foi
rejeitada com `AUTH_FAILED`.

### Limite de contas por IP

Cada `POST /:proto` bem-sucedido é registado com o IP de origem e o login. Passando
do limite, a API devolve **429** antes de escrever qualquer coisa.

| Variável (`.env`) | Padrão | O que faz |
|---|---|---|
| `LIMITE_CONTAS_POR_IP` | `5` | quantas contas um IP cria na janela |
| `LIMITE_JANELA_HORAS` | `24` | tamanho da janela, em horas |
| `LIMITE_ATIVO` | `1` | `0` desliga o limite |
| `LIMITE_ISENTOS` | `127.0.0.1,::1` | IPs ou faixas (CIDR) que não contam |

A janela é deslizante: só contam as criações das últimas N horas. **Apagar uma
conta devolve a vaga** — senão quem errasse o login uma vez ficava travado até a
janela passar. O estado fica em `/var/lib/vpn-api/limites.json` (chmod 600, fora
do repositório, porque tem IPs de clientes).

**Vale para os 13 protocolos, e a cota é uma só.** O limite é checado na rota
`POST /:proto`, que é a mesma para `ssh`, `vmess`, `vless`, `trojan`, `trgo`,
`ss`, `ssr`, `wg`, `l2tp`, `pptp`, `sstp`, `grpc` e `openvpn`. O contador é por
IP, não por IP+protocolo: criar 3 SSH e 2 VMess do mesmo IP gasta as 5 vagas.
Sem isso, bastava trocar de protocolo para criar sem teto.

O limite vive **só na API**. Os scripts do menu (`addssh`, `addws`, `addvless`,
`addtr`, `addss`, `trial*`, `sdo`) e os wrappers `sakaru*` continuam sem limite,
porque são operação do dono do servidor, não caminho de cliente.

**Dois limites diferentes, e a resposta diz qual bateu.** O `express-rate-limit`
já existia e continua: 200 requisições por 15 minutos por IP, para conter rajada
e força bruta. Ele não conta contas — 200 requisições podem ser 200 contas. Por
isso as duas respostas 429 trazem `tipo`:

| `tipo` | Significa | Espera |
|---|---|---|
| `requisicoes` | rajada, 200 chamadas em 15 min | 15 minutos |
| `contas` | cota de contas do IP | a janela (24h), ou apagar uma conta |

`GET /limite` mostra a situação do IP que está a chamar:

```json
{"ip":"203.0.113.9","ativo":true,"isento":false,"limite":5,"janela_horas":24,"criadas":2,"restantes":3}
```

Resposta da criação traz `contas_restantes`, para o painel mostrar a cota sem
precisar de outra chamada.

**Três coisas que o limite exigiu arrumar, e que sem elas não funcionava:**

1. **`trust proxy` / IP real.** O node escutava em `0.0.0.0`, então dava para
   chamar a `3101` direto e forjar o `X-Real-IP`. Agora escuta só em
   `127.0.0.1` e quem escreve o header é o nginx.
2. **Cloudflare.** Com o domínio proxied, o nginx via só IPs da Cloudflare e
   **todos os clientes viravam o mesmo IP** — o limite virava um limite global e
   o primeiro a gastar a cota derrubava todos. Resolvido com
   `media/nginx-cloudflare-realip.conf` (`set_real_ip_from` nas faixas da CF +
   `real_ip_header CF-Connecting-IP`). O header só é aceito vindo dessas faixas,
   então não dá para forjar por fora.
3. **`/openvpn` dava 404 pela porta 80.** O regex de `api80.conf` não listava
   `openvpn`: o nginx caía no `location /` (arquivos estáticos). Corrigido, e o
   `limite` entrou na lista junto.

Testado com IP fictício: 5 criações passam com o contador a descer (4, 3, 2, 1,
0), a 6ª e a 7ª levam 429, apagar uma conta liberta a vaga, e outro IP tem cota
própria. O caminho da Cloudflare foi testado simulando uma origem CF: o IP real
é honrado e cada cliente recebe a sua cota.

**Cobertura dos 13 protocolos.** Com a cota esgotada, os 13 (`ssh`, `vmess`,
`vless`, `trojan`, `trgo`, `ss`, `ssr`, `wg`, `l2tp`, `pptp`, `sstp`, `grpc`,
`openvpn`) devolvem 429 com `tipo: contas` — 13/13 barrados, 0 vazaram. Testado
também o contrário: 5 protocolos diferentes do mesmo IP consomem as 5 vagas
(4, 3, 2, 1, 0) e o 6º protocolo, mesmo sendo outro, leva 429. A cota é do IP,
não do par IP+protocolo.

### Teste

```bash
curl -H "x-api-key: SUA_CHAVE" http://localhost:3000/health
curl -H "x-api-key: SUA_CHAVE" http://localhost:3000/ssh
curl -H "x-api-key: SUA_CHAVE" http://localhost:3101/openvpn
```

### Observacao sobre o `config.json` do Xray

Os wrappers `sakaru2/3/4/6` gravam em `/etc/xray/config.json` via
`json.load`/`json.dump` do Python, ou seja, esperam **JSON valido**. O
`media/config.json` deste repositorio tem marcadores de comentario
(`#&`, `###`, `#!`, `#!#`) inseridos entre os clientes e **nao e JSON
valido** - `json.load` falha nele. Se for usar esses wrappers, o
`/etc/xray/config.json` do servidor precisa estar em JSON puro.

---

## OPENVPN UDP 53 (`install-openvpn-udp53.sh`)

Instalador separado de um OpenVPN extra na porta **53/UDP** com aceleracao DCO,
rede `10.66.66.0/24`, criptografia AES-256-GCM e tunel completo. Gera
`/root/<cliente>.ovpn` pronto para importar.

Roda automaticamente na instalacao principal (funcao `ins_openvpn_udp53` no
`setup.sh`), logo depois do OpenVPN padrao, e tambem e reativado em
`enable_services` como `openvpn-server@vpn`.

### Conflito de porta resolvido

A porta 53/UDP e disputada por tres coisas. O estado final deste projeto:

| Servico | Porta | Observacao |
|---|---|---|
| OpenVPN UDP 53 (`openvpn-server@vpn`) | 53 (UDP) | dono da porta |
| UDP Custom / ePro (`udp-custom`) | 36712 (UDP) | movido da 53 para a 36712 |
| SlowDNS (`dnstt-server`) | 5300 (UDP) | nunca usou a 53 |

O instalador do OpenVPN 53 preserva as instancias `openvpn-server@server-tcp`
(1194/TCP) e `openvpn-server@server-udp` (2200/UDP) do setup principal - so
para instancias `openvpn-server@*` que nao sejam essas. Se encontrar uma
instalacao antiga com o `udp-custom` ainda na 53, ele e parado de forma
controlada (nao com SIGKILL, para nao deixar socket orfao no kernel) e o resumo
final avisa como mover para a 36712.

### Uso manual

```bash
bash install-openvpn-udp53.sh nome-do-cliente
```

Novos clientes depois:

```bash
cd /etc/openvpn/easy-rsa
EASYRSA_BATCH=1 ./easyrsa build-client-full NOME nopass
```