# 도미노 꾸밈(스킨) 면 그림 만들기 (사용자 참고 그림: 도트 금속 장식 도미노)
#  단계 1 강화: 금 모서리 + 가운데 금 띠와 속성 보석 + 모서리 속성 무늬(불길·물결·번개)   → <속성>_1.png (24x30, 면 크기)
#  단계 2 최종: 금 테두리 + 위 왕관·아래 장식 + 큰 보석 + 바깥으로 뻗는 속성 기운 3장(움직임) → <속성>_2_<0~2>.png (40x44, 면 바깥 여백 포함)
# 실행: python3 tools/skins/make_skins.py
from PIL import Image
import os, math, random

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "art", "skins")
def C(h, a=255):
    h = h.lstrip("#"); return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)
O = C("#1a1008")                                   # 테두리 어두운 선
G = {"d": C("#7a4f16"), "m": C("#c9963a"), "l": C("#f2d27a"), "w": C("#fff6d0")}   # 금
EL = {   # 1 어둠 2 중간 3 밝음 4 반짝
    "fire":  [C("#7a1a0a"), C("#e0401c"), C("#ff9a2a"), C("#fff0a0")],
    "water": [C("#0e3a7a"), C("#2a7ae0"), C("#6cc8ff"), C("#e8f8ff")],
    "elec":  [C("#2a2a9a"), C("#5a6aff"), C("#a8c8ff"), C("#ffffff")],     # 참고 그림처럼 번개는 푸른 빛
    "none":  [C("#7a4f16"), C("#c9963a"), C("#f2d27a"), C("#fff6d0")],
}
GEM = {
    "fire":  [C("#7a1a0a"), C("#e0401c"), C("#ffb03a"), C("#fff0a0")],
    "water": [C("#0e3a7a"), C("#2a7ae0"), C("#6cc8ff"), C("#e8f8ff")],
    "elec":  [C("#6a4a00"), C("#e0a800"), C("#ffe14d"), C("#ffffff")],
    "none":  [C("#7a4f16"), C("#e0b84a"), C("#fff0a0"), C("#ffffff")],
}
def paint(im, x0, y0, art, pal, flipx=False, flipy=False):
    # 글자 그림: o=어두운 선, d m l w=금, 1~4=속성 색, .=빈칸
    h = len(art); w = len(art[0])
    for j, line in enumerate(art):
        for i, ch in enumerate(line):
            if ch == ".": continue
            c = O if ch == "o" else (G[ch] if ch in G else pal[int(ch) - 1])
            x = x0 + (w - 1 - i if flipx else i); y = y0 + (h - 1 - j if flipy else j)
            if 0 <= x < im.width and 0 <= y < im.height:
                im.putpixel((x, y), c)

CORNER = ["llllll", "lmmmmo", "lmoooo", "lmo...", "lmo...", "lo...."]
GEM_S = {   # 가운데 작은 보석 (받침 포함 7x7)
    "fire":  ["...o...", "..olo..", ".ol3lo.", "ol232lo", ".ol1lo.", "..olo..", "...o..."],
    "water": ["...o...", "..olo..", ".ol4lo.", "ol233lo", ".ol2lo.", "..olo..", "...o..."],
    "elec":  ["...o...", "..olo..", ".ol4lo.", "ol343lo", ".ol3lo.", "..olo..", "...o..."],
    "none":  ["...o...", "..olo..", ".ol4lo.", "ol434lo", ".ol3lo.", "..olo..", "...o..."],
}
GEM_B = {   # 큰 보석 (받침 포함 11x11)
    "fire":  [".....o.....", "....owo....", "...ol4lo...", "..ol343lo..", ".oml343lmo.", "omll232llmo", ".oml232lmo.", "..om121mo..", "...om1mo...", "....odo....", ".....o....."],
    "water": [".....o.....", "....owo....", "...ol4lo...", "..ol343lo..", ".oml343lmo.", "omll233llmo", ".oml223lmo.", "..om122mo..", "...om1mo...", "....odo....", ".....o....."],
    "elec":  [".....o.....", "....owo....", "...ol33o...", "..ol33lo...", ".oml3344lo.", "omll443llmo", ".om2233lmo.", "..om32mo...", "...o32mo...", "....odo....", ".....o....."],
    "none":  [".....o.....", "....owo....", "...ol4lo...", "..ol434lo..", ".oml434lmo.", "omll434llmo", ".oml323lmo.", "..om323mo..", "...om2mo...", "....odo....", ".....o....."],
}
MOTIF = {   # 강화 단계 모서리 무늬 (왼쪽 위, 오른쪽 아래는 뒤집어서)
    "fire":  ["..o.....", ".o3o....", ".o32o...", "o32o....", "o3o.o...", "o32o3o..", ".o2232o.", "..oo22o.", "....oo.."],
    "water": ["..oooo..", ".o3443o.", "o3o..o3o", "o3o.o2o.", "o2o.oo..", ".o2o....", "..o2oo..", "...o22o.", "....oo.."],
    "elec":  ["....oo..", "...o4o..", "..o43o..", ".o44ooo.", "o444443o", ".ooo43o.", "...o3o..", "..o3o...", "..oo...."],
    "none":  ["........", "........", "..o.....", ".olo....", "olwlo...", ".olo....", "..o.....", "........", "........"],
}

