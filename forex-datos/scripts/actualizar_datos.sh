
#!/usr/bin/env bash
# Descarga y actualiza historicos Forex desde Dukascopy.
# Pares base: EURUSD, GBPUSD, USDJPY, USDCHF, USDMXN y USDCNH.
# Formato: CSV OHLC con timestamps Unix en milisegundos (UTC).
# Ejecutar desde GitHub Actions o Linux.

set -Eeuo pipefail

# Ubicacion del proyecto: carpeta que contiene README.md
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

mkdir -p data .cache/dukascopy

PARES=("eurusd" "gbpusd" "usdjpy" "usdchf" "usdmxn" "usdcnh")

declare -A DIAS=(
  [m15]=30
  [h1]=120
  [h4]=365
  [d1]=730
)

TEMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TEMP_DIR"' EXIT

HASTA="$(date -u +%F)"
OK=0
FALLOS=0

validar_csv() {
  local archivo="$1"

  [ -s "$archivo" ] || return 1

  awk -F',' '
    NR == 1 {
      if ($1 != "timestamp" || $2 != "open" ||
          $3 != "high" || $4 != "low" || $5 != "close") {
        exit 1
      }
      next
    }
    NF != 5 { exit 1 }
    $1 !~ /^[0-9]+$/ { exit 1 }
    $2 !~ /^-?[0-9]+([.][0-9]+)?$/ { exit 1 }
    $3 !~ /^-?[0-9]+([.][0-9]+)?$/ { exit 1 }
    $4 !~ /^-?[0-9]+([.][0-9]+)?$/ { exit 1 }
    $5 !~ /^-?[0-9]+([.][0-9]+)?$/ { exit 1 }
    {
      if ($3 < $4 || $3 < $2 || $3 < $5 ||
          $4 > $2 || $4 > $5) exit 1
    }
    END {
      if (NR < 2) exit 1
    }
  ' "$archivo"
}

echo "Inicio de actualizacion Forex"
echo "Fuente: Dukascopy"
echo "Fecha final UTC: $HASTA"

for par in "${PARES[@]}"; do
  for tf in m15 h1 h4 d1; do

    DESDE="$(date -u -d "${DIAS[$tf]} days ago" +%F)"
    NOMBRE="${par}_${tf}.csv"
    DESTINO="data/$NOMBRE"
    DESCARGA="$TEMP_DIR/$NOMBRE"

    echo "Descargando $par - $tf desde $DESDE"

    if npx --yes dukascopy-node \
      -i "$par" \
      -from "$DESDE" \
      -to "$HASTA" \
      -t "$tf" \
      -f csv \
      -dir "$TEMP_DIR" \
      -fn "${par}_${tf}" \
      --retries 3 \
      --retry-pause 1500 \
      --cache \
      --cache-path "$ROOT_DIR/.cache/dukascopy" \
      --batch-size 5 \
      --batch-pause 1000; then

      if [ ! -s "$DESCARGA" ]; then
        echo "ERROR: No se genero el CSV de $par $tf"
        FALLOS=$((FALLOS + 1))
        continue
      fi

      # Combinar historico anterior con la descarga nueva.
      COMBINADO="$TEMP_DIR/combinado.csv"

      if [ -s "$DESTINO" ]; then
        {
          head -n 1 "$DESCARGA"
          tail -n +2 "$DESTINO"
          tail -n +2 "$DESCARGA"
        } > "$COMBINADO"
      else
        cp "$DESCARGA" "$COMBINADO"
      fi

      # Ordenar por timestamp y eliminar fechas duplicadas.
      {
        head -n 1 "$COMBINADO"
        tail -n +2 "$COMBINADO" |
          LC_ALL=C sort -t',' -k1,1n -u
      } > "$TEMP_DIR/ordenado.csv"

      REGISTROS=$(($(wc -l < "$TEMP_DIR/ordenado.csv") - 1))

      if [ "$REGISTROS" -lt 100 ]; then
        echo "ERROR: $NOMBRE tiene menos de 100 registros ($REGISTROS)."
        FALLOS=$((FALLOS + 1))
        continue
      fi

      if ! validar_csv "$TEMP_DIR/ordenado.csv"; then
        echo "ERROR: Validacion de datos fallida para $NOMBRE."
        FALLOS=$((FALLOS + 1))
        continue
      fi

      # Solo reemplazar el archivo si la validacion fue exitosa.
      cp "$TEMP_DIR/ordenado.csv" "$DESTINO"

      echo "OK: $NOMBRE - $REGISTROS registros"
      OK=$((OK + 1))

    else
      echo "ERROR: Fallo la descarga de $par $tf"
      FALLOS=$((FALLOS + 1))
    fi

  done
done

echo "--------------------------------"
echo "Descargas correctas: $OK"
echo "Descargas fallidas: $FALLOS"
echo "Archivos guardados en: data/"

if [ "$FALLOS" -gt 0 ]; then
  exit 1
fi
