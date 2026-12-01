#!/usr/bin/env bash
# Pemasang 1 Des 2026: 3 akun iklan baru (setelah di-assign admin SVO Connect ke BM PT Zaratech):
#   JUSTIN1301 pindah ke "SVO BISNISHACK - 08" (akun lama tetap, supaya riwayat Agu-Okt tidak hilang),
#   Rani1243 akun ke-3 "SVO DENNI - 01", J1348 Laelatul Masrofah (SE baru, DE Miraa, kantor Kaliurang).
# Sekalian: produk Justin & Saefulloh = Novia, Febriana = SGLOW (keputusan BL klaim Oktober), dan data rekrutmen 1 Des.
# Langkah 1 juga menunjukkan belanja Oktober tiap akun. Sumber html/kantor.json dikunci ke commit 1bcabafd265703d6420807c33c3c7a71b81924d8. Token tidak pernah dicetak.
R=https://raw.githubusercontent.com/zainalrauf862/svo-ads/1bcabafd265703d6420807c33c3c7a71b81924d8
W=/var/www/tim; O=/opt/svo-ads
trap 'rm -f "$W/.kantor.json.new" "$W/.index.html.new" "$W/.iklan.html.new"' EXIT
trap 'echo "   DIBATALKAN (Ctrl+C) — langkah berikutnya tidak dijalankan."; exit 130' HUP INT TERM
# akun_iklan|ID SE|DE|nama akun yang diharapkan
DAFTAR='3717439395202171|JUSTIN1301|Satia|SVO BISNISHACK - 08
955976279005824|Rani1243|Denni|SVO DENNI - 01
7349041305132962|J1348|Miraa|SVO LAELATUL MASROFAH - 01'

echo "== 0) Cadangan"
B=$O/bak-$(date +%Y%m%d-%H%M%S); mkdir "$B" || exit 1
for f in $O/accounts.json $W/index.html $W/iklan.html $W/kantor.json; do [ -f "$f" ] && cp -a "$f" "$B"/; done
echo "   tersimpan di $B"

echo "== 1) Cek token bisa membaca 3 akun iklan + belanja Oktober 2026 (langsung dari Meta)"
python3 - "$DAFTAR" <<'PY'
import json, sys, urllib.request, urllib.error, urllib.parse
T = open('/opt/svo-ads/token.txt').read().strip()
G = 'https://graph.facebook.com/v21.0/act_%s%s?%s'
def ambil(aid, path, q):
    q = dict(q, access_token=T)
    return json.load(urllib.request.urlopen(G % (aid, path, urllib.parse.urlencode(q)), timeout=60))
for baris in sys.argv[1].splitlines():
    aid, se, de, harap = baris.split('|')
    try:
        d = ambil(aid, '', {'fields': 'name,account_status,currency'})
        ins = ambil(aid, '/insights', {'fields': 'spend', 'level': 'account',
                                      'time_range': json.dumps({'since': '2026-10-01', 'until': '2026-10-31'})})
        okt = sum(float(r.get('spend', 0)) for r in ins.get('data', []))
        if se in ('J1348',):   # SE baru: tentukan bulan mulai
            hasil = 'CUKUP >= Rp10 jt -> ikut OKTOBER' if okt >= 10000000 else 'KURANG dari Rp10 jt -> mulai NOVEMBER'
        else:                  # akun tambahan SE lama: klaim Oktober SE ini sudah dikirim 27 Nov tanpa akun ini
            hasil = ('akun tambahan; belanja Oktober ini BELUM termasuk di klaim Oktober yang sudah dikirim — kabari Claude'
                     if okt > 0 else 'akun tambahan; tidak ada belanja Oktober (klaim Oktober tidak terpengaruh)')
        print('   %-5s %-16s %s (harusnya: %s) | status %s %s | belanja Oktober Rp%s | %s'
              % (se, aid, d.get('name'), harap, d.get('account_status'), d.get('currency'), format(round(okt), ','), hasil))
    except urllib.error.HTTPError as e:
        try: m = json.load(e).get('error', {}).get('message')
        except Exception: m = ''
        print('   %-5s %-16s BELUM BISA DIBACA (HTTP %s: %s)' % (se, aid, e.code, m))
    except Exception as e:
        print('   %-5s %-16s BELUM BISA DIBACA (%s)' % (se, aid, type(e).__name__))
PY

echo "== 2) Pasang kantor.json, index.html & iklan.html baru (semuanya diperiksa dulu, baru dipasang)"
ambil() { # $1 file, $2 penanda wajib
  curl -fsSL --retry 3 "$R/$1" -o "$W/.$1.new" && grep -q "$2" "$W/.$1.new" && tail -c 20 "$W/.$1.new" | grep -q '</html>'
}
if curl -fsSL --retry 3 "$R/kantor.json" -o "$W/.kantor.json.new" \
   && python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); assert len(d["se"])==45 and d["se"]["J1348"]=="Kaliurang" and d["nama"]["J1348"]=="Laelatul Masrofah"' "$W/.kantor.json.new" \
   && ambil index.html "Laelatul Masrofah','',0,'J1348'" && ambil iklan.html "'sulthon1287':10000000,'J1348':10000000"; then
  for f in kantor.json index.html iklan.html; do
    { chmod 644 "$W/.$f.new" && mv -f "$W/.$f.new" "$W/$f" && echo "   OK: $f terpasang"; } || { echo "   GAGAL memasang $f. Berhenti."; exit 1; }
  done
