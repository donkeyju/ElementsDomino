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
			if ch == "o": c = Color("#18101d")
			elif flash: c = Color.WHITE
			elif ch == "b": c = Color("#201b23")
			elif ch == "c": c = col * 0.6
			elif ch == "d": c = Color("#facb42")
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
			img.set_pixel(x, y, Color("#facb42") if on else Color("#3e3541"))
	var t := ImageTexture.create_from_image(img)
	_cache["stripes"] = t
	return t

# ===== 적 그림으로 3D 말 만들기 =====
# 체스 말은 대부분 둥글게 돌려 깎은 모양이라, 그림의 줄마다 폭을 재서 그 폭의 원기둥을 층층이 쌓아요(선반 깎기).
# 겉면 색은 그림의 그 줄 색을 그대로 입혀서 도트 느낌이 남아요. 뒤쪽은 눈을 지운 그림을 입혀요.
# 나이트(말 머리)는 둥글지 않아서 그림을 두께 있게 뽑아낸 블록으로 만들어요.
const PX := 0.045          # 그림 1점 = 0.045칸 (손으로 찍은 16점 폭 말이 칸의 약 3/4)
const SEG := 8             # 둘레를 8조각으로 깎아 각진 도트 느낌
const FLAT := ["iron"]     # 둥글지 않은 말: 두께 있는 판으로

static var _mesh := {}
static var _mat := {}

# 3D용 그림: 바깥 검은 테두리를 벗겨냄 (3D에선 화면 외곽선이 대신 그려 줌)
static func core(type: String) -> Image:
	if _mat.has(type + "#core"):
		return _mat[type + "#core"]
	var src: Image = tex(type, false).get_image()
	src.decompress()
	src.convert(Image.FORMAT_RGBA8)
	var w := src.get_width()
	var h := src.get_height()
	for it in 2:
		var cut := []
		for y in h:
			for x in w:
				var c := src.get_pixel(x, y)
				if c.a < 0.5 or c.v >= 0.16:
					continue
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var q: Vector2i = Vector2i(x, y) + d
					if q.x < 0 or q.y < 0 or q.x >= w or q.y >= h or src.get_pixelv(q).a < 0.5:
						cut.append(Vector2i(x, y))
						break
		for q in cut:
			src.set_pixelv(q, Color(0, 0, 0, 0))
	_mat[type + "#core"] = src
	return src

# 앞(왼쪽 절반) + 눈을 지운 뒤(오른쪽 절반)를 붙인 그림
static func _two_side(type: String) -> Image:
	var src: Image = core(type)
	var w := src.get_width()
	var h := src.get_height()
	var img := Image.create(w * 2, h, false, Image.FORMAT_RGBA8)
	img.blit_rect(src, Rect2i(0, 0, w, h), Vector2i.ZERO)
	var back := src.duplicate() as Image
	for y in h:
		for x in w:
			var c := src.get_pixel(x, y)
			if c.a < 0.5 or not _glow(c):
				continue
			# 양옆에 빛나지 않는 몸 색이 있으면 눈으로 보고 몸 색으로 덮음
			var l = _body(src, x, y, -1)
			var r = _body(src, x, y, 1)
			if l != null and r != null:
				back.set_pixel(x, y, (l as Color).lerp(r, 0.5))
	img.blit_rect(back, Rect2i(0, 0, w, h), Vector2i(w, 0))
	return img

static func _glow(c: Color) -> bool:
	return c.v > 0.7 and c.s > 0.45

static func _body(src: Image, x: int, y: int, d: int):
	var i := x + d
	while i >= 0 and i < src.get_width():
		var c := src.get_pixel(i, y)
		if c.a < 0.5:
			return null
		if not _glow(c) and c.v > 0.12:
			return c
		i += d
	return null

