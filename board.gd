# ===== 3D 보드 =====
# 맵(바닥, 지형), 도미노, 적, 구슬을 3D로 그리고 카메라를 움직여요.
# 화면 전체를 작은 해상도(640x360)로 그린 뒤 정수배로 키우기 때문에 3D도 도트처럼 보여요.
#  좌표: 판의 x칸 → 3D의 X, 판의 y칸 → 3D의 Z(화면 앞쪽), 높이 → Y
class_name Board
extends Node3D

const DominoSkin = preload("res://domino_skin.gd")
const DominoFX = preload("res://domino_fx.gd")
const FLOOR := {
	normal = [Color("#3e3541"), Color("#5c5560")], pond = [Color("#5c5560"), Color("#5c5560")],
	elec = [Color("#3e3541"), Color("#5c5560")], lava = [Color("#3e3541"), Color("#5d3723")],
	boss = [Color("#3e3541"), Color("#3e3541")],
}
const FIXED_COL := Color("#a49b98")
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
var trail_nodes := []    # 속성 효과 (칸마다): 바닥 자국 + 움직이는 조각들
var wood_nodes := {}     # 장작더미: 칸 → {parts, embers}
var wood_burn := {}      # 장작더미: 칸 → 불붙은 때
var lava_bits := []      # 용암 칸에서 튀어 오르는 불똥
var liquid_strips := []  # 물·용암 위에서 흘러가는 밝은 줄 (예전 방식, 지금은 안 씀)
var start_surf := []     # 시작 칸 금판 윗면 (빛이 천천히 숨 쉼)
var liquid_surf := []    # 물·용암 표면: [메시, 용암?, 가장자리 비트, 씨앗] → 도트 그림 3장을 번갈아 (일렁임)
var _liq := {}
var door_nodes := []     # 문 (스위치가 눌리면 바닥으로 내려감)
var sw_nodes := []       # 스위치 버튼: [누름돌, 원래 높이]
var rune_nodes := []     # 버튼·문의 열쇠 구멍 빛 (눌리면 금빛)
var _rune_m := {}
var skin_eq := {}        # 속성별로 끼운 꾸밈 단계 (main 이 넣어 줌)
var deco_v2 := false     # 시안: 새 구조물 모양 (바위·버튼·문·나무·전선·용암·물웅덩이·구멍)
var ghost: Node3D = null
var sol_nodes := []
var sol_only := []   # 힌트: 정답 중 이 칸들만 보여 줌 ([줄 번호, 몇째] 목록). 비면 정답 전체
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
	e.background_color = Color("#18101d")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#86aecd")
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

# 돌바닥 타일 그림 (24x24 도트, 시작화면 그림의 이끼 낀 돌바닥 느낌)
# v: 모양 0=통판 1=가로 두 장 2=세로 두 장 3=금 간 판 / moss: 이끼 끼었는지
var _stone := {}
func stone_tex(base: Color, v: int, moss: bool, seed_: int) -> ImageTexture:
	var key := "%s%d%s%d" % [base.to_html(), v, moss, seed_]
	if _stone.has(key):
		return _stone[key]
	var n := 24
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_ * 7919 + v * 131
	var mortar := base.darkened(0.45)
	var hi := base.lightened(0.14)
	var lo := base.darkened(0.16)
	# 돌 조각 나누기: 각 조각은 [x0, y0, x1, y1]
	var parts := [[0, 0, n, n]]
	if v == 99:   # (나눈 돌판은 칸이 헷갈려서 안 씀; v는 얼룩 모양만 바꿈)
		parts = [[0, 0, n, 12], [0, 12, n, n]]
	for pr in parts:
		var tint := rng.randf_range(-0.05, 0.05)
		for y in range(pr[1], pr[3]):
			for x in range(pr[0], pr[2]):
				var c: Color = base.lightened(tint) if tint > 0 else base.darkened(-tint)
				if x == pr[2] - 1 or y == pr[3] - 1:
					c = mortar           # 이음매 (오른쪽·아래)
				elif x == pr[0] or y == pr[1]:
					c = hi               # 빛 받는 모서리 (왼쪽·위)
				elif x == pr[2] - 2 or y == pr[3] - 2:
					c = lo               # 그늘진 모서리
				img.set_pixel(x, y, c)
	# 돌 표면: 자잘한 점 대신 큼직하고 흐린 얼룩 몇 개 (닳은 자국)
	for i in 3:
		var bx := rng.randi_range(3, n - 8)
		var by := rng.randi_range(3, n - 8)
		var bw := rng.randi_range(3, 5)
		var bh := rng.randi_range(2, 4)
		var lighter := rng.randf() < 0.5
		for y in range(by, by + bh):
			for x in range(bx, bx + bw):
				if (x == bx or x == bx + bw - 1) and (y == by or y == by + bh - 1):
					continue   # 모서리 깎아 둥글게
				var c0 := img.get_pixel(x, y)
				img.set_pixel(x, y, c0.lightened(0.035) if lighter else c0.darkened(0.04))
	if false:   # (예전: 금 간 선. 어색하다는 의견으로 뺌)
		var cx := rng.randi_range(5, 10)
		var cy := rng.randi_range(4, 8)
		for i in 9:
			if cx < 1 or cy < 1 or cx > n - 3 or cy > n - 3:
				break
			img.set_pixel(cx, cy, mortar)
			if rng.randf() < 0.5:
				cx += 1
			else:
				cy += 1
			cx += 1 if rng.randf() < 0.3 else 0
	if moss:     # 이끼: 이음매 근처에 초록 점 무리
		var mx := rng.randi_range(0, n - 1)
		var my := n - 2 if rng.randf() < 0.5 else 1
		for i in 6:
			var px := clampi(mx + rng.randi_range(-2, 2), 0, n - 1)
			var py := clampi(my + rng.randi_range(-1, 1), 0, n - 1)
			img.set_pixel(px, py, img.get_pixel(px, py).lerp(Color("#5c5560"), 0.6))
	var t := ImageTexture.create_from_image(img)
	_stone[key] = t
	return t

var _stone_mats := {}
func stone_mat(base: Color, v: int, moss: bool, seed_: int, uv := 1.0) -> StandardMaterial3D:
	var key := "%s%d%s%d%f" % [base.to_html(), v, moss, seed_, uv]
	if _stone_mats.has(key):
		return _stone_mats[key]
	var sm := StandardMaterial3D.new()
	sm.albedo_texture = stone_tex(base, v, moss, seed_)
	sm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sm.uv1_scale = Vector3(uv, uv, 1)
	sm.roughness = 1.0
	_stone_mats[key] = sm
	return sm

# 테마 바닥색을 돌 색 쪽으로 섞음 (밝은 칸 / 어두운 칸 = 체스판)
func stone_base(fl: Array, dark: bool) -> Color:
	var st := Color("#6d6271") if not dark else Color("#5c5560")
	return st.lerp(fl[1] if not dark else fl[0], 0.22)

# 판 위에 깔리는 돌판 한 장 (윗면 그림)
func floor_plane(parent: Node3D, sz: Vector2, p: Vector3, mt: Material) -> MeshInstance3D:
	var pm := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = sz
	pm.mesh = plane
	pm.material_override = mt
	pm.position = p
	parent.add_child(pm)
	return pm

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
	tm.inner_radius = r - 0.09
	tm.outer_radius = r
	tm.rings = 16
	tm.ring_segments = 4
	mi.mesh = tm
	mi.scale = Vector3(1, 0.15, 1)
	var mm := StandardMaterial3D.new()
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.albedo_color = c
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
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
	o.albedo_color = Color("#170d0e")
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
	liquid_surf.clear()
	start_surf.clear()
	wood_nodes.clear()
	wood_burn.clear()
	lava_bits.clear()
	door_nodes.clear()
	sw_nodes.clear()
	rune_nodes.clear()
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
	gmat.albedo_texture = stone_tex(stone_base(fl, true).darkened(0.45), 1, false, 3)
	gmat.uv1_scale = Vector3(120, 120, 1)
	gmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	gmat.roughness = 1.0
	gm.material_override = gmat
	gm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	terrain.add_child(gm)
	# 판 몸통 (돌 받침)
	box(terrain, Vector3(W + 0.3, 0.6, H + 0.3), Vector3(W / 2.0, -0.42, H / 2.0), stone_base(fl, true).darkened(0.5))
	box(terrain, Vector3(W + 0.5, 0.12, H + 0.5), Vector3(W / 2.0, -0.66, H / 2.0), stone_base(fl, true).darkened(0.65))
	# 판 둘레 낮은 돌담: 칸마다 같은 크기 돌덩이를 가지런히, 네 모서리엔 조금 큰 기둥돌
	var wall_c := stone_base(fl, false).darkened(0.1)
	var wm := block_mat(wall_c)
	for i in W:
		for zz in [-0.2, H + 0.2]:
			var wb := box(terrain, Vector3(0.96, 0.22, 0.36), Vector3(i + 0.5, 0.0, zz), wall_c)
			wb.material_override = wm
	for j in H:
		for xx in [-0.2, W + 0.2]:
			var wb := box(terrain, Vector3(0.36, 0.22, 0.96), Vector3(xx, 0.0, j + 0.5), wall_c)
			wb.material_override = wm
	var cm := block_mat(wall_c.darkened(0.08))
	for cx in [-0.2, W + 0.2]:
		for cz in [-0.2, H + 0.2]:
			var cb := box(terrain, Vector3(0.44, 0.3, 0.44), Vector3(cx, 0.04, cz), wall_c)
			cb.material_override = cm
	for y in H:
		for x in W:
			var c: Dictionary = m.cells[y * W + x]
			var p := Vector3(x + 0.5, 0, y + 0.5)
			var t: String = c.t
			if t == "hole":
				box(terrain, Vector3(1, 0.1, 1), p + Vector3(0, -0.45, 0), Color("#070409"))
				if deco_v2:
					hole_v2(p, x, y, fl)
				continue
			if deco_v2 and t == "lava":
				lava_v2(p, x, y)
				continue
			if t == "water" or t == "lily" or t == "lava":
				liquid_cell(p, x, y, t)
				continue
			var dark_cell := (x + y) % 2 == 1
			box(terrain, Vector3(1, 0.1, 1), p + Vector3(0, -0.05, 0), stone_base(fl, dark_cell).darkened(0.3))
			var hsh := (x * 73856093) ^ (y * 19349663) ^ int(m.get("seed", 0))
			hsh = absi(hsh)
			floor_plane(terrain, Vector2(1, 1), p + Vector3(0, 0.001, 0), stone_mat(stone_base(fl, dark_cell), hsh % 3, (hsh >> 3) % 4 == 0, (hsh >> 6) % 3))
			if c.push:
				start_plate(p)
			if deco_v2 and t in ["wire", "door", "sw", "rock", "wood"]:
				prop_v2(t, p, x, y)
			elif t == "puddle":
				overlay(p + Vector3(0, 0.003, 0), puddle_tex(absi(x * 31 + y * 17)), true)
			elif t == "wire":
				make_wire(p, x, y)
			elif t == "mir":
				# 반사벽: 대각선으로 놓인 은빛 벽 (m=0 "/", m=1 "\")
				var mt: int = c.get("m", 0)
				var wall := Node3D.new()
				wall.position = p
				wall.rotation.y = deg_to_rad(45 if mt == 0 else -45)
				terrain.add_child(wall)
				box(wall, Vector3(1.25, 0.08, 0.3), Vector3(0, 0.04, 0), Color("#3e3541"))
				box(wall, Vector3(1.2, 0.72, 0.1), Vector3(0, 0.4, 0), Color("#9fe0ff"))
				box(wall, Vector3(1.2, 0.06, 0.12), Vector3(0, 0.78, 0), Color("#faf0ce"))
			elif t == "door":
				make_door(p, x, y)
			elif t == "sw":
				make_switch(p)
			elif t == "rock":
				theme_rock(p, m.get("decor", m.get("theme", "normal")))
			elif t == "wood":
				make_woodpile(terrain, p, Vector2i(x, y))
	# 바닥 위로 솟은 것(바위, 나무, 벽, 문)에 외곽선
	for n in terrain.get_children():
		if n is MeshInstance3D and n.mesh is BoxMesh and n.mesh.size.y >= 0.2:
			add_outline(n)
		elif not (n is MeshInstance3D):
			add_outline(n)

