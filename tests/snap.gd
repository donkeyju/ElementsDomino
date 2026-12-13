# 시험용 화면 찍기: -- --snap=/tmp/a.png [--snapf=40] [--click=x,y@프레임 ...]
# 정해진 프레임에 화면을 저장하고 끝냄. --click 으로 그 프레임에 마우스를 눌렀다 뗌 (480x270 좌표)
extends Node

var f := 0
var path := ""
var at := 40
var clicks := {}
var shots := {}
var holds := {}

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
	if shots.has(f):
		get_viewport().get_texture().get_image().save_png(shots[f])
	if f == at:
		get_viewport().get_texture().get_image().save_png(path)
		get_tree().quit()
