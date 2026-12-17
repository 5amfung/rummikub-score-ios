#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
work=$(mktemp -d)
swift -module-cache-path "$work/cache" render.swift "$work"

# An original eight-bar mallet phrase under the screen recording.
python3 - "$work/music.wav" <<'PY'
import math, sys, wave
from array import array

rate = 48000
mix = [0.] * (rate * 21 * 2)
def note(beat, midi, gain, pan):
    start = round(beat * 0.625 * rate)
    omega = 2 * math.pi * 440 * 2 ** ((midi - 69) / 12)
    for i in range(min(rate * 2, len(mix) // 2 - start)):
        t = i / rate
        phase = omega * t
        sample = gain * min(1, t * 140) * math.exp(-4.2*t) * (
            math.sin(phase) + 0.24 * math.sin(2*phase) + 0.18 * math.exp(-12*t) * math.sin(4.03*phase))
        mix[2*(start+i)] += sample * (1-pan)
        mix[2*(start+i)+1] += sample * (1+pan)

for bar, (bass, low, high, tune) in enumerate([
    (48, 64, 67, [76, 79, 81]), (45, 60, 64, [79, 76, 72]),
    (41, 60, 65, [69, 72, 76]), (43, 59, 62, [74, 71, 67]),
    (48, 64, 67, [76, 79, 84]), (45, 60, 64, [83, 81, 76]),
    (43, 59, 65, [74, 77, 71]), (48, 64, 67, [72, 79, 84])
]):
    b = 4 * bar
    note(b, bass, .21, 0)
    note(b+2, bass+7, .13, 0)
    for offset in (.5, 2.5):
        note(b+offset, low, .085, -.36)
        note(b+offset+.04, high, .08, .36)
    for offset, pitch in zip([0, 1.5, 3], tune):
        note(b+offset, pitch, .09, .12)
with wave.open(sys.argv[1], 'wb') as track:
    track.setparams((2, 2, rate, 0, 'NONE', ''))
    track.writeframes(array('h', (round(x*32767) for x in mix)).tobytes())
PY

render_preview() {
    local round=$1 finish=$2 output=$3 scenes=$4 frame=$5 keypad=$6
    ffmpeg -hide_banner -loglevel error -y -i "$round" -i "$work/music.wav" \
        -i "$work/caption-0.png" -i "$work/caption-1.png" -i "$work/caption-2.png" \
        -i "$work/caption-3.png" -i "$work/caption-4.png" -i "$work/caption-5.png" \
        -i "$finish" \
        -filter_complex "
        $scenes
        [footage]$frame,setsar=1[base];
        [base][2:v]overlay=(W-w)/2:0[a];
        [a][3:v]overlay=(W-w)/2:0:enable='gte(t,$keypad)'[b];
        [b][4:v]overlay=(W-w)/2:0:enable='gte(t,8)'[c];
        [c][5:v]overlay=(W-w)/2:0:enable='gte(t,10.85)'[d];
        [d][6:v]overlay=(W-w)/2:0:enable='gte(t,13)'[e];
        [e][7:v]overlay=(W-w)/2:0:enable='gte(t,17)'[video]" \
        -map '[video]' -map 1:a -t 20.5 -af 'afade=t=out:st=19.5:d=1' \
        -c:v libx264 -profile:v high -level:v 4.0 -pix_fmt yuv420p -preset medium \
        -b:v 10500k -minrate 10500k -maxrate 10500k -bufsize 10500k -x264-params 'nal-hrd=cbr' \
        -c:a aac -ac 2 -ar 48000 -b:a 256k -movflags +faststart "$output"
}

render_preview source/round.mp4 source/game-history.mp4 en-US/preview.mp4 \
    '[0:v]fps=30[round];
     [8:v]fps=30,trim=start_frame=43,setpts=PTS-STARTPTS+13/TB,crop=iw:ih-192:0:192[history];
     [round][history]overlay=0:192:enable=gte(t\,13)[footage];' \
    'scale=776:1688:flags=lanczos,pad=886:1920:54:212:color=0x07554F' 5.4

render_preview source/iPad/round.mp4 source/iPad/finish.mp4 en-US/iPad/preview.mp4 \
    '[0:v]fps=30,trim=end=10.5[round];
     [8:v]fps=30,split[save][games];
     [save]trim=start=0.9:end=3.4,setpts=PTS-STARTPTS[totals];
     [games]trim=start=5.95,setpts=PTS-STARTPTS[history];
     [round][totals][history]concat=n=3:v=1:a=0[footage];' \
    'scale=1038:1384:flags=lanczos,pad=1200:1600:80:212:color=0x07554F' 5.5
