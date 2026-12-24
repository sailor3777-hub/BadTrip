#!/bin/bash
# Все проверки движения и оружия разом: bash run_tests.sh [папка для логов]
cd "$(dirname "$0")"; G=./engine/Godot_v4.8-stable_win64_console.exe; D="${1:-$(mktemp -d)}"
for c in $(grep -o '^func case_[a-z_]*' game/tests/movement_test.gd | sed 's/func case_//'); do
	(timeout 60 $G --headless --fixed-fps 120 --path game res://tests/movement_test.tscn -- $c > "$D/$c.log" 2>&1; code=$? # 124: завис
	grep -hE '^(PASS|FAIL)|  FAIL|SCRIPT ERROR|Parse Error|at: .*gd:' "$D/$c.log" | head -6 || true
	grep -qE '^PASS' "$D/$c.log" || echo "НЕ ПРОШЛО: $c, код $code") &
done; wait
