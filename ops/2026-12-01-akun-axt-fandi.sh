#!/usr/bin/env bash
# Pemasang 1 Des 2026: akun iklan "AXT" 2387195715355790 didaftarkan ke FANDI1326 (Ahmad Fandi, DE Denni, Wonosobo).
# AXT = akun milik Fandi sendiri (bukan akun SVO Connect), tetapi sudah bisa dibaca token dashboard dan dipakai Fandi
# beriklan sejak akun lamanya "As 2" 897087610056697 nonaktif. Audit 1 Des: AXT Okt Rp6.462.075, Nov Rp30.783.656.
# Keputusan BL 1 Des 2026: belanja AXT dihitung sebagai belanja Fandi. Akun lama TETAP terdaftar (riwayat Okt).
# Hanya accounts.json yang diubah (+ tarik data). Token tidak pernah dicetak.
O=/opt/svo-ads; W=/var/www/tim
AID=2387195715355790; SE=FANDI1326
trap 'echo "   DIBATALKAN (Ctrl+C) — langkah berikutnya tidak dijalankan."; exit 130' HUP INT TERM

echo "== 0) Cadangan"
B=$O/bak-$(date +%Y%m%d-%H%M%S); mkdir "$B" && cp -a $O/accounts.json "$B"/ && echo "   tersimpan di $B" || exit 1

echo "== 1) Cek token bisa membaca akun AXT + belanja Okt/Nov/Des (langsung dari Meta)"
python3 - "$AID" <<'PY' || { echo "   Akun belum bisa dibaca — accounts.json TIDAK diubah. Kabari Claude."; exit 1; }
import json, sys, datetime, urllib.request, urllib.error, urllib.parse
T = open('/opt/svo-ads/token.txt').read().strip(); aid = sys.argv[1]
kini = datetime.datetime.now(datetime.timezone(datetime.timedelta(hours=7))).strftime('%Y-%m-%d')
def api(path, q):
    u = 'https://graph.facebook.com/v21.0/act_%s%s?%s' % (aid, path, urllib.parse.urlencode(dict(q, access_token=T)))
    return json.load(urllib.request.urlopen(u, timeout=60))
try:
    d = api('', {'fields': 'name,account_status,currency'})
    ins = api('/insights', {'fields': 'spend', 'level': 'account', 'time_increment': 'monthly',
                            'time_range': json.dumps({'since': '2026-10-01', 'until': kini})})
except urllib.error.HTTPError as e:
    try: m = json.load(e).get('error', {}).get('message', '')
    except Exception: m = ''
    print('   BELUM BISA DIBACA (HTTP %s: %s)' % (e.code, m)); sys.exit(1)
except Exception as e:
    print('   BELUM BISA DIBACA (%s)' % type(e).__name__); sys.exit(1)
b = {'2026-10': 0.0, '2026-11': 0.0, '2026-12': 0.0}
for r in ins.get('data', []):
    k = (r.get('date_start') or '')[:7]
    if k in b: b[k] += float(r.get('spend', 0) or 0)
f = lambda x: 'Rp' + format(round(x), ',').replace(',', '.')
print('   %s | %s | status %s %s | Okt %s | Nov %s | Des %s' % (aid, d.get('name'), d.get('account_status'), d.get('currency'),
      f(b['2026-10']), f(b['2026-11']), f(b['2026-12'])))
if d.get('currency') != 'IDR':
    print('   PERHATIAN: mata uang akun bukan IDR — kabari Claude sebelum dipakai.')
if b['2026-10'] > 0:
    print('   CATATAN: belanja Oktober akun ini belum termasuk di klaim Oktober yang sudah dikirim 27 Nov (Claude sudah tahu).')
PY

echo "== 2) Daftarkan akun ke accounts.json (DE & produk disamakan dengan akun lama Fandi)"
python3 - "$AID" "$SE" <<'PY' || { echo "   GAGAL mengubah accounts.json — berhenti."; exit 1; }
import json, os, sys
aid, se = sys.argv[1], sys.argv[2]
p = '/opt/svo-ads/accounts.json'
a = json.load(open(p, encoding='utf-8'))
lama = [v for k, v in a.items() if v.get('se') == se and k != aid]
if not lama:
    print('   %s belum punya akun di accounts.json — tidak diubah, kabari Claude' % se); sys.exit(1)
baru = {'se': se, 'de': lama[0].get('de', ''), 'produk': lama[0].get('produk', '')}
v = a.get(aid)
if v is None:
    a[aid] = baru; print('   DITAMBAH:', aid, '->', baru)
elif v == baru:
    print('   SUDAH SESUAI, tidak diubah:', aid, v); sys.exit(0)
elif v.get('se') == se:
    a[aid] = dict(v, **baru); print('   DIUBAH  :', aid, v, '->', baru)
else:
    print('   LEWATI  : akun %s terdaftar atas %s (bukan %s) — tidak diubah, kabari Claude' % (aid, v.get('se'), se)); sys.exit(1)
with open(p + '.tmp', 'w', encoding='utf-8') as f:
    json.dump(a, f, ensure_ascii=False, indent=1); f.flush(); os.fsync(f.fileno())
assert json.load(open(p + '.tmp', encoding='utf-8')) == a
os.replace(p + '.tmp', p); print('   total akun:', len(a), '| akun Fandi sekarang:', sum(1 for v in a.values() if v.get('se') == se))
PY

echo "== 3) Tarik data sekarang (menunggu bila jadwal otomatis sedang jalan, maks 10 menit)"
/usr/bin/flock -w 600 -E 75 /run/svo-ads.lock /usr/bin/python3 $O/fetch.py 2>&1 | tee -a /var/log/svo-ads.log; rc=${PIPESTATUS[0]}
[ "$rc" = 0 ] && echo "   fetch OK" || echo "   FETCH GAGAL (kode $rc; 75 = jadwal otomatis masih jalan, ulangi sebentar lagi)"

echo "== 4) Fandi di data dashboard"
python3 - "$SE" <<'PY'
import json, sys
d = json.load(open('/var/www/tim/data.json', encoding='utf-8'))
a = next((x for x in d['accounts'] if x['se'] == sys.argv[1]), None)
if not a: print('   TIDAK ADA di data'); sys.exit(0)
p = a['periods']; f = lambda k: 'Rp' + format(round(p.get(k, {}).get('spend', 0)), ',').replace(',', '.')
print('   diperbarui %s | %s: %d akun | Okt %s | Nov %s | Des %s' % (d['updated'], a['se'], a['id'].count(',') + 1, f('2026-10'), f('2026-11'), f('2026-12')))
PY

echo "== Selesai. Buka dashboard iklan lalu tekan Cmd+Shift+R."
