# 📜 HISTÓRICO DO PROJETO BLAYLOOK VPN

> Documento de contexto para continuar o trabalho no servidor (Linux).

---

## 🎯 Resumo do Projeto

Script auto-instalador de VPN (SSH + Xray) baseado no `fahrialimudin/autoscript-vip`,
renomeado para **BLAYLOOK**, instalado localmente (sem depender do GitHub).

- **Domínio:** `usa.checker.mobi`
- **IP do VPS:** `192.241.137.170`
- **Usuário SSH:** `root` / senha definida na instalação (não fica no repositório)
- **SO:** Ubuntu 24.04.4 LTS (x86_64)

---

## 🕐 Linha do Tempo (o que foi feito)

1. **Remoção das URLs do GitHub** — instalação 100% local
2. **Renomeação do projeto** — `autoscript-vip` → `BLAYLOOK`
3. **Documentação de portas** no README
4. **Correção do UDP Custom** — porta 53 UDP
5. **Stunnel4** adicionado na porta 444
6. **SSLH** adicionado na porta 443 (multiplexador)
7. **Squid** adicionado na porta 3128
8. **NoobzVPN** corrigido (binário + config)
9. **WS Proxy** — recompilado (Go→Python, formato faizalsalato)
10. **SlowDNS** — recompilado + corrigido para apontar ao Dropbear
11. **Xray** — UUIDs reais restaurados (correção crítica)
12. **Menu** — bordas adaptáveis + 21 opções
13. **Nginx/Haproxy** — `proxy_protocol` restaurado no listener (correção crítica)
14. **Xray config.json** — restaurados marcadores `#vless`/`#vmess`/... + UUID "terr" (correção crítica)
15. **Portas** — Xray TLS movido para 8443; 443 dedicada ao SSLH; swap 4GB
16. **Nginx `location /`** — painel servido para HTTP normal; SSH-WS só com upgrade (corrige "bad 400")
17. **Porta 143** — proxy WebSocket (faizalsalato) → dropbear 109 (dropbear só na 109)
18. **SlowDNS** — consertado túnel local (client → 127.0.0.1:5300); documentado NS record para Cloudflare
19. **OpenVPN UDP 53** — corrigido conflito NAT (removeu redirect 53→5300 do SlowDNS; 53 agora é do OpenVPN)
20. **OpenVPN ultra-fast** — DCO ativo + BBR + buffers 64MB + sysctl tuning + reneg-sec 0/mssfix 0
21. **Porta 143 em Python puro** — `media/ws143.py` substitui a cadeia
    `muxws -> nginx:10016 -> ws(Go):10015 -> dropbear` por um salto unico
    `ws143.py:143 -> dropbear:109`. Aceita WebSocket, SSH cru, CONNECT e
    navegador na mesma porta.
22. **Porta 8080 no mesmo servico da 10015** — a 8080 nao usa o `ws143.py`.
    O binario Go `/usr/bin/ws` so abre 10012 e 10015 (portas hardcoded, ele
    ignora o `listen_port` do `tun.conf`), entao a 8080 e um `REDIRECT` do
    iptables para a 10015: mesmo processo, mesmo comportamento. Regras em
    `PREROUTING` e `OUTPUT`, persistidas em `/etc/iptables/rules.v4`.
    O `muxws` fica so com 8880 e 2082.
23. **Porta 8081 (OpenVPN over WS) consertada** — estava no bloco `http` do
    nginx apontando para a 10012 (o `ws` Go). Dois defeitos: o nginx espera
    resposta HTTP do upstream antes do upgrade (dava `502 Bad Gateway` /
    `upstream prematurely closed connection`), e a 10012 fazia um **segundo**
    handshake WS, injetando outro header HTTP dentro do tunel (o cliente
    OpenVPN via `Bad encapsulated packet length (18516)` = `"HT"`). Movida para
    `/etc/nginx/stream.d/ovpn.conf` como TCP puro -> 1194, com o modulo
    `libnginx-mod-stream` instalado (no Ubuntu ele e dinamico e nao estava
    carregado: `unknown directive "stream"`).
24. **Certificado do OpenVPN expirado** — `server.crt` de 2021 venceu em
    18/06/2023, e o `tcp.ovpn`/`udp.ovpn`/`ws-ssl.ovpn` traziam a CA velha
    (`CN=ChangeMe`) enquanto o servidor ja usava a PKI nova (`CN=vpn-ca`).
    Emitido `vpn-server-2026` (10 anos) na easy-rsa, trocado em
    `server-tcp`/`server-udp`, e a CA dos tres `.ovpn` alinhada com `vpn-ca`.
25. **`trip`/`vlip`/`vmip` (limite de IP) consertados** — os tres estavam em
    `start-limit-hit`. Eram tres defeitos somados: `Restart=always` num script
    que sai com `exit 0` (loop de 1s), `cut -f 3` pegando a palavra `from` em
    vez do IP (campo 4), e o proprio script truncando o `access.log` que
    precisava ler. Reescrito como job `oneshot` com timer de 1 min
    (`limit-ip-{vmess,vless,trojan}`), parser por `awk`, log preservado e
    rotacionado por `logrotate`. Detalhes na correcao critica 10.
