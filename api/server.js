// ===================================================================
// server.js - API VPN v2.1 (12 protocolos - todos via sakaru*)
// ===================================================================

// Carrega /opt/api-ssl/.env (API_KEY, API_PORT) sem depender de dotenv
(function carregarEnv() {
  const fs = require('fs');
  const path = require('path');
  const arquivos = [
    path.join(__dirname, '.env'),
    '/opt/api-ssl/.env',
    '/etc/api-ssl/.env'
  ];
  for (const f of arquivos) {
    try {
      if (!fs.existsSync(f)) continue;
      const linhas = fs.readFileSync(f, 'utf8').split(/\r?\n/);
      for (const linha of linhas) {
        const l = linha.trim();
        if (!l || l.startsWith('#')) continue;
        const i = l.indexOf('=');
        if (i < 1) continue;
        const chave = l.slice(0, i).trim();
        let valor = l.slice(i + 1).trim();
        if ((valor.startsWith('"') && valor.endsWith('"')) ||
            (valor.startsWith("'") && valor.endsWith("'"))) {
          valor = valor.slice(1, -1);
        }
        if (process.env[chave] === undefined) process.env[chave] = valor;
      }
      // Sem break: o primeiro arquivo que define uma chave ganha, mas as chaves
      // que so existem num arquivo posterior (ex.: LIMITE_* em /opt/api-ssl)
      // tambem entram. Com break, um .env antigo em api/.env mascarava o novo.
    } catch (e) { /* segue para o proximo */ }
  }
})();

const express = require('express');
const { execFile } = require('child_process');
const fs = require('fs');
const path = require('path');
const rateLimit = require('express-rate-limit');
const app = express();
app.use(express.json());

const API_KEY = process.env.API_KEY;
if (!API_KEY) { console.error('ERRO: API_KEY não definida'); process.exit(1); }

// ──────────────────────────────────────────────
// LIMITE DE CONTAS CRIADAS POR IP
// ──────────────────────────────────────────────
// Cada criacao bem-sucedida (POST /:proto) fica registada com o IP de origem e
// o login. A janela e deslizante: so contam as criacoes das ultimas N horas.
// Apagar uma conta devolve a vaga, senao quem errou o login uma vez ficava
// travado ate a janela passar.
//
// O IP vem do header X-Real-IP, que o nginx escreve e sobrescreve sempre. Nao
// se usa X-Forwarded-For porque o cliente pode forjar o primeiro valor dele.
// O node escuta so em 127.0.0.1, entao ninguem fala com ele sem passar pelo
// nginx, e o header e confiavel.
//
// ATRAS DA CLOUDFLARE: quando o dominio esta proxied (nuvem laranja), quem fala
// com o nginx e um IP da Cloudflare, nao o cliente. Sem tratamento, TODOS os
// clientes viram o mesmo IP e o limite derruba todo mundo junto. O nginx
// resolve isso com set_real_ip_from (faixas da CF) + real_ip_header
// CF-Connecting-IP, que reescreve o $remote_addr antes de virar X-Real-IP.
// Aqui so resta ler o header.
// Estado do limite em /var/lib, fora do repositorio: se ficasse ao lado do
// server.js, um git add no servidor versionaria os IPs dos clientes.
const ARQ_LIMITES = process.env.LIMITE_ARQUIVO || '/var/lib/vpn-api/limites.json';

const LIMITE_ATIVO   = (process.env.LIMITE_ATIVO || '1') !== '0';
const LIMITE_QTD     = Number(process.env.LIMITE_CONTAS_POR_IP || 5);
const LIMITE_JANELA  = Number(process.env.LIMITE_JANELA_HORAS || 24);
const LIMITE_ISENTOS = (process.env.LIMITE_ISENTOS || '127.0.0.1,::1')
    .split(',').map(s => s.trim()).filter(Boolean);

