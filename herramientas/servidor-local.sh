#!/bin/bash
# Levanta sys-facturacion para probar la app, sin correos ni tareas automáticas.
# Otro puerto: PORT=3011 herramientas/servidor-local.sh · Hacienda caída: SIN_HACIENDA=1 herramientas/servidor-local.sh
set -e
export PORT="${PORT:-3001}"
if lsof -nP -iTCP:"$PORT" -sTCP:LISTEN >/dev/null; then
  echo "El puerto $PORT está ocupado. Usa otro: PORT=3011 $0"; exit 1
fi
aqui="$(cd "$(dirname "$0")" && pwd)"
cd "$aqui/../../sys-facturacion"
export REPORTE_CONTADOR_ENABLED=false DTE_VERIFICACION_ENABLED=false BACKUP_CRON_ENABLED=false
export MAILGUN_API_URL=http://127.0.0.1:5599
exec node --require "$aqui/proteccion-red.js" dist/main.js