# =====================================================================
#  시안: 새 구조물 모양 (deco_v2). 모두 면 방향 3단계 명암(block_mat)으로 또렷하게
# =====================================================================
func sbox(parent: Node3D, sz: Vector3, p: Vector3, c: Color, rot_y := 0.0) -> MeshInstance3D:
	var b := box(parent, sz, p, c)
	b.material_override = block_mat(c)
	b.rotation.y = rot_y
	return b

func glow_box(parent: Node3D, sz: Vector3, p: Vector3, c: Color) -> MeshInstance3D:
	var b := box(parent, sz, p, c, true)
	b.material_override = _fx_mat(c)
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return b

func prop_v2(t: String, p: Vector3, x: int, y: int) -> void:
	var W: int = m.W
	var hsh := absi((x * 73856093) ^ (y * 19349663))
	match t:
		"rock":
			# 바위: 어두운 점판암 덩어리 3단 + 작은 돌 + 가끔 이끼 (판 돌과 같은 계열 색)
			var r0 := deg_to_rad(float(hsh % 5 - 2) * 7.0)
			sbox(terrain, Vector3(0.84, 0.26, 0.8), p + Vector3(0, 0.13, 0), Color("#5c5560"), r0)
			sbox(terrain, Vector3(0.64, 0.3, 0.6), p + Vector3(-0.04, 0.4, 0.02), Color("#6d6271"), r0 + 0.2)
			sbox(terrain, Vector3(0.34, 0.2, 0.34), p + Vector3(0.06, 0.64, -0.04), Color("#817783"), r0 - 0.15)
			sbox(terrain, Vector3(0.18, 0.12, 0.18), p + Vector3(0.3, 0.06, 0.3), Color("#6d6271"), 0.4)
			if hsh % 3 == 0:
				box(terrain, Vector3(0.3, 0.03, 0.22), p + Vector3(-0.1, 0.56, 0.1), Color("#5c5560"))
		"sw":
			# 버튼: 돌 받침판 + 금 징 4개 + 가운데 룬 판 (눌리면 내려가며 초록 빛)
			sbox(terrain, Vector3(0.86, 0.06, 0.86), p + Vector3(0, 0.03, 0), Color("#5c5560"))
			box(terrain, Vector3(0.62, 0.02, 0.62), p + Vector3(0, 0.061, 0), Color("#201b23"))
			for cx in [-0.34, 0.34]:
				for cz in [-0.34, 0.34]:
					sbox(terrain, Vector3(0.08, 0.05, 0.08), p + Vector3(cx, 0.085, cz), Color("#e2a940"))
			var bt := box(terrain, Vector3(0.46, 0.1, 0.46), p + Vector3(0, 0.05, 0), Color("#a49b98"))
			sw_nodes.append([bt, bt.position.y])
			glow_box(terrain, Vector3(0.24, 0.012, 0.06), p + Vector3(0, 0.108, 0), Color("#faf0ce"))
			glow_box(terrain, Vector3(0.06, 0.012, 0.24), p + Vector3(0, 0.108, 0), Color("#faf0ce"))
		"door":
			# 문: 쇠창살 내리닫이 문 + 가운데 보라 자물쇠 보석 (버튼과 같은 색) / 모서리엔 낮은 돌 받침
			var wl := func(i): return i < 0 or i >= W or m.cells[y * W + i].t in ["rock", "door", "hole"]
			var horiz: bool = wl.call(x - 1) or wl.call(x + 1)
			for cx in [-0.42, 0.42]:
				for cz in [-0.42, 0.42]:
					sbox(terrain, Vector3(0.16, 0.18, 0.16), p + Vector3(cx, 0.09, cz), Color("#6d6271"))
			var dn := Node3D.new()
			dn.position = p
			terrain.add_child(dn)
			var g := Node3D.new()
			g.rotation.y = 0.0 if horiz else PI / 2
			dn.add_child(g)
			var iron := Color("#3e3541")
			for i in 5:
				sbox(g, Vector3(0.08, 0.92, 0.08), Vector3(-0.36 + i * 0.18, 0.46, 0), iron)
				sbox(g, Vector3(0.05, 0.1, 0.05), Vector3(-0.36 + i * 0.18, -0.02, 0), iron)   # 창살 끝 뾰족
			for hy in [0.2, 0.7]:
				sbox(g, Vector3(0.9, 0.08, 0.12), Vector3(0, hy, 0), Color("#5c5560"))
			sbox(g, Vector3(0.96, 0.1, 0.18), Vector3(0, 0.95, 0), Color("#5c5560"))
			sbox(g, Vector3(0.26, 0.26, 0.16), Vector3(0, 0.45, 0), Color("#2b252f"))
			glow_box(g, Vector3(0.12, 0.12, 0.2), Vector3(0, 0.45, 0), Color("#86aecd"))
			door_nodes.append(dn)
		"wire":
			# 전선: 검은 피복 굵은 줄 + 위에 구리 심 / 칸 가운데 이음 상자(노란 번개 판)
			var isw := func(i, j): return i >= 0 and j >= 0 and i < W and j < m.H and m.cells[j * W + i].t == "wire"
			for dv in Rules.DIRS:
				if isw.call(x + dv.x, y + dv.y):
					var hz: bool = dv.x != 0
					sbox(terrain, Vector3(0.5 if hz else 0.18, 0.09, 0.5 if not hz else 0.18), p + Vector3(dv.x * 0.25, 0.045, dv.y * 0.25), Color("#2b252f"))
					box(terrain, Vector3(0.5 if hz else 0.06, 0.012, 0.5 if not hz else 0.06), p + Vector3(dv.x * 0.25, 0.096, dv.y * 0.25), Color("#ea8c2c"))
					# 피복 고정쇠 (칸 경계 쪽)
					sbox(terrain, Vector3(0.05 if hz else 0.24, 0.11, 0.24 if hz else 0.05), p + Vector3(dv.x * 0.4, 0.055, dv.y * 0.4), Color("#5c5560"))
			sbox(terrain, Vector3(0.3, 0.16, 0.3), p + Vector3(0, 0.08, 0), Color("#6c473e"))
			sbox(terrain, Vector3(0.22, 0.02, 0.22), p + Vector3(0, 0.17, 0), Color("#e2a940"))
			box(terrain, Vector3(0.05, 0.012, 0.14), p + Vector3(0.01, 0.185, 0), Color("#301a0b"))
			box(terrain, Vector3(0.12, 0.012, 0.04), p + Vector3(0, 0.185, 0.0), Color("#301a0b"))
		"wood":
			# 장작더미: 원래 통나무 3개 + 양끝 말뚝 두 개
			make_woodpile(terrain, p, Vector2i(x, y))
			# 장작더미: 통나무 3개 + 바닥에 흩어진 잔가지·나뭇조각 (불이 번지는 칸임을 더 알기 쉽게)
			box(terrain, Vector3(0.9, 0.006, 0.9), p + Vector3(0, 0.003, 0), Color(0.16, 0.1, 0.05, 0.55))
			for k in 3:
				var tw := sbox(terrain, Vector3(0.34, 0.035, 0.05), p + Vector3(-0.28 + k * 0.28, 0.02, 0.4 - (k % 2) * 0.82), Color("#6c473e"), 0.5 - k * 0.45)
				tw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func hole_v2(p: Vector3, x: int, y: int, fl: Array) -> void:
	# 구멍: 안쪽 벽이 보이게 (위는 바닥 돌색, 아래로 갈수록 어둡게) → 깊이가 느껴짐
	var c := stone_base(fl, true).darkened(0.55)
	for sg in [-1, 1]:
		box(terrain, Vector3(1, 0.36, 0.04), p + Vector3(0, -0.2, sg * 0.48), c)
		box(terrain, Vector3(0.04, 0.36, 1), p + Vector3(sg * 0.48, -0.2, 0), c)
	box(terrain, Vector3(0.9, 0.02, 0.9), p + Vector3(0, -0.39, 0), Color("#070409"))

func lava_v2(p: Vector3, x: int, y: int) -> void:
	# 용암: 한 칸 낮게 깔린 밝은 용암 + 떠다니는 검은 굳은 판 + 판 사이 빛줄기 + 불똥
	box(terrain, Vector3(1, 0.1, 1), p + Vector3(0, -0.15, 0), Color("#de442c"), true)
	var hsh := absi((x * 73856093) ^ (y * 19349663))
	# 굳은 현무암 조각: 육각 기둥 모양, 칸마다 자리·크기 다르게
	var crust := Color("#422a13")
	var spots := [Vector3(-0.24, 0, -0.22), Vector3(0.22, 0, 0.2), Vector3(0.26, 0, -0.24), Vector3(-0.2, 0, 0.26)]
	for i in spots.size():
		if (hsh >> (i * 2)) % 3 == 0:
			continue
		var r := 0.13 + 0.05 * float((hsh >> (i + 3)) % 3)
		var hx := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = r * 0.8
		cm.bottom_radius = r
		cm.height = 0.07
		cm.radial_segments = 6
		cm.rings = 1
		hx.mesh = cm
		hx.position = p + spots[i] + Vector3(0, -0.08, 0)
		hx.rotation.y = float(i) * 0.5
		hx.material_override = block_mat(crust)
		terrain.add_child(hx)
	var s := box(terrain, Vector3(0.3, 0.02, 0.06), p + Vector3(0, -0.085, 0), Color("#facb42"), true)
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	liquid_strips.append([s, x + 0.5, (x * 0.37 + y * 0.21), true])
	for j in 2:
		var fb := box(terrain, Vector3(0.07, 0.07, 0.07), Vector3.ZERO, Color.WHITE, true)
		fb.material_override = _fx_mat(Color("#f5c542"))
		fb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lava_bits.append([fb, fposmod(x * 0.61 + y * 0.37 + j * 0.5, 1.0), p + Vector3(-0.25 + j * 0.5, -0.05, 0.15 - j * 0.3)])
	# 바닥과 닿는 가장자리: 붉게 달아오른 테두리
	var W: int = m.W
	for dv in Rules.DIRS:
		var nx: int = x + dv.x
		var ny: int = y + dv.y
		if nx >= 0 and ny >= 0 and nx < W and ny < m.H and m.cells[ny * W + nx].t != "lava":
			glow_box(terrain, Vector3(1.0 if dv.y != 0 else 0.06, 0.03, 1.0 if dv.x != 0 else 0.06), p + Vector3(dv.x * 0.47, -0.09, dv.y * 0.47), Color("#ea8c2c"))
#  물·용암 웅덩이 (사용자 요청 12-15: 연못·용암·나무 디자인 다시)
#  칸을 한 단 파낸 웅덩이. 이웃도 같은 액체면 벽 없이 이어지고, 아닌 쪽에만 돌 테두리 벽
#  표면은 24x24 도트 그림 3장을 번갈아 보여 일렁임 (물: 물결 줄 / 용암: 굳은 판 사이로 빛나는 금)
# =====================================================================
func liquid_cell(p: Vector3, x: int, y: int, t: String) -> void:
	var lv := t == "lava"
	var W: int = m.W
	var same := func(i: int, j: int) -> bool:
		if i < 0 or j < 0 or i >= W or j >= m.H:
			return false
		var tt: String = m.cells[j * W + i].t
		return tt == "lava" if lv else (tt == "water" or tt == "lily")
	var mask := 0   # 테두리 벽이 있는 쪽: 1=위 2=오른쪽 4=아래 8=왼쪽
	var sides := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
	for i in 4:
		if not same.call(x + sides[i].x, y + sides[i].y):
			mask |= 1 << i
	# 바닥(깊은 곳)
	box(terrain, Vector3(1, 0.1, 1), p + Vector3(0, -0.36, 0), Color("#170d0e") if lv else Color("#201b23"))
	# 테두리 벽: 물은 젖은 어두운 돌, 용암은 그을린 돌 (윗면은 판 바닥 높이)
	var rim := Color("#422a13") if lv else Color("#3e3541")
	for i in 4:
		if mask & (1 << i):
			var d: Vector2i = sides[i]
			var hz := d.y != 0
			var wb := box(terrain, Vector3(1.0 if hz else 0.1, 0.3, 0.1 if hz else 1.0), p + Vector3(d.x * 0.45, -0.15, d.y * 0.45), rim)
			wb.material_override = block_mat(rim)
			wb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # 벽 그림자가 물을 까맣게 덮지 않게
	# 표면
	var hs := absi(x * 73856093 ^ y * 19349663) % 997
	var sf := floor_plane(terrain, Vector2(1, 1), p + Vector3(0, -0.08, 0), liquid_mat(lv, mask, 0, hs))   # 판 몸통 윗면(-0.12)과 겹치면 줄무늬가 생겨서 조금 위로
	sf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	liquid_surf.append([sf, lv, mask, hs])
	if lv:
		for j in 2:
			var fb := box(terrain, Vector3(0.07, 0.07, 0.07), Vector3.ZERO, Color.WHITE, true)
			fb.material_override = _fx_mat(Color("#f5c542"))
			fb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			lava_bits.append([fb, fposmod(x * 0.61 + y * 0.37 + j * 0.5, 1.0), p + Vector3(-0.25 + j * 0.5, -0.06, 0.15 - j * 0.3)])
	if t == "lily":
		overlay(p + Vector3(0, -0.07, 0), lily_tex(hs % 4), false)

