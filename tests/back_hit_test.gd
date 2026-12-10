# '등을 맞아야 넘어진다' 규칙 검사: → 도미노가 옆 칸 도미노를 칠 때, 그 도미노 방향에 따라 넘어지는지
extends SceneTree

func _init() -> void:
	var names := ["→", "↘", "↓", "↙", "←", "↖", "↑", "↗"]
	var ok := true
	for bdir in 8:
		var cells := []
		for i in 25:
			cells.append({t = "f", push = false})
		var m := {W = 5, H = 5, cells = cells, enemies = [], balls = [], doms = [
			{x = 1, y = 2, dir = 0, p = {k = "n", el = ""}},
			{x = 2, y = 2, dir = bdir, p = {k = "n", el = ""}}]}
		var o := Rules.simulate(m, [0], true, {})
		var fell: bool = m.doms[1].get("fell", false)
		var expect := Rules.dir_diff(0, bdir) <= 1
		print("→ 가 %s 도미노를 침: %s" % [names[bdir], "넘어짐" if fell else "툭 (안 넘어짐)"])
		if fell != expect:
			ok = false
	print("결과: ", "통과" if ok else "실패")
	quit()
