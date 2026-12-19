# 도미노 메이트 · 기물 모양과 속성 색을 독립적으로 조합한다.
class_name Pieces
extends RefCounted

const SEG := 8
const SHADER := preload("res://piece.gdshader")
const DARK := Color("#18101d")
const BASE = [[.36,0],[.36,.115],[.298,.17],[.298,.23],[.24,.23]]
const PAWN = [[.136,.35],[.103,.64],[.19,.68],[.19,.755],[.11,.755],[.11,.792],[.196,.89],[.211,.99],[.177,1.084],[.096,1.165],[0,1.165]]
const MITRE=[[.14,.38],[.105,.74],[.212,.78],[.212,.86],[.104,.89],[.225,1.035],[.215,1.13],[.085,1.345],[.065,1.36],[.065,1.427],[0,1.427]]

static var _mats := {}
static var _meshes := {}

static func mat(c: Color, bishop := false) -> ShaderMaterial:
	var key := [bishop, c]
	if _mats.has(key):
		return _mats[key]
	var sm := ShaderMaterial.new()
	sm.shader = SHADER
	sm.set_shader_parameter("bishop", bishop)
	sm.set_shader_parameter("col", c)
	_mats[key] = sm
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

static func kind(type: String) -> String:
	return "king" if type == "boss" else Rules.FOES.get(type, {}).get("pc", "pawn")

static func height(type: String) -> float:
	return {"pawn":1.165, "bishop":1.427, "knight":1.342, "rook":1.136, "king":1.843}[kind(type)]

# 옆 모양을 돌려 깎은 메시 (면마다 평평한 명암 → 각진 도트 느낌)
static func lathe(prof: Array, segments := SEG) -> ArrayMesh:
	var key := str(segments) + str(prof)
	if _meshes.has(key):
		return _meshes[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in prof.size() - 1:
		var r0: float = prof[i][0]
		var y0: float = prof[i][1]
		var r1: float = prof[i + 1][0]
		var y1: float = prof[i + 1][1]
		for s in segments:
			var a0 := TAU * (s + 0.5) / segments
			var a1 := TAU * (s + 1.5) / segments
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
		for s in segments:
			var a0 := TAU * (s + 0.5) / segments
			var a1 := TAU * (s + 1.5) / segments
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

static func _part(root: Node3D, mesh: Mesh, c: Color, pos := Vector3.ZERO, rot := Vector3.ZERO, glow := false, bishop := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	mi.material_override = glow_mat(c) if glow else mat(c, bishop)
	mi.set_meta("base_material", mi.material_override)
	root.add_child(mi)
	return mi

static func _box(root: Node3D, sz: Vector3, c: Color, pos: Vector3, rot := Vector3.ZERO, glow := false) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = sz
	return _part(root, bm, c, pos, rot, glow)

# 적 한 마리의 3D 말 (원점 = 바닥 가운데)
static func box(r,c,x,y,z,w,h,d,angle=0.0):
	_box(r,Vector3(w,h,d),c,Vector3(x,y,z),Vector3(0,0,angle))
static func build(type: String, element: String = "default") -> Node3D:
	var el: String = Rules.FOES.get(type, {}).get("imm", "") if element == "default" else element
	var c: Color = Rules.EL[el].c
	var r := Node3D.new()
	match kind(type):
		"bishop":
			_part(r,lathe(BASE+MITRE),c,Vector3.ZERO,Vector3.ZERO,false,true)
		"rook":
			_part(r,lathe(BASE+[[.189,.35],[.173,.75],[.307,.836],[.307,.993],[.164,.993],[.164,.94],[0,.94]]),c)
			for x in [-.204,0,.204]:
				for z in [-.19,.19]:
					box(r,c,x,1.055,z,.133,.162,.157)
		"knight":
			_part(r,lathe(BASE+[[.23,.31],[0,.31]]),c)
			var horse=[[.246,.30],[.20,.885],[.105,1.124],[.022,1.182],[-.004,1.342],[-.104,1.202],[-.182,1.161],[-.197,1.075],[-.399,.886],[-.36,.746],[-.265,.73],[-.072,.835],[-.083,.673],[-.222,.436],[-.23,.30]]
			_part(r,extrude(horse,.123),c)
			for i in 4:
				box(r,c.darkened(.33),.102+i*.044,1.091-i*.145,0,.118,.159,.285,.31)
			for z in [-.128,.128]:
				box(r,DARK,-.13,1.062,z,.067,.051,.018,.18)
		"king":
			var g=Color("#ffbf39")
			_part(r,lathe(BASE+[[.164,.495],[.129,.826],[.264,.88],[.264,.963],[.17,.993],[.266,1.205],[0,1.205]]),c)
			_part(r,lathe([[.30,.166],[.30,.223],[.28,.223]]),g)
			_part(r,lathe([[.207,1.082],[.32,1.26],[.32,1.314],[0,1.314]]),g)
			var ink=Color("#392338")
			_part(r,lathe([[.221,1.064],[.243,1.133],[.17,1.133]]),ink)
			box(r,ink,0,1.552,0,.109,.582,.087)
			box(r,ink,0,1.623,0,.425,.10,.086)
			box(r,ink,0,1.213,.285,.128,.128,.076,.785)
			box(r,c,0,1.213,.329,.075,.075,.019,.785)
		"pawn": _part(r,lathe(BASE+PAWN),c)
	return r

# 맞았을 때 하얗게 / 원래 색으로
static func set_flash(root: Node3D, on: bool) -> void:
	for ch in root.get_children():
		if ch is MeshInstance3D and ch.has_meta("base_material"):
			ch.material_override = glow_mat(Color.WHITE) if on else ch.get_meta("base_material")

static func queen(el:String) -> Node3D:
	var r := Node3D.new()
	var c:Color = Rules.EL[el].c
	var pearl := Color("#fff1d4")
	var silver := Color("#d4e0ee")
	var gold := Color("#efae43")
	_part(r,lathe(BASE+[[.25,.32],[.17,.52],[.117,.78],[.24,.84],[.24,.91],[.156,.97],[.22,1.11],[0,1.11]]),c)
	_part(r,lathe([[.318,.16],[.318,.217],[.294,.235]]),silver)
	_part(r,lathe([[.16,.965],[.295,1.12],[.318,1.19],[0,1.19]]),silver)
	_part(r,lathe([[.235,1.024],[.288,1.083],[.285,1.115]]),gold)
	for i in 8:
		var a:=TAU*i/8
		var v:=Vector3(sin(a),0,cos(a))
		_part(r,lathe([[.09,0],[.048,.162],[.062,.183],[.04,.226],[0,.23]],6),pearl,v*.272+Vector3.UP*1.15,Vector3(.38,a,0))
	_part(r,lathe([[.082,1.18],[.07,1.33],[.126,1.41],[.121,1.5],[.066,1.56],[0,1.57]]),gold)
	box(r,c,0,1.095,.297,.118,.118,.05,PI/4)
	return r
