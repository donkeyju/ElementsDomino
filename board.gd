# ===== 3D 보드 =====
# 맵(바닥, 지형), 도미노, 적, 구슬을 3D로 그리고 카메라를 움직여요.
# 화면 전체를 작은 해상도(640x360)로 그린 뒤 정수배로 키우기 때문에 3D도 도트처럼 보여요.
#  좌표: 판의 x칸 → 3D의 X, 판의 y칸 → 3D의 Z(화면 앞쪽), 높이 → Y
class_name Board
extends Node3D

const FLOOR := {
	normal = [Color("#3a4157"), Color("#434b63")], pond = [Color("#34506a"), Color("#3b5874")],
	elec = [Color("#45465a"), Color("#4e4f63")], lava = [Color("#4b3833"), Color("#54403a")],
	boss = [Color("#3d3550"), Color("#463c5a")],
}
const FIXED_COL := Color("#a59d8c")
const SHATTER_DELAY := 0.12   # (예전 값, 안 씀)
const TIP_T := 1.0       # 말이 쓰러져 다음 칸에 닿기까지 (박자)
const BREAK_T := 1.25    # 맞은 뒤 산산조각 나는 때 (박자): 쓰러져 누운 모습을 잠깐 보여 준 뒤
const DOM_T := 0.32      # 도미노 두께 (넘어지는 방향 쪽)

var cam: Camera3D
var terrain: Node3D
var dyn: Node3D
var fxn: Node3D
var m: Dictionary = {}
var dom_nodes := []      # m.doms와 같은 순서의 도미노 노드
var spin := false       # 시험용: 적 말을 빙글빙글 돌려 입체 확인
var en_nodes := []       # m.enemies와 같은 순서의 적 그림
var ball_nodes := []
var trail_nodes := []    # [노드, 나타나는 때]
var liquid_strips := []  # 물·용암 위에서 흘러가는 밝은 줄
var door_nodes := []     # 문 (스위치가 눌리면 바닥으로 내려감)
var sw_nodes := []       # 스위치 버튼
var ghost: Node3D = null
var sol_nodes := []
var _mats := {}
var _outl := {}
var pixel := true        # 도트 느낌: 계단 명암(툰) + 어두운 외곽선
var outline_pp: MeshInstance3D = null
var shrink := 1          # 3D를 몇 배 작게 그려서 키우는지 (화면 좌표 바꿀 때 씀)

# 카메라 상태 (지금 값과 목표 값 사이를 부드럽게 따라감)
var pitch := 50.0        # 내려다보는 각도 (90 = 바로 위)
var size := 8.0          # 화면 세로에 보이는 칸 수
var focus := Vector3.ZERO
var off := Vector2.ZERO  # 화면 안에서 보드를 옮기는 양 (도구 줄을 피하려고)
var shake := 0.0
var yaw := 0.0           # 좌우로 돌린 각도 (라디안)
var center_now := Vector3.ZERO  # 지금 화면 가운데가 보는 곳

func _ready() -> void:
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.near = 0.1
	cam.far = 200
	add_child(cam)
	# 화면 전체 외곽선 판 (카메라에 붙여서 늘 화면을 덮음)
	outline_pp = MeshInstance3D.new()
	var qm := QuadMesh.new()
	outline_pp.mesh = qm
	var sm := ShaderMaterial.new()
	sm.shader = load("res://outline.gdshader")
	sm.render_priority = 100
	outline_pp.material_override = sm
	outline_pp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	outline_pp.extra_cull_margin = 16384
	outline_pp.position = Vector3(0, 0, -1)
	cam.add_child(outline_pp)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -35, 0)
	sun.light_energy = 0.75
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.55
	sun.directional_shadow_max_distance = 40
	add_child(sun)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("#141620")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#aab0d0")
	e.ambient_light_energy = 0.45
	env.environment = e
	add_child(env)
	terrain = Node3D.new()
	add_child(terrain)
	dyn = Node3D.new()
	add_child(dyn)
	fxn = Node3D.new()
	add_child(fxn)

# 판 바깥 바닥 무늬: 2칸 크기 돌판 + 작은 자갈 점 (16x16 그림을 반복)
var _ground := {}
func ground_tex(fl: Array) -> ImageTexture:
	var key: String = fl[0].to_html()
	if _ground.has(key):
		return _ground[key]
	var a: Color = fl[0].darkened(0.5)
	var b: Color = fl[1].darkened(0.55)
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for y in 16:
		for x in 16:
			var c := a if ((x >> 3) + (y >> 3)) % 2 == 0 else b
			if x % 8 == 0 or y % 8 == 0:
				c = c.darkened(0.18)
			img.set_pixel(x, y, c)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 6:
		var px := rng.randi_range(1, 14)
		var py := rng.randi_range(1, 14)
		if px % 8 != 0 and py % 8 != 0:
			img.set_pixel(px, py, img.get_pixel(px, py).lightened(0.12))
	var t := ImageTexture.create_from_image(img)
	_ground[key] = t
	return t