function ipv4ParaInt(ip) {
    const p = String(ip).split('.').map(Number);
    if (p.length !== 4 || p.some(n => !Number.isInteger(n) || n < 0 || n > 255)) return null;
    return ((p[0] << 24) >>> 0) + (p[1] << 16) + (p[2] << 8) + p[3];
}

function ipNaFaixa(ip, faixa) {
    if (ip === faixa) return true;
    if (!faixa.includes('/')) return false;
    const partes = faixa.split('/');
    const bits = Number(partes[1]);
    const a = ipv4ParaInt(ip), b = ipv4ParaInt(partes[0]);
    if (a === null || b === null || !Number.isInteger(bits) || bits < 0 || bits > 32) return false;
    const mascara = bits === 0 ? 0 : (0xFFFFFFFF << (32 - bits)) >>> 0;
    return (a & mascara) === (b & mascara);
}

function ipIsento(ip) { return LIMITE_ISENTOS.some(f => ipNaFaixa(ip, f)); }

function ipDoCliente(req) {
    const xr = req.headers['x-real-ip'];
    if (typeof xr === 'string' && xr.trim()) return xr.trim();
    return String(req.ip || req.socket.remoteAddress || '').replace(/^::ffff:/, '');
}

function janelaMs() { return LIMITE_JANELA * 3600 * 1000; }

function lerLimites() {
    try {
        const d = JSON.parse(fs.readFileSync(ARQ_LIMITES, 'utf8'));
        return (d && typeof d === 'object' && !Array.isArray(d)) ? d : {};
    } catch (e) { return {}; }
}

function gravarLimites(d) {
    try {
        fs.mkdirSync(path.dirname(ARQ_LIMITES), { recursive: true, mode: 0o700 });
        const tmp = ARQ_LIMITES + '.tmp';
        fs.writeFileSync(tmp, JSON.stringify(d), { mode: 0o600 });
        fs.renameSync(tmp, ARQ_LIMITES);
    } catch (e) { console.error('[limite] falha ao gravar: ' + e.message); }
}

// Devolve as criacoes ainda dentro da janela para aquele IP.
function criadasNoPeriodo(ip) {
    const agora = Date.now();
    return (lerLimites()[ip] || []).filter(r => agora - r.t < janelaMs());
}

function registrarCriacao(ip, login) {
    const d = lerLimites();
    const agora = Date.now();
    const lista = (d[ip] || []).filter(r => agora - r.t < janelaMs());
    lista.push({ t: agora, l: login });
    d[ip] = lista;
    gravarLimites(d);
}

// Apagar uma conta liberta a vaga que ela ocupava.
function liberarVaga(ip, login) {
    const d = lerLimites();
    const lista = d[ip];
    if (!Array.isArray(lista) || !lista.length) return;
    for (let i = lista.length - 1; i >= 0; i--) {
        if (lista[i].l === login) { lista.splice(i, 1); break; }
    }
    d[ip] = lista;
    gravarLimites(d);
}

// Checa o limite. Devolve {ok:true, restantes, usadas} ou {ok:false, ...}.
function checarLimite(ip) {
    if (!LIMITE_ATIVO || ipIsento(ip)) {
        return { ok: true, restantes: null, usadas: criadasNoPeriodo(ip).length, isento: true };
    }
    const usadas = criadasNoPeriodo(ip).length;
    if (usadas >= LIMITE_QTD) {
        return { ok: false, usadas, limite: LIMITE_QTD, janela: LIMITE_JANELA };
    }
    return { ok: true, restantes: LIMITE_QTD - usadas, usadas, limite: LIMITE_QTD };
}

// Teto de requisicoes por IP, independente do limite de contas. Existe para
// conter rajada e forca bruta, nao para contar contas: 200 chamadas em 15
// minutos ainda podem ser 200 contas. A mensagem diz qual dos dois limites
// bateu, senao o suporte nao sabe se espera 15 minutos ou 24 horas.
app.use(rateLimit({
  windowMs: 15*60*1000,
  max: 200,
  message: { erro: 'limite de requisicoes excedido', tipo: 'requisicoes', janela_minutos: 15, max: 200 }
}));
app.use((req, res, next) => {
    if (req.headers['x-api-key'] !== API_KEY) return res.status(401).json({ erro: 'Acesso negado' });
    next();
});

