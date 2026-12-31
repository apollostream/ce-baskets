#!/usr/bin/env bash
# Draw every frame and join picture, sound and captions into out/compared-with-whom.mp4.
# Needs: PY (a Python with playwright), ffmpeg, and the repository served: python3 -m http.server 7795 --bind 127.0.0.1
# Finished parts are kept, so a stopped build carries on. Use a new PARTS folder after changing the picture.
set -euo pipefail; cd "$(dirname "$0")"; JOBS=${JOBS:-5}; PARTS=${PARTS:-out/parts}; N=${N:-30}; mkdir -p "$PARTS"
D=$(python3 -c "import json; print(json.load(open('out/timing.json'))['duration'])"); TOTAL=$(python3 -c "print(int($D * 30))"); STEP=$(( (TOTAL + N - 1) / N ))
for ((i = 0; i < N; i++)); do a=$((i * STEP)); z=$((a + STEP)); ((z > TOTAL)) && z=$TOTAL; ((a >= TOTAL)) && break; f=$(printf "%s/p%02d.mkv" "$PARTS" $i); [ -f "$f" ] || echo "$a $z $f"; done | xargs -r -P "$JOBS" -L 1 bash -c '"$PY" render.py part "$0" "$1" "$2" 30 1'
(cd "$PARTS"; for f in p*.mkv; do case $f in *.part.mkv) ;; *) echo "file '$f'";; esac; done > list.txt)
ffmpeg -y -loglevel error -f concat -safe 0 -i "$PARTS/list.txt" -i out/mix.wav -i compared-with-whom.srt -map 0:v -map 1:a -map 2:s \
  -c:v libx264 -preset medium -crf 18 -pix_fmt yuv420p -color_primaries bt709 -color_trc bt709 -colorspace bt709 -c:a aac -b:a 256k -c:s mov_text -metadata:s:s:0 language=eng -metadata title="Compared with whom?" -movflags +faststart out/compared-with-whom.mp4
ffprobe -v error -show_entries format=duration,size -show_entries stream=codec_name,width,height,nb_frames -of compact out/compared-with-whom.mp4
[ "$(ffprobe -v error -select_streams v -count_packets -show_entries stream=nb_read_packets -of csv=p=0 out/compared-with-whom.mp4 | tr -d ,)" = "$TOTAL" ] || { echo "WRONG NUMBER OF FRAMES, expected $TOTAL"; exit 1; }
