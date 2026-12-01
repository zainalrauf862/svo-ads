#!/usr/bin/env bash
# Pemasang 1 Des 2026 (sore): dashboard rekrutmen — tanda "Rekrutan Oktober" (17 SE) + kartu Rekrutan Oktober.
# Sapuan Drive 1 Des: tidak ada kandidat/berkas baru sejak 5 Nov, angka lain tetap (47 / 45 CV / 45 ID / 44 lengkap / 22 DE).
# Hanya index.html; iklan.html, kantor.json, accounts.json, dan data tidak disentuh.
# Sumber dikunci ke commit 8d31028f7dd9b3d93fdc59bb77e154f994569470.
R=https://raw.githubusercontent.com/zainalrauf862/svo-ads/8d31028f7dd9b3d93fdc59bb77e154f994569470
W=/var/www/tim
trap 'rm -f "$W/.index.html.new"' EXIT
trap 'echo "DIBATALKAN (Ctrl+C) — tidak ada yang diubah."; exit 130' HUP INT TERM
B=/opt/svo-ads/bak-$(date +%Y%m%d-%H%M%S); mkdir "$B" && cp -a "$W/index.html" "$B"/ && echo "cadangan: $B" || exit 1
if curl -fsSL --retry 3 "$R/index.html" -o "$W/.index.html.new" \
   && grep -q "Laelatul Masrofah','',0,'J1348','Okt'" "$W/.index.html.new" \
   && grep -q "<h3>Rekrutan Oktober</h3>" "$W/.index.html.new" \
   && tail -c 20 "$W/.index.html.new" | grep -q '</html>'; then
  { chmod 644 "$W/.index.html.new" && mv -f "$W/.index.html.new" "$W/index.html" && echo "OK: index.html terpasang"; } || { echo "GAGAL memasang index.html. Berhenti."; exit 1; }
  echo "Selesai. Buka dashboard rekrutmen lalu tekan Cmd+Shift+R: ada kartu 'Rekrutan Oktober' (17 SE, 15 lengkap);"
  echo "di tab DE & Tim SE, ke-17 SE itu bertuliskan 'Rekrutan Oktober' di bawah namanya. Angka lain tetap 47 / 45 / 45 / 44."
else
  rm -f "$W/.index.html.new"; echo "GAGAL: unduhan/pemeriksaan tidak lolos — index.html lama TIDAK diubah."; exit 1
fi