const SAFE = /^[a-zA-Z0-9_.-]{3,32}$/;
function ok(v) { return typeof v === 'string' && SAFE.test(v); }
function dias(v) { const n = Number(v); return Number.isInteger(n) && n>0 && n<=365 ? n : null; }

function run(script, args, res, map) {
    execFile(script, args, { timeout: 30000 }, (err, stdout, stderr) => {
        // Check stdout first - may contain ERRO even on non-zero exit
        if (stdout) {
            const p = stdout.trim().split('|');
            if (p[0] === 'ERRO') return res.status(400).json({ erro: p[1] || 'Erro' });
            if (p[0] === 'SUCESSO') return res.json(map(p));
        }
        if (err) return res.status(500).json({ erro: 'Falha: ' + (stderr||err.message) });
        if (stdout) return res.status(502).json({ erro: stdout.trim() });
        res.status(500).json({ erro: 'Erro desconhecido' });
    });
}

// ──────────────────────────────────────────────
// DEFINIÇÃO DOS PROTOCOLOS
// ──────────────────────────────────────────────
const PROTOCOLS = {
  // name, sakaru#, args (l=login, p=pass, d=dias), response mapper
  ssh:    { script: '/usr/bin/sakaru',  args: 'lpd', map: p => ({ status:p[0], conta:p[1], senha:p[2], expiracao:p[3], ip:p[4], dominio:p[5] }) },
  vmess:  { script: '/usr/bin/sakaru2', args: 'ld',  map: p => ({ status:p[0], usuario:p[1], uuid:p[2], expiracao:p[3], ip:p[4], dominio:p[5], link_tls:p[6], link_notls:p[7] }) },
  vless:  { script: '/usr/bin/sakaru3', args: 'ld',  map: p => ({ status:p[0], usuario:p[1], uuid:p[2], expiracao:p[3], ip:p[4], dominio:p[5], link_tls:p[6], link_notls:p[7] }) },
  trojan: { script: '/usr/bin/sakaru4', args: 'ld',  map: p => ({ status:p[0], usuario:p[1], password:p[2], expiracao:p[3], ip:p[4], dominio:p[5], link:p[6] }) },
  trgo:   { script: '/usr/bin/sakaru5', args: 'ld',  map: p => ({ status:p[0], usuario:p[1], password:p[2], expiracao:p[3], ip:p[4], dominio:p[5], link:p[6] }) },
  ss:     { script: '/usr/bin/sakaru6', args: 'lpd', map: p => ({ status:p[0], usuario:p[1], senha:p[2], expiracao:p[3], ip:p[4], dominio:p[5], link:p[6] }) },
  ssr:    { script: '/usr/bin/sakaru7', args: 'lpd', map: p => ({ status:p[0], usuario:p[1], senha:p[2], expiracao:p[3], ip:p[4], dominio:p[5] }) },
  wg:     { script: '/usr/bin/sakaru8', args: 'ld',  map: p => ({ status:p[0], usuario:p[1], expiracao:p[2], ip:p[3], dominio:p[4], client_ip:p[5], config:p[6] }) },
  l2tp:   { script: '/usr/bin/sakaru9', args: 'lpd', map: p => ({ status:p[0], usuario:p[1], senha:p[2], expiracao:p[3], ip:p[4] }) },
  pptp:   { script: '/usr/bin/sakaru10',args: 'lpd', map: p => ({ status:p[0], usuario:p[1], senha:p[2], expiracao:p[3], ip:p[4] }) },
  sstp:   { script: '/usr/bin/sakaru11',args: 'lpd', map: p => ({ status:p[0], usuario:p[1], senha:p[2], expiracao:p[3], ip:p[4], dominio:p[5] }) },
  grpc:   { script: '/usr/bin/sakaru12',args: 'ld',  map: p => ({ status:p[0], usuario:p[1], uuid:p[2], expiracao:p[3], ip:p[4], dominio:p[5] }) },
  // OpenVPN nao usa certificado por cliente: identidade e usuario/senha, e
  // todos compartilham a mesma CA e a mesma chave tls-crypt. O 'm' no args
  // pede o modo (tcp, udp, udp53, ws) e o sakaru13 devolve o .ovpn em base64,
  // porque o arquivo tem blocos <ca> e <tls-crypt> multilinha que quebrariam
  // o split('|').
  openvpn:{ script: '/usr/bin/sakaru13',args: 'lpdm',map: p => ({ status:p[0], usuario:p[1], senha:p[2], expiracao:p[3], ip:p[4], dominio:p[5], config_b64:p[6], modo:p[7], url_tcp:p[8], url_udp:p[9], url_ws:p[10] }) },
  // Hysteria2 na 53/udp (principal) e na 8443/udp (fallback, para clientes
  // que nao passam na 53). O sakaru14 gera a senha (UUID), grava o mapa
  // userpass inline nos DOIS configs (/etc/hysteria/config.yaml e
  // config-8443.yaml), reinicia os dois servicos e devolve o link
  // hysteria2://... com insecure=1. O cert TLS e o do proprio dominio
  // (Let's Encrypt, /etc/letsencrypt/live/<dominio>/), nao o do Xray.
  // A validade fica em /etc/hysteria/users.db, nao no config do Hysteria.
  hy2:    { script: '/usr/bin/sakaru14',args: 'ld',  map: p => ({ status:p[0], usuario:p[1], password:p[2], expiracao:p[3], ip:p[4], dominio:p[5], link:p[6] }) },
};

