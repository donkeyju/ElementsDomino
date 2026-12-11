# ===== 적: 진짜 체스 말 모양 3D =====
# 그림을 돌려 깎지 않고, 체스 말의 옆 모양(높이별 반지름)을 직접 적어서 8각으로 깎아요.
# 한눈에 체스 말로 보이게 특징을 크게: 폰=동그란 머리, 비숍=모자와 비스듬한 홈, 룩=성벽 톱니,
# 나이트=말 머리 옆모습, 킹=왕관과 십자가. 색은 면 방향별 3단계 명암(block_shade)으로 도트 느낌.
class_name Pieces
extends RefCounted

const SEG := 8
const STRETCH := 1.25   # 키 과장 비율
const SIZE := 1.15      # 전체 크기 (작은 화면에서도 모양이 읽히게)
const SHADER := preload("res://block_shade.gdshader")

# 옆 모양: [반지름, 높이] 아래부터 위로 (칸 = 1.0)
const BASE := [[0.34, 0.0], [0.34, 0.06], [0.27, 0.10], [0.25, 0.14]]
const PAWN := [[0.25, 0.14], [0.15, 0.24], [0.09, 0.40], [0.19, 0.43], [0.19, 0.47], [0.08, 0.50],
	[0.15, 0.54], [0.19, 0.62], [0.17, 0.71], [0.11, 0.78], [0.0, 0.81]]
const BISHOP := [[0.25, 0.14], [0.14, 0.30], [0.10, 0.56], [0.19, 0.59], [0.19, 0.63], [0.10, 0.66],
	[0.16, 0.74], [0.175, 0.82], [0.14, 0.92], [0.06, 0.99], [0.0, 1.0]]
const ROOK := [[0.27, 0.14], [0.21, 0.22], [0.19, 0.56], [0.26, 0.62], [0.26, 0.78], [0.14, 0.78], [0.14, 0.74], [0.0, 0.74]]
const KING_BODY := [[0.27, 0.14], [0.17, 0.34], [0.13, 0.70], [0.22, 0.74], [0.22, 0.78], [0.13, 0.81]]
const KING_CROWN := [[0.13, 0.81], [0.20, 0.95], [0.21, 1.0], [0.12, 1.03], [0.0, 1.04]]
# 나이트 머리 옆모습 (x, y): 왼쪽을 보는 말
const HORSE := [[0.17, 0.14], [0.20, 0.40], [0.17, 0.62], [0.12, 0.80], [0.07, 0.90], [0.05, 1.02],
	[-0.02, 0.92], [-0.12, 0.86], [-0.25, 0.73], [-0.29, 0.64], [-0.24, 0.57], [-0.11, 0.60],
	[-0.05, 0.52], [-0.13, 0.36], [-0.17, 0.14]]

const COL := {
	slime = Color("#3e2c26"), flame = Color("#e8d6a8"), drop = Color("#86c0ea"), spark = Color("#4c3c7c"),
	ice = Color("#b4def4"), shell = Color("#c8925a"), iron = Color("#7a5644"), boss = Color("#4a3426"),
}
const GOLD := Color("#e6ae3a")
const DARK := Color("#1c1416")

static var _mats := {}
static var _meshes := {}

static func mat(c: Color) -> ShaderMaterial:
	if _mats.has(c):
		return _mats[c]
	var sm := ShaderMaterial.new()
	sm.shader = SHADER
	sm.set_shader_parameter("col", c)
	_mats[c] = sm
	return sm

static func glow_mat(c: Color) -> StandardMaterial3D:
	var k := "g" + c.to_html()
	if _mats.has(k):
		return _mats[k]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	_mats[k] = m
	return m

# 말 높이 (V자 표시·체력 칸 자리)
static func height(type: String) -> float:
	return SIZE * STRETCH * {slime = 0.81, flame = 0.98, drop = 1.08, spark = 0.81, ice = 0.9, shell = 0.62, iron = 1.02, boss = 1.3}.get(type, 0.8)

