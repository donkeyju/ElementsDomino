# 손으로 그린 스테이지: 적힌 정답으로 전멸하는지, 더 적은 도미노로 깨지는지 컴퓨터가 풀어 봄
# 실행: godot --headless -s tests/stage_solve.gd -- [판 번호...]
extends SceneTree

const Solver = preload("res://tests/solver.gd")

func _init() -> void:
	var only := []
	for a in OS.get_cmdline_user_args():
		only.append(int(a))
	var bad := 0
	for i in Rules.LEVELS.size():
		var L: Dictionary = Rules.LEVELS[i]
		if not L.has("map") or (only.size() > 0 and not (i + 1) in only):
			continue
		var m := Rules.gen_level(i)
		var hand_n: int = L.hand.size()
		var sv = Solver.new(m, L.hand)
		var given := []
		for s in m.sol[0]:
			given.append({x = s.x, y = s.y, dir = s.dir, k = s.p.k, el = s.p.el})
		var ok_given: bool = given.size() > 0 and sv.probe(given)[0]
		var t0 := Time.get_ticks_msec()
		# 적힌 정답보다 적은 개수로 깨지는지만 찾아봄 (큰 판은 찾는 횟수에 한도)
		sv.limit_nodes = 400000 if given.size() > 10 else 3000000
		var best = sv.solve(given.size() - 1 if given.size() > 0 else hand_n)
		if best == null and sv.nodes <= sv.limit_nodes and given.size() > 0:
			best = given
		var ms := Time.get_ticks_msec() - t0
		var bs: String = "한도까지 더 짧은 정답 없음" if best == null else "%d개: %s" % [best.size(), sv.key_of(best)]
		print("%2d %s %dx%d 가방%d 적은정답%d(%s) | 컴퓨터 최소 %s | %d번 %dms%s" % [i + 1, L.n, m.W, m.H, hand_n, given.size(), "OK" if ok_given else "실패", bs, sv.nodes, ms, " (탐색 한도)" if sv.nodes > sv.limit_nodes else ""])
		if not ok_given or (best != null and best.size() < given.size()):
			bad += 1
	print("결과: 문제 %d" % bad)
	quit()
