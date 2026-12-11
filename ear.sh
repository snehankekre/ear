#!/bin/sh
# ear: keep the last 3 hours of microphone audio; transcribe only what you ask for.
#   ear.sh on | off | status
#   ear.sh <minutes> [name] [lang]   save + transcribe the last N minutes to $EAR_DIR/saved
#   ear.sh peek <minutes> [lang]     print a transcript of the last N minutes, save nothing
# `off` stops recording and deletes the buffer.
set -eu
PATH=/opt/homebrew/bin:$PATH # ffmpeg/whisper-cli from Homebrew even when the caller has no login PATH
EAR_DIR=${EAR_DIR:-$HOME/.ear}
DIR=$EAR_DIR/buffer SAVE=$EAR_DIR/saved PID=$EAR_DIR/buffer/ffmpeg.pid
WRAP=36 # 36 x 5 min = 3 h; ffmpeg overwrites the oldest chunk itself
MODEL=${EAR_MODEL:-$HOME/.cache/whisper-cpp/ggml-large-v3-turbo.bin}
VAD=${EAR_VAD:-$HOME/.cache/whisper-cpp/ggml-silero-v5.1.2.bin}
mkdir -p "$DIR" "$SAVE"
running() { [ -f "$PID" ] && kill -0 "$(cat "$PID")" 2>/dev/null; }
peek=
[ "${1:-}" = peek ] && { peek=1; shift; }

case "${1:-status}" in
on)
  running && { echo "ear: already on"; exit 0; }
  rm -f "$DIR"/chunk*.opus "$DIR"/peek*
  nohup ffmpeg -nostdin -loglevel error -f avfoundation -i ":default" -ac 1 -ar 16000 \
    -c:a libopus -b:a 16k -f segment -segment_time 300 -segment_wrap $WRAP -reset_timestamps 1 \
    -segment_format_options flush_packets=1:page_duration=200000 "$DIR/chunk%02d.opus" >"$DIR/ffmpeg.log" 2>&1 &
  echo $! >"$PID"
  sleep 3
  running && echo "ear: on (default input, keeps last 3 h)" || { echo "ear: failed to start"; cat "$DIR/ffmpeg.log"; exit 1; }
  ;;
off)
  running && kill "$(cat "$PID")"
  rm -f "$PID" "$DIR"/chunk*.opus "$DIR"/peek*
  echo "ear: off, buffer deleted"
  ;;
status)
  if running; then
    n=$(ls "$DIR"/chunk*.opus 2>/dev/null | wc -l | tr -d ' ')
    echo "ear: on since $(ps -o lstart= -p "$(cat "$PID")" | xargs), $n chunk(s) of 5 min buffered"
  else echo "ear: off"; fi
  ;;
*[!0-9]*) echo "usage: ear.sh on|off|status|<minutes> [name] [lang]|peek <minutes> [lang]"; exit 2 ;;
*)
  min=$1
  ls "$DIR"/chunk*.opus >/dev/null 2>&1 || { echo "ear: buffer empty"; exit 1; }
  if [ -n "$peek" ]; then
    out=$DIR/peek lang=${2:-auto}
  else
    lang=${3:-auto} out="$SAVE/$(date +%F)-${2:-ear}"
    [ -e "$out.opus" ] && out="$out-$(date +%H%M)"
  fi
  tmp=$(mktemp -d)
  # Oldest first by mtime (names stop sorting once the counter wraps); the live chunk is included.
  ls -tr "$DIR"/chunk*.opus | tail -n $((min / 5 + 2)) | sed "s|^|file '|; s|\$|'|" >"$tmp/list"
  ffmpeg -nostdin -loglevel error -f concat -safe 0 -i "$tmp/list" -ar 16000 -ac 1 "$tmp/all.wav"
  ffmpeg -nostdin -loglevel error -sseof -$((min * 60)) -i "$tmp/all.wav" "$tmp/cut.wav"
  [ -n "$peek" ] || ffmpeg -nostdin -loglevel error -i "$tmp/cut.wav" -c:a libopus -b:a 16k "$out.opus"
  # Lift quiet, far-off voices before transcribing (7 Dec test: 178 -> 298 words on the same 10 min); the saved audio stays raw.
  ffmpeg -nostdin -loglevel error -i "$tmp/cut.wav" -af "highpass=f=80,afftdn=nf=-25,dynaudnorm=f=150:g=15:p=0.9:m=20" "$tmp/boost.wav"
  whisper-cli -m "$MODEL" --vad -vm "$VAD" -l "$lang" -otxt -of "$out-transcript" -f "$tmp/boost.wav" >/dev/null 2>&1
  # The boost makes whisper loop on near-silence ("I'm going to go for it." x152 on 7 Dec): drop runs of 3+ identical lines
  awk '{if($0==p){n++}else{if(n>0&&n<3)print p;p=$0;n=1}} END{if(n>0&&n<3)print p}' "$out-transcript.txt" >"$tmp/t" && mv "$tmp/t" "$out-transcript.txt"
  rm -rf "$tmp"
  [ -n "$peek" ] && cat "$out-transcript.txt" || echo "ear: saved $out.opus and $out-transcript.txt"
  ;;
esac