26. **OpenVPN unificado** — havia dois instaladores com PKIs diferentes
    (`CN=ChangeMe` de 2021 e `CN=vpn-ca`), dois certificados de servidor e
    duas chaves `tls-crypt`, e nenhuma das tres redes do tunel tinha NAT.
    Agora `media/openvpn` e o unico instalador: uma PKI, um certificado,
    uma chave, tres listeners (1194/tcp, 2200/udp, 53/udp) e `MASQUERADE`
    para as tres redes. Detalhes na correcao critica 11.

  27. **Protocolos do Xray testados e consertados** - os 8 caminhos (VLESS,
      VMess, Trojan, Shadowsocks, cada um em WebSocket e em gRPC) foram
      testados com cliente real e trafego saindo pela internet. Comecaram 3 de
      8 no WS e 0 de 4 no gRPC; terminaram 8 de 8. Tres defeitos: os vhosts
      gRPC escutavam em 1010/1013 esperando um sslh que esta mascarado (e a 443
      nao tinha HTTP/2), o regex /vless do WS casava com /vless-grpc e engolia
      o gRPC, e o processo do Xray estava com a lista de clientes antiga em
      memoria (UUID valido no disco, rejeitado ate reiniciar). Detalhes na
      secao "Protocolos do Xray: os 8 caminhos testados".

  28. **XHTTP em producao** - o transporte que o Xray usa para substituir
      WebSocket e gRPC (os dois marcados deprecated). Tres inbounds VLESS
      novos em 127.0.0.1: 10011 `/xhttp-one` (stream-one), 10013 `/xhttp-up`
      (stream-up) e 10014 `/xhttp-pkt` (packet-up), com os mesmos clientes do
      inbound WS. Os 8 caminhos antigos ficaram intactos: 11 inbounds no total.
      O XHTTP nao faz upgrade de WebSocket, e HTTP normal com POST e GET no
      mesmo path, entao o nginx precisa de `proxy_request_buffering off` e
      `proxy_buffering off`, e **nao** de header `Upgrade`. Testado 3 de 3 em
      producao e 9 de 9 em bancada (tres modos x h2c, TLS e h3/QUIC).

  29. **OpenVPN: o "nao conecta" era autenticacao, nao certificado** - os tres
      servidores estavam de pe, com NAT e certificado valido ate 2036, e o
      cliente morria em `AUTH_FAILED`. Tres causas empilhadas: o plugin PAM so
      autentica usuario do Linux (e o painel cria usuario que existe apenas no
      `config.json` do Xray), `via-env` entrega senha vazia no OpenVPN 2.6
      (tem que ser `via-file`), e a unit `openvpn-server@` roda com
      `PrivateTmp=yes` (script em `/tmp` e invisivel). Substituido por base
      propria em `/etc/openvpn/users.db` com `ovpn-auth` e `ovpn-user`.
      Detalhes na secao "OpenVPN: por que nao conectava".

  30. **API ganhou o endpoint de OpenVPN** - `POST /openvpn` cria a conta em
      `/etc/openvpn/users.db` e devolve o `.ovpn` em base64, mais os links dos
      `.ovpn` genericos. O wrapper e o `api/sakaru13`; o `server.js` passou a
      ter 13 protocolos, e o `ovpn-user` ganhou `renew` e `check` para as rotas
      de renovacao e consulta. Testado de ponta a ponta: os 4 modos (`tcp`,
      `udp`, `udp53`, `ws`) criados pela API conectaram de verdade, com IP nas
      redes certas, e senha errada foi rejeitada.

  31. **Limite de contas por IP na API** - cada `POST /:proto` bem-sucedido fica
      registado com o IP de origem, e a partir do limite a API responde 429
      antes de escrever nada. Janela deslizante (padrao 5 contas / 24h),
      configuravel pelo `.env`, e apagar uma conta devolve a vaga. Cobre **os 13
      protocolos com uma cota so**: o limite fica na rota `POST /:proto`, que e a
      mesma para todos, e o contador e do IP, nao do par IP+protocolo - senao
      bastava trocar de protocolo para criar sem teto. Vive **so na API**: os
      scripts do menu e os wrappers `sakaru*` sao operacao do dono do servidor,
      nao caminho de cliente. As duas respostas 429 agora trazem `tipo`
      (`requisicoes` = rajada, 200/15min; `contas` = cota), senao nem o suporte
      nem o cliente sabiam se esperavam 15 minutos ou 24 horas. `GET /limite`
      mostra a cota do IP que chama. Tres defeitos apareceram no caminho e
      foram corrigidos junto: o node escutava em `0.0.0.0` (dava para forjar o
      `X-Real-IP` chamando a 3101 direto), atras da Cloudflare todos os clientes
      chegavam com o mesmo IP (o limite virava global), e o `/openvpn` dava 404
      pela porta 80 porque o regex do nginx nao listava ele. Detalhes na secao
      "Limite de contas por IP".
  32. **xray.service sem teto de partida** - achado ao testar o limite, e e
      defeito de producao. O painel reinicia o xray a cada cliente criado ou
      removido; numa limpeza em lote sao dezenas de restarts em segundos, e o
      start-limit do systemd (5 partidas em 10s) derrubava o servico com
      `start-limit-hit`. O xray ficava **parado** e todos os protocolos caiam
      junto, porque o `Restart=on-failure` nao cobre falha de partida.
      Reproduzido com 20 remocoes em sequencia. Corrigido com
      `StartLimitIntervalSec=0` no `[Unit]` do `xray.service` e no `setup.sh`;
      provado com 30 `systemctl restart xray` seguidos, continua `active` com os
      11 inbounds de pe.

---

## 🔧 Correções Críticas (causa → solução)

### 1. Xray "conecta e não gera dados"
- **Causa:** UUIDs dos clientes foram substituídos por placeholder `1d1c1d94-...`
  quando reescrevi o config.json. Log: `invalid request user id`.
- **Solução:** Restaurados UUIDs reais do `config.json.bak`.

### 2. SlowDNS "não conecta"
- **Causa:** `dnstt-server` apontava para `127.0.0.1:443` (SSLH), que não
  envia banner SSH imediatamente (faz probe).
- **Solução:** Apontar para `127.0.0.1:109` (Dropbear), que envia banner imediato.

### 3. WS Proxy crash (SIGILL)
- **Causa:** binário Go compilado com instruções AVX2 incompatíveis com a CPU.
- **Solução:** Recompilado com `GOAMD64=v1` + depois trocado por Python puro.

### 4. Stunnel4 falhou
- **Causa:** opção `NO_TLSv1.1` não suportada no Ubuntu 24.04.
- **Solução:** Removida a opção.

### 5. SlowDNS namespace errado
- **Causa:** `dns.usa.checker.mobi` vs `dns.checker.mobi` (registro NS no Cloudflare).
- **Solução:** voltou para `dns.usa.checker.mobi`.

