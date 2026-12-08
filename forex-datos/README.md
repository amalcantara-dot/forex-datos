# Datos forex automáticos (proyecto académico)
Cada 6 horas una tarea de GitHub Actions descarga velas OHLC de Dukascopy (con la herramienta
dukascopy-node, licencia MIT) y las guarda en la carpeta `data/` como `PAR_TF.csv`
(por ejemplo `usdmxn_d1.csv`). Pares: EUR/USD, GBP/USD, USD/JPY, USD/CHF, USD/MXN, USD/CNH.
Temporalidades: m15, h1, h4, d1. Los demás pares se calculan como cruces.
Fuente: Dukascopy (precios bid). Datos históricos, no es un precio en vivo.
No es asesoría financiera.
