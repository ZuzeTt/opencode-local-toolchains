#!/usr/bin/env bash
# Converts every pack in manifest.json from dist/<name>.zip into a deterministic
# dist/<name>.tar.zst and writes manifest-v2.json (with "format": "tar.zst").
# The legacy manifest.json (zip URLs) stays unchanged for older app versions.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
OUT="$ROOT/dist"
WORK="${TARZST_WORK:-$ROOT/.work/tarzst}"
mkdir -p "$OUT" "$WORK"
python3 - <<'PY' > /tmp/opencode-tarzst-list.txt
import json
m=json.load(open('manifest.json'))
for p in m['packs']:
    fname=p['url'].rsplit('/',1)[-1]
    print(p['id'], fname)
PY
while read -r id fname; do
  src="$OUT/$fname"
  [ -f "$src" ] || { echo "package-tarzst: missing $src" >&2; exit 1; }
  base="${fname%.zip}"
  zst="$OUT/$base.tar.zst"
  rm -rf "$WORK/src"; mkdir -p "$WORK/src"
  unzip -q "$src" -d "$WORK/src"
  tar --format=gnu --sort=name --mtime='@0' --owner=0 --group=0 --numeric-owner \
    -C "$WORK/src" -cf - . | zstd -22 --ultra -q -f -o "$zst"
  rm -rf "$WORK/src"
  printf '%s\t%s\t%s\n' "$id" "$base.tar.zst" "$(stat -c %s "$zst")"
done < /tmp/opencode-tarzst-list.txt > "$WORK/results.tsv"
python3 - <<'PY'
import json, hashlib, os
m=json.load(open('manifest.json'))
rows={}
for line in open('.work/tarzst/results.tsv'):
    id_, fname, _ = line.strip().split('\t')
    rows[id_] = fname
out=json.loads(json.dumps(m))
for p in out['packs']:
    fname=rows[p['id']]
    path=os.path.join('dist', fname)
    p['format']='tar.zst'
    p['url']='https://github.com/ZuzeTt/opencode-local-toolchains/releases/download/packs-v2/'+fname
    p['size']=os.path.getsize(path)
    p['sha256']=hashlib.sha256(open(path,'rb').read()).hexdigest()
open('manifest-v2.json','w').write(json.dumps(out, indent=2, ensure_ascii=False)+"\n")
print('wrote manifest-v2.json:', len(out['packs']), 'packs')
PY
rm -f /tmp/opencode-tarzst-list.txt