### 6. Xray "conecta e não gera dados" (regressão — proxy_protocol)
- **Causa:** o arquivo vivo `/etc/nginx/conf.d/xray.conf` perdeu a opção
  `proxy_protocol` nos `listen` das portas **1010/1012/1013**, enquanto o
  HAProxy envia `send-proxy` (cabeçalho PROXY protocol v1) para esses backends.
  Resultado: o nginx lia a linha `PROXY TCP4 ...` como requisição HTTP inválida
  e respondia **400 Bad Request** → o cliente conectava (TCP/TLS via HAProxy)
  mas nenhum dado passava pelo túnel WS/gRPC.
- **Solução:** restaurar `proxy_protocol` nos 3 `listen` e `nginx -s reload`
  + `systemctl restart haproxy`. O template correto já está em
  `media/xray.conf` (que o `setup.sh` copia e aplica `sed s/xxx/$domain/`).

### 7. Xray "invalid request user id" (regressão — config.json sem marcadores)
- **Causa:** o `media/config.json` (copiado pelo `init.sh`/`setup.sh` para
  `/etc/xray/config.json`) foi reescrito como JSON "limpo", **sem** os
  marcadores de comentário (`#vless`, `#vmess`, `#trojanws`, `#ssws`,
  `#vlessgrpc`, `#vmessgrpc`, `#trojangrpc`, `#ssgrpc` e os de usuário
  `#&`/`###`/`#!`/`#!#`). Os scripts de menu (`addvless`, `addws`, `addtr`,
  `addss`, `trial*`) fazem `sed -i '/#vless$/a\...'` para inserir o UUID do
  novo usuário — sem o marcador, o `sed` não encontra a linha e o UUID **nunca
  é gravado**. Resultado: a conta é criada (link/`.db` gerados) mas o xray
  rejeita a conexão com `invalid request user id` → "conecta e não gera dados".
- **Solução:** reescrever `media/config.json` no formato com marcadores de
  comentário (o xray aceita linhas `#...` no JSON) + re-adicionar a conta
  `terr` (`164a045e-21d8-4157-8953-8e576771f704`). Validado com cliente real:
  VLESS WS/gRPC e VMESS WS retornam `HTTP 204` (dados fluem).
- **Contas ativas:** jone `f0154cc0-…` (VLESS), teel `c1b6f74d-…` (VMESS),
  sers `1a490018-…` (SS), terr `164a045e-…` (VLESS), plughin `1d1c1d94-…` (default).

### 8. Acesso 80/443 dava "400 Bad Request" (navegador)
- **Causa:** o `location /` do nginx (porta 1010) encaminhava **todo** o tráfego
  que não era `/vless`/`/vmess`/etc. para o proxy SSH-over-WebSocket (10015).
  Requisição HTTP normal (navegador) não faz upgrade de WebSocket → o proxy
  devolve banner SSH binário/trava (o nginx logava `upstream timed out` / 400).
- **Solução:** `location /` agora serve o painel (`root /var/www/html`) e só
  encaminha ao SSH-WS quando `Upgrade: websocket` está presente. Adicionado
  `root`/`index` também no bloco gRPC (1013) para o 443 TLS servir o painel.

### 9. SlowDNS "não conecta" (regressão — client loopback)
- **Causa:** o `dnstt-client` local enviava queries DNS para
  `192.241.137.170:53` (IP público). Tráfego originado localmente **não passa**
  pelo chain `PREROUTING` do iptables, portanto o `REDIRECT 53→5300` não o
  capturava. Como nada escuta em `0.0.0.0:53` (só systemd-resolved nos
  127.0.0.x), o cliente nunca alcançava o `dnstt-server:5300`. A sessão iniciava
  (`begin session`) mas nenhum dado trafegava → "não conecta".
- **Solução:** apontar o `dnstt-client` diretamente para `127.0.0.1:5300`
  (servidor local), em vez de `192.241.137.170:53`. Com isso o túnel local
  (127.0.0.1:88 → SSH via DNS) funciona.
- **Para clientes externos (SlowDNS real):** é necessário criar os registros
  DNS no Cloudflare (zona `checker.mobi`):
  1. **A record:** `ns-usa.checker.mobi` → `192.241.137.170`
  2. **NS record:** `dns.usa.checker.mobi` → `ns-usa.checker.mobi`
  Sem esse NS record, o `dnstt-client` externo não consegue resolver o
  servidor via DNS.

### 10. `trip`/`vlip`/`vmip` em restart loop (`start-limit-hit`)
- **Causa (três defeitos somados):**
  1. **`Restart=always` num job.** O `/usr/bin/limit-ip` é um script que
     termina com `exit 0`. Com `Restart=always`, o systemd reexecutava assim
     que ele saía. O journal mostrava `Deactivated successfully` seguido de
     `Scheduled restart job` a cada ~1 segundo, até `start-limit-hit`.
  2. **Campo errado no `cut`.** O script fazia
     `cut -d " " -f 3` para achar o IP de origem, mas o campo 3 da linha do
     `access.log` é a palavra `from`. O IP está no **campo 4**:
     ```
     2026/12/07 15:02:53.024808 from 127.0.0.1:42324 accepted tcp:dest:443 [direct] email: plughin
     ```
     Consequência: `sort | uniq` sempre devolvia 1 (a string `from`), então o
     limite de IP **nunca** era detectado. E com `iplimit=0` a condição
     `1 > 0` era verdadeira, removendo o usuário.
  3. **`echo -n > /var/log/xray/access.log`** dentro do script, somado ao
     `cron.d/log.xray` (`*/1 * * * * echo -n > access.log`). O log de
     auditoria do xray era truncado a cada minuto e ficava permanentemente
     em 0 bytes — o script apagava a própria evidência que precisava ler.
