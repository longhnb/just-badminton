#!/usr/bin/env bash
# Chạy các bộ test headless và chỉ in phần cần đọc. Dùng: bash tools/gate.sh [bộ ...]  (không ghi tên = đủ 12 bộ)
cd "$(dirname "$0")/.." || exit 2
[ "$#" -gt 0 ] || set -- verify accept dive sim paths input flow cases gait reset regressions no_versions
for s in "$@"; do [ -f "tests/$s.gd" ] || { echo "Không có tests/$s.gd"; exit 2; }; done
out="$(mktemp -d)"
cp -R docs/generated "$out/generated"      # paths và cases ghi đè hai file CSV ở đây
trap 'cp "$out"/generated/* docs/generated/' EXIT
printf '%s\n' "$@" | xargs -P 4 -I{} sh -c '
  log="$2/$1.txt"
  HOME="$(mktemp -d)" godot --headless --path . --script "tests/$1.gd" > "$log" 2>&1; code=$?
  if [ "$code" -eq 0 ] && ! grep -qE "SCRIPT ERROR|Parse Error" "$log"; then touch "$2/$1.ok"; fi
  echo "exit=$code" >> "$log"' _ {} "$out"
ok=0
for s in "$@"; do
  if [ -e "$out/$s.ok" ]; then ok=$((ok + 1)); continue; fi
  echo "FAIL $s ($(tail -n 1 "$out/$s.txt"))"
  grep -E "FAIL|SCRIPT ERROR|Parse Error" "$out/$s.txt" | sort -u | head -n 12 | cut -c1-200
done
[ -e "$out/cases.txt" ] && echo "cases: $(grep -oE "[0-9]+/34" "$out/cases.txt" | tail -n 1) (phải đủ 34/34)"
echo "GATE $ok/$# PASS | log: $out"
[ "$ok" -eq "$#" ]