# 같은 색 재질은 한 번만 만들어 돌려 씀
func mat(c: Color, unshaded := false) -> StandardMaterial3D:
	var k := c.to_html() + ("u" if unshaded else "")
	if _mats.has(k):
		return _mats[k]
	var mt := StandardMaterial3D.new()
	mt.albedo_color = c
	mt.roughness = 1.0
	mt.metallic_specular = 0.0
	if unshaded:
		mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if c.a < 1.0:
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mats[k] = mt
	return mt

func box(parent: Node3D, sz: Vector3, p: Vector3, c: Color, unshaded := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = p
	mi.material_override = mat(c, unshaded)
	parent.add_child(mi)
	return mi

# 도미노 몸 재질: 면 방향별 3단계 명암 (block_shade.gdshader)
var _bmats := {}
func block_mat(c: Color) -> ShaderMaterial:
	if _bmats.has(c):
		return _bmats[c]
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://block_shade.gdshader")
	sm.set_shader_parameter("col", c)
	_bmats[c] = sm
	return sm

# 속성 고리: 납작한 둥근 띠 (빛 계산 없이 또렷한 색)
func ring_mesh(c: Color, r: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = r - 0.05
	tm.outer_radius = r
	tm.rings = 16
	tm.ring_segments = 4
	mi.mesh = tm
	mi.scale = Vector3(1, 0.15, 1)
	var mm := StandardMaterial3D.new()
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.albedo_color = c
	mi.material_override = mm
	return mi

func disc(parent: Node3D, r: float, h: float, p: Vector3, c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = 12
	mi.mesh = cm
	mi.position = p
	mi.material_override = mat(c)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func set_style(on: bool, sh: int) -> void:
	pixel = on
	shrink = sh
	_mats.clear()
	if outline_pp:
		outline_pp.visible = on

# 외곽선: 물체를 살짝 키운 뒤 뒷면만 어둡게 그리는 방법 (도트 게임의 1도트 테두리처럼 보임)
func outline_mat(base: Material) -> Material:
	if _outl.has(base):
		return _outl[base]
	var mt: StandardMaterial3D = (base as StandardMaterial3D).duplicate()
	var o := StandardMaterial3D.new()
	o.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	o.albedo_color = Color("#0d0e14")
	o.cull_mode = BaseMaterial3D.CULL_FRONT
	o.grow = true
	o.grow_amount = 0.035 * shrink
	mt.next_pass = o
	_outl[base] = mt
	return mt

func add_outline(n: Node) -> void:
	if true:
		return  # 예전 방식(물체를 키워 뒷면 칠하기)은 모서리가 끊겨서 안 씀. 화면 외곽선(outline_pp)으로 바꿈
	for c in n.get_children():
		add_outline(c)
	if n is MeshInstance3D and n.material_override is StandardMaterial3D:
		var mo: StandardMaterial3D = n.material_override
		var thin: bool = n.mesh is BoxMesh and minf(n.mesh.size.x, minf(n.mesh.size.y, n.mesh.size.z)) < 0.05
		if not thin and mo.albedo_color.a >= 1.0 and mo.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED:
			n.material_override = outline_mat(mo)

static func clear(n: Node) -> void:
	for c in n.get_children():
		c.queue_free()

# ----- 바닥과 지형 (판이 바뀔 때마다 새로 만듦) -----
func build_terrain(map: Dictionary) -> void:
	m = map
	clear(terrain)
	_outl.clear()
	liquid_strips.clear()
	door_nodes.clear()
	sw_nodes.clear()
	var W: int = m.W
	var H: int = m.H
	var fl: Array = FLOOR.get(m.get("theme", "normal"), FLOOR.normal)
	# 판 바깥 바닥: 검은 빈 공간 대신 테마 색 바닥이 화면 끝까지 이어지고, 판은 그 위에 올라온 받침처럼 보임
	var gm := MeshInstance3D.new()
	var gp := PlaneMesh.new()
	gp.size = Vector2(160, 160)
	gm.mesh = gp
	gm.position = Vector3(W / 2.0, -0.72, H / 2.0)
	var gmat := StandardMaterial3D.new()
	gmat.albedo_texture = ground_tex(fl)
	gmat.uv1_scale = Vector3(80, 80, 1)
	gmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	gmat.roughness = 1.0
	gm.material_override = gmat
	gm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	terrain.add_child(gm)
	# 판 몸통 (테두리는 테마 색을 어둡게)
	box(terrain, Vector3(W + 0.3, 0.6, H + 0.3), Vector3(W / 2.0, -0.42, H / 2.0), fl[0].darkened(0.62))
	box(terrain, Vector3(W + 0.5, 0.12, H + 0.5), Vector3(W / 2.0, -0.66, H / 2.0), fl[0].darkened(0.75))
	for y in H:
		for x in W:
			var c: Dictionary = m.cells[y * W + x]
			var p := Vector3(x + 0.5, 0, y + 0.5)
			var t: String = c.t
			if t == "hole":
				box(terrain, Vector3(1, 0.1, 1), p + Vector3(0, -0.45, 0), Color("#07080c"))
				continue
			if t == "water" or t == "lily" or t == "lava":
				var lv := t == "lava"
				box(terrain, Vector3(1, 0.1, 1), p + Vector3(0, -0.13, 0), Color("#b8431c") if lv else Color("#2d6fb3"), lv)
				var sc := Color("#f08a3c") if lv else Color("#5aa7e6")
				for j in 2:
					var s := box(terrain, Vector3(0.28, 0.02, 0.08), p + Vector3(0, -0.07, -0.2 + j * 0.4), sc, true)
					s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					liquid_strips.append([s, x + 0.5, (x * 0.37 + y * 0.21 + j * 0.5), lv])
				if t == "lily":
					disc(terrain, 0.4, 0.04, p + Vector3(0, -0.05, 0), Color("#4fae4a"))
				continue
			box(terrain, Vector3(1, 0.1, 1), p + Vector3(0, -0.05, 0), fl[(x + y) % 2])
			if c.push:
				var pm := MeshInstance3D.new()
				var plane := PlaneMesh.new()
				plane.size = Vector2(0.9, 0.9)
				pm.mesh = plane
				var sm := StandardMaterial3D.new()
				sm.albedo_texture = Sprites.stripes()
				sm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				sm.uv1_scale = Vector3(2, 2, 1)
				sm.roughness = 1.0
				pm.material_override = sm
				pm.position = p + Vector3(0, 0.004, 0)
				terrain.add_child(pm)
			if t == "puddle":
				disc(terrain, 0.44, 0.02, p + Vector3(0, 0.005, 0), Color(0.23, 0.56, 0.82, 0.7))
			elif t == "wire":
				var isw := func(i, j): return i >= 0 and j >= 0 and i < W and j < H and m.cells[j * W + i].t == "wire"
				for dv in Rules.DIRS:
					if isw.call(x + dv.x, y + dv.y):
						box(terrain, Vector3(0.5 if dv.x != 0 else 0.1, 0.04, 0.5 if dv.y != 0 else 0.1), p + Vector3(dv.x * 0.25, 0.02, dv.y * 0.25), Color("#d9b23a"))
				box(terrain, Vector3(0.2, 0.08, 0.2), p + Vector3(0, 0.04, 0), Color("#8a6f20"))
			elif t == "mir":
				# 반사벽: 대각선으로 놓인 은빛 벽 (m=0 "/", m=1 "\")
				var mt: int = c.get("m", 0)
				var wall := Node3D.new()
				wall.position = p
				wall.rotation.y = deg_to_rad(45 if mt == 0 else -45)
				terrain.add_child(wall)
				box(wall, Vector3(1.25, 0.08, 0.3), Vector3(0, 0.04, 0), Color("#3b4a5c"))
				box(wall, Vector3(1.2, 0.72, 0.1), Vector3(0, 0.4, 0), Color("#a8e6ff"))
				box(wall, Vector3(1.2, 0.06, 0.12), Vector3(0, 0.78, 0), Color("#e8fbff"))
			elif t == "door":
				# 문: 보라색 두꺼운 문. 스위치가 눌리면 바닥으로 내려감
				var dn := Node3D.new()
				dn.position = p
				terrain.add_child(dn)
				box(dn, Vector3(0.92, 0.95, 0.92), Vector3(0, 0.47, 0), Color("#6b4fc4"))
				box(dn, Vector3(0.96, 0.08, 0.96), Vector3(0, 0.95, 0), Color("#b39dff"))
				for sg in [-1, 1]:
					box(dn, Vector3(0.94, 0.1, 0.1), Vector3(0, 0.5, sg * 0.42), Color("#4a3590"))
					box(dn, Vector3(0.1, 0.1, 0.94), Vector3(sg * 0.42, 0.5, 0), Color("#4a3590"))
				door_nodes.append(dn)
			elif t == "sw":
				# 스위치: 보라 테두리 바닥판 + 가운데 버튼
				box(terrain, Vector3(0.84, 0.03, 0.84), p + Vector3(0, 0.015, 0), Color("#4a3590"))
				var bt := disc(terrain, 0.22, 0.1, p + Vector3(0, 0.05, 0), Color("#b39dff"))
				sw_nodes.append(bt)
			elif t == "rock":
				box(terrain, Vector3(0.7, 0.4, 0.74), p + Vector3(0, 0.2, 0), Color("#8d8f99"))
				box(terrain, Vector3(0.32, 0.62, 0.36), p + Vector3(-0.08, 0.31, -0.1), Color("#a2a4ad"))
			elif t == "wood":
				box(terrain, Vector3(0.8, 0.22, 0.22), p + Vector3(0, 0.11, 0.2), Color("#8a5a2b"))
				box(terrain, Vector3(0.8, 0.22, 0.22), p + Vector3(0, 0.11, -0.2), Color("#8a5a2b"))
				box(terrain, Vector3(0.22, 0.22, 0.8), p + Vector3(0, 0.33, 0), Color("#a8713a"))
	# 바닥 위로 솟은 것(바위, 나무, 벽, 문)에 외곽선
	for n in terrain.get_children():
		if n is MeshInstance3D and n.mesh is BoxMesh and n.mesh.size.y >= 0.2:
			add_outline(n)
		elif not (n is MeshInstance3D):
			add_outline(n)

# ----- 도미노 하나 만들기 -----
#  pivot(칸 가운데, 방향으로 돌림) → tilt(앞쪽 아래 모서리, 넘어질 때 이 축으로 기울어짐) → 몸통
func make_domino(parent: Node3D, p: Dictionary, fixed: bool, ghost_alpha := 1.0) -> Node3D:
	var pivot := Node3D.new()
	var tilt := Node3D.new()
	tilt.name = "tilt"
	pivot.add_child(tilt)
	var T := 0.36 if fixed else DOM_T   # 두께: 옆에서 봐도 가는 기둥처럼 안 보이게 조금 두껍게
	var Wd := 0.84 if fixed else 0.9   # 넓적하게: 기둥이 아니라 도미노 패로 보이게 (칸 폭 1.0, 옆 칸과 0.1 틈)
	var h: float = Rules.KIND[p.k].h
	var col: Color = FIXED_COL if fixed else Rules.EL[p.el].c
	col.a = ghost_alpha
	tilt.position = Vector3(T / 2, 0, 0)
	if p.k == "split":
		# 갈래 도미노: 진짜 Y자. 아래 기둥 + 위에서 양옆으로 벌어지는 두 팔
		# 앞으로 넘어지면 두 팔이 앞쪽 대각선 두 칸으로 떨어져요
		var sh := h * 0.4
		var ang := deg_to_rad(50)
		var arm := 0.75 / sin(ang) + 0.05
		var parts := [box(tilt, Vector3(T, sh, 0.2), Vector3(-T / 2, sh / 2, 0), col)]
		for sg in [-1, 1]:
			var a := box(tilt, Vector3(T, arm, 0.17), Vector3(-T / 2, sh + arm / 2 * cos(ang) - 0.04, sg * arm / 2 * sin(ang)), col)
			a.rotation = Vector3(sg * ang, 0, 0)
			parts.append(a)
			# 팔 끝 점
			var tip := Vector3(-T / 2, sh + arm * 0.8 * cos(ang) - 0.04, sg * arm * 0.8 * sin(ang))
			for side in [-1, 1]:
				box(tilt, Vector3(0.01, 0.08, 0.08), tip + Vector3(side * (T / 2 + 0.003), 0, 0), Color(0.106, 0.114, 0.149, ghost_alpha))
		if ghost_alpha < 1.0:
			for pt in parts:
				pt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			for pt in parts:
				pt.material_override = block_mat(col)
		parent.add_child(pivot)
		return pivot
	var body := box(tilt, Vector3(T, h, Wd), Vector3(-T / 2, h / 2, 0), col)
	if ghost_alpha >= 1.0:
		body.material_override = block_mat(col)   # 면마다 3단계 명암
	if ghost_alpha < 1.0:
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 크기 표시 점: 1칸=점 1개, 2칸=점 2개(위아래), 갈래=Y 모양 점 3개
	var dots := []
	if p.k == "big":
		dots = [Vector2(0, 0.33), Vector2(0, 0.67)]
	elif p.k == "split":
		dots = [Vector2(-0.1, 0.7), Vector2(0.1, 0.7), Vector2(0, 0.4)]
	else:
		dots = [Vector2(0, 0.55)]
	var dc := Color("#1b1d26")
	dc.a = ghost_alpha
	for side in [-1, 1]:
		for dpt in dots:
			var q := 0.09 if not fixed else 0.08
			box(tilt, Vector3(0.01, q, q), Vector3(-T / 2 + side * (T / 2 + 0.003), h * dpt.y, dpt.x * Wd / 0.6), dc)
	parent.add_child(pivot)
	return pivot

# 넘어지는 각도 (라디안). p = 넘어지기 시작한 뒤 지난 박자
#  0~1박자: 점점 빨라지며 기울어져서, 1박자 때 앞 칸의 도미노에 '탁' 닿음(contact 각도)
#  그 뒤: 앞에 도미노가 있으면 그 도미노가 넘어지는 동안 기대어 따라 눕고(lean),
#        없으면 바닥까지 떨어져 살짝 튕김
static func fall_angle(p: float, h: float, reach: float, lean: bool) -> float:
	var thc := asin(clampf((reach - DOM_T - 0.03) / h, 0.0, 1.0))
	if p < 1.0:
		return thc * p * p
	var q := p - 1.0
	if lean:
		var rest := acos(clampf(0.26 / h, 0.0, 1.0))
		return thc + (rest - thc) * smoothstep(0.0, 1.0, q)
	if q < 0.25:
		var r := q / 0.25
		return thc + (PI / 2 - thc) * r * r
	if q < 0.5:
		return PI / 2 - 0.1 * sin(PI * (q - 0.25) / 0.25)
	return PI / 2

static func reach_of(k: String, dir: int) -> float:
	return (2.0 if k == "big" else 1.0) * (1.414 if dir % 2 == 1 else 1.0)

func place_domino(node: Node3D, x: float, y: float, dir: int, th: float) -> void:
	var f: Vector2i = Rules.D8[dir]
	node.position = Vector3(x + 0.5, 0, y + 0.5)
	node.rotation = Vector3(0, atan2(-f.y, f.x), 0)
	(node.get_node("tilt") as Node3D).rotation = Vector3(0, 0, -th)

# ----- 움직이는 것들 (도미노, 적, 구슬) 다시 만들기 -----
func build_dynamic() -> void:
	clear(dyn)
	dom_nodes.clear()
	en_nodes.clear()
	ball_nodes.clear()
	ghost = null
	for d in m.doms:
		dom_nodes.append(make_domino(dyn, d.p, d.get("fixed", false)))
	for e in m.enemies:
		# 적: 체스 말 모양 3D (Pieces.build). 원점은 말 바닥 가운데
		var s := Pieces.build(e.type)   # 진짜 체스 말 모양 3D (pieces.gd)
		var big: bool = e.type == "boss"
		s.set_meta("sz", 0.0)
		dyn.add_child(s)
		# 발밑 동그란 그늘
		var sh := disc(s, 0.5 if big else 0.32, 0.01, Vector3.ZERO, Color(0, 0, 0, 0.35))
		sh.top_level = true
		s.set_meta("shadow", sh)
		# 발밑 속성 고리: 적의 속성 색 (무속성은 흰색)
		var ring := ring_mesh(Sprites.elem_color(Sprites.elem(e)), 0.5 if big else 0.36)
		ring.top_level = true
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s.add_child(ring)
		s.set_meta("ring", ring)
		# 머리 위 V자 표시: 늘 카메라를 봄, 색 = 속성
		var fc := MeshInstance3D.new()
		fc.mesh = Sprites.face_mesh()
		fc.material_override = Sprites.face_mat(Sprites.elem(e))
		fc.top_level = true
		fc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s.add_child(fc)
		s.set_meta("face", fc)
		# 쓰러질 때 흩어질 조각들 (처음엔 숨김)
		var bits := []
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(str(e.x) + "," + str(e.y) + e.type)
		var csz := Sprites.CHUNK * Sprites.PX
		for ch in Sprites.chunks(e.type):
			var b := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3.ONE * csz
			b.mesh = bm
			var bmat := StandardMaterial3D.new()
			bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			bmat.albedo_color = ch.c
			b.material_override = bmat
			b.visible = false
			dyn.add_child(b)   # 몸(s)이 숨겨져도 조각은 보이게 따로 둠
			# 바깥쪽 + 위로 튀는 속도, 돌아가는 빠르기
			var out: Vector3 = ch.p
			var ang := rng.randf() * TAU
			var dirv := Vector3(out.x + cos(ang) * 0.6, 0, sin(ang) * 0.8).normalized()
			bits.append({n = b, p = ch.p, v = dirv * rng.randf_range(1.2, 2.8) + Vector3(0, rng.randf_range(1.5, 3.5), 0),
				r = Vector3(rng.randf_range(-12, 12), rng.randf_range(-12, 12), rng.randf_range(-12, 12)), sz = csz})
		s.set_meta("bits", bits)
		en_nodes.append(s)
	for n in dom_nodes:
		add_outline(n)
	for b in m.balls:
		var mi := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 0.22
		sp.height = 0.44
		sp.radial_segments = 12
		sp.rings = 6
		mi.mesh = sp
		mi.material_override = mat(Color("#7fd0f5"))
		dyn.add_child(mi)
		ball_nodes.append(mi)
		add_outline(mi)

func set_ghost(cell, dir: int, p) -> void:
	if ghost:
		ghost.queue_free()
		ghost = null
	if cell == null or p == null:
		return
	ghost = make_domino(dyn, p, false, 0.45)
	place_domino(ghost, cell.x, cell.y, dir, 0)

func show_solution(on: bool) -> void:
	for n in sol_nodes:
		n.queue_free()
	sol_nodes.clear()
	if not on:
		return
	for turn in m.sol:
		for s in turn:
			var n := make_domino(dyn, s.p, false, 0.4)
			place_domino(n, s.x, s.y, s.dir, 0)
			sol_nodes.append(n)

# 연쇄가 지나간 칸에 속성 색을 깔기
func build_trail(tr: Array) -> void:
	clear(fxn)
	trail_nodes.clear()
	for t in tr:
		var c: Color = Rules.EL[t.el].c
		c.a = 0.0
		var mt := StandardMaterial3D.new()
		mt.albedo_color = c
		mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var mi := MeshInstance3D.new()
		var pl := PlaneMesh.new()
		pl.size = Vector2(1, 1)
		mi.mesh = pl
		mi.material_override = mt
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(t.x + 0.5, 0.008, t.y + 0.5)
		fxn.add_child(mi)
		trail_nodes.append([mi, t.t])

# ----- 매 프레임: 연출 시계(at)에 맞춰 모양 바꾸기 -----
#  anim이 없으면(배치 중) at=아주 큰 값 → 모든 일이 다 끝난 상태로 그림
func update_frame(at: float, animating: bool, now: float) -> void:
	for i in dom_nodes.size():
		if i >= m.doms.size():
			break
		var d: Dictionary = m.doms[i]
		var th := 0.0
		if d.get("fell", false):
			th = fall_angle(maxf(0, at - d.fallT) if animating else 9.0, Rules.KIND[d.p.k].h, reach_of(d.p.k, d.dir), d.get("lean", false))
		place_domino(dom_nodes[i], d.x, d.y, d.dir, th)
		var node: Node3D = dom_nodes[i]
		# 비스듬히(45도) 맞은 도미노: 넘어지는 동안 맞은 쪽으로 살짝 비틀림
		if animating and d.get("fell", false) and d.get("twist", 0) != 0:
			var p := clampf(at - d.fallT, 0.0, 1.3)
			node.rotation.y -= d.twist * deg_to_rad(45) * 0.3 * sin(PI * minf(p / 1.3, 1.0))
		# 옆면을 맞은 도미노: 넘어지지 않고 '툭' 흔들림
		if animating and d.has("wob"):
			var tl: Node3D = node.get_node("tilt")
			for wt in d.wob:
				var q: float = at - wt
				if q >= 0 and q < 0.8:
					tl.rotation.x = 0.2 * sin(q * 28.0) * (1.0 - q / 0.8)
	for i in en_nodes.size():
		var e: Dictionary = m.enemies[i]
		var s: Node3D = en_nodes[i]
		var alpha := 1.0
		var flash := false
		if animating and e.has("hits"):
			for h in e.hits:
				if at >= h.t and at < h.t + 0.5:
					flash = int((at - h.t) * 8) % 2 == 0
		var bits: Array = s.get_meta("bits")
		var shatter := -1.0   # 부서진 뒤 지난 시간
		var tip := 0.0        # 쓰러진 정도 0~1
		# 말: 맞으면 1박자 동안 맞은 방향으로 쓰러져 다음 칸을 친 뒤, 산산조각 나며 사라짐 (도미노와 구분)
		if e.get("dead", false):
			if not animating:
				alpha = 0.0
			else:
				var brk: float = e.get("brk", e.deadT + BREAK_T)
				if e.get("fmode", "tip") == "tip":
					tip = clampf((at - e.deadT) / TIP_T, 0.0, 1.0)
				if at > brk:
					alpha = 0.0
					shatter = at - brk
		# 조각: 부서진 순간부터 튀어 올랐다 떨어져 바닥에서 통통, 1.4박자 뒤 사라짐
		var ep0 := enemy_pos(e, e.deadT if e.get("dead", false) else at, animating) + slide_off(e, e.get("brk", 0.0))
		for bt in bits:
			var bn: MeshInstance3D = bt.n
			bn.visible = shatter >= 0 and shatter < 1.6
			if not bn.visible:
				continue
			var q := shatter * 1.6
			var pos: Vector3 = Vector3(ep0.x + 0.5, 0, ep0.y + 0.55) + bt.p + bt.v * q + Vector3(0, -9.0 * q * q / 2, 0)
			var floor_y: float = bt.sz / 2
			if pos.y < floor_y:
				pos.y = floor_y + absf(sin(q * 9)) * 0.05 * maxf(0, 1 - q)
			bn.position = pos
			bn.rotation = bt.r * minf(q, 0.5)
			bn.scale = Vector3.ONE * clampf((1.6 - shatter) * 2.0, 0.0, 1.0)
		s.visible = alpha > 0
		(s.get_meta("shadow") as Node3D).visible = alpha > 0
		if alpha <= 0:
			continue
		if s.get_meta("fl", false) != flash:
			Pieces.set_flash(s, flash)
			s.set_meta("fl", flash)
		if spin:
			s.rotation.y = Engine.get_process_frames() * 0.12
		var ep := enemy_pos(e, at, animating)
		var lean := 0.0
		if animating and e.get("dead", false) and e.get("fmode", "") == "slide" and at >= e.deadT:
			ep += slide_off(e, at)
			# 밀려가는 동안 앞으로 살짝 기울었다가, 부딪히면 뒤로 젖혀짐
			lean = 0.35 if at < e.ftc else -0.25
		var kx := 0.0
		if animating and e.has("hits"):
			for h in e.hits:
				if at >= h.t and at < h.t + 0.3 and h.dmg:
					kx = sin((at - h.t) * 60) * 0.06
		# 맞으면 납작하게 눌렸다가 튕겨 돌아옴 (쓰러지는 한 방은 더 세게 눌림)
		var sq := 0.0
		if animating and e.has("hits"):
			for h in e.hits:
				var dt2: float = at - h.t
				if dt2 >= 0 and dt2 < 0.45:
					var killing: bool = e.get("dead", false) and e.deadT == h.t
					var amp := 0.15 if killing else (0.4 if h.dmg else 0.15)   # 쓰러지는 한 방은 납작해지지 않게
					sq = maxf(sq, amp * (1.0 - dt2 / 0.45) * cos(dt2 * 22.0 if not killing else 0.0))
		s.scale = Vector3(1 + sq * 0.6, maxf(0.3, 1 - sq), 1 + sq * 0.6)
		# 쓰러지는 말: 맞은 방향(fdir)으로 바닥에 눕기. 방향 없이 쓰러지면 화면 앞쪽으로
		if lean != 0.0:
			var fv2: Vector2i = Rules.D8[maxi(0, e.get("fdir", 2))]
			var ax2 := Vector3.UP.cross(Vector3(fv2.x, 0, fv2.y).normalized()).normalized()
			s.basis = Basis(ax2, lean) * Basis.from_scale(s.scale)
		elif tip > 0:
			var fd: int = e.get("fdir", -1)
			var fv: Vector2i = Rules.D8[fd if fd >= 0 else 2]
			var dir3 := Vector3(fv.x, 0, fv.y).normalized()
			var axis := Vector3.UP.cross(dir3).normalized()
			var ang := PI / 2 * (1.0 - pow(1.0 - tip, 2.0))   # 처음에 휙 기울고 끝에 바닥에 닿음
			s.basis = Basis(axis, ang).scaled(s.scale) if false else Basis(axis, ang) * Basis.from_scale(s.scale)
		else:
			s.basis = Basis.from_scale(s.scale)
		var sz: float = s.get_meta("sz")
		var hop := enemy_hop(e, at) if animating else 0.0
		s.position = Vector3(ep.x + 0.5 + kx, sz + hop, ep.y + 0.55)
		(s.get_meta("shadow") as Node3D).position = Vector3(ep.x + 0.5, 0.006, ep.y + 0.55)
		var ring: MeshInstance3D = s.get_meta("ring")
		ring.position = Vector3(ep.x + 0.5, 0.012, ep.y + 0.55)
		var fc: MeshInstance3D = s.get_meta("face")
		# V자 표시: 체력 칸보다 위에 떠서 위아래로 살짝 흔들림
		var bob := 0.04 * sin(Engine.get_process_frames() * 0.12 + i)
		fc.position = s.position + Vector3(0, Pieces.height(e.type) + 0.30 + bob, 0)
		fc.visible = alpha > 0 and not e.get("dead", false)
		ring.visible = not e.get("dead", false)
		# 보스는 약점이 바뀌면 눈·고리 색도 바뀜
		if e.type == "boss":
			var el := Sprites.elem(e)
			fc.material_override = Sprites.face_mat(el)
			(ring.material_override as StandardMaterial3D).albedo_color = Sprites.elem_color(el)
	for i in ball_nodes.size():
		var b: Dictionary = m.balls[i]
		var mi: MeshInstance3D = ball_nodes[i]
		var bx: float = b.x
		var by: float = b.y
		var z := 0.22
		var vis := true
		if animating and b.has("path"):
			var pa: Array = b.path
			if at < pa[0].t:
				bx = pa[0].x
				by = pa[0].y
			else:
				var k := 0
				while k < pa.size() - 1 and at >= pa[k + 1].t:
					k += 1
				var a: Dictionary = pa[k]
				if k + 1 < pa.size():
					var n: Dictionary = pa[k + 1]
					var qq: float = (at - a.t) / (n.t - a.t)
					bx = lerpf(a.x, n.x, qq)
					by = lerpf(a.y, n.y, qq)
					if n.get("hole", false):
						z = 0.22 - qq * 0.5
				else:
					bx = a.x
					by = a.y
					if a.get("hole", false):
						vis = false
		elif b.get("gone", false):
			vis = false
		mi.visible = vis
		mi.position = Vector3(bx + 0.5, z, by + 0.5)
	for tn in trail_nodes:
		var k := clampf((at - tn[1]) * 2, 0, 1) if animating or at > 1e8 else 0.0
		var mt: StandardMaterial3D = tn[0].material_override
		mt.albedo_color.a = 0.35 * k
	# 문과 스위치: 눌린 때(press_t)부터 버튼이 들어가고 문이 내려감
	var pt: float = m.get("press_t", -1.0)
	var open_k := 0.0
	var btn_k := 0.0
	if pt >= 0:
		if animating:
			open_k = clampf((at - pt - Rules.DOOR_T) / 0.4, 0.0, 1.0)
			btn_k = clampf((at - pt) / 0.15, 0.0, 1.0)
		elif at > 1e8:
			open_k = 1.0
			btn_k = 1.0
	for dn in door_nodes:
		dn.position.y = -0.98 * ease(open_k, 0.5)
		dn.visible = open_k < 1.0
	for bt in sw_nodes:
		bt.position.y = 0.05 - 0.04 * btn_k
		bt.material_override = mat(Color("#7fe08a") if btn_k >= 1.0 else Color("#b39dff"))
	for st in liquid_strips:
		var o: float = fmod(now * (0.4 if st[3] else 0.7) + st[2], 1.0)
		st[0].position.x = st[1] - 0.3 + 0.6 * o

# 물에 밀린 적: 밀린 때에 맞춰 0.5박자 동안 미끄러지듯 이동 (처음엔 빠르게, 끝엔 천천히)
const KNOCK_T := 0.5
# 적 그림의 세운 높이 (체력 칸을 머리 위에 두는 데 씀)
func enemy_h(type: String) -> float:
	return Pieces.height(type)

func enemy_pos(e: Dictionary, at: float, animating: bool) -> Vector2:
	if not animating or not e.has("path"):
		return Vector2(e.x, e.y)
	var ex: float = e.path[0].x
	var ey: float = e.path[0].y
	for i in range(1, e.path.size()):
		var a: Dictionary = e.path[i]
		if at >= a.t + KNOCK_T:
			ex = a.x
			ey = a.y
		else:
			if at > a.t:
				var qq: float = ease((at - a.t) / KNOCK_T, 0.4)
				ex = lerpf(ex, a.x, qq)
				ey = lerpf(ey, a.y, qq)
			break
	return Vector2(ex, ey)

# 쓰러진 말이 밀려간 거리: 맞은 때 → 부딪힌 때(ftc)까지 점점 빠르게 밀려가고, 부딪힌 뒤엔 반동으로 살짝 튕겨 돌아옴
func slide_off(e: Dictionary, at: float) -> Vector2:
	if e.get("fmode", "") != "slide" or not e.get("dead", false):
		return Vector2.ZERO
	var to: Vector2 = e.fto
	var t0: float = e.deadT
	var tc: float = e.ftc
	if at <= t0:
		return Vector2.ZERO
	if at < tc:
		var q := (at - t0) / maxf(0.01, tc - t0)
		return to * q * q
	var r := clampf((at - tc) / 0.2, 0.0, 1.0)
	return to * (1.0 - 0.3 * sin(r * PI * 0.5))

# 밀릴 때 살짝 뛰어오르는 높이
func enemy_hop(e: Dictionary, at: float) -> float:
	if not e.has("path"):
		return 0.0
	for i in range(1, e.path.size()):
		var a: Dictionary = e.path[i]
		if at > a.t and at < a.t + KNOCK_T:
			return 0.3 * sin(PI * (at - a.t) / KNOCK_T)
	return 0.0

# ----- 카메라 -----
# 판 전체가 화면의 area(도구 줄을 뺀 빈 곳) 안에 꽉 차도록 크기와 위치를 계산
func fit_params(area: Rect2, vp: Vector2, pit: float) -> Dictionary:
	var W: float = m.W
	var H: float = m.H
	var ph := deg_to_rad(pit)
	var need_w := W + 0.2
	var need_h := H * sin(ph) + 1.0 * cos(ph) + 0.2
	var u := maxf(need_w / area.size.x, need_h / area.size.y)   # 화면 1점 = 몇 칸
	var c := area.get_center()
	return {size = u * vp.y, focus = Vector3(W / 2.0, 0.35, H / 2.0), off = Vector2(vp.x / 2 - c.x, c.y - vp.y / 2) * u}

func apply_camera(vp: Vector2) -> void:
	var ph := deg_to_rad(pitch)
	# 카메라는 보는 곳(focus)에서 pitch만큼 위로, yaw만큼 옆으로 돌아간 자리에 있음
	var dirv := Vector3(sin(yaw) * cos(ph), sin(ph), cos(yaw) * cos(ph))
	cam.size = size
	cam.position = focus + dirv * 40
	if pitch > 89.5:
		cam.look_at(focus, Vector3(-sin(yaw), 0, -cos(yaw)))
	else:
		cam.look_at(focus, Vector3.UP)
	var u := size / vp.y
	var sx := (randf() - 0.5) * 2 * shake * u
	var sy := (randf() - 0.5) * 2 * shake * u
	var bx := cam.basis.x
	var by := cam.basis.y
	cam.position += bx * (off.x + sx) + by * (off.y + sy)
	center_now = focus + bx * off.x + by * off.y

# 화면 위치 → 판의 칸 (바닥 평면과 만나는 점)
func cell_at(screen: Vector2):
	if m.is_empty():
		return null
	var o := cam.project_ray_origin(screen / shrink)
	var n := cam.project_ray_normal(screen / shrink)
	if absf(n.y) < 0.0001:
		return null
	var t := -o.y / n.y
	var p := o + n * t
	var x := int(floor(p.x))
	var y := int(floor(p.z))
	if x >= 0 and y >= 0 and x < m.W and y < m.H:
		return Vector2i(x, y)
	return null

func to_screen(p: Vector3) -> Vector2:
	return cam.unproject_position(p) * shrink