- **Solução:** reescrito `media/limit-ip`:
  - `awk` localiza o e-mail pelo token `email:` (não por posição fixa) e lê o
    IP do campo 4, removendo `tcp:`/`udp:` e a porta.
  - O log é **lido**, nunca escrito. Rotação passou a ser do `logrotate`
    (`/etc/logrotate.d/xray`, diário, 7 cópias, `copytruncate`).
  - Limite `0` ou não numérico é ignorado (não remove mais ninguém).
  - Antes de reiniciar o xray, valida com `xray -test`; se o config não
    validar, restaura o backup sozinho.
  - Units novos `limit-ip-{vmess,vless,trojan}.service` com `Type=oneshot`
    (sem `Restart`), agendados por `limit-ip-*.timer` (1 min). Os units
    `trip`/`vlip`/`vmip` foram removidos.
  - A remoção do cliente do `config.json` é feita por
    `/usr/local/sbin/limit-ip-rm`, que trabalha por linha (o config tem
    marcadores `#&`/`###`/`#!` e não é JSON puro).
- **Validado:** parser devolve 2 IPs onde o método antigo devolvia 1; remoção
  testada nos três protocolos com `xray -test` = `Configuration OK`; log
  preservado após o ciclo; 4 execuções por timer em 3 min, 0 falhas, 0
  restarts.

### 11. OpenVPN com duas PKIs, duas chaves e sem NAT
- **Causa (instalacao duplicada):** existiam dois instaladores independentes,
  cada um criando a sua propria infraestrutura:
  - `media/openvpn` descompactava `media/vpn.zip` com uma PKI de 2021
    (CA `CN=ChangeMe`) e gerava `server-tcp.conf` (1194/tcp) e
    `server-udp.conf` (2200/udp), sem `tls-crypt`.
  - `install-openvpn-udp53.sh` gerava outra PKI (CA `CN=vpn-ca`) e
    `vpn.conf` (53/udp), com `tls-crypt`.

  Resultado: duas CAs, dois certificados de servidor, duas chaves
  `tls-crypt` diferentes (`tc.key` e `tls-crypt.key`), e tres configs com
  cifras, compressao e `keepalive` inconsistentes. Um cliente so funcionava
  na porta cuja PKI ele conhecia.
- **Causa (sem NAT):** nenhuma das tres redes do tunel tinha `MASQUERADE`.
  As unicas regras em `POSTROUTING` eram para `10.8.0.0/24` e `20.8.0.0/24`,
  que nao sao usadas por instancia nenhuma. O cliente conectava, recebia IP
  (`10.6.0.2`, `10.7.0.2`, `10.66.66.2`) e `Initialization Sequence
  Completed`, mas nada saia para a internet.
- **Solucao:** `media/openvpn` reescrito como instalador unico:
  - Uma PKI (`/etc/openvpn/easy-rsa`, CA `CN=vpn-ca`), um certificado de
    servidor (`vpn-server-2026`, RSA 2048, ate 2036) e **uma** chave
    `tls-crypt` compartilhada pelos tres listeners e por todos os clientes.
  - As tres configs saem do mesmo template, mudando so porta, protocolo e
    rede: `1194/tcp -> 10.6.0.0/24`, `2200/udp -> 10.7.0.0/24`,
    `53/udp -> 10.66.66.0/24`.
  - `MASQUERADE` + `FORWARD` para as tres redes, persistidos em
    `/etc/iptables/rules.v4`.
  - A PKI velha (`/etc/openvpn/server/easy-rsa`, `CN=ChangeMe`) e movida
    para `/root/_oldpki_*` em vez de apagada.
  - `install-openvpn-udp53.sh` virou um wrapper que chama `media/openvpn`.
- **Autenticacao:** login do sistema via PAM (`verify-client-cert none` +
  `username-as-common-name`). O cliente nao precisa de certificado proprio —
  so da CA e da chave `tls-crypt`, iguais para todos. Criar usuario de VPN =
  `adduser NOME`.
- **Cuidado com o udp-custom:** ele escuta na 36712 (SSH-over-UDP) e nao
  conflita com a 53. Uma versao anterior do instalador o desativava sem
  necessidade; agora so mexe nele se estiver realmente segurando a 53.
- **Validado** com cliente em network namespace isolado (externo de verdade):
  os tres tuneis sobem, recebem IP e o contador de `MASQUERADE` sobe
  (`0 -> 1` pacote) com `HTTP 301` de `1.1.1.1`. O 8081 (nginx stream ->
  1194) tambem sobe.

---

## 🧪 Protocolos do Xray: os 8 caminhos testados

Teste real, com cliente Xray na propria maquina e `curl` saindo pela internet
(`ifconfig.me` devolvendo o IP do servidor). Nao e teste de porta aberta: e
trafego passando.

| Protocolo | WebSocket (443) | gRPC (443) |
|-----------|-----------------|------------|
| VLESS | OK | OK |
| VMess | OK | OK |
| Trojan | OK | OK |
| Shadowsocks | OK | OK |

**8 de 8 funcionando.** Antes deste teste, 3 de 8 no WS e 0 de 4 no gRPC.

### Defeito 1 — gRPC nao existia na 443

Os inbounds gRPC do Xray (10005-10008) estavam publicados em dois vhosts do
`/etc/nginx/conf.d/xray.conf` que escutavam em **1010** e **1013** com
`proxy_protocol`, esperando o sslh na frente. O sslh esta **mascarado** desde
que o nginx assumiu a 443. Nada alimentava essas portas: os quatro protocolos
gRPC estavam mortos, e a 443 so negociava HTTP/1.1.

Correcao: HTTP/2 na 443 (`listen 443 ssl http2;` — a sintaxe `http2 on;` so
existe a partir do nginx 1.25, e aqui e 1.24) e os `location` de gRPC trazidos
para o vhost TLS via `media/xray-grpc-locations.conf`.

### Defeito 2 — o regex do WS engolia o gRPC

