# ===== 적 도트 그림 =====
# 8x8 글자 그림을 EPX 방식으로 2배(또는 4배) 부드럽게 키우고, 검은 테두리를 둘러서 텍스처로 만들어요.
#  a=몸 색, b=눈(짙은 남색), c=몸 색을 어둡게, d=노랑(왕관), o=테두리
class_name Sprites
extends RefCounted

const SPR := {
	slime = ["........", "...aa...", "..aaaa..", ".abaaba.", ".aaaaaa.", "aaaccaaa", "aaaaaaaa", ".a.aa.a."],
	flame = ["...a....", "..aa.a..", "..aaaa..", ".aacaaa.", ".abaaba.", ".aaccaa.", "..aaaa..", "...aa..."],
	drop = ["...a....", "...a....", "..aaa...", ".aaaaa..", ".abaaba.", "aaaaaaa.", ".aacaa..", "..aaa..."],
	spark = ["a..a..a.", ".aaaaa..", "aabaaba.", ".aaaaa..", "aaacaaa.", ".aaaaa..", "a..a..a.", "........"],
	shell = ["..aaaa..", ".acacaa.", "aacaacaa", "aaaaaaaa", "abaaaaba", "aaaccaaa", ".aaaaaa.", "aa....aa"],
	iron = ["..cccc..", ".caaaac.", "caaaaaac", "abbaabba", "aaaaaaaa", "caaccaac", ".aaaaaa.", "aa....aa"],
	ice = ["...a....", "..aaa...", ".aaaaa..", "aabaaba.", "aaaaaaa.", ".aacaa..", "..aaa...", "...a...."],
	boss = ["..d..d..", ".aaaaaa.", "aaaaaaaa", "abbaabba", "aaaaaaaa", "aacccaaa", "aaaaaaaa", ".a.aa.a."],
}

static var _cache := {}

static func _g(m: Array, x: int, y: int) -> String:
	if y < 0 or y >= m.size() or x < 0 or x >= m[0].length():
		return "."
	return m[y][x]

# EPX: 점 하나를 2x2로 키우되, 이웃을 보고 모서리를 다듬어 계단이 덜 지게 함
static func epx(m: Array) -> Array:
	var h := m.size()
	var w: int = m[0].length()
	var o := []
	for y in h * 2:
		var row := []
		row.resize(w * 2)
		row.fill(".")
		o.append(row)
	for y in h:
		for x in w:
			var p := _g(m, x, y)
			var A := _g(m, x, y - 1)
			var B := _g(m, x + 1, y)
			var C := _g(m, x - 1, y)
			var D := _g(m, x, y + 1)
			var a := p
			var b := p
			var c := p
			var d := p
			if C == A and C != D and A != B: a = A
			if A == B and A != C and B != D: b = B
			if D == C and D != B and C != A: c = C
			if B == D and B != A and D != C: d = D
			o[2 * y][2 * x] = a
			o[2 * y][2 * x + 1] = b
			o[2 * y + 1][2 * x] = c
			o[2 * y + 1][2 * x + 1] = d
	var out := []
	for r in o:
		out.append("".join(r))
	return out

# 바깥에 1점 테두리(o)를 두름
static func outline(m: Array) -> Array:
	var h := m.size()
	var w: int = m[0].length()
	var o := []
	for y in range(-1, h + 1):
		var r := ""
		for x in range(-1, w + 1):
			var c := _g(m, x, y)
			if c != ".":
				r += c
			elif _g(m, x + 1, y) != "." or _g(m, x - 1, y) != "." or _g(m, x, y + 1) != "." or _g(m, x, y - 1) != ".":
				r += "o"
			else:
				r += "."
		o.append(r)
	return o

# 적 종류별 텍스처. flash=true면 맞았을 때 번쩍이는 흰색 그림
# 적 그림: art/enemies/<종류>.png (저주받은 보드게임 말, 배경 투명 도트 그림)
# 맞았을 때(flash)는 같은 모양을 하얗게 칠한 그림을 씀
static func tex(type: String, flash: bool) -> Texture2D:
	var k := type + ("!" if flash else "")
	if _cache.has(k):
		return _cache[k]
	var path := "res://art/enemies/%s.png" % type
	var t: Texture2D
	if ResourceLoader.exists(path):
		t = load(path)
		if flash:
			var img := t.get_image()
			img.decompress()
			img.convert(Image.FORMAT_RGBA8)
			for y in img.get_height():
				for x in img.get_width():
					if img.get_pixel(x, y).a > 0.5:
						img.set_pixel(x, y, Color.WHITE)
			t = ImageTexture.create_from_image(img)
	else:
		t = old_tex(type, flash)
	_cache[k] = t
	return t

# 예전 8x8 글자 그림 (그림 파일이 없는 적에만 씀)
static func old_tex(type: String, flash: bool) -> ImageTexture:
	var m := outline(epx(epx(SPR[type])))
	var col: Color = Rules.FOES[type].c
	var n := m.size()
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in n:
		for x in n:
			var ch: String = m[y][x]
			if ch == ".":
				continue
			var c := col
			if ch == "o": c = Color("#14161f")
			elif flash: c = Color.WHITE
			elif ch == "b": c = Color("#1b1d26")
			elif ch == "c": c = col * 0.6
			elif ch == "d": c = Color("#ffd23f")
			c.a = 1.0
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)

# 밀기 칸의 노란 줄무늬 텍스처
static func stripes() -> ImageTexture:
	if _cache.has("stripes"):
		return _cache["stripes"]
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for y in 16:
		for x in 16:
			var on := ((x + y) % 8) < 3
			img.set_pixel(x, y, Color("#ffd23f") if on else Color("#3b3a2a"))
	var t := ImageTexture.create_from_image(img)
	_cache["stripes"] = t
	return t