# ----- 버튼과 문 (12-15 다시) -----
# 둘을 잇는 표시 = 푸른 룬 빛. 버튼이 눌리면 룬이 금빛으로 바뀌고 문이 바닥으로 가라앉음
const RUNE_OFF := Color("#86aecd")
const RUNE_ON := Color("#facb42")

# 문: 쇠띠 두른 두꺼운 나무 덩어리. 위에서 보면 쇠 뚜껑에 큰 열쇠 구멍(버튼과 같은 무늬) → 둘이 짝인 게 한눈에
func make_door(p: Vector3, _x: int, _y: int) -> void:
	var dn := Node3D.new()
	dn.position = p
	terrain.add_child(dn)
	var wood := Color("#5d3723")
	var plank := Color("#422a13")
	var iron := Color("#2b252f")
	var body := box(dn, Vector3(0.88, 0.86, 0.88), Vector3(0, 0.43, 0), wood)
	body.material_override = block_mat(wood)
	# 널빤지 틈 (네 면)
	for k in [-0.22, 0.0, 0.22]:
		for sd in [-1, 1]:
			box(dn, Vector3(0.025, 0.84, 0.01), Vector3(k, 0.43, sd * 0.441), plank)
			box(dn, Vector3(0.01, 0.84, 0.025), Vector3(sd * 0.441, 0.43, k), plank)
	# 쇠띠 두 줄 + 징
	for by in [0.2, 0.66]:
		var bd := box(dn, Vector3(0.92, 0.08, 0.92), Vector3(0, by, 0), iron)
		bd.material_override = block_mat(iron)
		for k in [-0.33, 0.33]:
			for sd in [-1, 1]:
				box(dn, Vector3(0.05, 0.05, 0.02), Vector3(k, by, sd * 0.465), Color("#817783"))
				box(dn, Vector3(0.02, 0.05, 0.05), Vector3(sd * 0.465, by, k), Color("#817783"))
	# 쇠 뚜껑 + 열쇠 구멍
	var cap := box(dn, Vector3(0.92, 0.06, 0.92), Vector3(0, 0.89, 0), iron)
	cap.material_override = block_mat(iron)
	box(dn, Vector3(0.56, 0.02, 0.56), Vector3(0, 0.925, 0), Color("#201b23"))
	keyhole(dn, Vector3(0, 0.94, 0), 1.4)
	# 앞뒤 자물쇠판 + 작은 룬
	for sd in [-1, 1]:
		box(dn, Vector3(0.18, 0.2, 0.03), Vector3(0, 0.43, sd * 0.45), iron)
		var kd := disc(dn, 0.03, 0.02, Vector3(0, 0.47, sd * 0.468), RUNE_OFF)
		kd.rotation.x = PI / 2
		rune_nodes.append(kd)
		rune_nodes.append(box(dn, Vector3(0.03, 0.07, 0.02), Vector3(0, 0.43, sd * 0.468), RUNE_OFF, true))
	door_nodes.append(dn)

# 바위 (12-15 다시): 각진 바윗덩이 2~3개를 비뚤게 포갠 돌무더기. 칸마다 돌림·크기를 조금씩 다르게,
# 면 방향 3단계 명암(block_mat) + 금 간 줄 + 아래쪽 이끼
func make_rock(p: Vector3, x: int, y: int) -> void:
	var h := absi(x * 92821 ^ y * 68917)
	var rk := Node3D.new()
	rk.position = p
	rk.rotation.y = float(h % 7 - 3) * 0.12
	terrain.add_child(rk)
	var c1 := Color("#6d6271")
	var c2 := Color("#817783")
	var c3 := Color("#5c5560")
	var f := 1.0 if h % 2 == 0 else -1.0
	var parts := [
		[Vector3(0.78, 0.34, 0.7), Vector3(0, 0.17, 0.02), c1, 0.0],
		[Vector3(0.5, 0.3, 0.46), Vector3(-0.08 * f, 0.47, -0.04), c2, 0.35 * f],
		[Vector3(0.24, 0.16, 0.24), Vector3(0.24 * f, 0.42, 0.18), c3, -0.4 * f],
	]
	for pr in parts:
		var b := box(rk, pr[0], pr[1], pr[2])
		b.rotation.y = pr[3]
		b.material_override = block_mat(pr[2])
	# 금 간 줄 (앞면)
	var crack := Color("#2b252f")
	box(rk, Vector3(0.025, 0.2, 0.01), Vector3(0.12 * f, 0.18, 0.375), crack)
	box(rk, Vector3(0.1, 0.025, 0.01), Vector3(0.07 * f, 0.1, 0.375), crack)
	# 아래쪽 이끼
	box(rk, Vector3(0.3, 0.06, 0.02), Vector3(-0.18 * f, 0.03, 0.38), Color("#5c5560"))
	box(rk, Vector3(0.02, 0.06, 0.24), Vector3(0.4 * f, 0.03, 0.12), Color("#5c5560"))

# 전선 (12-15 다시): 바닥에 판 홈 + 검은 피복 굵은 줄 + 위에 구리 심, 칸 경계엔 쇠 고정쇠,
# 칸 가운데엔 낮은 놋쇠 이음판(번개 무늬). 말·도미노가 올라서도 되게 낮게(0.06 이하)
func make_wire(p: Vector3, x: int, y: int) -> void:
	var isw := func(i: int, j: int) -> bool:
		return i >= 0 and j >= 0 and i < m.W and j < m.H and m.cells[j * m.W + i].t == "wire"
	var n := 0
	for dv in Rules.DIRS:
		if absi(dv.x) + absi(dv.y) != 1 or not isw.call(x + dv.x, y + dv.y):
			continue
		n += 1
		var hz: bool = dv.x != 0
		var a := Vector3(0.5 if hz else 0.2, 0.004, 0.5 if not hz else 0.2)
		box(terrain, a, p + Vector3(dv.x * 0.25, 0.002, dv.y * 0.25), Color("#201b23"))   # 바닥 홈
		var cb := box(terrain, Vector3(0.5 if hz else 0.12, 0.04, 0.5 if not hz else 0.12), p + Vector3(dv.x * 0.25, 0.02, dv.y * 0.25), Color("#2b252f"))
		cb.material_override = block_mat(Color("#2b252f"))
		box(terrain, Vector3(0.5 if hz else 0.04, 0.008, 0.5 if not hz else 0.04), p + Vector3(dv.x * 0.25, 0.044, dv.y * 0.25), Color("#ea8c2c"))
		var cl := box(terrain, Vector3(0.05 if hz else 0.18, 0.055, 0.18 if hz else 0.05), p + Vector3(dv.x * 0.42, 0.027, dv.y * 0.42), Color("#5c5560"))
		cl.material_override = block_mat(Color("#5c5560"))
	# 이음판: 이어진 줄이 없거나 꺾이는 곳·끝에도 늘 있음
	var pl := box(terrain, Vector3(0.3, 0.05, 0.3), p + Vector3(0, 0.025, 0), Color("#a2642f"))
	pl.material_override = block_mat(Color("#a2642f"))
	box(terrain, Vector3(0.22, 0.008, 0.22), p + Vector3(0, 0.053, 0), Color("#2b252f"))
	# 번개 무늬 (위에서 보는 ㄱ자 두 개)
	var bolt := Color("#facb42")
	box(terrain, Vector3(0.05, 0.006, 0.09), p + Vector3(0.03, 0.06, -0.045), bolt, true)
	box(terrain, Vector3(0.1, 0.006, 0.04), p + Vector3(0.0, 0.06, 0.0), bolt, true)
	box(terrain, Vector3(0.05, 0.006, 0.09), p + Vector3(-0.03, 0.06, 0.045), bolt, true)

# 열쇠 구멍 무늬 (위에서 보는 바닥 무늬): 둥근 머리 + 아래로 벌어진 꼬리. 버튼·문 짝 표시
func keyhole(parent: Node3D, at: Vector3, sc: float) -> void:
	rune_nodes.append(disc(parent, 0.08 * sc, 0.02, at + Vector3(0, 0, -0.05 * sc), RUNE_OFF))
	rune_nodes.append(box(parent, Vector3(0.07 * sc, 0.02, 0.1 * sc), at + Vector3(0, 0, 0.05 * sc), RUNE_OFF, true))
	rune_nodes.append(box(parent, Vector3(0.11 * sc, 0.02, 0.05 * sc), at + Vector3(0, 0, 0.09 * sc), RUNE_OFF, true))

# 버튼: 어두운 돌 받침(네모) + 청동 테 + 둥근 누름돌, 누름돌 위에 열쇠 구멍
func make_switch(p: Vector3) -> void:
	var base := box(terrain, Vector3(0.78, 0.04, 0.78), p + Vector3(0, 0.02, 0), Color("#2b252f"))
	base.material_override = block_mat(Color("#2b252f"))
	var ring := disc(terrain, 0.3, 0.05, p + Vector3(0, 0.045, 0), Color("#a2642f"))
	ring.material_override = block_mat(Color("#a2642f"))
	var cap := Node3D.new()
	cap.position = p + Vector3(0, 0.075, 0)
	terrain.add_child(cap)
	var top := disc(cap, 0.23, 0.1, Vector3.ZERO, Color("#6d6271"))
	top.material_override = block_mat(Color("#6d6271"))
	keyhole(cap, Vector3(0, 0.055, 0), 1.05)
	sw_nodes.append([cap, cap.position.y])

# 시작 칸(밀기 칸): 바닥보다 살짝 솟은 어두운 돌판 + 금 테두리·모서리 징 + 가운데 금빛 문양(네 방향 화살촉)
func start_plate(p: Vector3) -> void:
	var rim := box(terrain, Vector3(0.9, 0.03, 0.9), p + Vector3(0, 0.015, 0), Color("#6c473e"))
	rim.material_override = block_mat(Color("#6c473e"))
	var top := floor_plane(terrain, Vector2(0.9, 0.9), p + Vector3(0, 0.032, 0), start_mat(0))
	top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	start_surf.append(top)

var _start := {}
func start_mat(frame: int) -> StandardMaterial3D:
	if _start.has(frame):
		return _start[frame]
	var sm := StandardMaterial3D.new()
	sm.albedo_texture = start_tex(frame)
	sm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_start[frame] = sm
	return sm

