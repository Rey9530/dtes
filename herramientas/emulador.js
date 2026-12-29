#!/usr/bin/env node
// Maneja la app en el emulador con adb. Si un paso falla termina con error: encadenar siempre con «&&».
//   node emulador.js lista                 lo que se ve en pantalla
//   node emulador.js toca "Continuar"      toca lo que lleve ese texto (primero los botones)
//   node emulador.js escribe 2 "hola"      escribe en el 2.º campo visible y cierra el teclado
//   node emulador.js hay "Factura creada"  espera hasta 10 s a que aparezca
//   node emulador.js foto ruta.png         captura la pantalla
//   node emulador.js red no | red si       corta o devuelve la conexión
const { execFileSync } = require('child_process');
const fs = require('fs');
const ADB = `${process.env.ANDROID_HOME ?? `${process.env.HOME}/Library/Android/sdk`}/platform-tools/adb`;
// Nunca elige un teléfono conectado por USB; para usarlo a propósito: ANDROID_SERIAL=…
const SERIE = process.env.ANDROID_SERIAL
  ?? (execFileSync(ADB, ['devices']).toString().match(/^emulator-\d+(?=\tdevice)/m) ?? [])[0];
if (!SERIE) { console.error('No hay ningún emulador encendido'); process.exit(1); }
const adb = (...a) => execFileSync(ADB, ['-s', SERIE, ...a], { maxBuffer: 5e7, stdio: ['ignore', 'pipe', 'ignore'] });
const espera = (ms) => new Promise((r) => setTimeout(r, ms));
const salir = (m) => { console.error(m); process.exit(1); };

function nodos() {
  adb('shell', 'uiautomator dump /sdcard/u.xml');
  return [...adb('exec-out', 'cat /sdcard/u.xml').toString().matchAll(/<node [^>]*>/g)].map(([n]) => {
    const g = (k) => (n.match(new RegExp(` ${k}="([^"]*)"`)) ?? [])[1] ?? '';
    const [x1, y1, x2, y2] = g('bounds').match(/\d+/g).map(Number);
    return {
      clase: g('class').split('.').pop(),
      texto: (g('text') || g('content-desc')).replaceAll('&#10;', ' | '),
      x: (x1 + x2) >> 1, y: (y1 + y2) >> 1, boton: g('clickable') === 'true',
    };
  });
}
const tocar = (n, dy = 0) => adb('shell', `input tap ${n.x} ${n.y + dy}`);

(async () => {
  const [op, a, b] = process.argv.slice(2);
  switch (op) {
    case 'lista': {
      // Los campos vacíos salen sin nombre: Android 13 no informa su etiqueta.
      for (const n of nodos()) if (n.texto || n.clase === 'EditText') console.log(n.clase, JSON.stringify(n.texto));
      break;
    }
    case 'toca': {
      const l = nodos().filter((n) => n.texto.includes(a));
      const n = l.find((x) => x.boton && x.texto.startsWith(a)) ?? l.find((x) => x.boton) ?? l[0];
      if (!n) salir(`No está: ${a}`);
      tocar(n);
      await espera(900);
      break;
    }
    case 'escribe': {
      const n = nodos().filter((x) => x.clase === 'EditText')[a - 1];
      if (!n) salir(`No hay campo ${a}`);
      tocar(n, 20);
      await espera(400);
      adb('shell', `input text '${b.replaceAll(' ', '%s')}'`);
      await espera(300);
      if (adb('shell', 'dumpsys input_method').includes('mInputShown=true')) adb('shell', 'input keyevent 4');
      await espera(500);
      break;
    }
    case 'hay': {
      const fin = Date.now() + 10000;
      while (!nodos().some((n) => n.texto.includes(a))) {
        if (Date.now() > fin) salir(`No apareció: ${a}`);
        await espera(500);
      }
      break;
    }
    case 'foto': fs.writeFileSync(a, adb('exec-out', 'screencap -p')); break;
    case 'red': {
      const v = a === 'no' ? 'disable' : 'enable';
      adb('shell', `svc wifi ${v}; svc data ${v}`);
      break;
    }
    default: salir('Opciones: lista, toca, escribe, hay, foto, red');
  }
})();
