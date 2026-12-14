# 도미노 꾸밈(스킨) 도트 그림 만들기 (시안 3 다듬기)
#  단계 1 강화: 돌 질감 + 금 모서리 + 가운데 금 띠·보석 + 모서리 속성 무늬
#  단계 2 최종: 짙은 돌 + 금 테두리·왕관·큰 보석 + 안쪽 속성 빛줄 + 면 바깥 속성 기운(3장 반복)
#  면마다 그림: 앞뒤 면 <속성>_<단계>[_프레임].png, 옆면 <속성>_<단계>_side.png, 윗면 <속성>_<단계>_top.png
# 실행: python3 tools/skins/make_skins.py
from PIL import Image
import os, math, random

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "art", "skins")
def C(h, a=255):
    h = h.lstrip("#"); return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)
def mul(c, k):
    return (max(0, min(255, int(c[0] * k))), max(0, min(255, int(c[1] * k))), max(0, min(255, int(c[2] * k))), 255)
O = C("#160d06")
G = {"d": C("#6e4512"), "m": C("#b8862e"), "l": C("#e8c35e"), "w": C("#fff2c0")}
BODY = {"none": C("#efe6d2"), "fire": C("#ff6b3d"), "water": C("#3aa0ff"), "elec": C("#ffd23f")}   # rules.gd EL 색
EL = {   # 속성 무늬 색: 1 어둠 2 중간 3 밝음 4 반짝
    "fire":  [C("#6a1206"), C("#e0401c"), C("#ffa030"), C("#fff0a0")],
    "water": [C("#0a2e66"), C("#2a7ae0"), C("#7cd0ff"), C("#effbff")],
    "elec":  [C("#22228a"), C("#5a6aff"), C("#b0ccff"), C("#ffffff")],
    "none":  [C("#6e4512"), C("#b8862e"), C("#e8c35e"), C("#fff2c0")],
}
GEM = {
    "fire":  [C("#6a1206"), C("#e0401c"), C("#ffb03a"), C("#fff0a0")],
    "water": [C("#0a2e66"), C("#2a7ae0"), C("#7cd0ff"), C("#effbff")],
    "elec":  [C("#3a2a90"), C("#6a5aff"), C("#b8b0ff"), C("#ffffff")],
    "none":  [C("#6e4512"), C("#e0b84a"), C("#fff0a0"), C("#ffffff")],
}
def px(im, x, y, c):
    if 0 <= x < im.width and 0 <= y < im.height and c is not None: im.putpixel((x, y), c)
def paint(im, x0, y0, art, pal, flipx=False, flipy=False):
    h = len(art); w = len(art[0])
    for j, line in enumerate(art):
        for i, ch in enumerate(line):
            if ch == ".": continue
            c = O if ch == "o" else (G[ch] if ch in G else pal[int(ch) - 1])
            px(im, x0 + (w - 1 - i if flipx else i), y0 + (h - 1 - j if flipy else j), c)

def stone(im, x0, y0, w, h, base, seed, dark=1.0):
    # 돌판: 바탕색 + 큰 얼룩(밝고 어둡게) + 잔점 + 왼쪽 위 밝은 모서리 / 오른쪽 아래 그림자
    rnd = random.Random(seed)
    b = mul(base, 0.8 * dark)
    blot = {}
    for k in range(6):
        cx, cy, r, v = rnd.uniform(0, w), rnd.uniform(0, h), rnd.uniform(2, 5), rnd.choice([0.92, 1.07])
        for y in range(h):
            for x in range(w):
                if (x - cx) ** 2 + (y - cy) ** 2 < r * r: blot[(x, y)] = v
    for y in range(h):
        for x in range(w):
            k = blot.get((x, y), 1.0)
            if rnd.random() < 0.08: k *= rnd.choice([0.88, 1.1])
            if x == 0 or y == 0: k *= 1.15
            if x == w - 1 or y == h - 1: k *= 0.72
            px(im, x0 + x, y0 + y, mul(b, k))
    for k in range(2 if h > 12 else 0):   # 가는 금(실금)
        x, y = rnd.randrange(3, w - 3), rnd.randrange(3, h - 6)
        for j in range(rnd.randrange(3, 6)):
            px(im, x0 + x, y0 + y, mul(b, 0.75)); x += rnd.choice([-1, 0, 1]); y += 1