# 22x22 도트: 금 테두리(밝은 위·왼, 어두운 아래·오른) + 모서리 징 + 돌판 + 금 문양. frame 0~3: 문양 빛이 밝아졌다 어두워짐
func start_tex(frame: int) -> ImageTexture:
	var n := 22
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var g_hi := Color("#fff0a0")
	var g := Color("#e2a940")
	var g_lo := Color("#a2642f")
	var slate := Color("#2b252f")
	var slate2 := Color("#3e3541")
	var glow: Array = [Color("#ea8c2c"), Color("#e2a940"), Color("#facb42"), Color("#e2a940")]
	var gc: Color = glow[frame]
	img.fill(slate)
	for y in n:
		for x in n:
			var d := mini(mini(x, y), mini(n - 1 - x, n - 1 - y))
			if d == 0:
				img.set_pixel(x, y, g_lo)
			elif d == 1:
				img.set_pixel(x, y, g_hi if (x == 1 or y == 1) else g)
			elif d == 2:
				img.set_pixel(x, y, Color("#201b23"))   # 테두리 안쪽 그늘
			elif (x * 7 + y * 3) % 11 == 0:
				img.set_pixel(x, y, slate2)              # 돌 결
	# 모서리 징
	for cx in [3, n - 4]:
		for cy in [3, n - 4]:
			img.set_pixel(cx, cy, g_hi)
	# 가운데 문양: 마름모 + 네 방향 화살촉 (여기서 밀어 퍼져 나감)
	var c := n / 2.0 - 0.5
	for y in n:
		for x in n:
			var dx := absf(x - c)
			var dy := absf(y - c)
			var md := dx + dy
			if md <= 2.0:
				img.set_pixel(x, y, g_hi if md <= 1.0 else gc)
			elif md <= 3.0:
				img.set_pixel(x, y, Color("#201b23"))
			# 화살촉: 중심에서 5~7칸 떨어진 곳에 바깥을 향한 ㅅ자
			var a := maxf(dx, dy)
			var b := minf(dx, dy)
			if a >= 5.0 and a <= 7.0 and b <= 7.0 - a and b <= 2.0:
				img.set_pixel(x, y, gc if a > 5.5 else g_lo)
	return ImageTexture.create_from_image(img)

# 도트 그림 한 장을 판 위에 눕혀 깔기 (투명한 곳은 비침)
func overlay(p: Vector3, tex: Texture2D, unshaded: bool) -> MeshInstance3D:
	var sm := StandardMaterial3D.new()
	sm.albedo_texture = tex
	sm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	sm.alpha_scissor_threshold = 0.5
	sm.roughness = 1.0
	if unshaded:
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mi := floor_plane(terrain, Vector2(1, 1), p, sm)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

func liquid_mat(lv: bool, mask: int, frame: int, seed_: int) -> StandardMaterial3D:
	var key := "%s%d%d%d" % [lv, mask, frame, seed_ % 4]
	if _liq.has(key):
		return _liq[key]
	var sm := StandardMaterial3D.new()
	sm.albedo_texture = lava_tex(mask, frame, seed_ % 4) if lv else water_tex(mask, frame, seed_ % 4)
	sm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sm.roughness = 1.0
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED   # 물·용암 모두 그림자에 묻히지 않게 (색이 그대로 보임)
	_liq[key] = sm
	return sm

# 테두리 쪽 그늘/빛 띠: 가장자리에서 몇 칸 떨어졌는지 (테두리 없는 쪽은 큰 값)
static func _edge_d(x: int, y: int, mask: int, n: int) -> int:
	var d := 99
	if mask & 1: d = mini(d, y)
	if mask & 2: d = mini(d, n - 1 - x)
	if mask & 4: d = mini(d, n - 1 - y)
	if mask & 8: d = mini(d, x)
	return d

# 물: 깊은 남색 바탕 + 옆으로 흐르는 밝은 물결 줄 + 가끔 반짝 / 테두리 밑은 그늘
func water_tex(mask: int, frame: int, v: int) -> ImageTexture:
	var n := 24
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var deep := Color("#5c5560")
	var mid := Color("#3c8cd9")
	var lite := Color("#3aa0ff")
	var foam := Color("#9fe0ff")
	var dark := Color("#3e3541")
	img.fill(mid)
	# 물결 줄: 줄마다 길이·자리 다르게, 장면마다 2점씩 옆으로 흘러감
	var rows := [[4, 4, 3], [12, 3, 15], [19, 4, 8]]
	for r in rows:
		var yy: int = (r[0] + v * 3) % n
		var x0: int = (r[2] + frame * 2 + v * 5) % n
		for k in r[1]:
			var xx: int = (x0 + k) % n
			img.set_pixel(xx, yy, lite)
			if k == 1:
				img.set_pixel(xx, yy, foam)
		img.set_pixel((x0 + 1) % n, (yy + 1) % n, deep)
	# 테두리 그늘 (벽 바로 밑은 가장 어둡게)
	for y in n:
		for x in n:
			var d := _edge_d(x, y, mask, n)
			if d == 0:
				img.set_pixel(x, y, dark)
			elif d <= 2:
				img.set_pixel(x, y, deep)
	return ImageTexture.create_from_image(img)

# 용암: 검게 굳은 판들 사이로 주황·노랑 금이 빛남 / 테두리 벽 밑은 뜨겁게 빛나는 띠. 장면마다 금 밝기가 번갈아 바뀜
func lava_tex(mask: int, frame: int, v: int) -> ImageTexture:
	var n := 24
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var crust := Color("#301a0b")
	var crust2 := Color("#422a13")
	var molten := Color("#de442c")
	var hot := Color("#ea8c2c")
	var white := Color("#facb42")
	var rng := RandomNumberGenerator.new()
	rng.seed = 4021 + v * 97
	var seeds := []
	for i in 5:
		seeds.append([Vector2(rng.randf_range(0, n), rng.randf_range(0, n)), rng.randf() < 0.35])
	for y in n:
		for x in n:
			var d1 := 1e9
			var d2 := 1e9
			var open := false
			var id := 0
			for i in seeds.size():
				var sp: Vector2 = seeds[i][0]
				var dx := absf(x - sp.x)
				var dy := absf(y - sp.y)
				dx = minf(dx, n - dx)   # 이웃 칸과 이어지게 감싸서 계산
				dy = minf(dy, n - dy)
				var dd := maxf(dx, dy) + minf(dx, dy) * 0.4
				if dd < d1:
					d2 = d1
					d1 = dd
					open = seeds[i][1]
					id = i
				elif dd < d2:
					d2 = dd
			var c: Color
			if d2 - d1 < 1.2:
				c = white if (id + frame) % 3 == 0 else hot     # 판 사이 금: 번갈아 밝게
			elif open:
				c = molten if (x + y + frame) % 5 != 0 else hot  # 녹은 웅덩이
			else:
				c = crust2 if d1 < 2.5 else crust               # 굳은 판 (가운데 살짝 밝게)
			img.set_pixel(x, y, c)
	for y in n:
		for x in n:
			var d := _edge_d(x, y, mask, n)
			if d == 0:
				img.set_pixel(x, y, white if frame != 1 else hot)
			elif d == 1:
				img.set_pixel(x, y, hot)
	return ImageTexture.create_from_image(img)

# 연잎: 가장자리 어두운 초록 + 잎맥 + 갈라진 틈 (rot: 90도 단위로 돌림)
func lily_tex(rot: int) -> ImageTexture:
	var n := 24
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c0 := Vector2(11.5, 12.5)
	for y in n:
		for x in n:
			var d := Vector2(x, y).distance_to(c0)
			if d > 9.6:
				continue
			var ang := atan2(y - c0.y, x - c0.x)
			if ang > -0.35 and ang < 0.25 and d > 1.5:
				continue   # 갈라진 틈
			var c := Color("#817783")
			if d > 8.4:
				c = Color("#2b252f")
			elif d > 7.2:
				c = Color("#5c5560")
			elif (x - y) % 7 == 0 and d > 2:
				c = Color("#5c5560")   # 잎맥
			elif x < c0.x - 3 and y < c0.y - 3 and d > 4 and d < 6:
				c = Color("#a49b98")   # 빛 받는 곳
			img.set_pixel(x, y, c)
	for i in rot:
		img.rotate_90(CLOCKWISE)
	return ImageTexture.create_from_image(img)

# 물웅덩이: 바닥 돌 위에 고인 얕은 물 (젖은 테두리 + 비친 하늘 반짝임)
var puddles := {}

func puddle_tex(v: int) -> ImageTexture:
	# 말 받침(반지름 0.36칸) 바깥의 네 귀퉁이에도 물결이 남도록 한다.
	var variant := v % 3
	if puddles.has(variant):
		return puddles[variant]
	var img := Image.create(24, 24, false, Image.FORMAT_RGBA8)
	img.fill(Color.TRANSPARENT)
	var inset := [12, 6, 4, 3, 2, 2, 1, 1, 1, 1, 1, 1]
	for y in range(1, 23):
		var pad: int = inset[mini(y, 23 - y)]
		for x in range(pad, 24 - pad):
			var edge := mini(mini(x, 23 - x) - pad, mini(y, 23 - y) - int(inset[mini(x, 23 - x)]))
			var color := Color("#308bd0")
			if edge == 0:
				color = Color("#173c69")
			elif edge <= 2:
				color = Color("#6dd7f9") if y > 9 else Color("#4db4ed")
			img.set_pixel(x, y, color)
	for pt in [Vector2i(4, 5), Vector2i(16, 18), Vector2i(3, 16), Vector2i(17, 6)]:
		img.fill_rect(Rect2i(pt.x, pt.y, 3 + variant, 1), Color("#d4fcff"))
	img.fill_rect(Rect2i(9 + variant, 20, 5, 1), Color("#d4fcff"))
	puddles[variant] = ImageTexture.create_from_image(img)
	return puddles[variant]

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
	var skn: int = int(p.get("skin", skin_eq.get("none" if p.el == "" else p.el, 0))) if not fixed else 0
	if p.k == "n" and ghost_alpha >= 1.0:
		DominoSkin.build(tilt, p.el, skn, col, T, Wd)
	else:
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
		var dc := Color("#201b23")
		dc.a = ghost_alpha
		for side in [-1, 1]:
			for dpt in dots:
				var q := 0.09 if not fixed else 0.08
				box(tilt, Vector3(0.01, q, q), Vector3(-T / 2 + side * (T / 2 + 0.003), h * dpt.y, dpt.x * Wd / 0.6), dc)
		if skn > 0 and ghost_alpha >= 1.0:
			add_skin3(tilt, skn, p.el, T, h, Wd)
	if skn >= 2 and ghost_alpha >= 1.0:
		var fx := DominoFX.new()
		pivot.add_child(fx)
		pivot.set_meta("skin_fx", fx)
	parent.add_child(pivot)
	return pivot

# ----- 시안 3: 도트 금속 장식 도미노 (사용자 참고 그림 방향) -----
#  1 강화 = 금 모서리 + 가운데 금 띠·작은 보석 + 모서리 속성 무늬            (art/skins/<속성>_1.png, 면 크기)
#  2 최종 = 금 테두리 + 왕관 + 큰 보석 + 면 바깥으로 뻗는 속성 기운 3장 반복 (art/skins/<속성>_2_<0~2>.png, 여백 포함)
#  그림은 tools/skins/make_skins.py 로 만듦
var _skin_mats := {}
func skin_mat(key: String) -> StandardMaterial3D:
	if _skin_mats.has(key):
		return _skin_mats[key]
	var sm := StandardMaterial3D.new()
	sm.albedo_texture = load("res://art/skins/%s.png" % key)
	sm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	sm.alpha_scissor_threshold = 0.5
	sm.albedo_color = Color.WHITE
	_skin_mats[key] = sm
	return sm

func add_skin3(tilt: Node3D, tier: int, el: String, T: float, h: float, Wd: float) -> void:
	var e := el if el != "" else "none"
	var final := tier >= 2
	var qs := []
	for side in [1, -1]:
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(Wd * 40.0 / 24.0, h * 44.0 / 30.0) if final else Vector2(Wd, h)
		q.mesh = qm
		q.material_override = skin_mat("%s_2_0" % e if final else "%s_1" % e)
		q.rotation.y = PI / 2 * side
		q.position = Vector3(0.007 if side > 0 else -T - 0.007, h / 2, 0)
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tilt.add_child(q)
		qs.append(q)
	# 옆면 두 개(두께 쪽)와 윗면에도 같은 단계 그림 → 어느 쪽에서 봐도 꾸밈이 보임
	var t := 2 if final else 1
	for sd in [1, -1]:
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(T, h)
		q.mesh = qm
		q.material_override = skin_mat("%s_%d_side" % [e, t])
		q.rotation.y = 0.0 if sd > 0 else PI
		q.position = Vector3(-T / 2, h / 2, sd * (Wd / 2 + 0.006))
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tilt.add_child(q)
	var tq := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(Wd, T)
	tq.mesh = pm
	tq.material_override = skin_mat("%s_%d_top" % [e, t])
	tq.rotation.y = PI / 2
	tq.position = Vector3(-T / 2, h + 0.006, 0)
	tq.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tilt.add_child(tq)
	if final:
		# 속성 기운 그림 3장을 번갈아 (초당 8장)
		var ph := randi() % 3
		var tw := create_tween().bind_node(tilt).set_loops()
		tw.tween_method(func(u: float):
			var fr := (int(u * 3.0) + ph) % 3
			for q in qs:
				q.material_override = skin_mat("%s_2_%d" % [e, fr]), 0.0, 0.999, 0.375)