static func mat(type: String, flash: bool, alpha := 1.0) -> StandardMaterial3D:
	var k := "%s%s%.2f" % [type, flash, snappedf(alpha, 0.05)]
	if _mat.has(k):
		return _mat[k]
	var mm := StandardMaterial3D.new()
	if flash:
		mm.albedo_color = Color.WHITE
		mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	else:
		if not _mat.has(type + "#tex"):
			_mat[type + "#tex"] = ImageTexture.create_from_image(_two_side(type))
		mm.albedo_texture = _mat[type + "#tex"]
		mm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		mm.roughness = 1.0
		# 빛 계산 없이 그림 색 그대로 (도트 색이 정확히 보임). 입체감은 면마다 미리 칠한 밝기(정점 색)로
		mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mm.vertex_color_use_as_albedo = true
	mm.cull_mode = BaseMaterial3D.CULL_DISABLED   # 면 방향 걱정 없이 양면 다 그림
	if alpha < 1.0:
		mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mm.albedo_color.a = alpha
	_mat[k] = mm
	return mm

# 말 높이(칸 단위)
static func height(type: String) -> float:
	return tex(type, false).get_height() * PX

static func mesh(type: String) -> ArrayMesh:
	if _mesh.has(type):
		return _mesh[type]
	var src: Image = core(type)
	var am := _flat_mesh(src) if FLAT.has(type) else _lathe_mesh(src)
	_mesh[type] = am
	return am

# 선반 깎기: 줄마다 [왼쪽 끝, 오른쪽 끝]을 재서 원기둥 층으로
static func _lathe_mesh(src: Image) -> ArrayMesh:
	var w := src.get_width()
	var h := src.get_height()
	var cx := w / 2.0
	var rows := []   # 줄마다 반지름(점)
	var cxs := []    # 줄마다 색칠 가운데
	for y in h:
		var l := -1
		var r := -1
		for x in w:
			if src.get_pixel(x, y).a > 0.5:
				if l < 0:
					l = x
				r = x
		rows.append((r + 1 - l) / 2.0 if l >= 0 else 0.0)
		cxs.append((l + r + 1) / 2.0 if l >= 0 else cx)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tw := w * 2.0
	for y in h:
		var rad: float = rows[y]
		if rad <= 0:
			continue
		var yb := (h - 1 - y) * PX       # 이 줄의 아래 높이
		var yt := yb + PX
		var vv := (y + 0.5) / h
		var R := rad * PX
		var ccx: float = cxs[y]
		for s in SEG:
			var a0 := TAU * s / SEG
			var a1 := TAU * (s + 1) / SEG
			var am := (a0 + a1) / 2.0
			var front := cos(am) >= 0.0
			var p0 := Vector3(sin(a0) * R, 0, cos(a0) * R)
			var p1 := Vector3(sin(a1) * R, 0, cos(a1) * R)
			var u0 := _u(ccx + 0.94 * sin(a0) * rad, front, w, tw)
			var u1 := _u(ccx + 0.94 * sin(a1) * rad, front, w, tw)
			var n := Vector3(sin(am), 0, cos(am))
			_quad(st, p0 + Vector3(0, yb, 0), p1 + Vector3(0, yb, 0), p1 + Vector3(0, yt, 0), p0 + Vector3(0, yt, 0),
				Vector2(u0, vv), Vector2(u1, vv), n)
			# 위 뚜껑: 위 줄이 더 좁으면 그 차이만큼 고리 (맨 위는 가운데까지)
			var up: float = rows[y - 1] if y > 0 else 0.0
			if up < rad:
				var Ri := up * PX
				var q0 := Vector3(sin(a0) * Ri, yt, cos(a0) * Ri)
				var q1 := Vector3(sin(a1) * Ri, yt, cos(a1) * Ri)
				var uc := _u(ccx + 0.94 * sin(am) * rad, front, w, tw)
				_quad(st, p0 + Vector3(0, yt, 0), p1 + Vector3(0, yt, 0), q1, q0, Vector2(uc, vv), Vector2(uc, vv), Vector3.UP, true)
			# 아래 고리: 아래 줄이 더 좁으면 (맨 아래는 바닥이라 안 보여서 생략)
			var dn: float = rows[y + 1] if y + 1 < h else rad
			if dn < rad:
				var Rj := dn * PX
				var r0 := Vector3(sin(a0) * Rj, yb, cos(a0) * Rj)
				var r1 := Vector3(sin(a1) * Rj, yb, cos(a1) * Rj)
				var ud := _u(ccx + 0.94 * sin(am) * rad, front, w, tw)
				_quad(st, r0, r1, p1 + Vector3(0, yb, 0), p0 + Vector3(0, yb, 0), Vector2(ud, vv), Vector2(ud, vv), Vector3.DOWN, true)
	return st.commit()

