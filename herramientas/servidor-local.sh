#!/bin/bash
# Levanta sys-facturacion en 3001 para probar la app, sin correos ni tareas automáticas.
set -e
aqui="$(cd "$(dirname "$0")" && pwd)"
cd "$aqui/../../sys-facturacion"
export REPORTE_CONTADOR_ENABLED=false DTE_VERIFICACION_ENABLED=false BACKUP_CRON_ENABLED=false
export MAILGUN_API_URL=http://127.0.0.1:5599
exec node --require "$aqui/proteccion-red.js" dist/main.js
