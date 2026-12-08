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
      break;
    } catch (e) { /* segue para o proximo */ }
  }
})();

const express = require('express');
const { execFile } = require('child_process');
const rateLimit = require('express-rate-limit');
const app = express();
app.use(express.json());

const API_KEY = process.env.API_KEY;
if (!API_KEY) { console.error('ERRO: API_KEY não definida'); process.exit(1); }

app.use(rateLimit({ windowMs: 15*60*1000, max: 200, message: { erro: 'Limite excedido' } }));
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
    };
    const queue = cmds[name] || [['echo','ok']];
    function execQueue(i) {
      if (i >= queue.length) return res.json({ status:'SUCESSO', usuario:login, mensagem:name+' deletado' });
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
app.get('/', (req, res) => res.json({
  api:'VPN API v2.1',
  protocolos:Object.keys(PROTOCOLS),
  operacoes:['POST /:proto','DELETE /:proto/:login','POST /:proto/:login/renew','GET /:proto','GET /:proto/:login'],
  auth:'Header: x-api-key'
}));

const PORT = process.env.API_PORT || 3000;
app.listen(PORT, '0.0.0.0', () => console.log('[API] Porta '+PORT+' | '+Object.keys(PROTOCOLS).length+' protocolos | OK'));
