# godot --headless --script tests/domino_fx_test.gd
extends SceneTree

func _initialize() -> void:
	check.call_deferred()

func check() -> void:
	var board := Board.new()
	root.add_child(board)
	var data := Rules.parse_level({th="normal", map=[".......",".......",".P.....",".......","......."]}, [])
	for el in ["", "fire", "water", "elec"]:
		data.doms.append({x=data.doms.size()+1, y=2, dir=0, p={k="n", el=el, skin=2}})
	board.build_terrain(data)
	board.build_dynamic()
	board.play_placement(1)
	board.update_frame(0, false, 1.0)
	board.update_frame(0, false, 1.25)
	for i in 4:
		assert(board.dom_nodes[i].get_meta("skin_fx").visible == (i == 1))
	board.update_frame(0, false, 1.6)
	assert(not board.dom_nodes[1].get_meta("skin_fx").visible)
	Rules.simulate(data, [0], true, {})
	for i in 4:
		var d: Dictionary = data.doms[i]
		assert(d.fell)
		d.lean = i < 3
	for i in 4:
		var fx = board.dom_nodes[i].get_meta("skin_fx")
		for phase in [0.5, 1.35]:
			board.update_frame(data.doms[i].fallT + phase, true, 2.0)
			assert(fx.visible and fx.multimesh.visible_instance_count > 0)
	board.update_frame(10, true, 3.0)
	for n in board.dom_nodes:
		assert(not n.get_meta("skin_fx").visible)
	for tier in [0,1]:
		var node := board.make_domino(board.dyn, {k="n", el="fire", skin=tier}, false)
		assert(not node.has_meta("skin_fx"))
	board.free()
	print("PASS: placement, chain, impact and cleanup")
	quit()
