#!/bin/bash
# Проверка сетевой игры: три сервера и десять игроков без людей, около 50 секунд. bash run_net_tests.sh [папка для логов]
cd "$(dirname "$0")"; G=./engine/Godot_v4.8-stable_win64_console.exe; D="${1:-$(mktemp -d)}"; rm -f "$D"/*.net.log
# Быстрый выходит раньше остальных: в его итоге должны быть все.
srv() { n=$1; shift; timeout 70 $G --headless --path game res://server/server.tscn -- start "$@" > "$D/server_$n.net.log" 2>&1 & }
bot() { n=$1; shift; timeout 60 $G --headless --path game res://tests/net_client.tscn -- "$@" > "$D/$n.net.log" 2>&1 & }
srv full players=4 port=9891 quit=34; srv sniper players=4 frags=1 weapons=128 port=9892 quit=45; srv bad players=4 port=9893 quit=24
sleep 4
bot quick БЫСТРЫЙ 127.0.0.1:9891 17 fight 0 77; bot far ДАЛЬНИЙ 127.0.0.1:9891 20 fight 100 1
bot web ВЕБ ws://127.0.0.1:9891 20 idle; bot web2 ВЕБ ws://localhost:9891 20 fight
bot sniper СНАЙПЕР 127.0.0.1:9892 36 fight
bot lost СВЯЗЬ 127.0.0.1:9893 50 idle; bot old СТАРЫЙ 127.0.0.1:9893 5 old
bot cheat ЖУЛИК 127.0.0.1:9893 14 cheat; bot junk МУСОР 127.0.0.1:9893 14 junk
sleep 7; bot extra ЛИШНИЙ 127.0.0.1:9891 5 idle
wait
ok() { if grep -qE "$2" "$D/$1.net.log"; then echo "PASS $3"; else echo "FAIL $3   ($D/$1.net.log)"; fi; }
ok extra "ОТКАЗ: СЕРВЕР ПОЛОН" "лишнему отказано"
ok quick "hits\": [1-9]" "попадания считаются"
ok far "ИТОГ пинг 1[0-9][0-9].*hits\": [1-9]" "попадания при задержке 100 мс"
ok sniper "optimus\": [1-9]" "оптимусы видны по сети"
ok sniper "spetsnaz\": [1-9]" "спецназовцы видны по сети"
ok web "moved\": [1-9][0-9]" "WebSocket: чужие движутся"
ok web2 "hits\": [1-9]" "WebSocket: попадания считаются"
ok lost "ВЫШЕЛ В МЕНЮ: ." "сервер пропал: игра вернулась в меню"
ok old "ОТКАЗ: ВЕРСИИ ИГРЫ И СЕРВЕРА РАЗНЫЕ" "другой версии отказано"
ok quick "ДАЛЬНИЙ\": 1" "выбранный персонаж виден другому игроку"
ok far "БЫСТРЫЙ\": 0" "неизвестный персонаж становится стрелком"
ok quick "ВЕБ\*.*ВЕБ 2\*|ВЕБ 2\*.*ВЕБ\*" "одинаковые имена, люди видят друг друга"
ok quick "back\": 0" "честного игрока назад не возвращает"
ok server_full "вышел, вместо него бот" "на место ушедшего встаёт бот"
ok sniper "ствол sniper, разрешено 128" "оружие ограничено"
ok sniper "overs\": [1-9].*new\": [1-9]" "матч кончается и начинается новый"
ok cheat "back\": [1-9]" "телепорт сквозь карту возвращается"
ok server_bad "МУСОР шлёт непонятное, отключён" "мусор отключают"
ok server_bad "ЖУЛИК вышел" "сервер пережил мусор"
for f in "$D"/*.net.log; do case $f in *server_bad*) ;; *) grep -HE -A2 "SCRIPT ERROR|Parse Error" "$f" | head -6 ;; esac; done
grep -hE "SCRIPT ERROR" -A2 "$D/server_bad.net.log" | head -6