Mesmo com HTTP/2 ligado, `vless-grpc` e `vmess-grpc` continuavam falhando.
Causa: os locations de WS sao `location ~ /vless` e `location ~ /vmess` —
regex, e `/vless-grpc` **casa** com `/vless`. O nginx escolhe o primeiro regex
que casa, entao o pedido gRPC caia no proxy de WebSocket e virava um upgrade
WS para o inbound 10001, que nao fala gRPC. Trojan e SS gRPC funcionavam
justamente porque `/trojan-ws` e `/ss-ws` nao sao prefixo de `/trojan-grpc`
nem de `/ss-grpc`.

Correcao: regex do gRPC ancorados com `^` (`location ~ ^/vless-grpc`) e o
include do gRPC **antes** do include do WS no vhost. As duas coisas, porque a
ordem de include decide o desempate entre regex.

### Defeito 3 — UUID rejeitado ate reiniciar o Xray

`plughin` levava `rejected proxy/vless/encoding: invalid request user id` no
access.log, com o UUID presente e valido no `config.json`. O mesmo UUID
funcionava num processo Xray novo. Depois de `systemctl restart xray`, passou
a ser aceito (`accepted ... email: plughin`).

Ou seja: o processo em memoria nao tinha o cliente que estava no disco. O
`limit-ip` reinicia o Xray quando remove alguem, mas o painel (`api/server.js`,
linhas 122-132) faz `sed -i` no `config.json` e reinicia numa sequencia que
pode deixar o processo com o estado antigo. Vale sempre conferir
`systemctl show xray -p ActiveEnterTimestamp` contra o mtime do config depois
de mexer em usuario pelo painel.

### Nota sobre os UUIDs por inbound

Cada inbound tem a **sua** lista de clientes, e elas nao sao iguais:

- 10001 (vless ws) e 10005 (vless grpc): `plughin`, `teersd`, `faizal`, `jone`
- 10002 (vmess ws) e 10006 (vmess grpc): `plughin`, `teel`

Um cliente que existe no VLESS nao necessariamente existe no VMess. Isso
explica falhas que parecem de transporte e sao so de credencial.

---

## 📊 Arquitetura Final (portas e serviços)

| Porta | Serviço | Fluxo |
|-------|---------|-------|
| 22, 2222, 2223 | OpenSSH | direto |
| 109 | Dropbear | direto (backend de tudo) |
| 143 | WS Proxy Python (`ws143.py`) | SSH over WS / CONNECT / SSH cru -> dropbear 109 |
| 8080 | WS Proxy Go (`ws`) | REDIRECT -> 10015 -> dropbear 109 (mesmo servico da 10015) |
| 443 | nginx | SSH WS/TLS -> 10015; Xray WS -> 10001-10004; Xray gRPC (HTTP/2) -> 10005-10008 |
| 8443, 2087, 2096 | nginx | SSH WS/TLS -> 10015; Xray WS -> 10001-10004 |
| 444 | Stunnel4 | TLS → Dropbear 109 |
| 80, 8880 | Python WS Proxy | WS → Dropbear 109 |
| 3128 | Squid | proxy HTTP |
| 8082, 7443 | NoobzVPN | OpenConnect |
| 1194, 2200 | OpenVPN | TCP/UDP (PKI unica, login PAM) |
| 53 UDP | OpenVPN | 10.66.66.0/24 (DCO, PKI unica) |
| 8081 | OpenVPN TCP over WS | nginx stream -> 1194 (TCP puro) |
| 5300 UDP | SlowDNS (dnstt) | → Dropbear 109 |
| 36712 UDP | UDP Custom (ePro) | SSH-over-UDP (nao usa a 53) |
| 7100-7300 UDP | BadVPN/UDP-mini | |
| 81 | Nginx painel | SSL |
| 10001-10008 | Xray | Vless/Vmess/Trojan/SS (WS+gRPC) |

---

## 👤 UUIDs dos Clientes (Xray)

| Usuário | UUID | Protocolo |
|---------|------|-----------|
| jone | `f0154cc0-64d1-4060-a08f-97ff9777bf45` | VLESS |
| teel | `c1b6f74d-157e-4619-8605-1a8233bb73bc` | VMESS |
| sers | `1a490018-bbac-40ea-bc3e-4170f2f85fec` | Shadowsocks |
| plughin | `1d1c1d94-6987-4658-a4dc-8821a30fe7e0` | VLESS/VMESS |

**PubKey SlowDNS:** `e01b21ac80d1630296d0bb3f1485c6d47b9422d7b0a8b431ca280bb85a11ce52`

---

## 📁 Arquivos importantes

| Arquivo | Descrição |
|---------|-----------|
| `init.sh` | Script principal (instala tudo + correções) |
| `setup.sh` | Instalador original |
| `media/config.json` | Xray (UUIDs reais + marcadores `#vless`/`#vmess`/... para o menu) |
| `media/ws-proxy.py` | Python WS proxy (formato faizalsalato, portas 80/8880) |
| `media/ws143.py` | Proxy Python da porta 143 -> dropbear 109 (WS + CONNECT + SSH cru) |
| `media/ws143.service` | Unit do `ws143` (porta 143) |
| `media/nginx-stream-ovpn.conf` | Stream do nginx: 8081 -> 1194 (OpenVPN TCP puro) |
| `media/openvpn` | Instalador unico do OpenVPN (PKI unica, 1194/tcp + 2200/udp + 53/udp, NAT) |
| `install-openvpn-udp53.sh` | Wrapper que chama `media/openvpn` (era um instalador separado) |
| `media/limit-ip` | Job de limite de IPs simultaneos (vmess/vless/trojan) |
| `media/limit-ip-rm` | Remove um cliente do `config.json` do xray pelos marcadores do painel |
| `media/limit-ip-*.service` / `.timer` | Units `oneshot` + timer de 1 min (substituem `trip`/`vlip`/`vmip`) |
| `media/stunnel.conf` | Stunnel 444 |
| `media/squid.conf` | Squid 3128 |
| `sslh-default` | SSLH config |
| `slowdns/server` | dnstt-server → Dropbear 109 |
| `slowdns/client` | dnstt-client → porta 88 |

---

## 🔐 OpenVPN: por que nao conectava

