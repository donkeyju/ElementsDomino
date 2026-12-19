# 가이드 카드용 말 그림 만들기: 말 모양마다 3D 말을 찍어 art/pieces/<모양>_<속성>.png 로 저장
# 실행: xvfb-run godot --rendering-driver opengl3 --path . -s tests/piece_icons.gd
extends SceneTree

const SHAPES := {pawn = "slime", bishop = "drop", knight = "iron", rook = "ice", king = "boss"}

func _initialize() -> void:
	_run()

func _run() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(24, 48)   # 말 하나 크기에 딱 맞게 (세로 2칸)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 2.04
	vp.add_child(cam)
	cam.position = Vector3(0, 0.98, 3.0)   # 옆에서 똑바로 봄 (킹 십자가까지 들어오게)
	for shape in ["pawn", "bishop", "knight", "rook", "queen", "king"]:
		for el in ["", "fire", "water", "elec"]:
			var p: Node3D = Pieces.queen(el) if shape == "queen" else Pieces.build(SHAPES[shape], el)
			p.rotation.y = -0.5
			vp.add_child(p)
			for i in 4:
				await process_frame
			var img := vp.get_texture().get_image()
			img.save_png("res://art/pieces/%s_%s.png" % [shape, el if el != "" else "none"])
			p.queue_free()
			await process_frame
	quit()
