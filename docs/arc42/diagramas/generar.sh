#!/usr/bin/env bash
# Regenera todas las imágenes de docs/arc42/img a partir de los ficheros .c4.
#
# Requisitos: Node 20 o superior. La primera vez, LikeC4 descarga un navegador
# (Chromium) para dibujar las imágenes; puede tardar un par de minutos.
#
# Uso: ./docs/arc42/diagramas/generar.sh
set -euo pipefail

# Versión fijada: la misma en cualquier máquina y en cualquier fecha.
LIKEC4_VERSION="1.60.0"

aqui="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
img="$aqui/../img"

command -v node >/dev/null 2>&1 || { echo "Falta Node (versión 20 o superior)." >&2; exit 1; }

echo "1/4 Comprobando el modelo..."
npx --yes "likec4@$LIKEC4_VERSION" validate "$aqui"

echo "2/4 Exportando imágenes..."
rm -rf "$img"
npx --yes "likec4@$LIKEC4_VERSION" export png --flat -o "$img" "$aqui"
# LikeC4 crea por su cuenta una vista "index" que repite la de contexto.
rm -f "$img/index.png"

echo "3/4 Poniendo fondo blanco..."
node "$aqui/fondo-blanco.mjs" "$img"

echo "4/4 Dibujando el diagrama por pisos..."
node "$aqui/pisos-isometrico.mjs" "$img/pisos.svg"

echo "Hecho: $(find "$img" -name '*.png' -o -name '*.svg' | wc -l) imágenes en docs/arc42/img"