# ----- 시안 4: 사용자 참고 그림을 잘라 쓴 도미노 (tools/skins/cut_ref.py → art/skins/ref_<속성>_<단계>.png) -----
#  앞뒤 면 = 그림 전체, 옆면·윗면 = 같은 그림의 가장자리 띠를 잘라 붙임 → 어느 쪽에서 봐도 꾸밈이 보임
#  REF_BODY = 그림 안에서 도미노 몸의 가운데(u, v)와 그림 크기 / 몸 크기 배율(가로, 세로). 최종은 바깥 기운 때문에 그림이 몸보다 큼
const REF_BODY := {
	none_1 = [0.5, 0.5, 1.0, 1.0], none_2 = [0.481, 0.505, 1.586, 1.191],
	fire_1 = [0.5, 0.5, 1.0, 1.0], fire_2 = [0.504, 0.492, 1.589, 1.209],
	water_1 = [0.5, 0.5, 1.0, 1.0], water_2 = [0.496, 0.498, 1.331, 1.199],
	elec_1 = [0.5, 0.5, 1.0, 1.0], elec_2 = [0.514, 0.495, 1.424, 1.219],
}
var _ref_tex := {}
func ref_part(key: String, part: String) -> StandardMaterial3D:
	var k := key + ":" + part
	if _skin_mats.has(k):
		return _skin_mats[k]
	var tex: Texture2D = load("res://art/skins/ref_%s.png" % key)
	var t2: Texture2D = tex
	if part != "face":
		var img := tex.get_image()
		img.decompress()
		var b: Array = REF_BODY[key]
		var W := img.get_width()
		var H := img.get_height()
		var bw := int(W / b[2])
		var bh := int(H / b[3])
		var bx := int(b[0] * W - bw / 2.0)
		var by := int(b[1] * H - bh / 2.0)
		var reg := Rect2i(bx, by, maxi(2, int(bw * 0.16)), bh) if part == "side" else Rect2i(bx, by, bw, maxi(2, int(bh * 0.14)))
		var sub := img.get_region(reg.intersection(Rect2i(0, 0, W, H)))
		if part == "top":
			sub.rotate_90(CLOCKWISE)
		t2 = ImageTexture.create_from_image(sub)
	var sm := StandardMaterial3D.new()
	sm.albedo_texture = t2
	sm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	sm.alpha_scissor_threshold = 0.5
	sm.albedo_color = Color(0.82, 0.82, 0.82) if part == "side" else Color.WHITE
	_skin_mats[k] = sm
	return sm

func add_skin4(tilt: Node3D, tier: int, el: String, T: float, h: float, Wd: float) -> void:
	var key := "%s_%d" % [el if el != "" else "none", mini(tier, 2)]
	var b: Array = REF_BODY[key]
	var qw: float = Wd * b[2]
	var qh: float = h * b[3]
	var cy: float = h / 2 - (0.5 - b[1]) * qh
	# 앞뒤 면
	for side in [1, -1]:
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(qw, qh)
		q.mesh = qm
		q.material_override = ref_part(key, "face")
		q.rotation.y = PI / 2 * side
		q.position = Vector3(0.008 if side > 0 else -T - 0.008, cy, 0)
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tilt.add_child(q)
	# 옆면 두 개 (두께 쪽)
	for side in [1, -1]:
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(T, h)
		q.mesh = qm
		q.material_override = ref_part(key, "side")
		q.rotation.y = 0.0 if side > 0 else PI
		q.position = Vector3(-T / 2, h / 2, side * (Wd / 2 + 0.006))
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tilt.add_child(q)
	# 윗면
	var tq := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(T, Wd)
	tq.mesh = pm
	tq.material_override = ref_part(key, "top")
	tq.position = Vector3(-T / 2, h + 0.006, 0)
	tq.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tilt.add_child(tq)
	if tier < 2:
		return
	# 최종: 둘레에 움직이는 속성 조각 (불똥이 피어오름 / 물방울이 감돎 / 번개 불꽃이 튐 / 금빛 반짝임)
	var cols: Array = {fire = SK_FIRE, water = SK_WATER, elec = [Color("#3e3541"), Color("#3c8cd9"), Color("#9fe0ff"), Color("#faf0ce")]}.get(el, [Color("#a2642f"), Color("#e2a940"), Color("#e5cfa1"), Color("#faf0ce")])
	for k in 8:
		var pb := glow_box(tilt, Vector3(0.06, 0.06, 0.06), Vector3.ZERO, cols[2 + k % 2])
		var ph := float(k) / 8.0
		var tw := create_tween().bind_node(pb).set_loops()
		match el:
			"fire":
				var z0 := (ph - 0.5) * (qw + 0.1)
				tw.tween_method(func(u: float):
					var v := fposmod(u + ph, 1.0)
					pb.position = Vector3(-T / 2, h * 0.2 + v * (h + 0.4), z0 + sin(v * 9.0 + k) * 0.06)
					pb.scale = Vector3.ONE * (1.0 - v * 0.8), 0.0, 1.0, 1.4)
			"water":
				tw.tween_method(func(u: float):
					var a := (u + ph) * TAU
					pb.position = Vector3(-T / 2 + cos(a) * 0.3, h * 0.5 + sin(a * 2.0) * h * 0.4, sin(a) * (qw / 2 + 0.05)), 0.0, 1.0, 2.4)
			_:
				var sp := Vector3(-T / 2, h * (0.1 + 0.11 * k), (1 if k % 2 == 0 else -1) * (qw / 2 + 0.02))
				tw.tween_method(func(u: float):
					var v := fposmod(u + ph, 1.0)
					pb.visible = v < 0.3
					pb.position = sp + Vector3(0, randf_range(-0.05, 0.05), randf_range(-0.05, 0.05)), 0.0, 1.0, 0.8)

# ----- 부딪힐 때 파편: 꾸밈 단계가 높을수록 더 많고 화려하게 -----
#  0 = 돌 부스러기 몇 개 / 1 = + 금 불티 / 2 = + 속성 터짐(불꽃 튐·물보라·번개 불꽃·금빛 별) + 번쩍 고리
func debris(pos: Vector3, body: Color, el: String, tier: int) -> void:
	var parts := []   # [색, 크기, 개수, 속도, 위로, 빛남]
	parts.append([body, 0.07, 3 + tier * 2, 1.2, 1.4, false])
	if tier >= 1:
		parts.append([Color("#e5cfa1"), 0.045, 4 + tier * 2, 1.8, 1.8, true])
	if tier >= 2:
		var ec: Array = {fire = [Color("#ea8c2c"), Color("#fff0a0")], water = [Color("#86aecd"), Color("#faf0ce")], elec = [Color("#9fe0ff"), Color("#faf0ce")]}.get(el, [Color("#fff0a0"), Color("#faf0ce")])
		parts.append([ec[0], 0.06, 10, 2.4, 2.2, true])
		parts.append([ec[1], 0.04, 6, 3.0, 2.6, true])
		# 번쩍 고리: 납작한 빛 판이 커지며 사라짐
		var ring := glow_box(fxn, Vector3(0.3, 0.01, 0.3), pos, Color(ec[0], 0.8))
		var rt := create_tween()
		rt.tween_property(ring, "scale", Vector3(5, 1, 5), 0.25)
		rt.parallel().tween_method(func(a: float): (ring.material_override as StandardMaterial3D).albedo_color.a = a, 0.8, 0.0, 0.25)
		rt.tween_callback(ring.queue_free)
	for pt in parts:
		for i in int(pt[2]):
			var b: MeshInstance3D
			if pt[5]:
				b = glow_box(fxn, Vector3.ONE * pt[1], pos, pt[0])
			else:
				b = sbox(fxn, Vector3.ONE * pt[1], pos, pt[0])
			var ang := randf() * TAU
			var v: Vector3 = Vector3(cos(ang), 0, sin(ang)) * randf_range(0.3, 1.0) * pt[3] + Vector3(0, randf_range(0.5, 1.0) * pt[4], 0)
			var life := randf_range(0.35, 0.6)
			var tw := create_tween()
			tw.tween_method(func(t: float):
				b.position = pos + v * t + Vector3(0, -4.9 * t * t, 0)
				b.position.y = maxf(b.position.y, 0.03)
				b.rotation = Vector3(t * 9.0, t * 7.0, 0)
				b.scale = Vector3.ONE * (1.0 - t / life * 0.7), 0.0, life, life)
			tw.tween_callback(b.queue_free)

# ----- 시안 2: 속성 장식 꾸밈. 단계 1 = 머리 장식, 2 = 양옆 날개, 3 = 둘레에 움직이는 효과 -----
#  불 = 불꽃 볏·불꽃 날개·피어오르는 불똥 / 물 = 물방울 볏·물결 지느러미·감도는 물방울 / 전기 = 번개 볏·번개 가지·튀는 불꽃
const SK_FIRE := [Color("#de442c"), Color("#ff6b3d"), Color("#f5c542"), Color("#fff0a0")]
const SK_WATER := [Color("#3c8cd9"), Color("#3c8cd9"), Color("#86aecd"), Color("#faf0ce")]
const SK_ELEC := [Color("#ea8c2c"), Color("#facb42"), Color("#fff0a0"), Color("#faf0ce")]

# 도트 그림(글자 줄)을 y-z 판에 작은 빛 상자로 세움. 글자 0~3 = 색 단계, . = 빈칸. 맨 아래 줄이 at 높이
func pix_art(parent: Node3D, rows: Array, cols: Array, at: Vector3, px: float, flip := false) -> Node3D:
	var g := Node3D.new()
	g.position = at
	parent.add_child(g)
	var n: int = rows.size()
	var L: int = String(rows[0]).length()
	var filled := {}
	for r in n:
		for i in String(rows[r]).length():
			if rows[r][i] != ".":
				filled[Vector2i(i, r)] = int(rows[r][i])
	# 칠한 칸 둘레에 어두운 테두리 한 줄 (몸 색과 겹쳐도 모양이 또렷하게)
	var edge := {}
	for k in filled:
		for dy in [-1, 0, 1]:
			for dx in [-1, 0, 1]:
				var q: Vector2i = k + Vector2i(dx, dy)
				if not filled.has(q):
					edge[q] = true
	var oc: Color = cols[0].darkened(0.75)
	for k in filled.keys() + edge.keys():
		var z := (float(k.x) - (L - 1) / 2.0) * px
		if flip:
			z = -z
		var py := px * 1.4   # 위에서 내려다보면 세로가 눌려 보여서 세로로 조금 길게
		var pos := Vector3(0, float(n - 1 - k.y) * py + py / 2, z)
		if filled.has(k):
			glow_box(g, Vector3(0.06, py, px), pos, cols[filled[k]])
		else:
			glow_box(g, Vector3(0.04, py, px), pos + Vector3(-0.012, 0, 0), oc)
	return g

