#!/bin/bash
# Diagnostic play session: runs the game from source (a debug build, so every log entry carries a stack
# trace) and writes the match-reset evidence into build/diagnostics/. Nothing is sent anywhere.
#   tools/diagnostic-play.command              play
#   tools/diagnostic-play.command --practice   play, with the confirmed result shown under the keys
# Double-clicking the file in Finder starts the game.
cd "$(dirname "$0")/.." || exit 1
godot_bin="${GODOT:-godot}"
command -v "$godot_bin" >/dev/null || { echo "godot not found: brew install --cask godot"; exit 1; }
mkdir -p build/diagnostics
log="$PWD/build/diagnostics/match-reset-$(date +%Y%m%d-%H%M%S).jsonl"
echo "Evidence log: $log"
MATCH_RESET_LOG="$log" "$godot_bin" ${GODOT_ARGS:-} --path . -- "$@"
echo
echo "Log entries by reason (ready, ready_menu, play_button, key_R, scene_exit are expected when you did those):"
grep -o '"reset_reason":"[^"]*"' "$log" 2>/dev/null | cut -d'"' -f4 | sort | uniq -c
echo
echo "If the score went back to 0-0 although you did not restart, keep this file: $log"
