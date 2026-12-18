# 인트로 하이라이트 자르기: tests/intro_reel.gd 로 찍은 프레임(/tmp/mov/f%08d.png)에서 장면만 골라 하얀 번쩍 전환으로 이음
# 순서: godot --write-movie /tmp/mov/f.png --fixed-fps 30 -- --reel → python3 tools/intro/cut.py → ffmpeg -framerate 30 -i /tmp/seq/%04d.png -c:v libtheora -q:v 8 intro/intro.ogv
# 장면(프레임 번호): 불 번짐 · 물 도미노 · 감전 번개 · 전멸 · 판 전체로 빠지기 (맵을 바꾸면 번호도 다시 고르기)
from PIL import Image
import os
SHOTS = [range(55, 106), range(135, 169), range(255, 291), range(292, 320)]   # 도미노 쓰러짐+불 도미노 · 장작 번짐 · 전기 도미노 번개 · 전멸 (게임 빠르기 그대로)
os.makedirs("/tmp/seq", exist_ok=True)
f = lambda n: Image.open("/tmp/mov/f%08d.png" % n).convert("RGB")
white = Image.new("RGB", (480, 270), (255, 250, 235))
out = []
for si, r in enumerate(SHOTS):
    fr = [f(n) for n in r]
    if si > 0:
        out += [Image.blend(fr[0], white, 0.85), Image.blend(fr[0], white, 0.5)]
    out += fr
    if si < len(SHOTS) - 1:
        out.append(Image.blend(fr[-1], white, 0.6))
out += [out[-1]] * 10   # 마지막 장면 잠깐 멈춤
for i, im in enumerate(out):
    im.save("/tmp/seq/%04d.png" % i)
print("%.1f초" % (len(out) / 30))