static func _u(x: float, front: bool, w: int, tw: float) -> float:
	var xi := clampf(x, 0.5, w - 0.5)
	if not front:
		xi = w - xi           # 뒤쪽은 좌우가 바뀜
		xi += w               # 오른쪽 절반(눈 지운 그림)
	return xi / tw

# 네 점 사각형 (a,b 아래 / c,d 위). flat=true면 한 색(위·아래 고리)
static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, ua: Vector2, ub: Vector2, n: Vector3, flat := false) -> void:
	var ud := ua if flat else Vector2(ua.x, ua.y)
	var uc := ub if flat else Vector2(ub.x, ub.y)
	var sh := _shade(n)
	for t in [[a, ua], [c, uc], [b, ub], [a, ua], [d, ud], [c, uc]]:
		st.set_color(sh)
		st.set_normal(n)
		st.set_uv(t[1])
		st.add_vertex(t[0])

# 두께 있는 판: 그림의 점마다 작은 블록 (앞·뒤 면 + 비어 있는 쪽 옆면)
static func _flat_mesh(src: Image) -> ArrayMesh:
	var w := src.get_width()
	var h := src.get_height()
	var tw := w * 2.0
	var D := 0.13   # 두께의 절반
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var solid := func(x: int, y: int) -> bool:
		return x >= 0 and y >= 0 and x < w and y < h and src.get_pixel(x, y).a > 0.5
	for y in h:
		for x in w:
			if not solid.call(x, y):
				continue
			var x0 := (x - w / 2.0) * PX
			var x1 := x0 + PX
			var y0 := (h - 1 - y) * PX
			var y1 := y0 + PX
			var uv := Vector2((x + 0.5) / tw, (y + 0.5) / h)
			var ub := Vector2((w + (w - 1 - x) + 0.5) / tw, (y + 0.5) / h)
			# 앞(+z), 뒤(-z)
			_face(st, Vector3(x0, y0, D), Vector3(x1, y0, D), Vector3(x1, y1, D), Vector3(x0, y1, D), uv)
			_face(st, Vector3(x1, y0, -D), Vector3(x0, y0, -D), Vector3(x0, y1, -D), Vector3(x1, y1, -D), ub)
			if not solid.call(x - 1, y):
				_face(st, Vector3(x0, y0, -D), Vector3(x0, y0, D), Vector3(x0, y1, D), Vector3(x0, y1, -D), uv)
			if not solid.call(x + 1, y):
				_face(st, Vector3(x1, y0, D), Vector3(x1, y0, -D), Vector3(x1, y1, -D), Vector3(x1, y1, D), uv)
			if not solid.call(x, y - 1):
				_face(st, Vector3(x0, y1, D), Vector3(x1, y1, D), Vector3(x1, y1, -D), Vector3(x0, y1, -D), uv)
			if not solid.call(x, y + 1):
				_face(st, Vector3(x0, y0, -D), Vector3(x1, y0, -D), Vector3(x1, y0, D), Vector3(x0, y0, D), uv)
	return st.commit()

static func _face(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, uv: Vector2) -> void:
	var n := (b - a).cross(d - a).normalized()
	var sh := _shade(n)
	for p in [a, c, b, a, d, c]:
		st.set_color(sh)
		st.set_normal(n)
		st.set_uv(uv)
		st.add_vertex(p)

# 면 방향에 따른 밝기: 왼쪽 위 앞에서 빛이 온다고 보고 3단계로만 (도트처럼 뚝뚝 끊기게)
static func _shade(n: Vector3) -> Color:
	var l := n.dot(Vector3(-0.5, 0.7, 0.6).normalized())
	var k := 1.0 if l > 0.45 else (0.82 if l > -0.1 else 0.64)
	return Color(k, k, k)

