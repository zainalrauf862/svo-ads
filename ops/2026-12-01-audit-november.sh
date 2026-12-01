#!/usr/bin/env bash
# Audit belanja November 2026 untuk SEMUA SE (1 Des 2026). HANYA MEMBACA: accounts.json, data.json,
# dan dashboard tidak diubah. Token dibaca dari /opt/svo-ads/token.txt dan tidak pernah dicetak.
#  1) Tiap SE di dashboard: belanja November menurut dashboard vs dibaca ulang langsung dari Meta, per akun.
#  2) Akun yang bisa dibaca token tapi BELUM terdaftar di dashboard (kandidat akun SE yang terlewat).
#  3) Akun yang dicoba khusus (AXT Fandi, SVO ADEN - 01).
# Hasil juga disimpan ke /var/www/tim/_audit-nov.json supaya bisa dibaca Claude tanpa salin-tempel.
python3 - /opt/svo-ads/token.txt /opt/svo-ads/accounts.json /var/www/tim/data.json /var/www/tim/_audit-nov.json <<'PY'
import json, os, sys, datetime, urllib.request, urllib.error, urllib.parse
T = open(sys.argv[1]).read().strip()
ACC = json.load(open(sys.argv[2]))
DATA = json.load(open(sys.argv[3]))
OUT = sys.argv[4]
BASE = 'https://graph.facebook.com/v21.0'
COBA = {'2387195715355790': 'AXT (akun pribadi Fandi?)', '1150762842770326': 'SVO ADEN - 01'}
STATUS = {1: 'aktif', 2: 'NONAKTIF', 3: 'tagihan belum dibayar', 7: 'ditinjau Meta', 8: 'menunggu pelunasan',
          9: 'masa tenggang', 100: 'menunggu ditutup', 101: 'DITUTUP'}
FIELDS = 'account_id,name,account_status,currency,business_name,created_time'
kini = datetime.datetime.now(datetime.timezone(datetime.timedelta(hours=7))).strftime('%Y-%m-%d')

def get(url):
    with urllib.request.urlopen(urllib.request.Request(url, headers={'User-Agent': 'svo-ads'}), timeout=90) as r:
        return json.load(r)
def api(path, q):
    return get(BASE + path + '?' + urllib.parse.urlencode(dict(q, access_token=T)))
def pesan(e):
    if isinstance(e, urllib.error.HTTPError):
        try: return 'HTTP %s: %s' % (e.code, json.load(e).get('error', {}).get('message', '')[:90])
        except Exception: return 'HTTP %s' % e.code
    return type(e).__name__
def rp(x):
    return '-' if x is None else 'Rp' + format(int(round(x)), ',').replace(',', '.')

def bulanan(aid):
    """Belanja Okt, Nov, Des (s/d hari ini) dalam satu panggilan (time_increment=monthly)."""
    d = api('/act_%s/insights' % aid, {'fields': 'spend', 'level': 'account', 'time_increment': 'monthly',
                                       'time_range': json.dumps({'since': '2026-10-01', 'until': kini})})
    m = {'2026-10': 0.0, '2026-11': 0.0, '2026-12': 0.0}
    for r in d.get('data', []):
        k = (r.get('date_start') or '')[:7]
        if k in m: m[k] += float(r.get('spend', 0) or 0)
    return m

# daftar akun yang bisa dibaca token (semua halaman)
terlihat, url = {}, BASE + '/me/adaccounts?' + urllib.parse.urlencode({'fields': FIELDS, 'limit': 200, 'access_token': T})
try:
    while url:
        d = get(url)
        for a in d.get('data', []):
            terlihat[a.get('account_id')] = a
        url = (d.get('paging') or {}).get('next')
except Exception as e:
    print('GAGAL membaca daftar akun dari token (%s). Berhenti, tidak ada yang diubah.' % pesan(e)); sys.exit(1)

hasil = {}
for aid in sorted(set(ACC) | set(terlihat) | set(COBA)):
    r = {'id': aid}
    try:
        info = terlihat.get(aid) or api('/act_%s' % aid, {'fields': FIELDS})
        r.update(nama=info.get('name', ''), status=STATUS.get(info.get('account_status'), info.get('account_status')),
                 mata_uang=info.get('currency', ''), bisnis=info.get('business_name', ''),
                 dibuat=(info.get('created_time') or '')[:10])
        r['bulan'] = bulanan(aid)
    except Exception as e:
        r['error'] = pesan(e)
    hasil[aid] = r

