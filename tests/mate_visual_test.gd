# godot --headless --script tests/mate_visual_test.gd
extends SceneTree

func _initialize() -> void:
	check.call_deferred()

func check() -> void:
	var board := Board.new()
	root.add_child(board)
	var elements := {}
	var order := ["", "fire", "water", "elec"]
	for y in 4:
		for x in 5:
			elements["%d,%d" % [x,y]] = order[y]
	var data := Rules.parse_level({th="normal", map=["pbnrB","pbnrB","pbnrB","pbnrB"], elements=elements}, [])
	board.build_terrain(data)
	board.build_dynamic()
	board.update_frame(0, false, 0)
	assert(board.en_nodes.size() == 20)
	for i in 20:
		var enemy: Dictionary = data.enemies[i]
		var model: Node3D = board.en_nodes[i]
		var base: MeshInstance3D = model.get_child(0)
		assert(enemy.imm == order[enemy.y])
		assert(base.mesh == board.en_nodes[enemy.x].get_child(0).mesh)
		assert(base.material_override.get_shader_parameter("col") == Rules.EL[enemy.imm].c)
		if enemy.imm != "":
			assert(Rules.dmg_of(enemy, enemy.imm, {}) == 0)
			assert(Rules.dmg_of(enemy, enemy.weak, {}) == 2)
		var rest := base.material_override
		Pieces.set_flash(model, true)
		Pieces.set_flash(model, false)
		assert(base.material_override == rest)
	var faces := []
	for el in order:
		for tier in 3:
			var node := board.make_domino(board.dyn, {k="n", el=el, skin=tier}, false)
			var body: Node3D = node.get_node("tilt").get_child(0)
			var face: MeshInstance3D = body.get_child(1)
			assert(face.material_override.albedo_texture.get_size() == Vector2(32, 50))
			assert(not faces.has(face.material_override))
			faces.append(face.material_override)
			assert(node.has_meta("skin_fx") == (tier == 2))
	board.free()
	print("PASS: 20 pieces, element damage, flash recovery, 12 skins")
	quit()