func add_skin2(tilt: Node3D, tier: int, el: String, T: float, h: float, Wd: float) -> void:
	var cols: Array = {fire = SK_FIRE, water = SK_WATER, elec = SK_ELEC}[el]
	var px := 0.1
	var top := Vector3(-T / 2, h + 0.1, 0)
	var crest: Array = {
		fire = ["...3...", "...3...", "..323..", ".22322.", ".12221.", "1112111", "0011100"],
		water = ["...3...", "..323..", "..222..", ".22321.", ".12221.", ".11111.", "..000.."],
		elec = ["....33.", "...32..", "..32...", ".33332.", "...23..", "..23...", ".23...."],
	}[el]
	pix_art(tilt, crest, cols, top, px)
	if tier >= 2:
		var wing: Array = {
			fire = ["3....", "23...", "122..", ".1223", "..112", "...01"],
			water = ["..33.", ".3..2", "2...1", "1..1.", ".11..", "00..."],
			elec = ["...3.", "..32.", ".22..", "3332.", "..2..", ".2..."],
		}[el]
		for sg in [-1, 1]:
			var wg := pix_art(tilt, wing, cols, Vector3(-T / 2, h * 0.42, sg * (Wd / 2 + 0.2)), px, sg < 0)
			wg.scale = Vector3.ONE
	if tier >= 3:
		# 발밑 빛판: 속성 색으로 숨쉬듯 밝아졌다 어두워짐
		var fl := glow_box(tilt, Vector3(T + 0.5, 0.01, Wd + 0.5), Vector3(-T / 2, 0.01, 0), Color(cols[1], 0.35))
		var ftw := create_tween().bind_node(fl).set_loops()
		ftw.tween_method(func(u: float): (fl.material_override as StandardMaterial3D).albedo_color.a = 0.15 + 0.25 * (0.5 + 0.5 * sin(u * TAU)), 0.0, 1.0, 1.6)
		# 둘레 효과: 작은 빛 조각이 계속 움직임
		for k in 8:
			var b := glow_box(tilt, Vector3(0.11, 0.11, 0.11), Vector3.ZERO, cols[2 + k % 2])
			var ph := float(k) / 8.0
			var tw := create_tween().bind_node(b).set_loops()
			match el:
				"fire":   # 피어오르는 불똥: 아래에서 위로, 흔들리며 사라짐
					var z0 := (ph - 0.5) * (Wd + 0.3)
					tw.tween_method(func(u: float):
						var v := fposmod(u + ph, 1.0)
						b.position = Vector3(-T / 2, v * (h + 0.5), z0 + sin(v * 9.0 + k) * 0.06)
						b.scale = Vector3.ONE * (1.0 - v * 0.8), 0.0, 1.0, 1.4)
				"water":  # 감도는 물방울: 도미노 둘레를 천천히 돎
					tw.tween_method(func(u: float):
						var a := (u + ph) * TAU
						b.position = Vector3(-T / 2 + cos(a) * 0.35, h * 0.5 + sin(a * 2.0) * h * 0.35, sin(a) * (Wd / 2 + 0.18)), 0.0, 1.0, 2.4)
				"elec":   # 튀는 불꽃: 가장자리 여기저기서 깜빡
					var spots := [Vector3(-T / 2, h * 0.2, Wd / 2 + 0.1), Vector3(-T / 2, h * 0.7, -Wd / 2 - 0.1), Vector3(-T / 2, h + 0.1, 0.25), Vector3(-T / 2, h * 0.5, Wd / 2 + 0.16), Vector3(-T / 2, h * 0.35, -Wd / 2 - 0.14), Vector3(-T / 2, h + 0.05, -0.3), Vector3(-T / 2, h * 0.9, Wd / 2 + 0.12), Vector3(-T / 2, h * 0.1, -Wd / 2 - 0.12)]
					var sp: Vector3 = spots[k]
					tw.tween_method(func(u: float):
						var v := fposmod(u + ph, 1.0)
						b.visible = v < 0.25
						b.position = sp + Vector3(0, randf_range(-0.04, 0.04), randf_range(-0.04, 0.04)), 0.0, 1.0, 0.7)

# ----- 시안: 도미노 꾸밈(스킨). 몸 색(속성)은 그대로, 단계가 오를수록 테두리·무늬·빛이 더해짐 -----
#  1 청동 테두리  2 은 테두리 + 모서리 징  3 금 테두리 + 안쪽 속성 빛줄  4 전설: 금 + 빛줄 + 위 보석 + 둘레 빛
const SKIN_TRIM := [Color.WHITE, Color("#ba7124"), Color("#a8dbc6"), Color("#facb42"), Color("#fff0a0")]
func add_skin(tilt: Node3D, tier: int, T: float, h: float, Wd: float, col: Color) -> void:
	var tc: Color = SKIN_TRIM[tier]
	var bw := 0.07   # 테두리 굵기
	for side in [-1, 1]:
		var fx: float = -T / 2 + side * (T / 2 + 0.004)
		# 네 변 테두리
		sbox(tilt, Vector3(0.012, bw, Wd), Vector3(fx, h - bw / 2, 0), tc)
		sbox(tilt, Vector3(0.012, bw, Wd), Vector3(fx, bw / 2, 0), tc)
		for sz in [-1, 1]:
			sbox(tilt, Vector3(0.012, h, bw), Vector3(fx, h / 2, sz * (Wd / 2 - bw / 2)), tc)
		if tier >= 2:
			# 네 모서리 징
			for sy in [0.09, h - 0.09]:
				for sz in [-1, 1]:
					sbox(tilt, Vector3(0.02, 0.06, 0.06), Vector3(fx + side * 0.006, sy, sz * (Wd / 2 - 0.09)), tc.lightened(0.3))
		if tier >= 3:
			# 안쪽 빛줄: 몸 색을 밝게 한 선이 테두리 안쪽을 한 바퀴
			var gc := col.lightened(0.55)
			var ins := 0.11
			glow_box(tilt, Vector3(0.014, 0.02, Wd - ins * 2), Vector3(fx, h - ins, 0), gc)
			glow_box(tilt, Vector3(0.014, 0.02, Wd - ins * 2), Vector3(fx, ins, 0), gc)
			for sz in [-1, 1]:
				glow_box(tilt, Vector3(0.014, h - ins * 2, 0.02), Vector3(fx, h / 2, sz * (Wd / 2 - ins)), gc)
	# 윗면 테두리
	sbox(tilt, Vector3(T + 0.01, 0.02, Wd + 0.01), Vector3(-T / 2, h + 0.005, 0), tc)
	if tier >= 4:
		# 위 보석 + 몸 둘레 은은한 빛 (반투명 껍질)
		sbox(tilt, Vector3(0.14, 0.1, 0.2), Vector3(-T / 2, h + 0.06, 0), Color("#fff0a0"))
		glow_box(tilt, Vector3(0.1, 0.1, 0.12), Vector3(-T / 2, h + 0.09, 0), col.lightened(0.4))
		var aura := box(tilt, Vector3(T + 0.08, h + 0.08, Wd + 0.08), Vector3(-T / 2, h / 2, 0), Color(col.lightened(0.5), 0.12), true)
		aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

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
	# 정답 보기 반투명 도미노도 dyn 안에 있어서 같이 지워짐 → 목록을 비우고, 켜져 있었으면 아래에서 다시 그림
	# (예전엔 지워진 도미노를 목록에 남겨 둬서, 다음에 정답 보기를 끄거나 PUSH 할 때 오류로 멈췄음)
	var sol_was_on := not sol_nodes.is_empty()
	sol_nodes.clear()
	dom_nodes.clear()
	en_nodes.clear()
	ball_nodes.clear()
	ghost = null
	for d in m.doms:
		dom_nodes.append(make_domino(dyn, d.p, d.get("fixed", false)))
	for e in m.enemies:
		# 적: 체스 말 모양 3D (Pieces.build). 원점은 말 바닥 가운데
		var element: String = e.get("imm", Rules.FOES[e.type].get("imm", ""))
		var mid:bool = e.type=="boss" and e.get("kind","")=="mid"
		var s := Pieces.queen(Sprites.elem(e)) if mid else Pieces.build(e.type, Sprites.elem(e) if e.type=="boss" else element)
		var big: bool = e.type == "boss"
		s.set_meta("sz", 0.0)
		dyn.add_child(s)
		# 발밑 동그란 그늘
		var sh := disc(s, 0.5 if big else 0.32, 0.01, Vector3.ZERO, Color(0, 0, 0, 0.35))
		sh.top_level = true
		s.set_meta("shadow", sh)
		# 발밑 속성 고리: 적의 속성 색 (무속성은 흰색)
		var ec := Sprites.elem_color(Sprites.elem(e))
		var ring := ring_mesh(ec, 0.56 if big else 0.46)
		ring.top_level = true
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s.add_child(ring)
		# 고리 안쪽을 속성 색으로 옅게 물들인 빛 (고리와 같이 보이고 숨음)
		var glow := MeshInstance3D.new()
		var gcm := CylinderMesh.new()
		gcm.top_radius = 0.5 if big else 0.4
		gcm.bottom_radius = gcm.top_radius
		gcm.height = 0.004
		gcm.radial_segments = 16
		glow.mesh = gcm
		var gm2 := StandardMaterial3D.new()
		gm2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		gm2.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		gm2.albedo_color = Color(ec, 0.3)
		glow.material_override = gm2
		glow.position = Vector3(0, -0.004, 0)
		glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.add_child(glow)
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
			bmat.albedo_color = Rules.EL[element].c
			b.material_override = bmat
			b.visible = false
			dyn.add_child(b)   # 몸(s)이 숨겨져도 조각은 보이게 따로 둠
			# 바깥쪽 + 위로 튀는 속도, 돌아가는 빠르기
			var out: Vector3 = ch.p
			var ang := rng.randf() * TAU
			var dirv := Vector3(out.x + cos(ang) * 0.6, 0, sin(ang) * 0.8).normalized()
			bits.append({n = b, p = ch.p, v = dirv * rng.randf_range(1.2, 2.8) + Vector3(0, rng.randf_range(1.5, 3.5), 0),
				r = Vector3(rng.randf_range(-12, 12), rng.randf_range(-12, 12), rng.randf_range(-12, 12)), sz = csz})
		if big:
			for j in bits.size():
				var shard = bits[j]
				var palette = ["#fefaff","#91b9e0","#dafaff","#b1adc8"] if mid else ["#ffdf70","#ffab30","#fff2a3","#ce7629"]
				shard.n.material_override.albedo_color = Color(palette[j%4])
				shard.n.mesh.size = Vector3(.08,.20,.075) if mid else Vector3(.12,.12,.12)
				shard.p = Vector3(0,.52+(j%4)*.12,.26)
				shard.v = Vector3(cos(j*2.4),0,sin(j*2.4))*(1.6+.32*(j%4))+Vector3.UP*(1.6+.6*(j%5))
			if not mid:
				var crown := Node3D.new()
				dyn.add_child(crown)
				s.set_meta("crown",crown)
				crown.visible=false
				sbox(crown,Vector3(.74,.16,.47),Vector3.ZERO,Color("#e89223"))
				for j in [-1,0,1]:
					sbox(crown,Vector3(.15,.31 if j==0 else .23,.4),Vector3(j*.31,.15,0),Color("#ffda54")).rotation.z=-j*.25
				sbox(crown,Vector3(.14,.14,.05),Vector3(0,.02,.25),Color("#bd2859")).rotation.z=PI/4
		s.set_meta("bits", bits)
		# 두 갈래 말(비숍·나이트): 쪼개질 반쪽 두 개를 미리 만들어 숨겨 둠
		var halves := []
		if Rules.FOES.get(e.type, {}).get("pc", "") in ["bishop", "knight"]:
			for k in 2:
				var hn := Pieces.build(e.type, element)
				hn.visible = false
				dyn.add_child(hn)
				halves.append(hn)
		s.set_meta("halves", halves)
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
		mi.material_override = mat(Color("#9fe0ff"))
		dyn.add_child(mi)
		ball_nodes.append(mi)
		add_outline(mi)
	if sol_was_on:
		show_solution(true)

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
		if is_instance_valid(n):
			n.queue_free()
	sol_nodes.clear()
	if not on:
		return
	for ti in m.sol.size():
		for si in m.sol[ti].size():
			if not sol_only.is_empty() and not sol_only.has([ti, si]):
				continue
			var s: Dictionary = m.sol[ti][si]
			var n := make_domino(dyn, s.p, false, 0.4)
			place_domino(n, s.x, s.y, s.dir, 0)
			sol_nodes.append(n)

