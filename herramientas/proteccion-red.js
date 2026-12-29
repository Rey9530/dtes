// Se carga con `node --require` solo en el servidor local de pruebas.
// 1. Los correos de Mailgun van al receptor local (correo-local.js).
// 2. Solo se permite conectar con los destinos de la lista.
const net = require('net');
const Module = require('module');

const PERMITIDOS = new Set([
  'localhost', '127.0.0.1', '::1',
  'apitest.dtes.mh.gob.sv', // Hacienda de PRUEBAS
  '89.116.187.83', // firmador
  'reports.helixsys.dev', // PDF
]);
// Para probar un corte con Hacienda: SIN_HACIENDA=1 herramientas/servidor-local.sh
if (process.env.SIN_HACIENDA) PERMITIDOS.delete('apitest.dtes.mh.gob.sv');
const CORREO = 'http://127.0.0.1:5599';

const cargar = Module._load;
const envueltos = new WeakMap();
Module._load = function (nombre, ...resto) {
  const modulo = cargar.call(this, nombre, ...resto);
  if (nombre !== 'mailgun.js') return modulo;
  if (!envueltos.has(modulo)) {
    const Original = modulo.default ?? modulo;
    class MailgunLocal extends Original {
      client(opciones) { return super.client({ ...opciones, url: CORREO }); }
    }
    envueltos.set(modulo, { __esModule: true, default: MailgunLocal });
  }
  return envueltos.get(modulo);
};

const conectar = net.Socket.prototype.connect;
net.Socket.prototype.connect = function (...args) {
  const lista = Array.isArray(args[0]) ? args[0] : args;
  const o = typeof lista[0] === 'object' && lista[0] !== null
    ? lista[0]
    : { port: lista[0], host: typeof lista[1] === 'string' ? lista[1] : 'localhost' };
  const host = o.path ? 'localhost' : (o.host ?? 'localhost');
  if (!PERMITIDOS.has(host)) {
    console.error(`[protección de red] bloqueado: ${host}`);
    process.nextTick(() => this.destroy(Object.assign(new Error(`Destino bloqueado: ${host}`), { code: 'ECONNREFUSED' })));
    return this;
  }
  return conectar.apply(this, args);
};
console.log('[protección de red] activa');
