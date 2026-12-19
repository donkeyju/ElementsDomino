extends SceneTree

const Game = preload("res://main.gd")

func _init() -> void:
	var fails := 0
	for i in Rules.LEVELS.size():
		var m := Rules.gen_level(i)
		var before := hash(m)
		var result := Game.check_solution(m, {}, Rules.level_hand(i))
		if result.alive or result.missing or before != hash(m):
			print("FAIL ", i+1, result)
			fails += 1
	var sample := Rules.gen_level(0)
	var bag := Rules.level_hand(0)
	var piece: Dictionary = sample.sol[0][0]
	sample.doms.append({x = piece.x, y = piece.y, dir = piece.dir, p = bag.pop_at(piece.pi)})
	if Game.check_solution(sample, {}, bag).missing != 0:
		fails += 1
	if Game.check_solution(sample, {}, []).missing == 0 and sample.sol[0].size() > 1:
		fails += 1
	sample.sol = []
	if Game.check_solution(sample, {}, bag).alive == 0:
		fails += 1
	print("levels ", Rules.LEVELS.size(), " failures ", fails)
	quit(int(fails > 0))
