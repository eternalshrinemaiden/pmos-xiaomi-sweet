#!/bin/sh
# Standard microphone check: play 440 Hz through the speaker and record it via
# PipeWire (UCM Mic device / Built-in Microphone), then verify the 440 Hz
# component. Run on the phone as the logged-in desktop user; does NOT stop
# PipeWire services.
set -eu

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
    SUDO="sudo"
    [ -n "${SUDO_ASKPASS:-}" ] && SUDO="sudo -A"
    PW() { $SUDO -u "$DESK_USER" env XDG_RUNTIME_DIR="/run/user/$DESK_UID" "$@"; }
fi

TMPDIR=$(mktemp -d /tmp/sweet-mic.XXXXXX)
chmod 777 "$TMPDIR"
trap 'rm -rf "$TMPDIR"' EXIT

python3 - "$TMPDIR/tone_440.wav" <<'PY'
import math, struct, sys, wave
path = sys.argv[1]
sr = 48000
n = int(sr * 2.0)
with wave.open(path, 'wb') as w:
    w.setnchannels(2)
    w.setsampwidth(2)
    w.setframerate(sr)
    for i in range(n):
        v = int(0.01 * 32767 * math.sin(2 * math.pi * 440 * i / sr))
        w.writeframes(struct.pack('<hh', v, v))
PY
chmod 644 "$TMPDIR/tone_440.wav"

i=0
while ! PW pactl list sources short 2>/dev/null | grep -qE 'HiFi__(Mic|Headset_Mic)__source|Built-in Microphone|Headset Microphone'; do
    i=$((i+1))
    if [ $i -ge 20 ]; then
        echo "PipeWire microphone source not found; check UCM/logs" >&2
        PW pactl list sources short >&2 || true
        exit 1
    fi
    sleep 1
done
echo "PipeWire default source: $(PW pactl get-default-source 2>/dev/null || true)"

PW pactl set-default-source @DEFAULT_SOURCE@ >/dev/null 2>&1 || true
PW pactl set-source-mute @DEFAULT_SOURCE@ 0 >/dev/null 2>&1 || true
PW pactl set-source-volume @DEFAULT_SOURCE@ 100% >/dev/null 2>&1 || true
SPEAKER_SINK=alsa_output.platform-sound.HiFi__Speaker__sink
PW pactl set-sink-mute "$SPEAKER_SINK" 0 >/dev/null 2>&1 || true
PW pactl set-sink-volume "$SPEAKER_SINK" 70% >/dev/null 2>&1 || true

( PW timeout 6 pw-record --rate 48000 --channels 1 --format s16 "$TMPDIR/mic.wav" >/dev/null 2>&1 ) &
REC_PID=$!
sleep 0.8
PW pw-play --target="$SPEAKER_SINK" "$TMPDIR/tone_440.wav"
wait "$REC_PID" || true

python3 - "$TMPDIR/mic.wav" <<'PY'
import math, struct, sys, wave
path = sys.argv[1]
w = wave.open(path)
sr = w.getframerate()
data = w.readframes(w.getnframes())
w.close()
vals = struct.unpack('<%dh' % (len(data) // 2), data)
if not vals:
    print("No samples recorded", file=sys.stderr)
    sys.exit(1)
def rms(seg):
    return math.sqrt(sum(x * x for x in seg) / len(seg)) if seg else 0.0
def goertzel(seg, freq, sr):
    k = 2 * math.cos(2 * math.pi * freq / sr)
    s0 = s1 = s2 = 0.0
    for x in seg:
        s0 = x + k * s1 - s2
        s2 = s1
        s1 = s0
    return math.sqrt(max(s1 * s1 + s2 * s2 - k * s1 * s2, 0.0)) / len(seg)
best440 = 0.0
best_rms = 0.0
for i in range(0, len(vals), 12000):
    seg = vals[i:i + 12000]
    g = goertzel(seg, 440.0, sr)
    r = rms(seg)
    best440 = max(best440, g)
    best_rms = max(best_rms, r)
    print(f"{i/sr:4.2f}s rms={r:7.1f} 440Hz={g:7.1f}")
print(f"Peak component: 440Hz={best440:.1f}, rms={best_rms:.1f}")
if best440 < 10.0:
    print("Microphone check FAILED: 440 Hz tone not detected", file=sys.stderr)
    sys.exit(1)
print("Microphone check OK")
PY