// ──────────────────────────────────────────────
// GERADOR DE ROTAS (CRUD)
// ──────────────────────────────────────────────
Object.entries(PROTOCOLS).forEach(([name, cfg]) => {

  // POST /proto - Criar conta
  app.post('/'+name, (req, res) => {
    const { login, pass, dias: d } = req.body||{};
    if (!ok(login)) return res.status(400).json({ erro: 'login invalido' });
    const dd = dias(d); if (!dd) return res.status(400).json({ erro: 'dias (1-365)' });

    // Limite por IP. A checagem vem antes de qualquer escrita, para nao criar
    // conta e so depois recusar. O registo so acontece se a criacao der certo.
    const ip = ipDoCliente(req);
    const lim = checarLimite(ip);
    if (!lim.ok) {
      return res.status(429).json({
        erro: 'limite de contas por IP atingido',
        tipo: 'contas',
        limite: lim.limite,
        criadas: lim.usadas,
        janela_horas: lim.janela,
        detalhe: 'apague uma conta para liberar vaga, ou tente de novo depois da janela'
      });
    }

    // Build args based on config pattern
    let args = [];
    for (const c of cfg.args) {
      if (c === 'l') args.push(login);
      else if (c === 'p') { if (!ok(pass)) return res.status(400).json({ erro: 'senha invalida' }); args.push(pass); }
      else if (c === 'd') args.push(String(dd));
      else if (c === 'm') {
        // modo do OpenVPN: tcp (padrao), udp, udp53 ou ws
        const m = (req.body||{}).modo || 'tcp';
        if (!['tcp','udp','udp53','ws'].includes(m)) return res.status(400).json({ erro: 'modo invalido (tcp, udp, udp53, ws)' });
        args.push(m);
      }
    }

    // Embrulha o res para registrar a criacao apenas quando ela deu certo.
    const resOriginal = res.json.bind(res);
    res.json = (corpo) => {
      if (corpo && corpo.status === 'SUCESSO') {
        registrarCriacao(ip, login);
        if (lim.restantes !== null) corpo.contas_restantes = Math.max(0, lim.restantes - 1);
      }
      return resOriginal(corpo);
    };
    run(cfg.script, args, res, cfg.map);
  });

  // DELETE /proto/:login
  app.delete('/'+name+'/:login', (req, res) => {
    const { login } = req.params;
    if (!ok(login)) return res.status(400).json({ erro: 'login invalido' });

    // Delete strategy depends on protocol
    // IMPORTANTE: apagar so a linha do marcador deixa o objeto do cliente
    // orfao no JSON (},{"id":...}) e o xray passa a rejeitar a config.
    // O padrao correto e apagar do marcador ate a linha que fecha o objeto,
    // igual fazem o delws/delvless/deltr/delss do menu.
    const delRange = (marker) => ['sed','-i','/'+marker+' '+login+'/,/^},{/d','/etc/xray/config.json'];
    const cmds = {
      ssh:   [['userdel','-rf',login]],
      vmess: [delRange('###'),['systemctl','restart','xray']],
      vless: [delRange('#&'),['systemctl','restart','xray']],
      trojan:[delRange('#!'),['systemctl','restart','xray']],
      trgo:  [['sed','-i','/'+login+'/d','/etc/trojan-go/config.json'],['systemctl','restart','trojan-go']],
      ss:    [delRange('#!#'),['systemctl','restart','xray']],
      ssr:   [['sed','-i','/'+login+'/d','/etc/shadowsocksr/config.json'],['systemctl','restart','shadowsocksr']],
      wg:    [['sed','-i','/^# '+login+'/,/AllowedIPs/d','/etc/wireguard/wg0.conf'],['systemctl','restart','wg-quick@wg0']],
      l2tp:  [['sed','-i','/^'+login+' /d','/etc/ppp/chap-secrets'],['sed','-i','/^'+login+' :/d','/etc/ipsec.secrets']],
      pptp:  [['sed','-i','/^'+login+' /d','/etc/ppp/chap-secrets']],
      sstp:  [['sed','-i','/^'+login+' /d','/etc/ppp/chap-secrets']],
      grpc:  [delRange('###'),['systemctl','restart','xray']],
      openvpn:[['/usr/local/sbin/ovpn-user','del',login]],
      // Hysteria: remove a linha do mapa userpass nos DOIS configs (53 e
      // 8443) e do DB de validade, depois reinicia os dois servicos. O
      // sakaru14 grava "    login: \"senha\"" no config; a regex abaixo e a
      // mesma do insert. O sed em config-8443.yaml falha sem efeito se o
      // arquivo nao existir (fallback desligado).
      hy2:    [['sed','-i','/^    '+login+': /d','/etc/hysteria/config.yaml'],
               ['sed','-i','/^    '+login+': /d','/etc/hysteria/config-8443.yaml'],
               ['sed','-i','/^'+login+' /d','/etc/hysteria/users.db'],
               ['systemctl','restart','hysteria'],
               ['systemctl','restart','hysteria-8443']],
    };
    const queue = cmds[name] || [['echo','ok']];
    function execQueue(i) {
      if (i >= queue.length) {
        // Conta removida com sucesso: devolve a vaga ao IP que a criou.
        liberarVaga(ipDoCliente(req), login);
        return res.json({ status:'SUCESSO', usuario:login, mensagem:name+' deletado' });
      }
      execFile(queue[i][0], queue[i].slice(1), { timeout: 10000 }, () => execQueue(i+1));
    }
    execQueue(0);
  });

  // POST /proto/:login/renew
  app.post('/'+name+'/:login/renew', (req, res) => {
    const { login } = req.params;
    const d = dias((req.body||{}).dias);
    if (!ok(login)||!d) return res.status(400).json({ erro: 'login/dias invalidos' });
    const exp = new Date(Date.now()+d*86400000).toISOString().slice(0,10);

    if (name === 'ssh') {
      execFile('chage', ['-E', exp, login], (err) => {
        if (err) return res.status(500).json({ erro: 'Falha ao renovar' });
        res.json({ status:'SUCESSO', conta:login, nova_expiracao:exp });
      });
    } else if (name === 'hy2') {
      // Hysteria: so a validade, em /etc/hysteria/users.db. A senha do
      // cliente continua a mesma; o config.yaml nao muda.
      execFile('sh', ['-c', 'sed -i "/^'+login+' /d" /etc/hysteria/users.db; echo "'+login+' '+exp+'" >> /etc/hysteria/users.db'], (err) => {
        if (err) return res.status(500).json({ erro: 'Falha ao renovar' });
        res.json({ status:'SUCESSO', usuario:login, nova_expiracao:exp });
      });
    } else if (name === 'openvpn') {
      // Renova so a validade; a senha do cliente continua a mesma.
      execFile('/usr/local/sbin/ovpn-user', ['renew', login, String(d)], { timeout: 10000 }, (err, out) => {
        const p = (out||'').trim().split('|');
        if (p[0] === 'ERRO') return res.status(400).json({ erro: p[1] || 'Erro' });
        if (err || p[0] !== 'OK') return res.status(500).json({ erro: 'Falha ao renovar' });
        res.json({ status:'SUCESSO', usuario:login, nova_expiracao:p[3] ? p[3].replace('expira=','') : exp });
      });
    } else {
      // For xray-based protocols, update the date in config
      const markers = { vmess:'###', vless:'####', trojan:'###', ss:'###', grpc:'###' };
      const m = markers[name];
      if (m) {
        execFile('sed', ['-i', 's/'+m+' '+login+' .*/'+m+' '+login+' '+exp+'/', '/etc/xray/config.json'], (err) => {
          execFile('systemctl', ['restart', 'xray'], () => {});
          res.json({ status:'SUCESSO', usuario:login, nova_expiracao:exp });
        });
      } else {
        res.json({ status:'SUCESSO', usuario:login, dias_adicionados:d });
      }
    }
  });

  // GET /proto - Listar
  app.get('/'+name, (req, res) => {
    if (name === 'ssh') {
      execFile('awk', ['-F:', '$3>=1000{print $1}', '/etc/passwd'], (err, out) => {
        res.json(out.trim().split('\n').filter(Boolean).map(u => ({ usuario:u })));
      });
    } else if (['vmess','vless','trojan','ss','grpc'].includes(name)) {
      const m = { vmess:'###', vless:'####', trojan:'###', ss:'###', grpc:'###' };
      execFile('sh', ['-c', 'grep -E "^'+m[name]+' " /etc/xray/config.json | sed "s/'+m[name]+' //"'], (err, out) => {
        const users = out.trim().split('\n').filter(Boolean).map(l => {
          const [u, exp] = l.split(' ');
          return { usuario:u, expiracao:exp||'?' };
        });
        res.json(users);
      });
    } else if (name === 'hy2') {
      // Listagem vem do DB de validade que o sakaru14 mantem; o config.yaml
      // so tem login+senha, sem data.
      execFile('sh', ['-c', 'grep -v "^#" /etc/hysteria/users.db 2>/dev/null | grep -v "^$"'], (err, out) => {
        const users = (out||'').trim().split('\n').filter(Boolean).map(l => {
          const c = l.trim().split(/\s+/);
          return { usuario:c[0], expiracao:c[1]||'?' };
        });
        res.json(users);
      });
    } else if (name === 'openvpn') {
      execFile('/usr/local/sbin/ovpn-user', ['list'], { timeout: 10000 }, (err, out) => {
        const users = (out||'').trim().split('\n').slice(1).filter(Boolean).map(l => {
          const c = l.trim().split(/\s+/);
          return { usuario:c[0], expiracao:c[1]||'?', status:c[2]||'?' };
        });
        res.json(users);
      });
    } else if (name === 'wg') {
      execFile('sh', ['-c', 'grep "^# " /etc/wireguard/wg0.conf | sed "s/^# //"'], (err, out) => {
        const users = out.trim().split('\n').filter(Boolean).map(l => {
          const [u, exp] = l.split(' / ');
          return { usuario:u, expiracao:exp||'?' };
        });
        res.json(users);
      });
    } else {
      execFile('sh', ['-c', 'grep -v "^#" /etc/ppp/chap-secrets | grep -v "^$" | awk "{print \$1}"'], (err, out) => {
        res.json(out.trim().split('\n').filter(Boolean).map(u => ({ usuario:u })));
      });
    }
  });

  // GET /proto/:login - Checar
  app.get('/'+name+'/:login', (req, res) => {
    const { login } = req.params;
    if (!ok(login)) return res.status(400).json({ erro: 'login invalido' });
    if (name === 'ssh') {
      execFile('id', [login], (err) => {
        if (err) return res.json({ usuario:login, existe:false });
        execFile('chage', ['-l', login], (e, out) => {
          const m = out.match(/Account expires.*: (.*)/);
          res.json({ usuario:login, existe:true, expiracao:m?m[1].trim():'never' });
        });
      });
    } else if (name === 'hy2') {
      execFile('sh', ['-c', 'grep -q "^    '+login+': " /etc/hysteria/config.yaml 2>/dev/null && echo found || echo not'], (err, out) => {
        res.json({ usuario:login, existe:out.trim()==='found' });
      });
    } else if (name === 'openvpn') {
      execFile('/usr/local/sbin/ovpn-user', ['check', login], { timeout: 10000 }, (err, out) => {
        const p = (out||'').trim().split('|');
        if (p[0] !== 'OK') return res.json({ usuario:login, existe:false });
        res.json({ usuario:login, existe:true, expiracao:p[2]||'never', status:p[3]||'?' });
      });
    } else {
      execFile('sh', ['-c', 'grep -q "'+login+'" /etc/xray/config.json 2>/dev/null && echo found || echo not'], (err, out) => {
        res.json({ usuario:login, existe:out.trim()==='found' });
      });
    }
  });

});