# 연쇄가 지나간 칸에 속성 색을 깔기
func build_trail(tr: Array) -> void:
	clear(fxn)
	trail_nodes.clear()
	wood_burn.clear()
	var seen := {}
	for t in tr:
		var k := Vector2i(t.x, t.y)
		var key := "%d,%d,%s" % [t.x, t.y, t.el]
		# 같은 칸·같은 속성이 여러 번이면 가장 이른 때 하나만
		if seen.has(key) and seen[key][1] <= t.t:
			continue
		if seen.has(key):
			seen[key][1] = t.t
			continue
		seen[key] = [t, t.t]
	for key in seen:
		var t: Dictionary = seen[key][0]
		var t0: float = seen[key][1]
		var k := Vector2i(t.x, t.y)
		if t.el == "fire" and wood_nodes.has(k):
			wood_burn[k] = t0
		_make_el_fx(t.x, t.y, t.el, t0, wood_nodes.has(k))

# 속성 효과 하나 (칸 하나에)
#  바닥 자국: 불=그을음, 물=젖은 물빛, 전기=노란 빛 (남아 있음)
#  움직이는 조각: 불=타오르는 불꽃, 물=튀는 물방울과 퍼지는 물결, 전기=번쩍이는 번개
func _make_el_fx(x: int, y: int, el: String, t0: float, on_wood: bool) -> void:
	var root := Node3D.new()
	root.position = Vector3(x + 0.5, 0, y + 0.5)
	fxn.add_child(root)
	var mark_c: Color = {fire = Color(0.08, 0.05, 0.04), water = Color(0.25, 0.6, 1.0), elec = Color(1.0, 0.85, 0.25)}.get(el, Color.WHITE)
	var mark := box(root, Vector3(0.92, 0.004, 0.92), Vector3(0, 0.006, 0), mark_c, true)
	mark.material_override = _fx_mat(mark_c)
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bits := []
	var n: int = {fire = 16 if on_wood else 9, water = 10, elec = 12}.get(el, 0)
	for i in n:
		var b := box(root, Vector3(0.1, 0.1, 0.1), Vector3.ZERO, Color.WHITE, true)
		b.material_override = _fx_mat(Color.WHITE)
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.visible = false
		bits.append(b)
	trail_nodes.append({root = root, mark = mark, bits = bits, t = t0, el = el, big = on_wood, seed = x * 7.13 + y * 3.71})

func _fx_mat(c: Color) -> StandardMaterial3D:
	var mt := StandardMaterial3D.new()
	mt.albedo_color = c
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return mt

const FIRE_COLS := [Color("#fff0a0"), Color("#f5c542"), Color("#ff6b3d"), Color("#de442c"), Color("#422a13")]

func _update_el_fx(at: float, animating: bool, now: float) -> void:
	for tn in trail_nodes:
		var r: float = at - tn.t
		var done: bool = not animating
		var mk: StandardMaterial3D = tn.mark.material_override
		if not animating and at < 1e8:
			tn.root.visible = false
			continue
		tn.root.visible = done or r >= 0.0
		if not tn.root.visible:
			continue
		var sd: float = tn.seed
		match tn.el:
			"fire":
				# 그을린 자국은 남고, 불꽃은 타오르다 잦아듦 (나무 위는 더 크고 오래)
				mk.albedo_color.a = 0.55 * clampf(r * 3.0, 0, 1) if not done else 0.55
				var life := 3.2 if tn.big else 1.7
				var env := 0.0 if done else clampf(r * 6.0, 0, 1) * clampf((life - r) / 0.6, 0, 1)
				var hmax := 1.4 if tn.big else 0.9
				for i in tn.bits.size():
					var b: MeshInstance3D = tn.bits[i]
					b.visible = env > 0.02
					if not b.visible:
						continue
					# 아래에서 위로 올라가며 작아지고 색이 노랑→주황→빨강→검붉음
					var ph := fposmod(now * (1.6 + 0.37 * i) + i * 0.618 + sd, 1.0)
					var ox := sin(i * 2.4 + sd) * 0.3 + sin(now * 7.0 + i) * 0.04
					var oz := cos(i * 1.7 + sd) * 0.24
					var hgt := ph * hmax * env
					var s := (0.3 if tn.big else 0.22) * (1.0 - ph * 0.7) * (0.6 + 0.4 * env)
					b.position = Vector3(ox * (1.0 - ph * 0.5), 0.06 + hgt, oz * (1.0 - ph * 0.5))
					b.scale = Vector3.ONE * (s / 0.1)
					var ci := mini(int(ph * 4.0), 4)
					var c: Color = FIRE_COLS[ci]
					c.a = 1.0 if ph < 0.8 else (1.0 - ph) * 5.0
					(b.material_override as StandardMaterial3D).albedo_color = c
			"water":
				mk.albedo_color.a = 0.32 * clampf(r * 3.0, 0, 1) if not done else 0.28
				for i in tn.bits.size():
					var b: MeshInstance3D = tn.bits[i]
					var q := r / 0.9
					b.visible = not done and q > 0.0 and q < 1.0
					if not b.visible:
						continue
					var mt: StandardMaterial3D = b.material_override
					if i < 6:
						# 퍼지는 물결 고리
						var an: float = i * TAU / 6.0 + sd
						var rad := 0.15 + q * 0.6
						b.position = Vector3(cos(an) * rad, 0.03, sin(an) * rad)
						b.scale = Vector3(1.6, 0.4, 1.6)
						mt.albedo_color = Color(0.75, 0.92, 1.0, 1.0 - q)
					else:
						# 튀어 오르는 물방울
						var an2: float = (i - 6) * TAU / 4.0 + sd + 0.4
						var d := q * 0.35
						b.position = Vector3(cos(an2) * d, 0.05 + 4.0 * q * (1.0 - q) * 0.9, sin(an2) * d)
						b.scale = Vector3.ONE * 1.3
						mt.albedo_color = Color(0.55, 0.82, 1.0, 1.0 - q * 0.6)
			"elec":
				mk.albedo_color.a = (0.25 + 0.4 * clampf(1.0 - r / 0.5, 0, 1)) * clampf(r * 8.0, 0, 1) if not done else 0.22
				# 번개: 0.06초마다 모양이 바뀌는 지그재그 (위에서 바닥으로)
				var on: bool = not done and r < 0.9 and fmod(r, 0.12) < 0.09
				var step := floorf(now / 0.06)
				for i in tn.bits.size():
					var b: MeshInstance3D = tn.bits[i]
					b.visible = on
					if not on:
						continue
					var bolt: int = i / 6
					var j: int = i % 6
					var hgt: float = 1.05 - j * 0.19
					var jx := sin(step * 12.9898 + j * 78.233 + bolt * 4.1 + sd) * 0.26
					var jz := cos(step * 39.425 + j * 11.13 + bolt * 2.3 + sd) * 0.26
					b.position = Vector3(jx + (bolt - 0.5) * 0.36, hgt, jz)
					b.scale = Vector3(1.4, 2.2, 1.4)
					(b.material_override as StandardMaterial3D).albedo_color = Color("#faf0ce") if j % 2 == 0 else Color("#facb42")
	# 탄 장작: 불이 닿은 뒤 0.8박자에 걸쳐 숯으로 바뀌고 잉걸불이 깜빡임
	for k in wood_nodes:
		var wn: Dictionary = wood_nodes[k]
		var b := 0.0
		if wood_burn.has(k):
			if not animating and at > 1e8:
				b = 1.0
			elif animating:
				b = clampf((at - wood_burn[k]) / 0.8, 0.0, 1.0)
		for pr in wn.parts:
			var mi: MeshInstance3D = pr[0]
			var c0: Color = pr[1]
			var cb: Color = c0.lerp(Color("#201b23") if pr[2] else Color("#5d3723"), roundf(b * 8.0) / 8.0)
			mi.material_override = block_mat(cb) if pr[2] else mat(cb)
		for e in wn.embers:
			e.visible = b > 0.5
			if e.visible:
				var fl := 0.5 + 0.5 * sin(now * 9.0 + e.position.x * 31.0)
				(e.material_override as StandardMaterial3D).albedo_color = Color("#ff6b3d").lerp(Color("#f5c542"), fl)
	# 용암 칸: 늘 불똥이 튀어 오름
	for lb in lava_bits:
		var ph := fposmod(now * 0.9 + lb[1], 1.0)
		var mi2: MeshInstance3D = lb[0]
		mi2.position = lb[2] + Vector3(0, ph * 0.5, 0)
		var c2: Color = FIRE_COLS[mini(int(ph * 4.0) + 1, 4)]
		c2.a = 1.0 - ph
		(mi2.material_override as StandardMaterial3D).albedo_color = c2

# 장작더미 (12-15 다시): 굵은 통나무를 아래 3개·위 2개로 가지런히 쌓음 (자른 면이 화면 쪽).
# 마구리(자른 면)는 밝은 나무색 + 나이테, 껍질은 어두운 갈색. 불이 붙으면 숯이 되고 마구리에 잉걸불
func make_woodpile(parent: Node3D, p: Vector3, k: Vector2i) -> void:
	var pile := Node3D.new()
	pile.position = p
	pile.rotation.y = PI / 2   # 자른 면(나이테)이 화면 쪽을 보게: 쌓인 장작으로 한눈에 보임
	parent.add_child(pile)
	var parts := []
	var embers := []
	var barks := [Color("#5d3723"), Color("#6c473e"), Color("#422a13")]
	var ring := Color("#e2a940")
	var ring2 := Color("#a2642f")
	var r := 0.13
	var logs := [[-0.27, 0], [0.0, 0], [0.27, 0], [-0.135, 1], [0.135, 1]]
	var len_ := 0.62
	for i in logs.size():
		var L: Array = logs[i]
		var yy: float = r + L[1] * r * 1.72
		var lg := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = r
		cm.bottom_radius = r
		cm.height = len_ - (0.04 if i % 2 == 1 else 0.0)
		cm.radial_segments = 6      # 각진 장작 (도트 느낌)
		cm.rings = 1
		lg.mesh = cm
		lg.rotation = Vector3(0, 0, PI / 2)
		lg.position = Vector3(0.0 if i % 2 == 0 else 0.02, yy, L[0])
		var bc: Color = barks[i % 3]
		lg.material_override = block_mat(bc)
		pile.add_child(lg)
		parts.append([lg, bc, true])
		for sx in [-1, 1]:
			var hx: float = sx * (cm.height / 2.0 + 0.006) + lg.position.x
			var cap := MeshInstance3D.new()
			var cc := CylinderMesh.new()
			cc.top_radius = r * 0.86
			cc.bottom_radius = r * 0.86
			cc.height = 0.012
			cc.radial_segments = 6
			cap.mesh = cc
			cap.rotation = Vector3(0, 0, PI / 2)
			cap.position = Vector3(hx, yy, L[0])
			cap.material_override = mat(ring)
			pile.add_child(cap)
			parts.append([cap, ring, false])
			var core := box(pile, Vector3(0.016, 0.1, 0.1), Vector3(hx + sx * 0.002, yy, L[0]), ring2)
			parts.append([core, ring2, false])
			var em := box(pile, Vector3(0.02, 0.05, 0.05), Vector3(hx + sx * 0.006, yy + 0.02, L[0] - 0.02), Color.WHITE, true)
			em.material_override = _fx_mat(Color("#ff6b3d"))
			em.visible = false
			embers.append(em)
	wood_nodes[k] = {parts = parts, embers = embers}

