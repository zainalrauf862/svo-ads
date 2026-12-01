#!/usr/bin/env bash
# Pemasang 1 Des 2026: dashboard iklan — masa klaim paling lambat Desember 2026 (tidak ada klaim Januari).
# 9 SE yang tadinya (November, Desember, Januari) kini (November, Desember). Hanya iklan.html;
# index.html, kantor.json, accounts.json, dan data tidak disentuh. Sumber dikunci ke commit da0916adc535fdf1d627486cc84e4195505a749a.
R=https://raw.githubusercontent.com/zainalrauf862/svo-ads/da0916adc535fdf1d627486cc84e4195505a749a
W=/var/www/tim
trap 'rm -f "$W/.iklan.html.new"' EXIT
trap 'echo "DIBATALKAN (Ctrl+C) — tidak ada yang diubah."; exit 130' HUP INT TERM
B=/opt/svo-ads/bak-$(date +%Y%m%d-%H%M%S); mkdir "$B" && cp -a "$W/iklan.html" "$B"/ && echo "cadangan: $B" || exit 1
if curl -fsSL --retry 3 "$R/iklan.html" -o "$W/.iklan.html.new" \
   && grep -q "var KLAIM_TERAKHIR='2026-12';" "$W/.iklan.html.new" \
   && grep -q "'sulthon1287':10000000,'J1348':10000000" "$W/.iklan.html.new" \
   && tail -c 20 "$W/.iklan.html.new" | grep -q '</html>'; then
  { chmod 644 "$W/.iklan.html.new" && mv -f "$W/.iklan.html.new" "$W/iklan.html" && echo "OK: iklan.html terpasang"; } || { echo "GAGAL memasang iklan.html. Berhenti."; exit 1; }
  echo "Selesai. Buka dashboard iklan lalu tekan Cmd+Shift+R: tidak ada lagi label Januari;"
  echo "Hakam, Hafid, Bagus Kresna, Laelatul, Ade, Tri Putra, Indra, Aditya, Daru kini (November, Desember)."
else
  rm -f "$W/.iklan.html.new"; echo "GAGAL: unduhan/pemeriksaan tidak lolos — iklan.html lama TIDAK diubah."; exit 1
fi
