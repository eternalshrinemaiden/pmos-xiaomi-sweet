#!/bin/sh
# Standard 4-tone audio check (ALSA 440 -> ALSA 880 -> PipeWire-Pulse 880 -> PipeWire-Pulse 440).
# Run on the phone as the logged-in desktop user; does NOT stop PipeWire services.
set -eu

# Determine which user owns the active graphical session (phoc may run as a
# greeter user when nobody is logged in to the desktop).
PHOC_PID=$(pgrep -x phoc | head -1 || true)
if [ -n "$PHOC_PID" ]; then
    DESK_UID=$(stat -c %u "/proc/$PHOC_PID" 2>/dev/null || echo "$(id -u)")
else
    DESK_UID=$(id -u)
fi
DESK_USER=$(awk -F: -v u="$DESK_UID" '$3==u {print $1}' /etc/passwd)
if [ "$DESK_UID" = "$(id -u)" ]; then
    PW() { env XDG_RUNTIME_DIR="/run/user/$DESK_UID" "$@"; }
else
    # May prompt for the sudo password when run interactively (or use
    # SUDO_ASKPASS with sudo -A for non-interactive runs).
    SUDO="sudo"
    [ -n "${SUDO_ASKPASS:-}" ] && SUDO="sudo -A"
    PW() { $SUDO -u "$DESK_USER" env XDG_RUNTIME_DIR="/run/user/$DESK_UID" "$@"; }
fi

TMPDIR=$(mktemp -d /tmp/sweet-tone.XXXXXX)
chmod 755 "$TMPDIR"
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
chmod 644 "$TMPDIR"/*.wav

amixer -c 0 cset name='Speaker PCM Playback Volume' 340 >/dev/null 2>&1 || true
amixer -c 0 cset name='Speaker2 PCM Playback Volume' 340 >/dev/null 2>&1 || true
amixer -c 0 cset name='PRI_MI2S_RX Audio Mixer MultiMedia1' 1 >/dev/null 2>&1 || true
PW pactl set-sink-mute @DEFAULT_SINK@ 0 >/dev/null 2>&1 || true
PW pactl set-sink-volume @DEFAULT_SINK@ 70% >/dev/null 2>&1 || true

# Let WirePlumber suspend the idle sink so the direct ALSA device is free.
i=0
while [ "$(cat /proc/asound/card0/pcm0p/sub0/status 2>/dev/null)" != "closed" ] && [ $i -lt 30 ]; do
    i=$((i+1))
    sleep 1
done

echo "1/4: ALSA 440 Hz"
aplay -D hw:0,0 "$TMPDIR/tone_440.wav"
sleep 1

echo "2/4: ALSA 880 Hz"
aplay -D hw:0,0 "$TMPDIR/tone_880.wav"
sleep 1

echo "3/4: PipeWire-Pulse 880 Hz"
PW paplay "$TMPDIR/tone_880.wav"
sleep 1

echo "4/4: PipeWire-Pulse 440 Hz"
PW paplay "$TMPDIR/tone_440.wav"
echo "Done"
