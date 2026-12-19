# 도전 모드 필요 도미노 곡선 검사: 가방 크기가 달라도 정답에 쓰는 도미노 수가 곡선대로 나오는지
# 실행: godot --headless --script res://tests/need_curve_test.gd   (N=판당 횟수, TO=마지막 스테이지)
extends SceneTree

func bag(n: int) -> Array:
	var a := []
	var base := [["n",""],["n",""],["n",""],["n",""],["n","fire"],["n","water"],["n","elec"],["big",""],["split",""]]
	for i in n:
		var p = base[i] if i < 9 else [Rules.pick(["n","n","n","big","split"]), Rules.pick(["","","fire","water","elec"])]
		a.append({k = p[0], el = p[1], id = i})
	return a

func used(m: Dictionary) -> Array:
	var u := 0
	var v := 0
	for t in m.sol:
		for x in t:
			if x.pi < 0: v += 1
			else: u += 1
	return [u, v]

func _init() -> void:
	var N := int(OS.get_environment("N")) if OS.get_environment("N") != "" else 8
	var TO := int(OS.get_environment("TO")) if OS.get_environment("TO") != "" else 27
	var bad := 0
	var FROM := int(OS.get_environment("FROM")) if OS.get_environment("FROM") != "" else 1
	for stage in range(FROM, TO + 1):
		var slot := (stage - 1) % 9 + 1
		var lap := (stage - 1) / 9
		var th: String = Rules.STAGES[slot - 1].th
		var te: String = Rules.THE.get(th, "")
		var line := "STAGE %2d 곡선 %2d |" % [stage, Rules.need_curve(stage)]
		for case in [[6, 0], [6, 12], [20, 0]]:   # [가방 수, 코인]
			var sum := 0.0
			var vs := 0
			var miss := 0
			var t0 := Time.get_ticks_msec()
			for i in N:
				var h := bag(case[0])
				if te != "" and not h.any(func(p): return p.el == te): h.append({k="n", el=te, id=999})
				if th == "normal":
					var nb := h.filter(func(p): return p.k == "n" and p.el == "").size()
					for j in maxi(0, 4 - nb): h.append({k="n", el="", id=900+j})
				if slot == 9: while h.size() < 8: h.append({k="n", el="", id=500+h.size()})
				var need := Rules.need_for(stage, th, h, case[1], 4)
				var m := Rules.gen(slot, h, {}, lap, need)
				if m.is_empty() or not m.has("need"):
					miss += 1
					continue
				var u := used(m)
				sum += u[0] + u[1]
				vs += u[1]
				if u[0] + u[1] != need: miss += 1
			var ms := (Time.get_ticks_msec() - t0) / N
			bad += miss
			line += "  가방%d·코인%d → %.1f개(살 것 %d) 못맞춤%d %dms |" % [case[0], case[1], sum / maxf(1, N - miss), vs, miss, ms]
		print(line)
	print("못 맞춘 판 합계 ", bad)
	quit()
