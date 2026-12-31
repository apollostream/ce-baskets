#!/usr/bin/env bash
# Typeset seven of the equations of docs/model.md as white-on-clear pictures. Needs pdflatex, and PY: a Python with PyMuPDF.
set -euo pipefail; cd "$(dirname "$0")/../out/eq"; i=0
while IFS= read -r q; do i=$((i+1)); printf '\\documentclass[border=4pt]{standalone}\\usepackage{amsmath,amssymb}\\usepackage{xcolor}\\begin{document}\\color{white}$\\displaystyle %s$\\end{document}' "$q" > e$i.tex
  pdflatex -interaction=batchmode e$i.tex >/dev/null; "$PY" -c "import pymupdf; pymupdf.open('e$i.pdf')[0].get_pixmap(dpi=420, alpha=True).save('e$i.png')"; done <<'Q'
p(y_1, \dots, y_{12} \mid x) = \prod_{k=1}^{12} p\left(y_k \mid x, y_1, \dots, y_{k-1}\right)
\omega_i(v) = \frac{1}{T} \sum_{t=1}^{T} \frac{w_i \, \mathbf{1}\{\ell_t(v_i) = \ell_t(v)\}}{\sum_j w_j \, \mathbf{1}\{\ell_t(v_j) = \ell_t(v)\}}
P(y) = 100 \, \frac{\sum_j w_j \mathbf{1}\{v_j < y\} + \tfrac12 \sum_j w_j \mathbf{1}\{v_j = y\}}{\sum_j w_j}
\mathrm{SE} = 2 \sqrt{ \frac{1}{44} \sum_{r=1}^{44} \left( P_r - P \right)^2 }
g(v) = \mathrm{asinh}\left(\frac{v}{1000}\right)
n_{\mathrm{eff}} = \frac{\left(\sum_i w_i\right)^2}{\sum_i w_i^2}
D_i = \sum_m a_m \, \lvert x_{im} - x_m \rvert
Q
