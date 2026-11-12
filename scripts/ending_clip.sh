#!/usr/bin/env bash
# The rescue, played to its end (Sam's check, 11-11: "choosing either hero and finishing the rescue"). Javier & Claude.
# Writes a test save (never the real one) at level 10 with the hero chosen, then the robot plays level 10 from it on the
# seed given, and the game runs on through the story to the ending, recorded: a clip, a sheet of the fight, and a sheet
# of the story pages. Fenced (capped.sh) and timed like every Godot run.
# Usage: scripts/ending_clip.sh OUT_DIR man|woman [seed]   (writes OUT_DIR/ending-<hero>.mp4, .png, -story.png, .txt)
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$1"
HERO="$2"
SEED="${3:-3}"
TMP="$ROOT/scratch/ending-clip.$$"
mkdir -p "$TMP" "$OUT"
SAVE="$TMP/save.json"
echo "{\"hero\": \"$HERO\", \"level\": 9, \"cat\": false, \"mode\": \"normal\", \"helper\": false, \"total\": 0, \"marked\": false}" > "$SAVE"
timeout 900 "$ROOT/scripts/capped.sh" godot --path "$ROOT/game" --write-movie "$TMP/run.avi" --fixed-fps 60 \
  --resolution 960x540 -- --save "$SAVE" --bot --seed "$SEED" 2>&1 | grep -v '^Godot Engine' > "$OUT/ending-$HERO.txt"
if grep -q 'SCRIPT ERROR' "$OUT/ending-$HERO.txt"; then cat "$OUT/ending-$HERO.txt"; echo "FAILED script error"; exit 1; fi
grep -q '^ENDING DONE' "$OUT/ending-$HERO.txt" || { tail -5 "$OUT/ending-$HERO.txt"; echo "FAILED the story never reached its end (the run: $(grep '^LEVEL ' "$OUT/ending-$HERO.txt" | tail -1))"; exit 1; }
ffmpeg -loglevel error -y -i "$TMP/run.avi" -c:v libx264 -crf 28 -pix_fmt yuv420p "$OUT/ending-$HERO.mp4"
ffmpeg -loglevel error -y -i "$TMP/run.avi" -vf "select='not(mod(n\,300))',scale=384:-1,tile=6x6:padding=3:color=black" \
  -frames:v 1 "$OUT/ending-$HERO.png"
# the story pages after the win: from the last 1/4 of the run, a frame every 2 s
N=$(ffprobe -v error -count_frames -select_streams v:0 -show_entries stream=nb_read_frames -of csv=p=0 "$TMP/run.avi")
WIN=$(grep -oE '^LEVEL WON at tick [0-9]+' "$OUT/ending-$HERO.txt" | grep -oE '[0-9]+$')
FROM=$(( WIN > 120 ? WIN - 120 : 0 ))
ffmpeg -loglevel error -y -i "$TMP/run.avi" -vf "select='gte(n\,$FROM)*not(mod(n-$FROM\,120))',scale=480:-1,tile=4x6:padding=3:color=black" \
  -frames:v 1 "$OUT/ending-$HERO-story.png"
rm -rf "$TMP"
echo "OK the rescue played through as the $HERO (seed $SEED): $OUT/ending-$HERO.mp4, .png, -story.png"