// ── Health / Docs ──
app.get('/health', (req, res) => res.json({ status:'ok', ts:new Date().toISOString() }));

// Estado do limite para o IP que esta a chamar. Serve para o painel mostrar
// "restam N contas" antes de o cliente tentar criar.
app.get('/limite', (req, res) => {
  const ip = ipDoCliente(req);
  const lim = checarLimite(ip);
  res.json({
    ip,
    ativo: LIMITE_ATIVO,
    isento: !!lim.isento,
    limite: LIMITE_QTD,
    janela_horas: LIMITE_JANELA,
    criadas: lim.usadas,
    restantes: lim.restantes
  });
});

app.get('/', (req, res) => res.json({
  api:'VPN API v2.1',
  protocolos:Object.keys(PROTOCOLS),
  operacoes:['POST /:proto','DELETE /:proto/:login','POST /:proto/:login/renew','GET /:proto','GET /:proto/:login','GET /limite'],
  auth:'Header: x-api-key',
  limite_por_ip: LIMITE_ATIVO ? (LIMITE_QTD + ' contas / ' + LIMITE_JANELA + 'h') : 'desligado'
}));

// Escuta so em loopback. Quem fala com o mundo e o nginx, que escreve o
// X-Real-IP. Se o node escutasse em 0.0.0.0, qualquer um chamaria a 3101 direto
// e forjaria o X-Real-IP para escapar do limite por IP.
const PORT = process.env.API_PORT || 3000;
app.listen(PORT, '127.0.0.1', () => console.log('[API] Porta '+PORT+' | '+Object.keys(PROTOCOLS).length+' protocolos | limite '+LIMITE_QTD+'/'+LIMITE_JANELA+'h | OK'));