func play_placement(index: int) -> void:
	var node: Node3D = dom_nodes[index]
	if node.has_meta("skin_fx"):
		node.set_meta("just_placed", true)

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
		var node: Node3D = dom_nodes[i]
		if animating and d.has("dir0") and Rules.dir_diff(d.dir0, d.dir) != 4 and at < d.fallT + 0.15:
			# 맞기 전에는 원래 방향 → 맞는 순간 0.15박자 동안 맞은 방향으로 휙 돌아감
			place_domino(node, d.x, d.y, d.dir0, th)
			if at > d.fallT:
				var f0: Vector2i = Rules.D8[d.dir0]
				var f1: Vector2i = Rules.D8[d.dir]
				node.rotation.y = lerp_angle(atan2(-f0.y, f0.x), atan2(-f1.y, f1.x), (at - d.fallT) / 0.15)
		else:
			place_domino(node, d.x, d.y, d.dir, th)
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
		if node.has_meta("skin_fx"):
			var fx: DominoFX = node.get_meta("skin_fx")
			if node.has_meta("just_placed"):
				node.remove_meta("just_placed")
				fx.placed_at = now
			var beat: float = at - d.fallT if animating and d.get("fell", false) else -1.0
			fx.draw_effect(d.p.el, node.get_node("tilt"), Rules.KIND[d.p.k].h, beat, d.get("lean", false), reach_of(d.p.k, d.dir), now)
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
		# 두 갈래 말이 쪼개지는 중: 몸은 숨기고 반쪽 두 개를 그림
		var hns: Array = s.get_meta("halves", [])
		for hn in hns:
			hn.visible = false
		var split: bool = e.get("dead", false) and e.get("fmode", "") == "split" and hns.size() == 2
		var half_end := [Vector2.ZERO, Vector2.ZERO]
		if split:
			for k in 2:
				half_end[k] = half_off(e, k, e.get("brk", 0.0))
			if animating and at >= e.deadT and at <= e.get("brk", 0.0):
				alpha = 0.0
				_draw_halves(e, hns, at)
		# 조각: 부서진 순간부터 튀어 올랐다 떨어져 바닥에서 통통, 1.4박자 뒤 사라짐
		var ep_base := enemy_pos(e, e.deadT if e.get("dead", false) else at, animating)
		var ep0 := ep_base + slide_off(e, e.get("brk", 0.0))
		if s.has_meta("crown"):
			var crown:Node3D=s.get_meta("crown")
			crown.visible=shatter>=0 and shatter<2.08
			if crown.visible:
				var t:=shatter
				var height:=maxf(0,1.32+2.75*t-4*t*t)
				if t>1.014: height=maxf(0,(t-1.014)*(1.85-4.6*(t-1.014)))
				crown.position=Vector3(ep0.x+.5+minf(t,1.4)*.48,.18+height,ep0.y+.65+minf(t,1.4)*.34)
				crown.rotation=Vector3(.15,t*.35,-.26+sin(minf(t,1.4)*4.48)*.6)
				crown.scale=Vector3.ONE*minf(1,(2.08-t)*3.5)
		var bi := 0
		for bt in bits:
			if split:
				ep0 = ep_base + half_end[bi % 2]
			bi += 1
			var bn: MeshInstance3D = bt.n
			bn.visible = shatter >= 0 and shatter < 1.6
			if not bn.visible:
				continue
			var q := shatter * (0.79 if e.type=="boss" else 1.6)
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
		s.scale = boss_size(e) * Vector3(1 + sq * 0.6, maxf(0.3, 1 - sq), 1 + sq * 0.6)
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
		fc.visible = false   # 머리 위 V자 표시는 뺌 (사용자 결정 12-13). 속성은 발밑 빛 고리로
		# 몸 전체 색은 면역, 킹의 발밑 고리는 현재 약점이다.
		ring.visible = not e.get("dead", false) and e.type == "boss" and Sprites.elem(e) != ""
		if ring.visible:
			var rm: StandardMaterial3D = ring.material_override
			var pulse := 0.5 + 0.5 * sin(Engine.get_process_frames() * 0.08 + i)
			rm.albedo_color.a = 0.65 + 0.35 * pulse
			((ring.get_child(0) as MeshInstance3D).material_override as StandardMaterial3D).albedo_color.a = 0.18 + 0.17 * pulse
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
	_update_el_fx(at, animating, now)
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
	for sw in sw_nodes:
		sw[0].position.y = sw[1] - 0.045 * btn_k
	var on := btn_k >= 1.0
	if not _rune_m.has(on):
		_rune_m[on] = _fx_mat(RUNE_ON if on else RUNE_OFF)
	for rn in rune_nodes:
		rn.material_override = _rune_m[on]
	var fr := int(now * 3.0) % 3
	var sfr := int(now * 2.0) % 4
	for sp in start_surf:
		sp.material_override = start_mat(sfr)
	for ls in liquid_surf:
		ls[0].material_override = liquid_mat(ls[1], ls[2], fr, ls[3])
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

# 쪼개진 반쪽 k가 밀려간 거리 (쪼개지는 쪽으로 살짝 벌어진 것 포함)
func half_side(e: Dictionary, k: int) -> Vector3:
	var fv: Vector2i = Rules.D8[maxi(0, e.get("fdir", 2))]
	var sep := Vector3(-fv.y, 0, fv.x).normalized()
	var hv: Dictionary = e.fhalves[k] if k < e.fhalves.size() else {to = Vector2.ZERO}
	var to: Vector2 = hv.to
	var sd := signf(sep.dot(Vector3(to.x, 0, to.y)))
	if sd == 0.0:
		sd = -1.0 if k == 0 else 1.0
	return sep * sd

func half_off(e: Dictionary, k: int, at: float) -> Vector2:
	var hv: Dictionary = e.fhalves[k] if k < e.fhalves.size() else {to = Vector2.ZERO}
	var to: Vector2 = hv.to
	var t0: float = e.deadT
	var tc: float = e.ftc
	var sd := half_side(e, k)
	var spread := Vector2(sd.x, sd.z) * 0.12 * clampf((at - t0) / 0.12, 0.0, 1.0)
	if at <= t0:
		return Vector2.ZERO
	if at < tc:
		var q := (at - t0) / maxf(0.01, tc - t0)
		return spread + to * q * q
	var r := clampf((at - tc) / 0.2, 0.0, 1.0)
	return spread + to * (1.0 - 0.25 * sin(r * PI * 0.5))

# 한 축(n)으로만 k배 줄이는 모양 (반쪽 만들기)
static func scale_along(n: Vector3, k: float) -> Basis:
	var c := k - 1.0
	return Basis(Vector3(1 + c * n.x * n.x, c * n.y * n.x, c * n.z * n.x), Vector3(c * n.x * n.y, 1 + c * n.y * n.y, c * n.z * n.y), Vector3(c * n.x * n.z, c * n.y * n.z, 1 + c * n.z * n.z))

func _draw_halves(e: Dictionary, hns: Array, at: float) -> void:
	var base := enemy_pos(e, e.deadT, true)
	for k in 2:
		var hn: Node3D = hns[k]
		hn.visible = true
		var sd := half_side(e, k)
		var hv: Dictionary = e.fhalves[k] if k < e.fhalves.size() else {to = Vector2.ZERO}
		var to: Vector2 = hv.to
		var mv := Vector3(to.x, 0, to.y).normalized() if to.length() > 0.01 else sd
		var axis := Vector3.UP.cross(mv).normalized()
		var lean := 0.0
		if to.length() > 0.01:
			lean = 0.4 if at < e.ftc else -0.2
		else:
			lean = PI / 2 * clampf((at - e.deadT) / 0.6, 0.0, 1.0)   # 갈 곳 없는 반쪽은 옆으로 넘어짐
		var off := half_off(e, k, at)
		hn.basis = Basis(axis, lean) * scale_along(sd, 0.5)
		hn.position = Vector3(base.x + 0.5 + off.x + sd.x * 0.1, (hn.get_meta("sz", 0.0) if hn.has_meta("sz") else 0.0), base.y + 0.55 + off.y + sd.z * 0.1)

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
	var padding := 0.0
	for actor in m.enemies:
		if actor.type=="boss" and actor.y==0: padding=1.24*cos(ph)
	need_h += padding
	var u := maxf(need_w / area.size.x, need_h / area.size.y)   # 화면 1점 = 몇 칸
	var c := area.get_center()
	return {size = u * vp.y, focus = Vector3(W / 2.0, 0.35, H / 2.0 - padding / (2*sin(ph))), off = Vector2(vp.x / 2 - c.x, c.y - vp.y / 2) * u}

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


# 맵의 rock 판정은 그대로 두고 렌더링만 바꾼다.
func theme_rock(p: Vector3, th: String) -> void:
	if th not in Rules.THEME_ORDER:
		th = "normal"
	var root := Node3D.new()
	root.position = p
	terrain.add_child(root)
	var part := func(x,y,z,w,h,d,c):
		return sbox(root,Vector3(w,h,d),Vector3(x,y,z),Color(c))
	part.call(0,.065,0,.84,.13,.84,"#393342")
	part.call(0,.156,0,.76,.075,.76,"#958a88")
	match th:
		"tutorial":
			part.call(0,.32,0,.66,.27,.63,"#817783")
			part.call(-.07,.51,-.06,.44,.16,.41,"#a49b98").rotation.y=.34
		"normal":
			for j in 2:
				for x in [-.17,.17]:
					var brick = part.call(x,.3+j*.2,0,.325,.19,.64,"#978778" if x>0 else "#b6a18e")
					if j:
						brick.position = Vector3(0,.50,x)
						brick.rotation.y = PI/2
			part.call(0,.635,0,.72,.09,.72,"#d3bc96")
			part.call(-.19,.69,.31,.12,.014,.08,"#ac9276")
			part.call(-.14,.69,.25,.055,.014,.09,"#ac9276")
		"pond":
			var seed_pos := absi(roundi(p.x*2)*37 + roundi(p.z*2)*11)
			root.rotation.y = [-.25,.05,.29][seed_pos%3]
			if seed_pos%5 < 2: root.scale.x = -1.0
			var stone = part.call(-.06,.40,-.035,.49,.43,.47,"#8392a0")
			stone.rotation = Vector3(.15,.36,-.24)
			part.call(-.035,.32,.05,.62,.26,.52,"#586479").rotation.y=-.16
			part.call(.20,.355,.16,.28,.26,.28,"#707e90").rotation=Vector3(-.1,-.32,.24)
			part.call(-.215,.29,.265,.22,.18,.18,"#8c939a").rotation.y=.31
			part.call(-.19,.661,-.04,.21,.052,.22,"#77974e").rotation=stone.rotation
			part.call(-.11,.65,-.1,.125,.05,.13,"#9fb65e").rotation=stone.rotation
			for j in 3:
				part.call(.235+.053*j,.37,-.19,.052,[.33,.44,.28][j],.06,["#658842","#a9bf60","#82a448"][j]).rotation.z=.31-j*.36
		"elec":
			part.call(0,.40,0,.64,.43,.64,"#384052")
			for y in [.25,.56]: part.call(0,y,0,.69,.065,.69,"#b77840")
			part.call(0,.64,0,.71,.09,.71,"#8c9ba3")
			for sx in [-.28,.28]:
				for sz in [-.28,.28]:
					part.call(sx,.698,sz,.062,.035,.062,"#cbd1c8")
			for x in [-.19,0,.19]:
				part.call(x,.692,0,.095,.02,.43,"#222639")
				part.call(x,.4,.322,.095,.16,.02,"#181426")
		"lava":
			for i in 4:
				var x := (i%2-.5)*.35
				var z := (i/2-.5)*.35
				var h:float = [.44,.32,.23,.39][i]
				part.call(x,.19+h/2,z,.30,h,.30,"#4e3542")
				part.call(x,.19+h,z,.30,.035,.30,"#87514d")
			glow_box(root,Vector3(.055,.24,.655),Vector3(0,.38,0),Color("#ff7632"))
			glow_box(root,Vector3(.65,.08,.055),Vector3(0,.46,0),Color("#ffaf40"))
		"mix":
			part.call(0,.38,0,.61,.4,.61,"#693552")
			part.call(0,.57,0,.69,.07,.69,"#c18436")
			part.call(0,.65,0,.76,.1,.76,"#7e6884")
			part.call(0,.71,0,.55,.04,.55,"#413047")
			for i in 4:
				var side := Node3D.new()
				root.add_child(side)
				side.rotation.y=i*PI/2
				sbox(side,Vector3(.15,.15,.025),Vector3(0,.38,.31),Color("#f6bc4b")).rotation.z=PI/4

func boss_size(e:Dictionary) -> Vector3:
	if e.type!="boss": return Vector3.ONE
	var mid:bool=e.get("kind","")=="mid"
	var w:=1.24 if mid else 1.36
	var h:=1.20 if mid else 1.32
	if e.y==0: h=minf(h,1.91/(1.57 if mid else 1.843))
	for other in m.enemies:
		if other.x==e.x and other.y==e.y-1:
			h=minf(h,1.87/(1.57 if mid else 1.843))
	return Vector3(w,h,w)

func actor_height(e:Dictionary) -> float:
	return (1.57 if e.get("kind","")=="mid" else Pieces.height(e.type))*boss_size(e).y