# 모서리 금 장식 (왼쪽 위 기준 7x7)
CORNER = ["lllllll", "lwmmmmo", "lmoooo.", "lmo.o..", "lmo....", "lmo....", "lo....."]
GEM_S = {
    "fire":  ["....o....", "...olo...", "..ol3lo..", ".ol343lo.", "oml232lmo", ".ol121lo.", "..ol1lo..", "...odo...", "....o...."],
    "water": ["....o....", "...olo...", "..ol4lo..", ".ol343lo.", "oml233lmo", ".ol223lo.", "..ol2lo..", "...odo...", "....o...."],
    "elec":  ["....o....", "...olo...", "..ol44o..", ".ol43lo..", "oml4433mo", "..o33lo..", "..ol3lo..", "...odo...", "....o...."],
    "none":  ["....o....", "...olo...", "..ol4lo..", ".ol434lo.", "oml434lmo", ".ol323lo.", "..ol3lo..", "...odo...", "....o...."],
}
GEM_B = {
    "fire":  [".....o.....", "....owo....", "...ol4lo...", "..ol343lo..", ".oml343lmo.", "omll232llmo", ".oml232lmo.", "..om121mo..", "...om1mo...", "....odo....", ".....o....."],
    "water": [".....o.....", "....owo....", "...ol4lo...", "..ol343lo..", ".oml343lmo.", "omll233llmo", ".oml223lmo.", "..om122mo..", "...om1mo...", "....odo....", ".....o....."],
    "elec":  [".....o.....", "....owo....", "...ol44o...", "..ol43lo...", ".oml4433lo.", "omll443llmo", ".om2433lmo.", "..om34mo...", "...o32mo...", "....odo....", ".....o....."],
    "none":  [".....o.....", "....owo....", "...ol4lo...", "..ol434lo..", ".oml434lmo.", "omll434llmo", ".oml323lmo.", "..om323mo..", "...om2mo...", "....odo....", ".....o....."],
}
# 모서리 속성 무늬 (왼쪽 위 기준 9x10, 오른쪽 아래는 뒤집어 씀)
MOTIF = {
    "fire":  ["...o.....", "..o4o....", "..o3o.o..", ".o32oo3o.", ".o32o32o.", "o322232o.", "o2112o...", ".o11o....", "..oo.....", "........."],
    "water": ["..ooooo..", ".o34432o.", "o3o...o2o", "o2o.oo.o.", "o2oo3o...", ".o22o....", "..o2o....", "...o2oo..", "....o22o.", ".....oo.."],
    "elec":  ["......oo.", ".....o4o.", "....o43o.", "...o44o..", "..o4444oo", ".oo4443o.", "...o43o..", "..o43o...", "..o3o....", "..oo....."],
    "none":  ["...o.....", "..olo....", ".olwlo...", "..olo....", "...o.....", ".........", ".........", ".........", ".........", "........."],
}

def band(im, x0, x1, cy):
    for x in range(x0, x1):
        px(im, x, cy - 1, O); px(im, x, cy, G["l"]); px(im, x, cy + 1, G["m"]); px(im, x, cy + 2, G["d"]); px(im, x, cy + 3, O)