O sintoma era "o OpenVPN nao conecta" e um erro de certificado do usuario. Os
tres servidores estavam de pe, escutando, com NAT correto e certificado valido
ate 2036. O cliente negociava TLS, trocava certificado, recebia `VERIFY OK` nas
duas profundidades e morria em `AUTH_FAILED`.

Tres causas, e as tres invisiveis de fora:

**1. O plugin PAM so conhece usuario do Linux.** Os configs usavam
`plugin /usr/lib/openvpn/openvpn-plugin-auth-pam.so login`. O painel cria
usuarios que existem apenas no `config.json` do Xray (`plughin`, `teersd`,
`faizal`, `jone`) e nunca no `/etc/passwd`. O log entregava o diagnostico:
`pam_unix(login:auth): check pass; user unknown`. Um usuario do sistema
(`root`) conectava inteiro: `PUSH_REPLY` e `Initialization Sequence Completed`.
Nenhum usuario do painel conectava.

**2. `via-env` nao entrega a senha.** Mesmo com validador proprio, a senha
chegava vazia. O OpenVPN 2.6 nao exporta `password` no ambiente para scripts de
`auth-user-pass-verify`, so `username`. Um script de depuracao mostrou
`username=[teste2026]` e `password=[]`. A correcao e `via-file`: o OpenVPN grava
usuario na linha 1 e senha na linha 2 de um temporario e passa o caminho em
`argv[1]`. Confirmado com o arquivo lido linha a linha.

**3. `PrivateTmp=yes` na unit.** A unit `openvpn-server@.service` roda com
`PrivateTmp=yes`, entao um script em `/tmp` e invisivel para o servico
(`No such file or directory`). Scripts de autenticacao vao em
`/usr/local/sbin`, nunca em `/tmp`.

O que ficou no lugar:

| Item | Onde |
|------|------|
| Validador | `/usr/local/sbin/ovpn-auth` (Python, `via-file`) |
| Gerenciador | `/usr/local/sbin/ovpn-user` (`add`/`passwd`/`del`/`list`) |
| Base | `/etc/openvpn/users.db` (PBKDF2-HMAC-SHA256, 200000 iteracoes) |
| Auditoria | `/var/log/openvpn/auth.log` (aceito, senha errada, expirado) |

A senha em claro nunca vai para o disco. Criar usuario de VPN deixou de ser
`adduser NOME` e passou a ser `ovpn-user add NOME SENHA [dias]`, com validade
por usuario. O `media/openvpn` ja instala os dois scripts e a base, e o
`setup.sh` reinicia os tres listeners.

Teste final, com tunel real e trafego: os tres protocolos autenticaram e
subiram com IP nas tres redes (`10.6.0.2`, `10.7.0.2`, `10.66.66.2`), e o
`8081` (OVPN sobre WebSocket) tambem estabeleceu. O `ping` no gateway da 10.0%
de perda por causa do `route-nopull` do teste, mas o DNS atravessou o tunel e
respondeu, que e a prova que importa.

Sobre o "erro de certificado": o aviso `WARNING: Your certificate has expired!`
que aparece no log e **historico**. A ultima ocorrencia e das 05:00 de
07/12/2026, antes da renovacao; o certificado atual (`vpn-server-2026`) vale
ate 04/12/2036. A CA embutida nos cinco `.ovpn` bate, por fingerprint SHA-256,
com a CA do servidor. Se o cliente ainda reclamar, ele esta com um `.ovpn`
antigo em cache: baixe de novo.

---

## 🔌 API: o endpoint de OpenVPN

O painel ja criava conta nos 12 protocolos por HTTP. O OpenVPN ficou de fora
porque nao tem script `sakaru` proprio e porque a autenticacao dele nao e a
mesma dos outros (nao ha certificado por cliente; a identidade e usuario/senha).

**Como ficou.** O `api/sakaru13` e o wrapper, no mesmo formato dos outros:
recebe `login senha dias [modo]` e devolve uma linha separada por `|`. O
`server.js` ganhou a entrada `openvpn` no mapa de protocolos, e as rotas CRUD
sairam de graca, porque sao geradas a partir desse mapa.

| Metodo | Rota | O que faz |
|--------|------|-----------|
| POST | `/openvpn` | cria a conta e devolve o `.ovpn` |
| GET | `/openvpn` | lista quem existe, com validade e status |
| GET | `/openvpn/:login` | consulta uma conta |
| POST | `/openvpn/:login/renew` | estende a validade (campo `dias`) |
| DELETE | `/openvpn/:login` | remove da base |

**Duas decisoes que valem explicar.**

O `.ovpn` vai em **base64** (`config_b64`). O arquivo tem blocos `<ca>` e
`<tls-crypt>` multilinha, e a API separa os campos por `|`; texto multilinha
quebraria o parse. Base64 em linha unica resolve sem inventar um segundo
formato de resposta.

O `modo` escolhe qual `.ovpn` volta: `tcp` (1194), `udp` (2200), `udp53` (53)
ou `ws` (8081, OpenVPN sobre WebSocket). O padrao e `tcp`. Alem do arquivo, a
resposta traz `url_tcp`, `url_udp` e `url_ws`, que sao os `.ovpn` genericos
servidos pelo nginx em `/var/www/html` — esses **nao** contem a senha, o cliente
importa e digita as credenciais.

**O `ovpn-user` cresceu por causa disso.** As rotas de renovar e consultar
precisavam de operacoes que so existiam como `add` e `del`. Entraram `renew`
(estende a validade sem mexer na senha) e `check` (devolve
`OK|login|expira|status`). O `media/openvpn` ja instala a versao com os dois.

**Teste de ponta a ponta, 08/12/2026.** Criei conta pela API nos quatro modos e
conectei com as credenciais devolvidas:

| Modo | Resultado | IP no tunel |
|------|-----------|-------------|
| `tcp` | tunel OK | 10.6.0.2 |
| `udp` | tunel OK | 10.7.0.2 |
| `udp53` | tunel OK | 10.66.66.2 |
| `ws` | tunel OK | 10.6.0.2 |

