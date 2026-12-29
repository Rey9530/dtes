#!/usr/bin/env node
// Consulta el servidor LOCAL con el usuario de herramientas/pruebas.env.
//   node api.js GET /perfil            PORT=3011 node api.js GET /perfil
//   node api.js POST /ruta '{"campo":1}'
const fs = require('fs');
const { USUARIO, CLAVE } = Object.fromEntries(
  fs.readFileSync(`${__dirname}/pruebas.env`, 'utf8').trim().split('\n').map((l) => l.split(/=(.*)/s).slice(0, 2)));
const base = `http://localhost:${process.env.PORT ?? 3001}`;
const pedir = (metodo, ruta, cuerpo, token) => fetch(base + ruta, {
  method: metodo,
  headers: { ...(token && { authorization: `Bearer ${token}` }), ...(cuerpo && { 'content-type': 'application/json' }) },
  body: cuerpo,
});
(async () => {
  const [metodo, ruta, cuerpo] = process.argv.slice(2);
  const ingreso = await (await pedir('POST', '/auth/sign-in', JSON.stringify({ usuario: USUARIO, password: CLAVE, origen: 'app' }))).json();
  if (!ingreso.data?.token) { console.error(ingreso); process.exit(1); }
  const r = await pedir(metodo, ruta, cuerpo, ingreso.data.token);
  console.log(r.status, (await r.text()).slice(0, Number(process.env.LIMITE ?? 3000)));
})();