def face1(el):
    W, H = 24, 30
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    stone(im, 0, 0, W, H, BODY[el], 11)
    pal = EL[el]
    paint(im, 2, 3, MOTIF[el], pal); paint(im, W - 11, H - 13, MOTIF[el], pal, True, True)
    paint(im, 0, 0, CORNER, pal); paint(im, W - 7, 0, CORNER, pal, flipx=True)
    paint(im, 0, H - 7, CORNER, pal, flipy=True); paint(im, W - 7, H - 7, CORNER, pal, True, True)
    cy = H // 2 - 2
    band(im, 1, W - 1, cy)
    paint(im, W // 2 - 5, cy - 3, GEM_S[el], GEM[el])
    return im

def face2(el, f):
    W, H = 40, 44
    ox, oy, FW, FH = 8, 7, 24, 30
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    pal = EL[el]
    rnd = random.Random(f * 31 + len(el))
    # 바깥 속성 기운 (프레임마다 조금씩 다름)
    if el == "fire":
        for side in (-1, 1):
            for k in range(3):
                bx = ox - 2 if side < 0 else ox + FW + 1
                by = oy + 8 + k * 9 - ((f + k) % 3)
                hgt = 7 + ((f + k) % 3) * 2
                for j in range(hgt):
                    wdt = max(1, 3 - j // 3)
                    sway = int(round(math.sin((j + f * 2 + k) * 0.9) * 1.2)) * side
                    for i in range(wdt):
                        x = bx + side * i + sway; y = by - j
                        c = pal[3] if (i == 0 and j < hgt - 2) else (pal[2] if i == 1 or j > hgt - 3 else pal[1])
                        px(im, x, y, c)
                        if 0 <= x + side < W and 0 <= y < H and im.getpixel((x + side, y))[3] == 0: px(im, x + side, y, pal[0])
        for k in range(5):
            px(im, rnd.randrange(2, W - 2), rnd.randrange(0, oy + 3), pal[3 if k % 2 else 2])
    elif el == "water":
        for side in (-1, 1):
            for j in range(FH + 6):
                a = (j + f * 4) * 0.35
                x = (ox - 3 if side < 0 else ox + FW + 2) + int(round(math.sin(a) * 2)) * side
                y = oy + FH + 1 - j
                for i, c in enumerate([pal[0], pal[1], pal[2]]):
                    px(im, x - side * (1 - i), y, c)
                if (j + f) % 4 == 0: px(im, x + side, y, pal[3])
            for k in range(3):
                x = (ox - 7 if side < 0 else ox + FW + 6); y = oy + 4 + ((k * 11 + f * 4) % FH)
                for (dx, dy, c) in [(0, -1, pal[3]), (0, 0, pal[2]), (1, 0, pal[1]), (0, 1, pal[1]), (1, 1, pal[0])]:
                    px(im, x + dx, y + dy, c)
    elif el == "elec":
        for side in (-1, 1):
            for k in range(3):
                x = ox - 1 if side < 0 else ox + FW
                y = oy + 3 + k * 9 + rnd.randrange(0, 4)
                for j in range(8):
                    x += side * rnd.choice([1, 1, 0]); y += rnd.choice([-1, 0, 1, 1])
                    px(im, x, y, pal[3] if j % 3 == 0 else pal[2])
                    if 0 <= y + 1 < H and 0 <= x < W and im.getpixel((x, y + 1))[3] == 0: px(im, x, y + 1, pal[1])
        for k in range(5):
            x = rnd.randrange(1, W - 1); y = rnd.randrange(1, H - 1)
            if not (ox - 1 <= x <= ox + FW and oy - 1 <= y <= oy + FH): px(im, x, y, pal[3])
    else:
        for side in (-1, 1):
            for j in range(12):
                a = (j - 5.5) / 7.0
                x = (ox - 3 if side < 0 else ox + FW + 2) + int(round((1 - a * a) * 2)) * side
                px(im, x, oy + FH // 2 - 6 + j, pal[2] if (j + f) % 3 else pal[3])
        for (x, y) in [(3, 6), (W - 4, 8), (4, H - 10), (W - 5, H - 8)]:
            if (x + y + f) % 3 != 0:
                for (dx, dy) in [(0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)]:
                    px(im, x + dx, y + dy, pal[3] if (dx, dy) == (0, 0) else pal[2])
    # 몸: 짙은 돌
    stone(im, ox, oy, FW, FH, BODY[el], 23, 0.92)
    # 안쪽 속성 빛줄 (테두리 안쪽 한 바퀴)
    for x in range(ox + 4, ox + FW - 4):
        px(im, x, oy + 4, pal[2]); px(im, x, oy + FH - 5, pal[2])
    for y in range(oy + 4, oy + FH - 4):
        px(im, ox + 4, y, pal[2]); px(im, ox + FW - 5, y, pal[2])
    # 금 테두리 (2칸 + 안쪽 어두운 선)
    for x in range(ox, ox + FW):
        for (y, c) in [(oy, "l"), (oy + 1, "m"), (oy + 2, "o"), (oy + FH - 3, "o"), (oy + FH - 2, "m"), (oy + FH - 1, "d")]:
            px(im, x, y, O if c == "o" else G[c])
    for y in range(oy, oy + FH):
        for (x, c) in [(ox, "l"), (ox + 1, "m"), (ox + 2, "o"), (ox + FW - 3, "o"), (ox + FW - 2, "m"), (ox + FW - 1, "d")]:
            if oy + 2 <= y <= oy + FH - 3 or c != "o": px(im, x, y, O if c == "o" else G[c])
    # 모서리 장식 징
    CK = ["oooo.", "owllo", "olmlo", "ollmo", ".ooo."]
    for (x, y) in [(ox - 1, oy - 1), (ox + FW - 4, oy - 1), (ox - 1, oy + FH - 4), (ox + FW - 4, oy + FH - 4)]:
        paint(im, x, y, CK, pal)
    # 왕관 (면 위로) + 아래 장식
    CROWN = ["......o......", ".....o4o.....", "o...ol3lo...o", "lo.olllllo.ol", "mlollwllllolm", ".mllllllllll.", "..ommmmmmmo.."]
    paint(im, ox + FW // 2 - 6, oy - 5, CROWN, GEM[el])
    BOT = ["..ommmmmo..", ".mlllllllm.", "..ollwllo..", "....olo....", ".....o....."]
    paint(im, ox + FW // 2 - 5, oy + FH - 2, BOT, pal)
    # 가운데 금 띠 + 덩굴 + 큰 보석
    cy = oy + FH // 2 - 2
    band(im, ox + 2, ox + FW - 2, cy)
    for side in (-1, 1):
        for k in range(3):
            x = ox + FW // 2 + side * (7 + k)
            px(im, x, cy - 2 - (k % 2), G["l"]); px(im, x, cy + 4 + (k % 2), G["m"])
    paint(im, ox + FW // 2 - 6, cy - 4, GEM_B[el], GEM[el])
    return im

def side(el, tier):
    # 옆면 (두께 쪽) 8x30: 돌 + 위아래 금 덮개 + 가운데 금 띠, 최종은 양쪽 금 가장자리 + 보석 징
    W, H = 8, 30
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    stone(im, 0, 0, W, H, BODY[el], 5, 0.7)
    for y in list(range(0, 3)) + list(range(H - 3, H)):
        for x in range(W):
            px(im, x, y, G["l"] if y in (0, H - 3) else (G["m"] if y in (1, H - 2) else G["d"]))
    band(im, 0, W, H // 2 - 2)
    if tier >= 2:
        for y in range(H):
            px(im, 0, y, G["l"]); px(im, W - 1, y, G["d"])
        paint(im, W // 2 - 2, H // 2 - 3, [".oo.", "o34o", "o23o", ".oo."], GEM[el])
        for y in (6, H - 7):
            paint(im, W // 2 - 1, y, ["lw", "ml"], EL[el])
    return im

def top(el, tier):
    # 윗면 24x8 (게임에서 돌려 붙임): 돌 + 양 끝 금 덮개, 최종은 금 테두리 전체 + 가운데 보석
    W, H = 24, 8
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    stone(im, 0, 0, W, H, BODY[el], 7, 1.0)
    for x in list(range(0, 3)) + list(range(W - 3, W)):
        for y in range(H):
            px(im, x, y, G["l"] if x in (0, W - 3) else (G["m"] if x in (1, W - 2) else G["d"]))
    if tier >= 2:
        for x in range(W):
            px(im, x, 0, G["l"]); px(im, x, H - 1, G["d"])
        paint(im, W // 2 - 3, H // 2 - 2, [".olo..", "ol34lo", "ol23lo", ".olo.."][0:4], GEM[el])
    else:
        paint(im, W // 2 - 2, H // 2 - 2, [".lo.", "lwmo", "lmmo", ".oo."], GEM[el])
    return im

os.makedirs(OUT, exist_ok=True)
for fn in os.listdir(OUT):
    if fn.endswith(".png") and not fn.startswith("ref_"): os.remove(os.path.join(OUT, fn))
for el in ["none", "fire", "water", "elec"]:
    face1(el).save(os.path.join(OUT, "%s_1.png" % el))
    for f in range(3):
        face2(el, f).save(os.path.join(OUT, "%s_2_%d.png" % (el, f)))
    for t in (1, 2):
        side(el, t).save(os.path.join(OUT, "%s_%d_side.png" % (el, t)))
        top(el, t).save(os.path.join(OUT, "%s_%d_top.png" % (el, t)))
print("ok")
