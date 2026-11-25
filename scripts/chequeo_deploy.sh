#!/bin/sh
set -u

NAMESPACE="${1:?Falta el namespace, por ejemplo atuel-test}"
IMAGEN="${2:?Falta la imagen esperada}"
INTENTOS=6
ESPERA=20
ESPERADO="$IMAGEN true"

kubectl -n "$NAMESPACE" rollout status deployment/telegrambot --timeout=300s || exit 1

i=1
while [ "$i" -le "$INTENTOS" ]; do
  ACTUAL=$(kubectl -n "$NAMESPACE" get pods -l app=telegrambot \
    -o jsonpath='{range .items[*]}{.spec.containers[0].image} {.status.containerStatuses[0].ready}{"\n"}{end}')
  if [ "$ACTUAL" = "$ESPERADO" ]; then
    echo "Chequeo OK: corre $IMAGEN"
    exit 0
  fi
  echo "Intento $i de $INTENTOS: corre $ACTUAL"
  if [ "$i" -lt "$INTENTOS" ]; then
    sleep "$ESPERA"
  fi
  i=$((i + 1))
done

echo "Chequeo FAIL: se esperaba $IMAGEN listo, y corre: $ACTUAL"
exit 1