# 옆 모양을 8각으로 돌려 깎은 메시 (면마다 평평한 명암 → 각진 도트 느낌)
static func lathe(prof: Array) -> ArrayMesh:
	var key := str(prof)
	if _meshes.has(key):
		return _meshes[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in prof.size() - 1:
		var r0: float = prof[i][0]
		var y0: float = prof[i][1]
		var r1: float = prof[i + 1][0]
		var y1: float = prof[i + 1][1]
		for s in SEG:
			var a0 := TAU * (s + 0.5) / SEG
			var a1 := TAU * (s + 1.5) / SEG
			var p00 := Vector3(sin(a0) * r0, y0, cos(a0) * r0)
			var p01 := Vector3(sin(a1) * r0, y0, cos(a1) * r0)
			var p10 := Vector3(sin(a0) * r1, y1, cos(a0) * r1)
			var p11 := Vector3(sin(a1) * r1, y1, cos(a1) * r1)
			var mid := (p00 + p01 + p10 + p11) / 4.0
			_tri(st, p00, p01, p11, mid)
			_tri(st, p00, p11, p10, mid)
	# 바닥 뚜껑
	var rb: float = prof[0][0]
	if rb > 0:
		for s in SEG:
			var a0 := TAU * (s + 0.5) / SEG
			var a1 := TAU * (s + 1.5) / SEG
			_tri(st, Vector3.ZERO + Vector3(0, prof[0][1], 0), Vector3(sin(a1) * rb, prof[0][1], cos(a1) * rb), Vector3(sin(a0) * rb, prof[0][1], cos(a0) * rb), Vector3(0, prof[0][1] - 1, 0))
	var am := st.commit()
	_meshes[key] = am
	return am

# 삼각형 하나. 옆 모양을 아래→위로 적었기 때문에 감는 순서대로 계산한 법선이 늘 바깥을 봄.
# ref.y < -0.5 이면 바닥 뚜껑 → 아래를 봄
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ref: Vector3) -> void:
	var n := (b - a).cross(c - a)
	if n.length() < 1e-9:
		return
	n = Vector3.DOWN if ref.y < -0.5 else n.normalized()
	for p in [a, b, c]:
		st.set_normal(n)
		st.add_vertex(p)

# 2D 옆모습을 두께 있게 뽑아낸 메시 (나이트 말 머리)
static func extrude(poly: Array, half: float) -> ArrayMesh:
	var key := "ex" + str(poly) + str(half)
	if _meshes.has(key):
		return _meshes[key]
	var pts := PackedVector2Array()
	for p in poly:
		pts.append(Vector2(p[0], p[1]))
	var tris := Geometry2D.triangulate_polygon(pts)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for zs in [1.0, -1.0]:
		for i in range(0, tris.size(), 3):
			for j in 3:
				var q := pts[tris[i + j]]
				st.set_normal(Vector3(0, 0, zs))
				st.add_vertex(Vector3(q.x, q.y, zs * half))
	var cen := Vector2.ZERO
	for q in pts:
		cen += q
	cen /= pts.size()
	for i in pts.size():
		var a := pts[i]
		var b := pts[(i + 1) % pts.size()]
		var e := b - a
		var n2 := Vector2(e.y, -e.x).normalized()
		if n2.dot((a + b) / 2.0 - cen) < 0:
			n2 = -n2
		var n := Vector3(n2.x, n2.y, 0)
		for v in [Vector3(a.x, a.y, half), Vector3(b.x, b.y, half), Vector3(b.x, b.y, -half),
				Vector3(a.x, a.y, half), Vector3(b.x, b.y, -half), Vector3(a.x, a.y, -half)]:
			st.set_normal(n)
			st.add_vertex(v)
	var am := st.commit()
	_meshes[key] = am
	return am

