#!/bin/bash
# Runs the audit harnesses and keeps their raw output as .txt files. Every process gets a new throwaway
# HOME, so the player's saved settings and logs are never touched.
#   tests/audit/run.sh <out dir> [fps] [anim] [wasd] [focus]        (default: fps anim wasd)
#   BEFORE=<path to a checkout to compare with; e3b6416 and older hold two modes and do not compare> tests/audit/run.sh <out dir> anim
#     copies common.gd and anim.gd into that checkout's tests/audit/ and measures it too.
# focus opens real windows and brings Finder to the front.
cd "$(dirname "$0")/../.." || exit 1
[ -n "$1" ] || { echo "usage: $0 <out dir> [fps anim wasd focus]"; exit 2; }
out="$1"; shift
what="${*:-fps anim wasd}"
mkdir -p "$out"
status=0

g() {   # g <log file> <godot arguments...>
	local log="$1" home; shift
	home="$(mktemp -d "${TMPDIR:-/tmp}/jb-audit.XXXXXX")"
	HOME="$home" godot "$@" >> "$log" 2>&1 || status=1
	if grep -qE 'SCRIPT ERROR|Parse Error' "$log"; then echo "script error in $log"; status=1; fi
}

for w in $what; do
	mkdir -p "$out/$w"
	case "$w" in
	fps)
		for fps in 30 60 120 144; do
			: > "$out/fps/$fps.txt"
			g "$out/fps/$fps.txt" --headless --fixed-fps $fps --path . --script tests/audit/fps.gd -- --fps=$fps
		done
		grep -h '^FPS' "$out"/fps/*.txt ;;
	anim)
		trees="after:."
		if [ -n "$BEFORE" ]; then
			mkdir -p "$BEFORE/tests/audit" && cp tests/audit/common.gd tests/audit/anim.gd "$BEFORE/tests/audit/"
			trees="before:$BEFORE after:."
		fi
		for t in $trees; do
			name="${t%%:*}"; dir="${t#*:}"
			: > "$out/anim/$name-constant.txt"
			g "$out/anim/$name-constant.txt" --headless --path "$dir" --script tests/audit/anim.gd -- --part=constant
			for fps in 60 120; do
				: > "$out/anim/$name-match-$fps.txt"
				g "$out/anim/$name-match-$fps.txt" --headless --fixed-fps $fps --path "$dir" --script tests/audit/anim.gd -- --part=match --fps=$fps
			done
		done
		grep -c '^ANIM' "$out"/anim/*.txt ;;
	wasd)
		: > "$out/wasd/wasd.txt"
		g "$out/wasd/wasd.txt" --headless --fixed-fps 60 --path . --script tests/audit/wasd.gd
		grep -h '^WASD' "$out"/wasd/*.txt ;;
	focus)
		# a window does not always get focus: up to three tries, an INVALID run is never a result
		before_status=$status
		for try in 1 2 3; do
			status=$before_status
			: > "$out/focus/focus.txt"
			g "$out/focus/focus.txt" --path . --script tests/audit/focus.gd
			grep -q 'focus_was_lost=true' "$out/focus/focus.txt" && break
			sleep 2
		done
		grep -h '^FOCUS' "$out"/focus/*.txt ;;
	*) echo "unknown harness: $w"; status=2 ;;
	esac
done
exit $status
