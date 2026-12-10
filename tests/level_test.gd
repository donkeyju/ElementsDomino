# 스테이지 모드 맵 12개를 만들어 보고, 정답으로 전멸하는지와 반사벽·문이 들어갔는지 확인
extends SceneTree

func _init() -> void:
	var bad := 0
	for i in Rules.LEVELS.size():
		var t0 := Time.get_ticks_msec()
		var m := Rules.gen_level(i)
		var ms := Time.get_ticks_msec() - t0
		if m.is_empty():
			print("%2d %s: 실패 (%dms)" % [i + 1, Rules.LEVELS[i].n, ms])
			bad += 1
			continue
		var cnt := {}
		for c in m.cells:
			cnt[c.t] = cnt.get(c.t, 0) + 1
		var par := 0
		for t in m.sol:
			par += t.size()
		# 정답대로 놓고 밀어 보기
		var mm: Dictionary = m.duplicate(true)
		var starts := []
		for t in mm.sol:
			for s in t:
				if mm.cells[s.y * mm.W + s.x].push:
					starts.append(mm.doms.size())
				mm.doms.append({x = s.x, y = s.y, dir = s.dir, p = s.p})
		Rules.simulate(mm, starts, true, {})
		var alive: int = mm.enemies.filter(func(e): return not e.get("dead", false)).size()
		if alive > 0:
			bad += 1
		print("%2d %s: %dms 적%d 남음%d 정답%d개 반사벽%d 문%d 스위치%d 눌림%s" % [i + 1, Rules.LEVELS[i].n, ms, m.enemies.size(), alive, par, cnt.get("mir", 0), cnt.get("door", 0), cnt.get("sw", 0), str(mm.get("press_t", -1))])
		# 같은 번호면 같은 맵인지
		var m2 := Rules.gen_level(i)
		if str(m2.cells) != str(m.cells):
			print("   같은 맵이 아님!")
			bad += 1
	print("레벨 결과: 문제 %d" % bad)
	quit()
