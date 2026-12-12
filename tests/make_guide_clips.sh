#!/bin/bash
# 장면 찍기 → 240x120으로 잘라 15fps 시트(8열)로
cd /home/user/elementsdomino
mkdir -p art/guide
for c in "$@"; do
  timeout 100 xvfb-run -a godot --rendering-driver opengl3 --resolution 480x270 --write-movie /tmp/clips/$c.avi --fixed-fps 30 -- --clip=$c > /tmp/clips/$c.log 2>&1
  read CX CY <<< $(grep -o 'CENTER [0-9]* [0-9]*' /tmp/clips/$c.log | awk '{print $2, $3}')
  X=$((CX-120)); Y=$((CY-62))
  rm -rf /tmp/clips/$c && mkdir -p /tmp/clips/$c
  ffmpeg -loglevel error -i /tmp/clips/$c.avi -vf "select='gte(n\,18)*not(mod(n\,2))',crop=240:120:$X:$Y" -vsync vfr /tmp/clips/$c/%03d.png
  N=$(ls /tmp/clips/$c | wc -l)
  ROWS=$(( (N+7)/8 ))
  ffmpeg -loglevel error -y -i /tmp/clips/$c/%03d.png -vf "tile=8x$ROWS:padding=0" -frames:v 1 art/guide/$c.png
  echo "$c center=$CX,$CY frames=$N"
done
