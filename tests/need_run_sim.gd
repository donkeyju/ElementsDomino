# 도전 모드 한 판씩 흉내 내기: 정답대로만 둔다고 치고 가방·코인이 곡선을 따라가는지 봄
#  매 판: 필요 개수만큼 쓰고, 처치+2 코인, 판 보상 캡슐(셋 중 도미노가 가장 많은 것)
#  가방이 모자라면 코인 4개로 상점 캡슐을 삼 (1칸 꾸러미 기준 4개)
# 실행: godot --headless --script res://tests/need_run_sim.gd  (RUNS=횟수, TO=마지막 스테이지)
extends SceneTree

func cap_items() -> int:
	# 상점/보상 캡슐 셋 중 가장 도미노가 많은 것 (main.gd roll_cap 확률 그대로)
	var best := 0
	for i in 3:
		var r := randf()
		var n := 0
		if r < 0.2: n = 0          # 부적·회복
		elif r < 0.6: n = 3        # 2칸/갈래 꾸러미
		else: n = 5                # 1칸 꾸러미
		best = maxi(best, n)
	return best

func _init() -> void:
	var RUNS := int(OS.get_environment("RUNS")) if OS.get_environment("RUNS") != "" else 4
	var TO := int(OS.get_environment("TO")) if OS.get_environment("TO") != "" else 36
	var rows := {}
	for run in RUNS:
		var hand := 9
		var coins := 0
		for stage in range(1, TO + 1):
			var slot := (stage - 1) % 9 + 1
			var lap := (stage - 1) / 9
			if hand < 2: hand += 2   # main.gd start_stage 와 같은 지원
			if slot == 9: hand = maxi(hand, 8)
			var h := []
			for i in hand: h.append({k = "n", el = "", id = i})
			var th: String = Rules.STAGES[slot - 1].th
			var te: String = Rules.THE.get(th, "")
			if te != "": h[0].el = te
			var need := Rules.need_for(stage, "x", h, coins, 4)
			var m := Rules.gen(slot, h, {}, lap, need)
			var kills: int = m.enemies.size() if not m.is_empty() else 0
			var buys := 0
			var hb := hand
			while hand < need and coins >= 4:
				coins -= 4
				hand += cap_items()
				buys += 1
			hand -= mini(hand, need)
			coins += kills + 2
			hand += cap_items()
			if not rows.has(stage): rows[stage] = []
			rows[stage].append([need, hb, coins, buys, kills])
	print("스테이지 | 곡선 | 실제 필요 | 판 시작 가방 | 판 끝 코인 | 산 캡슐 | 적 수")
	for st in rows:
		var a: Array = rows[st]
		var s := [0.0, 0.0, 0.0, 0.0, 0.0]
		for r in a:
			for j in 5: s[j] += r[j]
		print("%d | %d | %.1f | %.1f | %.1f | %.1f | %.1f" % [st, Rules.need_curve(st), s[0]/a.size(), s[1]/a.size(), s[2]/a.size(), s[3]/a.size(), s[4]/a.size()])
	quit()