Senha errada devolveu `AUTH_FAILED`, como devia. As contas de teste foram
removidas no fim; a base ficou so com o `teste2026`.

---

## 🚦 Limite de contas por IP

O problema que motivou: a API aceitava criacao sem teto. Um IP podia criar
quantas contas quisesse, e o `express-rate-limit` que ja existia limita
requisicoes por 15 minutos, nao contas. Sao coisas diferentes: 200 requisicoes
em 15 minutos ainda podem ser 200 contas.

**Como funciona.** Cada `POST /:proto` bem-sucedido grava `{t, l}` (timestamp e
login) sob o IP de origem, em `/var/lib/vpn-api/limites.json`. A janela e
deslizante: so contam os registos das ultimas N horas, entao o IP volta a ter
cota sozinho, sem cron. A checagem acontece **antes** de chamar o `sakaru*`, para
nao criar a conta e so depois recusar. O registo so entra se a criacao devolveu
`SUCESSO`.

**Apagar devolve a vaga.** Sem isso, um cliente que errasse o login uma vez
ficaria travado ate a janela passar, e o suporte nao teria o que fazer. O
`DELETE /:proto/:login` remove o registo daquele login.

**Configuracao** (no `.env`, sem tocar em codigo):

| Variavel | Padrao | Para que serve |
|----------|--------|----------------|
| `LIMITE_CONTAS_POR_IP` | 5 | contas por IP na janela |
| `LIMITE_JANELA_HORAS` | 24 | tamanho da janela |
| `LIMITE_ATIVO` | 1 | 0 desliga |
| `LIMITE_ISENTOS` | 127.0.0.1,::1 | IPs/CIDR que nao contam |

**Tres defeitos que so apareceram porque o limite foi testado a serio.**

O primeiro: o node escutava em `0.0.0.0:3101`, e a 3101 respondia de fora
(`157.245.230.230:3101 -> 401`). Qualquer um chamava a API direto, mandava um
`X-Real-IP` inventado e escapava do limite. Agora escuta em `127.0.0.1` e o
header so vem do nginx.

O segundo e o mais serio: **atras da Cloudflare, todos os clientes tinham o
mesmo IP**. O dominio `api.checker.mobi` esta proxied, entao quem abre a conexao
com o servidor e um IP da CF (`172.69.x`, `162.158.x`, `104.22.x` estao no access
log). Sem tratamento, `$remote_addr` e sempre CF, o limite vira um limite
**global** e o primeiro cliente a gastar a cota derrubaria todos os outros. A
correcao e `media/nginx-cloudflare-realip.conf`: `set_real_ip_from` nas faixas
publicadas da Cloudflare mais `real_ip_header CF-Connecting-IP`. O header so e
aceito vindo dessas faixas, entao nao ha como forjar de fora.

O terceiro: `/openvpn` devolvia **404 pela porta 80**. O regex de `api80.conf`
listava 12 protocolos e esquecia o `openvpn`, entao o nginx caia no `location /`
(arquivos estaticos). O endpoint existia e respondia na 3101, mas nao pela porta
que o site usa. Corrigido, e o `limite` entrou na lista junto.

**Teste, com IP ficticio.** Limite em 5, sete tentativas do mesmo IP:

| Tentativa | Resultado |
|-----------|-----------|
| 1 a 5 | 200, com `contas_restantes` a descer 4, 3, 2, 1, 0 |
| 6 e 7 | 429 `limite de contas por IP atingido` |

Apagar uma conta e tentar de novo: 200. Outro IP na mesma hora: 200, cota
propria. O caminho da Cloudflare foi testado simulando uma origem CF: o IP real
e honrado, cada cliente recebe a sua cota, e o `CF-Connecting-IP` vindo de IP
nao confiavel e ignorado.

**Cobertura: os 13 protocolos, com uma cota so.** O limite fica na rota
`POST /:proto`, que serve os 13. Com a cota esgotada, todos os 13 devolvem 429
com `tipo: contas`: 13/13 barrados, 0 vazaram. O teste inverso tambem passou:
5 protocolos diferentes do mesmo IP gastam as 5 vagas (4, 3, 2, 1, 0) e o 6o
protocolo, mesmo sendo outro, leva 429. O contador e do IP, nao do par
IP+protocolo - sem isso bastava trocar de protocolo para criar sem teto.

**O limite vive so na API.** Os scripts do menu (`addssh`, `addws`, `addvless`,
`addtr`, `addss`, `trial*`, `sdo`) e os wrappers `sakaru*` continuam sem limite:
sao operacao do dono do servidor, nao caminho de cliente.

**Dois limites, e a resposta diz qual bateu.** O `express-rate-limit` que ja
existia continua (200 requisicoes / 15 min por IP, contra rajada e forca bruta).
Ele nao conta contas: 200 requisicoes podem ser 200 contas. Por isso as duas
respostas 429 agora trazem `tipo` - `requisicoes` (espera 15 min) ou `contas`
(espera a janela, ou apagar uma conta). Antes as duas diziam so "Limite
excedido", e nem o suporte nem o cliente sabiam o que fazer.

### xray.service: sem teto de partida

Achado durante o teste do limite, e e defeito de producao. O painel reinicia o
xray a cada cliente criado ou removido. Numa limpeza em lote sao dezenas de
restarts em segundos, e o start-limit do systemd (5 partidas em 10s por padrao)
derruba o servico com `start-limit-hit`. O xray fica **parado** e todos os
protocolos caem junto - o `Restart=on-failure` nao salva, porque o que falhou
foi a partida, nao o processo.

Reproduzido: 20 remocoes em sequencia derrubaram o xray, e ele nao voltou
sozinho. Corrigido com `StartLimitIntervalSec=0` no `[Unit]` do
`xray.service` (e no `setup.sh`, para nao voltar numa instalacao nova). Provado
com 30 `systemctl restart xray` seguidos: continua `active`, 11 inbounds de pe,
0 units falhadas.

