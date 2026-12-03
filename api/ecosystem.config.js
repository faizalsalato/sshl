module.exports = {
  apps: [{
    name: 'api-ssl',
    script: 'server.js',
    cwd: '/opt/api-ssl',
    env: {
      // Defina API_KEY no /opt/api-ssl/.env (o install.sh cria com chmod 600).
      // Nunca versione a chave aqui.
      API_KEY: process.env.API_KEY,
      API_PORT: process.env.API_PORT || '3000'
    },
    autorestart: true,
    max_restarts: 5
  }]
};
