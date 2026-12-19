#!/usr/bin/env bash
# tests/intro_reel.gd에서 촬영한 PNG 168장을 게임 효과음과 함께 인코딩
set -eu
cd "$(dirname "$0")/.."
frames=${1:?프레임 디렉터리를 지정하세요}
output=${2:-intro/intro.ogv}
inputs=()
filters=""
tracks=""
n=0
cue() {
    n=$((n+1))
    inputs+=(-i "sfx/$2.ogg")
    filters+="[$n:a]volume=$3,adelay=$1:all=1[a$n];"
    tracks+="[a$n]"
}
# 컷 직전부터 짧게 공기가 스치는 소리를 넣는다.
swoosh() {
    n=$((n+1))
    inputs+=(-f lavfi -i "anoisesrc=color=pink:duration=0.28:seed=$1")
    filters+="[$n:a]highpass=f=160,lowpass=f=$2,afade=t=in:d=0.18:curve=qua,afade=t=out:st=0.18:d=0.1,volume=0.52,adelay=$1:all=1[a$n];"
    tracks+="[a$n]"
}
swoosh 455 970
swoosh 1050 1800
swoosh 2280 2900
swoosh 3550 1100
cue 425 ting 0.32
cue 615 knock 0.79
cue 812 domino_1 0.73
cue 1025 domino_2 0.76
cue 1233 domino_3 0.90
cue 1455 domino_4 0.72
cue 1670 domino_5 0.75
# 불과 물이 타격하는 순간을 서로 다른 컷에서 한 번씩 강조
cue 1890 fire 0.59
cue 1930 domino_1 0.63
cue 2233 enemy_hit 0.82
cue 2490 water 0.68
cue 2560 domino_2 0.65
cue 2866 enemy_hit 0.80
cue 3120 break_pawn 0.58
cue 3310 domino_3 0.75
cue 3520 domino_4 0.75
cue 3733 domino_5 0.66
cue 3980 elec 0.68
cue 4300 enemy_hit 0.94
cue 4660 knock 0.49
cue 4830 break_boss 0.98
cue 5060 ting 0.40
filters+="$tracks amix=inputs=$n:normalize=0,alimiter=limit=0.92:level=false,apad,atrim=duration=5.6,afade=t=out:st=5.35:d=0.25[mix]"
ffmpeg -v error -y -framerate 30 -i "$frames/%03d.png" "${inputs[@]}" \
    -filter_complex "$filters" -map 0:v -map '[mix]' -pix_fmt yuv420p \
    -c:v libtheora -q:v 8 -c:a libvorbis -q:a 5 -ar 44100 "$output"
