#!/usr/bin/env bash
# Cek akun iklan baru, 1 Des 2026. HANYA MEMBACA: tidak mengubah accounts.json, dashboard, atau data apa pun.
# Membandingkan semua akun iklan yang bisa dibaca token (System User zaratechdasboard) dengan accounts.json,
# lalu menampilkan akun yang BELUM terdaftar di dashboard beserta belanja Oktober, November & Desember-nya.
# Token dibaca dari /opt/svo-ads/token.txt dan tidak pernah dicetak.
python3 - /opt/svo-ads/token.txt /opt/svo-ads/accounts.json <<'PY'
import json, sys, datetime, urllib.request, urllib.error, urllib.parse
T = open(sys.argv[1]).read().strip()
ACC = json.load(open(sys.argv[2]))
BASE = 'https://graph.facebook.com/v21.0'
STATUS = {1: 'aktif', 2: 'NONAKTIF', 3: 'ada tagihan belum dibayar', 7: 'sedang ditinjau Meta',
          8: 'menunggu pelunasan', 9: 'masa tenggang', 100: 'menunggu ditutup', 101: 'DITUTUP'}

def get(url):
    with urllib.request.urlopen(urllib.request.Request(url, headers={'User-Agent': 'svo-ads'}), timeout=60) as r:
        return json.load(r)

def semua(path, fields):
    """Ambil semua halaman. URL halaman berikutnya memuat token, jadi tidak pernah dicetak."""
    url = BASE + path + '?' + urllib.parse.urlencode({'fields': fields, 'limit': 200, 'access_token': T})
    out = []
    while url:
        d = get(url)
        out += d.get('data', [])
        url = (d.get('paging') or {}).get('next')
    return out

def pesan(e):
    if isinstance(e, urllib.error.HTTPError):
        try: return 'HTTP %s: %s' % (e.code, json.load(e).get('error', {}).get('message', ''))
        except Exception: return 'HTTP %s' % e.code
    return type(e).__name__

def belanja(aid, since, until):
    q = urllib.parse.urlencode({'fields': 'spend', 'level': 'account', 'access_token': T,
                                'time_range': json.dumps({'since': since, 'until': until})})
    try:
        d = get('%s/act_%s/insights?%s' % (BASE, aid, q))
        return 'Rp' + format(round(sum(float(r.get('spend', 0)) for r in d.get('data', []))), ',').replace(',', '.')
    except Exception as e:
        return '? (%s)' % pesan(e)

kini = datetime.datetime.now(datetime.timezone(datetime.timedelta(hours=7))).strftime('%Y-%m-%d')
akun = {}   # account_id -> (nama, status, sumber)
sumber_gagal = []
# Hanya akun yang di-assign ke System User (sumber yang sama dengan fetch.py). Daftar BM sengaja tidak dipakai:
# bisa memuat ratusan akun cabang lain, dan akun yang belum di-assign memang belum bisa ditarik dashboard.
for label, path in (('token', '/me/adaccounts'),):
    try:
        for a in semua(path, 'account_id,name,account_status'):
            aid = a.get('account_id') or a.get('id', '').replace('act_', '')
            if aid not in akun:
                akun[aid] = (a.get('name', ''), a.get('account_status'), label)
    except Exception as e:
        sumber_gagal.append('%s (%s)' % (label, pesan(e)))

print('== Akun iklan yang bisa dibaca token: %d  |  terdaftar di dashboard (accounts.json): %d' % (len(akun), len(ACC)))
if sumber_gagal:
    print('   GAGAL membaca daftar akun: %s' % '; '.join(sumber_gagal)); sys.exit(1)
baru = sorted(a for a in akun if a not in ACC)
print('== AKUN BARU (belum ada di dashboard): %d' % len(baru))
for aid in baru:
    nama, st, src = akun[aid]
    print('   %-17s %-38s | %-10s | Okt %s | Nov %s | Des %s' % (
        aid, nama[:38], STATUS.get(st, st), belanja(aid, '2026-10-01', '2026-10-31'),
        belanja(aid, '2026-11-01', '2026-11-30'), belanja(aid, '2026-12-01', kini)))
hilang = sorted(a for a in ACC if a not in akun)
print('== Akun di dashboard yang TIDAK terlihat lagi oleh token: %d' % len(hilang))
for aid in hilang:
    print('   %-17s %s' % (aid, ACC[aid].get('se', '')))
mati = sorted(a for a in ACC if a in akun and akun[a][1] not in (1, None))
if mati:
    print('== Akun di dashboard yang statusnya tidak aktif: %d' % len(mati))
    for aid in mati:
        print('   %-17s %-18s %s | %s' % (aid, ACC[aid].get('se', ''), akun[aid][0][:38], STATUS.get(akun[aid][1], akun[aid][1])))
print('Selesai (tidak ada yang diubah). Salin semua teks di atas ke Claude.')
PY
