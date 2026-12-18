# 최종 스킨 전용. 한 블록의 빛 조각을 한 번에 그린다.
extends MultiMeshInstance3D

const WHITE := Color("#fffbdc")
const PALETTE := {
	"": [Color("#ffc334"), WHITE],
	"fire": [Color("#ff4921"), Color("#ffdf46")],
	"water": [Color("#23afff"), Color("#afffff")],
	"elec": [Color("#ffcf24"), WHITE],
}
var used := 0
var placed_at := -1.0

func _init() -> void:
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false

func prepare() -> void:
	if multimesh != null:
		return
	var box := BoxMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	box.material = mat
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = box
	multimesh.instance_count = 48

func stroke(a: Vector3, b: Vector3, w: float, color: Color) -> void:
	var v := b - a
	if v.length_squared() < 0.000001 or w < 0.005:
		return
	var axes := Basis(Quaternion(Vector3.UP, v.normalized())) * Basis.from_scale(Vector3(w, v.length(), w))
	multimesh.set_instance_transform(used, Transform3D(axes, (a + b) * 0.5))
	multimesh.set_instance_color(used, color)
	used += 1

func spark(pos: Vector3, size: float, color: Color, star: bool) -> void:
	var v := Vector3.UP * size
	stroke(pos - v, pos + v, size * (0.5 if star else 1.5), color)
	if star:
		v = Vector3(0.65, 0, 0.65) * size
		stroke(pos - v, pos + v, size * 0.5, color)

func arc(a: Vector3, b: Vector3, phase: float, width: float) -> void:
	var prev := a
	for j in range(1, 7):
		var p := a.lerp(b, j / 6.0)
		if j < 6:
			p += Vector3(0.07 * sin(j * 7 + phase), 0.105 * (-1 if j % 2 else 1), 0)
		stroke(prev, p, width, WHITE if j % 2 else PALETTE.elec[0])
		prev = p

func draw_effect(el: String, tilt: Node3D, height: float, beat: float, lean: bool, reach: float, now: float) -> void:
	var placing := placed_at >= 0.0 and beat < 0.0
	var t := (now - placed_at) / 0.54 if placing else beat
	var hit := 1.0 if lean else 1.25
	if t < 0.0 or t >= (1.0 if placing else hit + 0.76):
		visible = false
		placed_at = -1.0
		return
	prepare()
	used = 0
	var colors: Array = PALETTE[el]
	var tip := tilt.transform * Vector3(-0.16, height + 0.06, 0)
	var duration := 1.0 if placing else hit
	var width := sin(PI * t / duration)
	if t < duration:
		match el:
			"fire":
				for i in 11:
					var f := fmod(t * 1.65 + i * 0.37, 1.0)
					var pos := tip + Vector3(-f * (0.08 if placing else 0.36), f * (0.36 + 0.13 * sin(i)), 0.34 * sin(4.2 * i + f))
					spark(pos, width * (0.075 - 0.05 * f), colors[i % 2], false)
			"water":
				for i in 12:
					var z := (i - 5.5) * 0.065
					var wave := sin(t * TAU + i * 0.51)
					var pos := tip + Vector3(0, 0.12 + 0.115 * wave, z)
					stroke(pos - Vector3.UP * 0.12, pos, 0.071 * width, colors[0])
					spark(pos, 0.046 * width, colors[1], false)
			"elec":
				arc(tip + Vector3(0, 0.09, -0.48), tip + Vector3(0, 0.09, 0.48), floor(t * 9.0), 0.06 * width)
				arc(tip, tilt.transform * Vector3(-0.15, height * 0.56, 0.49), t * 26.0, 0.043 * width)
			_:
				for side in [-1, 1]:
					var glint := tilt.transform * Vector3(-0.16 + side * 0.25, height * (0.15 + 0.73 * t / duration), lerpf(-0.35, 0.35, t / duration))
					spark(glint, 0.19 * width, WHITE, true)
					spark(tip + Vector3(0, 0.08, side * 0.36), 0.112 * width, colors[0], true)
	if not placing and t >= hit:
		var u := (t - hit) / 0.76
		var origin := Vector3(height + 0.16, 0.04, 0)
		if lean:
			var x := minf(height, reach - 0.35)
			origin = Vector3(0.16 + x, sqrt(height * height - x * x), 0)
		if el == "elec":
			for side in [-1, 1]:
				arc(origin, origin + Vector3(0.39 * u, 0.22, side * (0.4 + 0.5 * u)), floor(8 * u), 0.061 * (1 - u))
		for i in 12:
			var a := TAU * i / 12
			var offset := Vector3(0.56 * cos(a) + 0.13, 0, 0.89 * sin(a)) * (0.14 + u)
			offset.y = (1.42 + 0.65 * sin(i * 4.0)) * u * (1.0 - u)
			if el == "fire":
				offset.y += u * 0.41
			spark(origin + offset, (0.105 if el == "" else 0.076) * (1 - u), colors[i % 2], el == "")
	multimesh.visible_instance_count = used
	visible = used > 0
