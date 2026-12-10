#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
fail=0
while IFS= read -r -d '' f; do
  if bash -n "$f"; then printf 'PASS syntax: %s\n' "${f#./}"; else printf 'FAIL syntax: %s\n' "${f#./}"; fail=1; fi
done < <(find . -type f -name '*.sh' -print0)
(( fail == 0 )) || exit 1

mkdir -p data logs
bash collector/collector.sh --once
bash brain/brain.sh --once
bash sleep/sleep.sh --once
bash guard/guard.sh --once
bash face/render_dashboard.sh
for f in data/current.env data/history.csv data/prediction.env data/sleep.env data/guard.env web/index.html; do
  [[ -s "$f" ]] || { echo "FAIL missing/empty output: $f"; exit 1; }
  echo "PASS output: $f"
done
for key in cpu ram disk_free gpu_name gpu_vendor gpu_util gpu_temperature gpu_memory_used gpu_memory_total mood; do
  grep -q "^${key}=" data/current.env || { echo "FAIL missing field: $key"; exit 1; }
done
grep -q '^epoch,timestamp,cpu,ram,disk_free,load,processes,temperature,gpu_vendor,gpu_util$' data/history.csv
grep -q 'SysPet.*System Companion' web/index.html
grep -q 'assets/syspet-cat.png' web/index.html
if grep -qi '<script' web/index.html; then echo 'FAIL: browser JavaScript found.'; exit 1; fi
# The project runtime is Bash-only: no non-shell source files or Python/JS/web runtimes.
if find . -type f \( -name '*.py' -o -name '*.pyc' -o -name '*.js' \) | grep -q .; then
  echo "FAIL: forbidden runtime/source file found."; exit 1
fi
if grep -RniE 'python(3)?|node(js)?|php|docker|javascript' --include='*.sh' --exclude='test.sh' .; then
  echo "FAIL: non-Bash runtime reference found in shell scripts."; exit 1
fi
echo "PASS: Bash syntax, module smoke tests, Firefox HTML generation, snapshot/history schemas, and no-JavaScript audit."
