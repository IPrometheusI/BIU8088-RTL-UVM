#!/bin/sh
# Exporta las figuras del artículo a docs/images en SVG, las que usa el README.
# Requiere pdflatex con standalone y pdftocairo. Las fuentes son los .tex de esta carpeta: no editar los SVG.
cd "$(dirname "$0")" || exit 1
SAL=../../docs/images; TMP=$(mktemp -d) || exit 1; trap 'rm -rf "$TMP"' EXIT
exporta() {  # exporta nombre contenido
  cat > "$TMP/$1.tex" <<FIN
\documentclass[border=8pt]{standalone}
\usepackage[T1]{fontenc}\usepackage[utf8]{inputenc}\usepackage{amsmath,tikz}
\renewcommand{\rmdefault}{ptm}\renewcommand{\ttdefault}{lmtt}
\input{estilo.tex}\input{../datos/ondas.tex}
\begin{document}$2\end{document}
FIN
  pdflatex -interaction=nonstopmode -halt-on-error -output-directory="$TMP" "$TMP/$1.tex" > "$TMP/$1.txt" < /dev/null || { grep -A6 '^!' "$TMP/$1.txt"; return 1; }
  pdftocairo -svg "$TMP/$1.pdf" "$TMP/$1.svg" &&
  # fondo blanco, para que se lea también con el tema oscuro de GitHub
  awk '!h && /<svg/ {print; print "<rect width=\"100%\" height=\"100%\" fill=\"white\"/>"; h=1; next} {print}' "$TMP/$1.svg" > "$SAL/$1.svg" && echo "$1.svg"
}
exporta biu_8088_block '\input{bloques.tex}' || exit 1
exporta biu_8088_fsm '\input{estados.tex}' || exit 1
exporta biu_8088_timing '\input{ciclos.tex}' || exit 1
exporta biu_8088_overview '\begin{tabular}{@{}c@{}}\input{bloques.tex}\\[7mm]\input{ciclos.tex}\end{tabular}' || exit 1
