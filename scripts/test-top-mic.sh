#!/bin/sh
# Check the top/upper built-in microphone (WCD9375 AMIC3 -> ADC2 MUX INP3 ->
# TX SWR_ADC0 -> TX DEC0 -> MultiMedia3 / hw:0,2).
# Plays a quiet 440 Hz tone through the Speaker sink and records the top mic
# directly from ALSA, then verifies the 440 Hz component.
# Run on the phone as the logged-in desktop user; does NOT stop PipeWire.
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

TMPDIR=$(mktemp -d /tmp/sweet-topmic.XXXXXX)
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

cset() { amixer -c 0 cset name="$1" "$2" >/dev/null 2>&1 || true; }
cset 'TX DEC0 MUX' 'SWR_MIC'
cset 'TX SMIC MUX0' 'ADC0'
cset 'TX_AIF1_CAP Mixer DEC0' 1
cset 'MultiMedia3 Mixer TX_CODEC_DMA_TX_3' 1
cset 'ADC1_MIXER Switch' 0
cset 'ADC1 Switch' 0
cset 'ADC2 MUX' 'INP3'
cset 'ADC2_MIXER Switch' 1
cset 'ADC2 Switch' 1
cset 'ADC2 Volume' 16

SPEAKER_SINK=alsa_output.platform-sound.HiFi__Speaker__sink
PW pactl set-sink-mute "$SPEAKER_SINK" 0 >/dev/null 2>&1 || true
PW pactl set-sink-volume "$SPEAKER_SINK" 70% >/dev/null 2>&1 || true

( timeout 6 arecord -D hw:0,2 -f S16_LE -r 48000 -c 1 -d 2 "$TMPDIR/topmic.wav" >/dev/null 2>&1 ) &
REC_PID=$!
sleep 0.8
PW pw-play --target="$SPEAKER_SINK" "$TMPDIR/tone_440.wav"
wait "$REC_PID" || true

# Restore the primary (AMIC1/ADC1) capture route.
cset 'ADC2_MIXER Switch' 0
cset 'ADC2 Switch' 0
cset 'ADC1_MIXER Switch' 1
cset 'ADC1 Switch' 1
cset 'ADC1 Volume' 16

python3 - "$TMPDIR/topmic.wav" <<'PY'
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
    print("Top microphone check FAILED: 440 Hz tone not detected", file=sys.stderr)
    sys.exit(1)
print("Top microphone check OK")
PY