def upgrade(el):
    W, H = 24, 30
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    pal = EL[el]
    paint(im, 0, 0, CORNER, pal); paint(im, W - 6, 0, CORNER, pal, flipx=True)
    paint(im, 0, H - 6, CORNER, pal, flipy=True); paint(im, W - 6, H - 6, CORNER, pal, True, True)
    paint(im, 2, 3, MOTIF[el], pal); paint(im, W - 10, H - 12, MOTIF[el], pal, True, True)
    cy = H // 2 - 1
    for x in range(2, W - 2):   # 가운데 금 띠
        im.putpixel((x, cy - 1), O); im.putpixel((x, cy), G["l"]); im.putpixel((x, cy + 1), G["d"]); im.putpixel((x, cy + 2), O)
    paint(im, W // 2 - 4, cy - 3, GEM_S[el], GEM[el])
    return im

def final(el, f):
    # 면(24x30)이 가운데 (8,7)부터. 바깥 여백에 왕관·장식·속성 기운
    W, H = 40, 44
    ox, oy = 8, 7
    FW, FH = 24, 30
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    pal = EL[el]
    rnd = random.Random(f * 31 + len(el))
    # 속성 기운 (면 뒤쪽에 먼저 그림 → 테두리가 위에 덮임)
    if el == "fire":
        for side in (-1, 1):
            for k in range(3):
                bx = ox - 3 if side < 0 else ox + FW + 2
                by = oy + 6 + k * 8 + ((f + k) % 3) * -1
                hgt = 6 + ((f + k) % 3) * 2
                for j in range(hgt):
                    wdt = max(1, 3 - j // 3)
                    sway = int(round(math.sin((j + f * 2 + k) * 0.9) * 1.2)) * side
                    for i in range(wdt):
                        x = bx + side * i + sway; y = by - j
                        c = pal[3] if (i == 0 and j < hgt - 2) else (pal[2] if i == 1 or j > hgt - 3 else pal[1])
                        if 0 <= x < W and 0 <= y < H: im.putpixel((x, y), c)
                        x2 = x + side
                        if 0 <= x2 < W and 0 <= y < H and im.getpixel((x2, y))[3] == 0: im.putpixel((x2, y), pal[0])
        for k in range(5):   # 불똥
            x = rnd.randrange(2, W - 2); y = rnd.randrange(0, oy + 4)
            im.putpixel((x, y), pal[3 if k % 2 else 2])
    elif el == "water":
        for side in (-1, 1):   # 감아 도는 물결
            for j in range(FH + 4):
                a = (j + f * 4) * 0.35
                x = (ox - 3 if side < 0 else ox + FW + 2) + int(round(math.sin(a) * 2)) * side
                y = oy + FH - j
                for i, c in enumerate([pal[0], pal[1], pal[2], pal[3]]):
                    xx = x - side * (1 - i) if i < 3 else x
                    if 0 <= xx < W and 0 <= y < H and (i < 3 or (j + f) % 4 == 0): im.putpixel((xx, y), c)
            for k in range(3):   # 물방울
                x = (ox - 7 if side < 0 else ox + FW + 6); y = oy + 4 + ((k * 11 + f * 4) % (FH))
                for (dx, dy, c) in [(0, 0, pal[2]), (1, 0, pal[1]), (0, 1, pal[1]), (1, 1, pal[0]), (0, -1, pal[3])]:
                    if 0 <= x + dx < W and 0 <= y + dy < H: im.putpixel((x + dx, y + dy), c)
    elif el == "elec":
        for side in (-1, 1):   # 지그재그 번개 가지 (프레임마다 모양 바뀜)
            for k in range(2):
                x = ox - 1 if side < 0 else ox + FW
                y = oy + 4 + k * 13 + rnd.randrange(0, 4)
                for j in range(9):
                    x += side * rnd.choice([1, 1, 0]); y += rnd.choice([-1, 0, 1, 1])
                    if 0 <= x < W and 0 <= y < H:
                        im.putpixel((x, y), pal[3] if j % 3 == 0 else pal[2])
                        if 0 <= y + 1 < H and im.getpixel((x, y + 1))[3] == 0: im.putpixel((x, y + 1), pal[1])
        for k in range(4):
            x = rnd.randrange(1, W - 1); y = rnd.randrange(1, H - 1)
            if not (ox - 1 <= x <= ox + FW and oy - 1 <= y <= oy + FH):
                im.putpixel((x, y), pal[3])
    else:   # 무속성: 반짝이는 금빛 점과 둥근 빛
        for side in (-1, 1):
            for j in range(10):
                a = (j - 4.5) / 6.0
                x = (ox - 3 if side < 0 else ox + FW + 2) + int(round((1 - a * a) * 2)) * side
                y = oy + FH // 2 - 5 + j
                im.putpixel((x, y), pal[2] if (j + f) % 3 else pal[3])
        for (x, y) in [(3, 6), (W - 4, 8), (4, H - 10), (W - 5, H - 8)]:
            if (x + y + f) % 3 != 0:
                for (dx, dy) in [(0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)]:
                    im.putpixel((x + dx, y + dy), pal[3] if (dx, dy) == (0, 0) else pal[2])
    # 금 테두리 2칸 + 바깥 어두운 선
    for x in range(ox, ox + FW):
        for (y, c) in [(oy, "l"), (oy + 1, "m"), (oy + 2, "o"), (oy + FH - 3, "o"), (oy + FH - 2, "m"), (oy + FH - 1, "d")]:
            im.putpixel((x, y), O if c == "o" else G[c])
    for y in range(oy, oy + FH):
        for (x, c) in [(ox, "l"), (ox + 1, "m"), (ox + 2, "o"), (ox + FW - 3, "o"), (ox + FW - 2, "m"), (ox + FW - 1, "d")]:
            if oy + 2 <= y <= oy + FH - 3 or c != "o":
                im.putpixel((x, y), O if c == "o" else G[c])
    # 네 모서리 장식 (바깥으로 살짝)
    CK = ["oo.", "olo", ".olo", "..o"]
    for (x, y, fx, fy) in [(ox - 2, oy - 2, False, False), (ox + FW - 2, oy - 2, True, False), (ox - 2, oy + FH - 2, False, True), (ox + FW - 2, oy + FH - 2, True, True)]:
        paint(im, x, y, ["oo..", "olo.", ".ol.", "...."], pal, fx, fy)
    # 위 왕관 (면 위로 솟음) + 아래 장식
    CROWN = ["....o....", "...o4o...", "..ol3lo..", "o.olllo.o", "lo.ollo.l", "mlollloml", ".mlllllm.", "..ommmo.."]
    paint(im, ox + FW // 2 - 4, oy - 6, CROWN, GEM[el])
    BOT = ["..ommmo..", ".mlllllm.", "..olllo..", "...olo...", "....o...."]
    paint(im, ox + FW // 2 - 4, oy + FH - 2, BOT, pal)
    # 가운데 금 띠 + 양옆 덩굴 + 큰 보석
    cy = oy + FH // 2 - 1
    for x in range(ox + 2, ox + FW - 2):
        im.putpixel((x, cy - 1), O); im.putpixel((x, cy), G["l"]); im.putpixel((x, cy + 1), G["d"]); im.putpixel((x, cy + 2), O)
    for side in (-1, 1):
        for k in range(3):
            x = ox + FW // 2 + side * (6 + k)
            im.putpixel((x, cy - 2 - (k % 2)), G["l"]); im.putpixel((x, cy + 3 + (k % 2)), G["m"])
    paint(im, ox + FW // 2 - 6, cy - 5, GEM_B[el], GEM[el])
    return im

os.makedirs(OUT, exist_ok=True)
for f in os.listdir(OUT):
    if f.endswith(".png"): os.remove(os.path.join(OUT, f))
for el in ["none", "fire", "water", "elec"]:
    upgrade(el).save(os.path.join(OUT, "%s_1.png" % el))
    for f in range(3):
        final(el, f).save(os.path.join(OUT, "%s_2_%d.png" % (el, f)))
print("ok")
