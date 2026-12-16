# 회색 도미노(Y자·1칸) 검사: 맞아도 놓인 방향이 바뀌지 않고, 넘어지면 두 갈래 칸을 침
# 실행: godot --headless --script res://tests/gray_y_test.gd
extends SceneTree

func _init() -> void:
	var bad := 0
	for kind in ["split", "n"]:
		for ydir in 8:
			for hit in 8:
				# 7x7 판 가운데(3,3)에 회색 Y자, 맞히는 도미노는 hit 방향 뒤쪽 칸에서 hit 방향으로
				var m := {W = 7, H = 7, cells = [], enemies = [], balls = [], doms = []}
				for k in 49:
					m.cells.append({t = "f", push = false})
				var hv: Vector2i = Rules.D8[hit]
				var sx := 3 - hv.x
				var sy := 3 - hv.y
				m.cells[sy * 7 + sx].push = true
				m.doms.append({x = sx, y = sy, dir = hit, p = {k = "n", el = ""}})
				m.doms.append({x = 3, y = 3, dir = ydir, p = {k = kind, el = "", fixed = true}, fixed = true})
				# 갈래 두 칸에 적
				for side in ([1, 7] if kind == "split" else [0]):
					var t: Vector2i = Vector2i(3, 3) + Rules.D8[(ydir + side) % 8]
					m.enemies.append({x = t.x, y = t.y, type = "slime", hp = 1, imm = "", weak = ""})
				Rules.simulate(m, [0], true, {})
				var y: Dictionary = m.doms[1]
				var dead: int = m.enemies.filter(func(e): return e.get("dead", false)).size()
				if y.dir != ydir or y.has("dir0"):
					bad += 1
					print("방향 바뀜: Y %d, 맞은 방향 %d → %d" % [ydir, hit, y.dir])
				elif y.get("fell", false) != (Rules.dir_diff(hit, ydir) <= 1):
					bad += 1
					print("등 맞기 규칙 어긋남: %s %d, 맞은 방향 %d" % [kind, ydir, hit])
				elif y.get("fell", false) and dead != (2 if kind == "split" else 1):
					bad += 1
					print("갈래 칸 못 침: Y %d, 맞은 방향 %d, 처치 %d" % [ydir, hit, dead])
	print("회색 도미노 검사 실패: ", bad)
	quit()