# ===== 얼굴: 어느 쪽에서 봐도 보이는 성난 눈 (늘 카메라를 봄) =====
# 눈 색 = 적의 속성 색 → "잡아야 할 적"이고 "무슨 속성인지" 한눈에
const FACE := [   # 머리 위 V자 표시 (아래를 가리킴 = "이게 잡을 대상")
	"oo.....oo",
	"oweo.oewo",
	".oeeoeeo.",
	"..oeeeo..",
	"...oeo...",
	"....o....",
]
const EYE_COLS := [Color("#facb42"), Color("#9fe0ff")]   # 손 도트 그림의 눈 색

# 적의 속성: 그 속성에는 끄떡없는(면역) 성질이 곧 그 적의 속성. 보스는 지금 약점 색
static func elem(e: Dictionary) -> String:
	if e.get("type", "") == "boss":
		return e.get("weak", "")
	return e.get("imm", Rules.FOES[e.type].imm)

static func elem_color(el: String) -> Color:
	return Color("#faf0ce") if el == "" else Rules.EL[el].c

static func face_tex(el: String) -> ImageTexture:
	var k := "face" + el
	if _mat.has(k):
		return _mat[k]
	var img := Image.create(FACE[0].length(), FACE.size(), false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in FACE.size():
		for x in FACE[y].length():
			var ch: String = FACE[y][x]
			if ch == "o":
				img.set_pixel(x, y, Color("#170d0e"))
			elif ch == "w":
				img.set_pixel(x, y, Color("#faf0ce"))   # 눈 속 반짝임
			elif ch == "e":
				img.set_pixel(x, y, elem_color(el))   # 무속성은 흰색, 속성 적은 그 속성 색
	var t := ImageTexture.create_from_image(img)
	_mat[k] = t
	return t

static func face_mat(el: String) -> StandardMaterial3D:
	var k := "facemat" + el
	if _mat.has(k):
		return _mat[k]
	var mm := StandardMaterial3D.new()
	mm.albedo_texture = face_tex(el)
	mm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mm.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat[k] = mm
	return mm

static func face_mesh() -> QuadMesh:
	if _mesh.has("face"):
		return _mesh["face"]
	var q := QuadMesh.new()
	q.size = Vector2(FACE[0].length(), FACE.size()) * PX
	_mesh["face"] = q
	return q

# 얼굴 자리: x = 높이(바닥에서), y = 그 높이에서 몸 반지름
static func face_spot(type: String) -> Vector2:
	var k := "spot" + type
	if _mat.has(k):
		return _mat[k]
	var src := core(type)
	var w := src.get_width()
	var h := src.get_height()
	var row := int(h * 0.3)
	for y in h:
		var hit := false
		for x in w:
			var c := src.get_pixel(x, y)
			for ec in EYE_COLS:
				if c.a > 0.5 and absf(c.r - ec.r) + absf(c.g - ec.g) + absf(c.b - ec.b) < 0.02:
					hit = true
		if hit:
			row = y
			break
	var l := -1
	var r := -1
	for x in w:
		if src.get_pixel(x, row).a > 0.5:
			if l < 0:
				l = x
			r = x
	var rad := (r + 1 - l) / 2.0 * PX if not FLAT.has(type) else 0.13
	var v := Vector2((h - row - 0.5) * PX, rad)
	_mat[k] = v
	return v

# ===== 산산조각: 그림을 3x3점 덩어리로 나눈 조각들 (색, 말 안에서의 자리) =====
const CHUNK := 3
static func chunks(type: String) -> Array:
	var k := "chunks" + type
	if _mat.has(k):
		return _mat[k]
	var src := core(type)
	var w := src.get_width()
	var h := src.get_height()
	var out := []
	for by in range(0, h, CHUNK):
		for bx in range(0, w, CHUNK):
			var sum := Color(0, 0, 0, 0)
			var n := 0
			for y in range(by, mini(by + CHUNK, h)):
				for x in range(bx, mini(bx + CHUNK, w)):
					var c := src.get_pixel(x, y)
					if c.a > 0.5:
						sum += c
						n += 1
			if n >= 3:
				var c: Color = sum / n
				c.a = 1.0
				out.append({c = c, p = Vector3((bx + CHUNK / 2.0 - w / 2.0) * PX, (h - by - CHUNK / 2.0) * PX, 0)})
	_mat[k] = out
	return out