static func _part(root: Node3D, mesh: Mesh, c: Color, pos := Vector3.ZERO, rot := Vector3.ZERO, glow := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	mi.material_override = glow_mat(c) if glow else mat(c)
	mi.set_meta("col", c)
	mi.set_meta("glow", glow)
	root.add_child(mi)
	return mi

static func _box(root: Node3D, sz: Vector3, c: Color, pos: Vector3, rot := Vector3.ZERO, glow := false) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = sz
	return _part(root, bm, c, pos, rot, glow)

# 적 한 마리의 3D 말 (원점 = 바닥 가운데)
static func build(type: String) -> Node3D:
	var root := Node3D.new()
	var c: Color = COL.get(type, Color.GRAY)
	match type:
		"slime", "spark", "flame":
			_part(root, lathe(BASE + PAWN), c)
			if type == "slime":
				# 그을린 나무 틈으로 비치는 용암 금
				_box(root, Vector3(0.03, 0.12, 0.03), Color("#ff7a1a"), Vector3(0.08, 0.30, 0.13), Vector3(0, 0, 0.4), true)
				_box(root, Vector3(0.03, 0.08, 0.03), Color("#ffb020"), Vector3(-0.1, 0.62, 0.11), Vector3(0, 0, -0.5), true)
			elif type == "spark":
				# 목둘레가 번쩍이는 전기 띠
				_part(root, lathe([[0.205, 0.425], [0.205, 0.485]]), Color("#ffe14d"), Vector3.ZERO, Vector3.ZERO, true)
				_box(root, Vector3(0.04, 0.14, 0.04), Color("#9ae8ff"), Vector3(0.12, 0.7, 0.12), Vector3(0, 0, 0.5), true)
				_box(root, Vector3(0.04, 0.14, 0.04), Color("#9ae8ff"), Vector3(-0.12, 0.66, 0.1), Vector3(0, 0, -0.5), true)
			else:
				# 촛불: 심지 + 2단 불꽃, 몸에 흘러내린 촛농
				_box(root, Vector3(0.03, 0.05, 0.03), DARK, Vector3(0, 0.83, 0))
				_box(root, Vector3(0.11, 0.12, 0.11), Color("#ff6a1a"), Vector3(0, 0.91, 0), Vector3(0, 0.78, 0), true)
				_box(root, Vector3(0.06, 0.08, 0.06), Color("#ffe066"), Vector3(0, 0.93, 0), Vector3(0, 0.78, 0), true)
				for k in 3:
					var an := k * TAU / 3 + 0.3
					_box(root, Vector3(0.05, 0.14, 0.05), Color("#fff4d8"), Vector3(sin(an) * 0.15, 0.66, cos(an) * 0.15))
		"drop":
			_part(root, lathe(BASE + BISHOP), c)
			_part(root, lathe([[0.0, 1.0], [0.05, 1.01], [0.055, 1.05], [0.0, 1.09]]), Color("#e8f6ff"))
			# 모자의 비스듬한 홈 (비숍의 상징)
			_box(root, Vector3(0.40, 0.035, 0.40), DARK, Vector3(0.03, 0.84, 0), Vector3(0, 0, 0.6))
			# 속에 비친 물
			_part(root, lathe([[0.0, 0.16], [0.12, 0.2], [0.09, 0.4], [0.0, 0.42]]), Color("#2a7ad8"))
		"ice":
			_part(root, lathe(BASE.slice(0, 3) + ROOK), c)
			# 성벽 톱니 4개 (룩의 상징)
			for k in 4:
				var an := k * TAU / 4 + TAU / 8
				_box(root, Vector3(0.15, 0.16, 0.15), Color("#e4f6ff"), Vector3(sin(an) * 0.18, 0.86, cos(an) * 0.18), Vector3(0, an, 0))
			# 얼음 결정
			for k in 3:
				var an := k * TAU / 3
				_box(root, Vector3(0.07, 0.24, 0.07), Color("#e4f6ff"), Vector3(sin(an) * 0.27, 0.12, cos(an) * 0.27), Vector3(0.4 * cos(an), 0, -0.4 * sin(an)))
		"shell":
			# 장기알 4개가 쌓인 탑 (8각 납작 알, 맨 위에 붉은 글자 자리)
			for k in 4:
				var y0 := k * 0.15
				_part(root, lathe([[0.30, y0], [0.32, y0 + 0.03], [0.32, y0 + 0.10], [0.29, y0 + 0.13], [0.0, y0 + 0.13]]), c if k % 2 == 0 else c.darkened(0.12))
			_box(root, Vector3(0.20, 0.02, 0.04), Color("#a01e1a"), Vector3(0, 0.59, 0), Vector3(0, 0.6, 0))
			_box(root, Vector3(0.04, 0.02, 0.20), Color("#a01e1a"), Vector3(0, 0.59, 0), Vector3(0, 0.6, 0))
		"iron":
			_part(root, lathe(BASE + [[0.25, 0.14], [0.22, 0.20], [0.0, 0.20]]), c)
			_part(root, extrude(HORSE, 0.12), c)
			# 갈기 (뒷머리 톱니)
			for k in 4:
				_box(root, Vector3(0.07, 0.07, 0.18), c.darkened(0.3), Vector3(0.16 - k * 0.025, 0.46 + k * 0.12, 0), Vector3(0, 0, -0.3))
			# 빛나는 눈
			for zs in [1, -1]:
				_box(root, Vector3(0.05, 0.03, 0.01), Color("#ffcc33"), Vector3(-0.1, 0.78, zs * 0.125), Vector3.ZERO, true)
		"boss":
			_part(root, lathe(BASE + KING_BODY), c)
			_part(root, lathe(KING_CROWN), GOLD)
			# 십자가 (킹의 상징)
			_box(root, Vector3(0.09, 0.26, 0.09), GOLD, Vector3(0, 1.16, 0))
			_box(root, Vector3(0.22, 0.08, 0.09), GOLD, Vector3(0, 1.20, 0))
			# 왕관 보석: 불·물·전기
			var gems := [Color("#ff4a20"), Color("#2a96ff"), Color("#b060ff")]
			for k in 3:
				var an := k * TAU / 3
				_box(root, Vector3(0.07, 0.07, 0.04), gems[k], Vector3(sin(an) * 0.205, 0.95, cos(an) * 0.205), Vector3(0, an, 0), true)
		_:
			_part(root, lathe(BASE + PAWN), c)
	# 위에서 내려다봐도 체스 말 실루엣이 잘 보이게 키를 조금 과장
	root.scale = Vector3(SIZE, SIZE * STRETCH, SIZE)
	return root

# 맞았을 때 하얗게 / 원래 색으로
static func set_flash(root: Node3D, on: bool) -> void:
	for ch in root.get_children():
		if ch is MeshInstance3D and ch.has_meta("col"):
			var mi := ch as MeshInstance3D
			if on:
				mi.material_override = glow_mat(Color.WHITE)
			else:
				mi.material_override = glow_mat(mi.get_meta("col")) if mi.get_meta("glow") else mat(mi.get_meta("col"))
