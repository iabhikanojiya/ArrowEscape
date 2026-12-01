#!/bin/sh
# One command rebuilds the whole ad: voice → score → events → mix → subtitles → picture → master.
set -e
LIB=${LIB:-/Users/abhi/lemo-opuscar}
export LIB
HERE=$(cd "$(dirname "$0")" && pwd)
[ -f "$LIB/core/render/video.mjs" ] || { echo "set LIB to the Lemo-Opuscar library folder"; exit 1; }
PY="$LIB/.venv/bin/python"
"$PY" "$LIB/core/audio/sampler.py" --need "$HERE/audio/score.py"
mkdir -p "$HERE/out"
node "$HERE/tools/dump_timeline.mjs"
cd "$LIB"
"$PY" core/tts/tts.py "$HERE/audio/lines_raw.json" "$HERE/audio/raw"
"$PY" "$HERE/audio/trim.py"
"$PY" core/tts/asr_check.py "$HERE/audio/lines.json" "$HERE/audio/vo" --lang en
"$PY" "$HERE/audio/score.py"
node core/render/events.mjs "$HERE" --size 1080x1920
"$PY" "$HERE/audio/mix.py"
"$PY" "$HERE/tools/subs.py"
node core/render/video.mjs "$HERE" --size 1080x1920 --fps 24 --workers 4 --out "$HERE/out/video.mp4"
sh core/render/mux.sh "$HERE/out/video.mp4" "$HERE/out/mix.wav" "$HERE/arrow-escape-ad.mp4" 24 0
node core/render/still.mjs "$HERE" 19.5 --size 1080x1920 --out "$HERE/out/poster"
cp "$HERE/out/poster/t_19.5.jpg" "$HERE/poster.jpg"
echo "done → $HERE/arrow-escape-ad.mp4"
