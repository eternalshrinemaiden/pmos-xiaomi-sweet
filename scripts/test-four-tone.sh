#!/bin/sh
# Standard 4-tone audio check (ALSA 440 -> ALSA 880 -> PipeWire-Pulse 880 -> PipeWire-Pulse 440).
# Run on the phone as the logged-in desktop user; does NOT stop PipeWire services.
set -eu

export XDG_RUNTIME_DIR=${XDG_RUNTIME_DIR:-/run/user/$(id -u)}

TMPDIR=$(mktemp -d /tmp/sweet-tone.XXXXXX)
trap 'rm -rf "$TMPDIR"' EXIT

make_tone() {
    file=$1
    freq=$2
    python3 - "$file" "$freq" <<'PY'
import math, struct, sys, wave
path, freq = sys.argv[1], int(sys.argv[2])
sr = 48000
dur = 2.0
n = int(sr * dur)
with wave.open(path, 'wb') as w:
    w.setnchannels(2)
    w.setsampwidth(2)
    w.setframerate(sr)
    for i in range(n):
        v = int(0.08 * 32767 * math.sin(2 * math.pi * freq * i / sr))
        w.writeframes(struct.pack('<hh', v, v))
PY
}

make_tone "$TMPDIR/tone_440.wav" 440
make_tone "$TMPDIR/tone_880.wav" 880

amixer -c 0 cset name='Speaker PCM Playback Volume' 340 >/dev/null 2>&1 || true
amixer -c 0 cset name='Speaker2 PCM Playback Volume' 340 >/dev/null 2>&1 || true
amixer -c 0 cset name='PRI_MI2S_RX Audio Mixer MultiMedia1' 1 >/dev/null 2>&1 || true
pactl set-sink-mute @DEFAULT_SINK@ 0 >/dev/null 2>&1 || true
pactl set-sink-volume @DEFAULT_SINK@ 70% >/dev/null 2>&1 || true

# Let WirePlumber suspend the idle sink so the direct ALSA device is free.
sleep 6

echo "1/4: ALSA 440 Hz"
aplay -D hw:0,0 "$TMPDIR/tone_440.wav"
sleep 1

echo "2/4: ALSA 880 Hz"
aplay -D hw:0,0 "$TMPDIR/tone_880.wav"
sleep 1

echo "3/4: PipeWire-Pulse 880 Hz"
paplay "$TMPDIR/tone_880.wav"
sleep 1

echo "4/4: PipeWire-Pulse 440 Hz"
paplay "$TMPDIR/tone_440.wav"
echo "Done"
