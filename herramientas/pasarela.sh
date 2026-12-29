#!/bin/bash
# La pasarela de cobro de la base local bloquea la app. Apagarla para probar y restaurarla al terminar.
# Uso: pasarela.sh off | activo | ver
set -e
sql() { docker exec desarrollo sh -c 'psql -U $POSTGRES_USER -d desarrollo -At -c "$0"' "$1"; }
case "$1" in
  off|activo) sql "update \"GeneralData\" set suscripcion_modo='$1' where id_general=1" ;;
  ver) ;;
  *) echo "Uso: pasarela.sh off | activo | ver"; exit 1 ;;
esac
echo "Pasarela: $(sql 'select suscripcion_modo from "GeneralData" where id_general=1')"
echo "Ambiente de la empresa 72 (debe ser 00): $(sql 'select ambiente from "GeneralData" where id_general=72')"