dash = {a['se']: a for a in DATA.get('accounts', [])}
per_se = {}
for aid, m in ACC.items():
    per_se.setdefault(m.get('se', aid), []).append(aid)

print('== Data dashboard: %s WIB | akun terdaftar %d | akun yang bisa dibaca token %d' % (DATA.get('updated'), len(ACC), len(terlihat)))
print('== 1) PER SE — November: dashboard vs Meta (dibaca ulang sekarang)')
baris = []
for se, ids in per_se.items():
    a = dash.get(se, {})
    nd = ((a.get('periods') or {}).get('2026-11') or {}).get('spend')
    od = ((a.get('periods') or {}).get('2026-10') or {}).get('spend')
    nm = sum((hasil[i].get('bulan') or {}).get('2026-11', 0) for i in ids)
    err = [i for i in ids if 'error' in hasil[i]]
    tanda = []
    if err: tanda.append('AKUN GAGAL DIBACA')
    elif nd is None: tanda.append('tidak ada di data.json')
    elif abs(nm - (nd or 0)) > 1000: tanda.append('BEDA dgn dashboard')
    if not err and nm < 1: tanda.append('NOV NOL')
    elif od and nm < 0.5 * od: tanda.append('turun >50% dari Okt')
    baris.append((nm, se, ids, nd, od, tanda))
for nm, se, ids, nd, od, tanda in sorted(baris):
    print('   %-22s Okt %-14s Nov dashboard %-14s Nov Meta %-14s %s' % (se, rp(od), rp(nd), rp(nm), ' · '.join(tanda)))
    for i in ids:
        h = hasil[i]
        if 'error' in h:
            print('        - %-17s GAGAL DIBACA (%s)' % (i, h['error']))
        else:
            print('        - %-17s %-34s %-9s %s Nov %s' % (i, h['nama'][:34], h['status'], h['mata_uang'], rp(h['bulan']['2026-11'])))

baru = [hasil[i] for i in sorted(terlihat) if i not in ACC]
print('== 2) AKUN BELUM TERDAFTAR di dashboard (bisa dibaca token): %d' % len(baru))
for h in sorted(baru, key=lambda h: -((h.get('bulan') or {}).get('2026-11', 0))):
    if 'error' in h:
        print('   %-17s GAGAL DIBACA (%s)' % (h['id'], h['error'])); continue
    b = h['bulan']
    print('   %-17s %-34s %-9s %s dibuat %s | Okt %s | Nov %s | Des %s' % (h['id'], h['nama'][:34], h['status'], h['mata_uang'],
          h['dibuat'], rp(b['2026-10']), rp(b['2026-11']), rp(b['2026-12'])))
print('== 3) AKUN YANG DICOBA KHUSUS')
for i, ket in COBA.items():
    h = hasil[i]
    if 'error' in h: print('   %-17s %-28s TIDAK BISA DIBACA token (%s)' % (i, ket, h['error']))
    else:
        b = h['bulan']; print('   %-17s %-28s %s | %s | Okt %s | Nov %s | Des %s | %s' % (i, ket, h['nama'], h['status'], rp(b['2026-10']),
              rp(b['2026-11']), rp(b['2026-12']), 'terdaftar' if i in ACC else 'BELUM terdaftar'))
lain = sorted({h.get('mata_uang') for h in hasil.values() if h.get('mata_uang') and h.get('mata_uang') != 'IDR'})
if lain: print('== PERHATIAN: ada akun bermata uang bukan IDR: %s (angkanya bukan Rupiah!)' % ', '.join(lain))

tmp = OUT + '.tmp'
with open(tmp, 'w') as f:
    json.dump({'dibuat': kini, 'data_dashboard': DATA.get('updated'), 'acc': ACC, 'hasil': hasil}, f, ensure_ascii=False)
os.chmod(tmp, 0o644); os.replace(tmp, OUT)
print('Selesai — tidak ada yang diubah di dashboard. Hasil lengkap juga tersimpan untuk Claude (_audit-nov.json).')
PY
