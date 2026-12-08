#!/usr/bin/env bash
# Descarga velas OHLC (CSV) de Dukascopy con dukascopy-node para 6 pares contra USD.
# Pares: eurusd gbpusd usdjpy usdchf usdmxn usdcnh  (CNH = yuan offshore; usdcny no existe en la herramienta)
# Temporalidades: m15 h1 h4 d1. Cada archivo queda en data/PAR_TF.csv
set -u
PARES="eurusd gbpusd usdjpy usdchf usdmxn usdcnh"
declare -A DIAS=( [m15]=30 [h1]=120 [h4]=365 [d1]=730 )   # cuántos días hacia atrás por temporalidad
mkdir -p data
HASTA=$(date -u -d "+1 day" +%F)
OK=0; FALLOS=0
for p in $PARES; do
  for tf in m15 h1 h4 d1; do
    DESDE=$(date -u -d "-${DIAS[$tf]} days" +%F)
    rm -rf tmp && mkdir tmp
    ( cd tmp && npx --yes dukascopy-node -i "$p" -from "$DESDE" -to "$HASTA" -t "$tf" -f csv ) \
      && f=$(ls tmp/download/*.csv 2>/dev/null | head -n1) \
      && [ -n "$f" ] && mv "$f" "data/${p}_${tf}.csv" && { echo "OK  $p $tf"; OK=$((OK+1)); } \
      || { echo "FALLO $p $tf"; FALLOS=$((FALLOS+1)); }
  done
done
rm -rf tmp
echo "Listos: $OK  Fallidos: $FALLOS"
[ "$OK" -gt 0 ]   # el job falla solo si no se descargó nada
