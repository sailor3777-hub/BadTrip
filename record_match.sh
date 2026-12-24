#!/bin/bash
# Записать матч на видео: bash record_match.sh [секунд] [врагов] [номер случайности] [dm]. Результат в папке video.
cd "$(dirname "$0")"; mkdir -p video; N="video/match_$(date +%Y-%m-%d_%H-%M-%S)_${3:-7}"
./engine/Godot_v4.8-stable_win64_console.exe --path game --windowed --resolution 1280x720 --disable-vsync --write-movie "$PWD/$N.avi" --fixed-fps 30 \
	res://tests/match.tscn -- "${1:-60}" "${2:-4}" "${3:-7}" $4 2>&1 | grep -E "счёт|убито|жил|ERROR|gd:|real-time"
ffmpeg -loglevel error -y -i "$N.avi" -c:v libx264 -crf 27 -preset fast -pix_fmt yuv420p -c:a aac "$N.mp4" && rm "$N.avi"
ls -la "$N.mp4"
