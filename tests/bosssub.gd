# 보스판 만들기 2 (시험용): 정답 연쇄에서 '테마 속성으로 맞아 쓰러지는 말' 하나를 보스로 바꿔요.
#  보스는 약점(테마 속성)으로 맞으면 2, 아니면 1 피해. 바꾼 뒤에도 정답대로 전멸하고, 정답이 하나뿐이면 출력.
# 실행: godot --headless -s tests/bosssub.gd -- 체력 약점속성 "맵|..." "정답"
extends SceneTree

const Solver = preload("res://tests/solver.gd")

func hand_of(sol: String) -> Array:
	var h := []
	for part in sol.split(" "):
		var a := part.split(",")
		var tag: String = a[3] if a.size() > 3 else ""
		var el := ""
		for e2 in Rules.EL_TAG:
			if tag.contains(Rules.EL_TAG[e2]):
				el = e2
		h.append({k = "big" if tag.contains("b") else "n", el = el})
	return h

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var hp := int(a[0])
	var te: String = a[1]
	var rows: Array = Array(a[2].split("|"))
	var sol: String = a[3]
	var hand := hand_of(sol)
	var und: String = a[4] if a.size() > 4 else ""
	var elm := {}
	if a.size() > 5:
		for part in a[5].split(" ", false):
			var q := part.split(",")
			elm["%s,%s" % [q[0], q[1]]] = q[2]
	var L := {map = rows, sol = sol, th = "normal", under = und, elements = elm}
	var m := Rules.parse_level(L, hand)
	var mm: Dictionary = m.duplicate(true)
	for s in m.sol[0]:
		mm.doms.append({x = s.x, y = s.y, dir = s.dir, p = {k = s.p.k, el = s.p.el}})
	var st := []
	for i in mm.doms.size():
		if m.cells[mm.doms[i].y * m.W + mm.doms[i].x].push:
			st.append(i)
	var S = Rules.Sim.new(mm, {})
	var out: Dictionary = S.run(st, false)
	var cands := []
	for h in out.hits:
		if h.el == te and not cands.has(h.e):
			cands.append(h.e)
	cands.shuffle()
	var done := 0
	for e in cands:
		if done >= 4:
			break
		var en: Dictionary = m.enemies[e]
		var r2: Array = rows.duplicate()
		r2[en.y] = r2[en.y].substr(0, en.x) + "B" + r2[en.y].substr(en.x + 1)
		var elm2: Dictionary = elm.duplicate()
		elm2.erase("%d,%d" % [en.x, en.y])
		var L2 := {map = r2, sol = sol, th = "normal", bhp = hp, bweak = te, kind = "boss", under = und, elements = elm2}
		var m2 := Rules.parse_level(L2, hand)
		var sv = Solver.new(m2, hand)
		var g := []
		for s in m2.sol[0]:
			g.append({x = s.x, y = s.y, dir = s.dir, k = s.p.k, el = s.p.el})
		if not sv.probe(g)[0]:
			continue
		done += 1
		sv.limit_nodes = 150000
		var best = sv.solve(g.size())
		if best == null:
			continue
		var hk := []
		for x in best:
			hk.append({k = x.k, el = x.get("el", "")})
		var sv3 = Solver.new(m2, hk)
		sv3.limit_nodes = 150000
		var c: int = sv3.count(best.size(), 2)
		if c != 1 or sv3.nodes > sv3.limit_nodes:
			continue
		print("BOSS hp=%d min=%d count=%d nodes=%d sol=%s" % [hp, best.size(), c, sv.nodes, sv.key_of(best)])
		print("BMAP " + "|".join(r2))
		print("BUNDER " + und)
		var es := []
		for k2 in elm2:
			es.append("%s,%s" % [k2, elm2[k2]])
		print("BELEM " + " ".join(es))
		break
	quit()