---

## 🚀 Como continuar no servidor

```bash
ssh root@usa.checker.mobi
cd /root/BLAYLOOK-novo
bash init.sh   # reinstala tudo com correções
```

Para verificar status: `systemctl is-active <servico>`
Para ver portas: `ss -tlnp` (TCP) / `ss -ulnp` (UDP)

---

## 🛡️ Instalação em servidor em uso + verificação de portas

Antes o `setup.sh` assumia máquina limpa. Rodar em servidor que já estava
funcionando era perigoso: ele fazia `apt-get remove --purge ufw firewalld exim4`,
apagava os scripts de `/root`, zerava os bancos de contas em `/etc/vmess`,
`/etc/vless`, `/etc/trojan`, `/etc/shadowsocks`, `/etc/ssh` e reiniciava a
máquina sem perguntar. Em produção isso derruba serviço e pode custar o acesso.

### Duas etapas novas (agora 31 no total)

- **2/31 — Verificar se o servidor está em uso.** Detecta instalação anterior
  (config do xray, PKI do OpenVPN, domínio, serviços ativos) e, se encontrar,
  faz backup de tudo que o setup vai sobrescrever em
  `/root/_backup_setup_<data>/` antes de tocar em qualquer coisa.
- **3/31 — Verificar portas em uso.** Percorre as 19 portas do projeto, mostra
  quem ocupa cada uma e pergunta o que fazer.

### Como a pergunta funciona

Para cada porta ocupada por **outro** processo:

```
  SSH: a porta 22/tcp JA ESTA EM USO
    ocupada por : sshd (pid 901)
    servico     : login SSH (OpenSSH)

  O que fazer? [m]anter / [t]rocar / [a]bortar:
```

- `Enter` ou `m` — mantém. O serviço que ocupa a porta será parado na instalação.
- `t` — pede a nova porta, valida o intervalo (1-65535), recusa porta já ocupada
  e repete até receber uma livre.
- `a` — aborta a instalação com exit 1.

Se quem ocupa a porta é o **próprio** serviço que está sendo instalado
(`dnstt-server` na 5300, `nginx` na 443, `openvpn` na 53), não pergunta: é
reinstalação, e o comportamento correto é reaproveitar.

Sem terminal e sem stdin, mantém a porta e avisa em amarelo, em vez de travar
esperando resposta que nunca vem.

### Portas configuráveis

As escolhas ficam em `/etc/blaylook/ports.conf` e são reaplicadas em toda
reinstalação. Para trocar sem interação:

```bash
P_SSH=2222 P_HTTPS=8443 bash setup.sh
```

Variável de ambiente vence o arquivo. Hoje são 20 portas: `P_SSH`, `P_HTTP`,
`P_HTTPS`, `P_WS`, `P_WS2`, `P_WS3`, `P_WSS`, `P_WSS2`, `P_WSS3`, `P_OVPN_TCP`,
`P_OVPN_UDP`, `P_OVPN_DNS`, `P_DROPBEAR`, `P_STUNNEL`, `P_SLOWDNS`,
`P_UDPCUSTOM`, `P_UDPCUSTOM_PUB`, `P_NOOBZ`, `P_NOOBZ_SSL`, `P_API`.

Cada etapa lê a porta do lugar certo, e não do arquivo estático:

| Serviço | Onde a porta é aplicada |
|---|---|
| nginx WSS | `sed` no `conf.d/ws-extra.conf` |
| muxws (8880/2082) | `sed` no dict `PORTAS` do `/usr/local/bin/muxws` |
| 8080 | `REDIRECT` do iptables para 10015 |
| dropbear | `DROPBEAR_PORT` em `/etc/default/dropbear` |
| stunnel | `accept = 0.0.0.0:<porta>` |
| OpenVPN | `P_OVPN_*` no ambiente, lido pelo `media/openvpn` |
| udp-custom | `listen` no `/etc/udp/config.json` + `REDIRECT` |
| noobzvpns | `tcp_std` no `/etc/noobzvpns/config.json` |
| SlowDNS | `SLOWDNS_PORT` nos units `server`/`client` |
| SSHD | `Port` no `sshd_config`, validado com `sshd -t` |

### Proteções contra destruição

| Antes | Agora |
|---|---|
| `apt-get remove --purge exim4 ufw firewalld` | só em máquina limpa |
| zerar os bancos de contas | só em máquina limpa |
| apagar os scripts de `/root` | só em máquina limpa |
| `reboot` no fim, incondicional | pergunta em servidor em uso |
| `sshd_config` sobrescrito sem rede | backup + `sshd -t`; se falhar, restaura e não reinicia |

### Dois defeitos encontrados durante o teste

- **`ask_tty` ignorava pipe.** A função só lia de stdin quando era terminal, e
  caía direto no `/dev/tty`. Resultado: `echo t | bash setup.sh` seria ignorado
  e o setup manteria a porta em conflito sem o usuário entender por quê. Agora
  lê de stdin sempre que houver linha disponível.
- **`init_ports` ignorava o ambiente.** O arquivo de portas era carregado por
  `source`, então `P_SSH=2222 bash setup.sh` era sobrescrito pelo que estava
  gravado. Agora cada valor do arquivo só preenche variável vazia.

### Validação

Duas suítes, ambas verdes:

- `_deploy/175-test-portas-local.sh` — 13 grupos: padrões, `port_in_use` por
  protocolo, `port_owner`, save/reload, ambiente vencendo o arquivo, porta
  livre, reinstalação, conflito sem terminal, troca, recusa de porta ocupada,
  abortar, porta inválida.
- `_deploy/179-test-servidor-em-uso.sh` — 14 grupos: detecção de servidor em
  uso, backup, as cinco proteções, `init_ports` em cada etapa, portas do
  OpenVPN pelo ambiente, e o `sed` real em `ws-extra.conf`, `muxws`,
  `stunnel.conf`, `dropbear.conf` e `sshd`.

`bash -n` limpo em `setup.sh` e `media/openvpn`.

