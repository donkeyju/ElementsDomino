# 시험용 화면 찍기: -- --snap=/tmp/a.png [--snapf=40] [--click=x,y@프레임 ...]
# 정해진 프레임에 화면을 저장하고 끝냄. --click 으로 그 프레임에 마우스를 눌렀다 뗌 (480x270 좌표)
extends Node

var f := 0
var path := ""
var at := 40
var clicks := {}
var shots := {}
var holds := {}
var drags := {}   # 시작 프레임 → [x, y, dy]: 누르고 8프레임 동안 dy 만큼 끈 뒤 놓기

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--snap="):
			path = a.substr(7)
		if a.begins_with("--snapf="):
			at = int(a.substr(8))
		if a.begins_with("--click="):
			var p: PackedStringArray = a.substr(8).split("@")
			var xy: PackedStringArray = p[0].split(",")
			clicks[int(p[1])] = Vector2(float(xy[0]), float(xy[1]))
		if a.begins_with("--hold="):   # 누르기만 (떼지 않음): 꾹 누르기 시험
			var p2: PackedStringArray = a.substr(7).split("@")
			var xy2: PackedStringArray = p2[0].split(",")
			holds[int(p2[1])] = Vector2(float(xy2[0]), float(xy2[1]))
		if a.begins_with("--drag="):   # --drag=x,y,dy@프레임
			var p3: PackedStringArray = a.substr(7).split("@")
			var v3: PackedStringArray = p3[0].split(",")
			drags[int(p3[1])] = [float(v3[0]), float(v3[1]), float(v3[2])]
		if a.begins_with("--shotat="):   # --shotat=프레임:/tmp/b.png
			var q: PackedStringArray = a.substr(9).split(":")
			shots[int(q[0])] = q[1]

func _process(_d: float) -> void:
	f += 1
	if clicks.has(f):
		var mv := InputEventMouseMotion.new()
		mv.position = clicks[f] * (Vector2(DisplayServer.window_get_size()) / Vector2(480, 270))
		mv.global_position = mv.position
		Input.parse_input_event(mv)
		Input.warp_mouse(mv.position)
		for pr in [true, false]:
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = pr
			e.position = clicks[f] * (Vector2(DisplayServer.window_get_size()) / Vector2(480, 270))
			e.global_position = e.position
			Input.parse_input_event(e)
	if holds.has(f):
		var e2 := InputEventMouseButton.new()
		e2.button_index = MOUSE_BUTTON_LEFT
		e2.pressed = true
		e2.position = holds[f] * (Vector2(DisplayServer.window_get_size()) / Vector2(480, 270))
		e2.global_position = e2.position
		Input.parse_input_event(e2)
	for d0 in drags:
		var k: int = f - d0
		if k >= 0 and k <= 9:
			var d: Array = drags[d0]
			var sc := Vector2(DisplayServer.window_get_size()) / Vector2(480, 270)
			var pos := Vector2(d[0], d[1] + d[2] * clampf((k - 1) / 7.0, 0.0, 1.0)) * sc
			var ev: InputEvent
			if k == 0 or k == 9:
				var b := InputEventMouseButton.new()
				b.button_index = MOUSE_BUTTON_LEFT
				b.pressed = k == 0
				ev = b
			else:
				var m := InputEventMouseMotion.new()
				m.button_mask = MOUSE_BUTTON_MASK_LEFT
				ev = m
			ev.position = pos
			ev.global_position = pos
			Input.parse_input_event(ev)
	if shots.has(f):
		get_viewport().get_texture().get_image().save_png(shots[f])
	if f == at:
		get_viewport().get_texture().get_image().save_png(path)
		get_tree().quit()
