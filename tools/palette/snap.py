# 우리 팔레트 32색(pal32.txt)에 그림·코드 색을 맞추는 도구 (12-18 사용자 선택 A안)
# 사용: python3 tools/palette/snap.py png <그림.png ...>   → 그림의 모든 점을 가장 가까운 팔레트 색으로 (투명도는 그대로)
#       python3 tools/palette/snap.py gd <파일.gd ...>     → 코드 속 Color("#rrggbb") 를 가장 가까운 팔레트 색으로
import sys, re, os
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
PAL = np.array([[int(h[i:i + 2], 16) for i in (0, 2, 4)] for h in open(os.path.join(HERE, "pal32.txt")).read().split()], np.float32)
W = np.array([0.30, 0.59, 0.11], np.float32) ** 0.5   # 사람 눈 밝기 감도로 거리 재기

def nearest(rgb):
    a = np.asarray(rgb, np.float32)
    d = (((a[..., None, :] - PAL) * W) ** 2).sum(-1)
    return PAL[d.argmin(-1)].astype(np.uint8)

def snap_png(p):
    im = Image.open(p)
    mode = im.mode
    a = np.asarray(im.convert("RGBA")).copy()
    a[..., :3] = nearest(a[..., :3])
    Image.fromarray(a, "RGBA").convert(mode if mode in ("RGB", "RGBA") else "RGBA").save(p)

def snap_gd(p):
    s = open(p, encoding="utf-8").read()
    def rep(m):
        h = m.group(1)
        c = nearest([int(h[i:i + 2], 16) for i in (0, 2, 4)])
        return 'Color("#%02x%02x%02x%s")' % (c[0], c[1], c[2], h[6:])
    s2 = re.sub(r'Color\("#([0-9a-fA-F]{6}(?:[0-9a-fA-F]{2})?)"\)', rep, s)
    open(p, "w", encoding="utf-8").write(s2)

if __name__ == "__main__":
    kind = sys.argv[1]
    for p in sys.argv[2:]:
        (snap_png if kind == "png" else snap_gd)(p)
        print("맞춤:", p)
