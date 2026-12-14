# 맵 생성 검사: 스테이지마다 여러 번 만들어 보고 못 깨는 판(실패)이 있는지 셉니다.
# 실행: godot --headless --script res://tests/gen_test.gd
extends SceneTree

func start_bag() -> Array:
	var a := []
	var id := 0
	for p in [["n",""],["n",""],["n",""],["n",""],["n","fire"],["n","water"],["n","elec"],["big",""],["split",""]]:
		a.append({k = p[0], el = p[1], id = id}); id += 1
	return a

func _init() -> void:
	var n := int(OS.get_environment("N")) if OS.get_environment("N") != "" else 30
	var total_fail := 0
	# LAP=1 처럼 주면 도전 모드 끝없는 바퀴(2바퀴째부터)의 판을 검사
	var lap := int(OS.get_environment("LAP")) if OS.get_environment("LAP") != "" else 0
	for st in range(1, 10):
		var fail := 0
		var t0 := Time.get_ticks_msec()
		var worst := 0
		var ens := 0
		var bhp := 0
		var bosses := 0
		for i in n:
			var hand := start_bag()
			# 뒤 스테이지는 가방이 커진 상태를 흉내 냄
			for j in (st - 1 + lap * 6):
				hand.append({k = Rules.pick(["n","n","big","split"]), el = Rules.pick(["","fire","water","elec"]), id = 100 + j})
			var th: String = Rules.STAGES[st-1].th
			var te: String = Rules.THE.get(th, "")
			if te != "" and not hand.any(func(p): return p.el == te):
				hand.append({k = "n", el = te, id = 999})
			if st == 9:
				while hand.size() < 8: hand.append({k = "n", el = "", id = 500 + hand.size()})
			var t1 := Time.get_ticks_msec()
			var m := Rules.gen(st, hand, {}, lap)
			worst = maxi(worst, Time.get_ticks_msec() - t1)
			if m.is_empty():
				fail += 1
				continue
			ens += m.enemies.size()
			for e in m.enemies:
				if e.type == "boss":
					bhp += e.hp
					bosses += 1
			# 정답대로 밀어서 전멸하는지 확인
			var doms: Array = m.doms.duplicate(true)
			for turn in m.sol:
				for s in turn:
					doms.append({x = s.x, y = s.y, dir = s.dir, p = s.p})
			var mm := {W = m.W, H = m.H, cells = m.cells, enemies = m.enemies.duplicate(true), doms = doms, balls = m.balls.duplicate(true)}
			var starts := []
			for k in doms.size():
				if mm.cells[doms[k].y * m.W + doms[k].x].push: starts.append(k)
			Rules.simulate(mm, starts, true, {})
			if mm.enemies.any(func(e): return not e.get("dead", false)):
				fail += 1
		total_fail += fail
		print("스테이지 %d (%s): %d판 중 실패 %d, 평균 %d ms, 최악 %d ms, 적 평균 %.1f, 보스 %d판 체력 평균 %.1f" % [st, Rules.STAGES[st-1].th, n, fail, (Time.get_ticks_msec() - t0) / n, worst, ens / float(n), bosses, bhp / maxf(1.0, bosses)])
	print("전체 실패: ", total_fail)
	quit()
