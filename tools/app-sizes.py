#!/usr/bin/env python3
"""Fill in `size:` for every app in apps.conf and check that each one can still be downloaded.
   app-sizes.py [--check]     needs PyYAML, internet and pacman's databases
Size = what the app adds to the packages in packages.x86_64, dependencies included."""
import json, os, re, sys, tarfile, urllib.request
import yaml
HERE = os.path.dirname(os.path.realpath(__file__))
CONF = os.environ.get('APPS_CONF', HERE + '/../archiso/airootfs/etc/calamares/modules/apps.conf')
SYNC = HERE + '/../../root.x86_64/var/lib/pacman/sync/'  # of the build box, or of this computer when the box has no multilib
SYNC = os.environ.get('SYNC') or (SYNC if os.path.exists(SYNC + 'multilib.db') else '/var/lib/pacman/sync/')
LIST = os.environ.get('PKGLIST', HERE + '/../archiso/packages.x86_64')
name = lambda s: re.split('[<>=:]', s)[0]
db, prov = {}, {}
for repo in ('core', 'extra', 'multilib'):
    with tarfile.open(f'{SYNC}{repo}.db') as t:
        for m in t:
            if m.name.endswith('/desc'):
                f = {k: v.strip().split('\n') for k, v in
                     re.findall(r'%(\w+)%\n((?:.+\n?)*)', t.extractfile(m).read().decode())}
                n = f['NAME'][0]
                if db.setdefault(n, f) is f:
                    for p in f.get('PROVIDES', []):
                        prov.setdefault(name(p), n)
def deps(n, seen):
    n = name(n)
    n = n if n in db else prov.get(n)
    if n and n not in seen:
        seen.add(n)
        for d in db[n].get('DEPENDS', []):
            deps(d, seen)
    return seen
base = set()
for l in open(LIST):
    if l := l.split('#')[0].strip():
        deps(l, base)
text = open(CONF).read()
bad, total, seen = 0, 0, set()
for g in yaml.safe_load(text)['groups']:
    for a in g['packages']:
        n, size = a['name'], 0
        if n in seen: print('DUPLICATE', n); bad += 1
        seen.add(n)
        if a.get('included') or 'user-tool' in a:  # on the image already / installed per user: sizes are set by hand
            if any(name(x) not in db and name(x) not in prov for x in a.get('pacman', [])): print('MISSING', n); bad += 1
            continue
        if 'pacman' in a:
            missing = [p for p in a['pacman'] if p not in db]
            if missing: print('MISSING', n, missing); bad += 1; continue
            new = set().union(*(deps(p, set()) for p in a['pacman'])) - base
            size = sum(int(db[x]['ISIZE'][0]) for x in new)
            have = base | new
            for x in new:
                for c in db[x].get('CONFLICTS', []):
                    if c == name(c) and name(c) in have and name(c) != x: print('CONFLICT', n, x, c); bad += 1
            for b in base & db.keys():
                for c in db[b].get('CONFLICTS', []):
                    if c == name(c) and name(c) in new: print('CONFLICT', n, b, c); bad += 1
        else:
            try:
                r = urllib.request.Request('https://flathub.org/api/v2/summary/' + a['flatpak'], headers={'User-Agent': 'curl/8'})
                s = json.load(urllib.request.urlopen(r, timeout=30))
                size = a.get('measured', 0) * 10**6 or s['installed_size']  # Flathub doesn't count what an app fetches from its maker
                print(f"  {n}: runtime {s['metadata']['runtime']}")
            except Exception as e:
                print('MISSING', n, e); bad += 1; continue
        mb = max(1, round(size / 1e6)); total += mb
        print(f'{n:26}{mb:6} MB')
        line = re.search(r'^.*\{ name: "%s",.*\}$' % re.escape(n), text, re.M).group()
        text = text.replace(line, re.sub(r'(, size: \d+)? \}$', f', size: {mb} }}', line))
print(f'{len(seen)} apps, {total} MB, {bad} problems')
if '--check' not in sys.argv:
    open(CONF, 'w').write(text)
    # Settings > Apps shows the same list
    out = HERE + '/../packages/margay-system/root/usr/share/margay/apps.json'
    json.dump(yaml.safe_load(text)['groups'], open(out, 'w'), ensure_ascii=False)
sys.exit(bad > 0)