else
  rm -f "$W/.kantor.json.new" "$W/.index.html.new" "$W/.iklan.html.new"; echo "   GAGAL: unduhan/pemeriksaan tidak lolos — dashboard lama TIDAK diubah. Berhenti."; exit 1
fi

echo "== 3) Daftarkan 3 akun iklan ke accounts.json (produk Novia)"
python3 - "$DAFTAR" <<'PY'
import json, os, sys
p = '/opt/svo-ads/accounts.json'
a = json.load(open(p, encoding='utf-8'))
for baris in sys.argv[1].splitlines():
    aid, se, de, harap = baris.split('|')
    baru = {'se': se, 'de': de, 'produk': 'Novia'}
    v = a.get(aid)
    if v is None: a[aid] = baru; print('   DITAMBAH:', aid, '->', baru)
    elif v == baru: print('   SUDAH SESUAI, tidak diubah:', aid, v)
    elif v.get('se') == se: print('   DIUBAH  :', aid, v, '->', baru); a[aid] = dict(v, **baru)
    else: print('   LEWATI  : akun %s terdaftar atas %s (bukan %s) — tidak diubah, kabari Claude' % (aid, v.get('se'), se))
with open(p + '.tmp', 'w', encoding='utf-8') as f:
    json.dump(a, f, ensure_ascii=False, indent=1); f.flush(); os.fsync(f.fileno())
assert json.load(open(p + '.tmp', encoding='utf-8')) == a
os.replace(p + '.tmp', p); print('   total akun:', len(a))
PY

echo "== 3b) Produk sesuai keputusan BL (Justin & Saefulloh Novia, Febriana SGLOW, Bayu Rahmanto DVN)"
python3 - <<'PY'
import json, os
p = '/opt/svo-ads/accounts.json'
a = json.load(open(p, encoding='utf-8'))
PRODUK = {'JUSTIN1301': 'Novia', 'Saefllh1318': 'Novia', 'FebrianaEkaPutri1315': 'SGLOW', 'J1324': 'DVN'}
ubah = 0
for aid, v in a.items():
    t = PRODUK.get(v.get('se'))
    if t and v.get('produk') != t:
        print('   DIUBAH  : %s %s produk %r -> %s' % (v['se'], aid, v.get('produk'), t)); v['produk'] = t; ubah += 1
if not ubah:
    print('   SUDAH SESUAI, tidak diubah')
else:
    with open(p + '.tmp', 'w', encoding='utf-8') as f:
        json.dump(a, f, ensure_ascii=False, indent=1); f.flush(); os.fsync(f.fileno())
    assert json.load(open(p + '.tmp', encoding='utf-8')) == a
    os.replace(p + '.tmp', p)
PY

echo "== 4) Tarik data sekarang (menunggu bila jadwal otomatis sedang jalan, maks 10 menit)"
/usr/bin/flock -w 600 -E 75 /run/svo-ads.lock /usr/bin/python3 $O/fetch.py 2>&1 | tee -a /var/log/svo-ads.log; rc=${PIPESTATUS[0]}
[ "$rc" = 0 ] && echo "   fetch OK" || echo "   FETCH GAGAL (kode $rc; 75 = jadwal otomatis masih jalan, ulangi sebentar lagi)"

echo "== 5) Ringkasan dari data dashboard"
python3 - <<'PY'
import json
d = json.load(open('/var/www/tim/data.json', encoding='utf-8'))
print('   diperbarui', d['updated'], '| panggilan gagal:', d.get('gagal'), '| jumlah SE:', len(d['accounts']))
for se in ('JUSTIN1301', 'Rani1243', 'J1348'):
    a = next((x for x in d['accounts'] if x['se'] == se), None)
    if not a: print('   %-5s TIDAK ADA di data' % se); continue
    p = a['periods']; okt = p.get('2026-10', {}); nov = p.get('2026-11', {})
    if se != 'J1348':
        mulai = 'sudah dihitung sejak Oktober (SE lama)'
    else:
        mulai = 'belum pasti (data Oktober gagal)' if okt.get('gagal') else ('OKTOBER' if okt.get('spend', 0) >= 10000000 else 'NOVEMBER')
    print('   %-10s akun %d | DE %-6s | Oktober Rp%s | November s/d hari ini Rp%s | %s'
          % (se, a['id'].count(',') + 1, a['de'], format(round(okt.get('spend', 0)), ','), format(round(nov.get('spend', 0)), ','), mulai))
PY
echo "== Selesai. Buka dashboard lalu tekan Cmd+Shift+R."
