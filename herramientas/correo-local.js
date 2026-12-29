// Receptor local que imita a Mailgun: guarda los correos en vez de enviarlos.
// Uso: node correo-local.js <carpeta>
const http = require('http');
const fs = require('fs');
const path = require('path');
const carpeta = process.argv[2];
if (!carpeta) throw new Error('Falta la carpeta de destino');
fs.mkdirSync(carpeta, { recursive: true });
let n = 0;
http.createServer((req, res) => {
  const partes = [];
  req.on('data', (d) => partes.push(d));
  req.on('end', () => {
    fs.writeFileSync(path.join(carpeta, `${Date.now()}-${++n}.txt`), Buffer.concat(partes));
    res.setHeader('Content-Type', 'application/json');
    res.end(JSON.stringify({ id: `<local-${n}>`, message: 'Queued. Thank you.' }));
  });
}).listen(5599, '127.0.0.1', () => console.log('Correo local en 5599'));
