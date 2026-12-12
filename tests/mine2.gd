# 퍼즐 맵 캐기 (시험용 도구): 정답 연쇄를 먼저 무작위로 깔고 → 맵으로 만들고 → 컴퓨터가 풀어서
# 최소 도미노 수를 구해요. 적이 많고 도미노가 적고, 풀이를 찾기 어려운(탐색 횟수가 큰) 맵을 골라 씀.
# 실행: godot --headless -s tests/mine2.gd -- 씨앗시작 개수 W H 말종류(pbnr) 구슬(0/1) 문(0/1) 최대도미노 보스체력 2칸구멍(0/1) 최소적
# mine.gd 보다 어렵게: 정답이 하나뿐인지 세고, 바위·구멍·가짜 밀기칸·가짜 구슬을 더해 다른 풀이를 막아요.
extends SceneTree

const Solver = preload("res://tests/solver.gd")
const D8 := Rules.D8

var W := 10
var H := 7
var cells := []
var res := {}       # 쓰인 칸
var norock := {}    # 바위를 두면 안 되는 칸 (나이트 길)
var ens := []
var balls := []
var sol := []
var push_n := 0
var sw_done := false
var door_done := false
var pcs := "pb"
var use_ball := false
var use_door := false
var dmax := 6
var pdom := 0.45
var bhp := 0
var boss := Vector2i(-1, -1)
var boss_hits := 0
var use_hole := false
var sd_dbg := 0
var min_en := 5
var bpost := true
var leaves := []
var lv_hist := [0,0,0,0,0,0]
var HARD := 0
var CL := 80000
var fail := [0,0,0,0,0,0,0,0]

func key(c: Vector2i) -> int:
	return c.y * W + c.x

func inb(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < W and c.y < H

func isfree(c: Vector2i) -> bool:
	return inb(c) and not res.has(key(c))

func take(c: Vector2i) -> void:
	res[key(c)] = true

func add_enemy(c: Vector2i, pc: String) -> void:
	var ty: String = {pawn = "slime", bishop = "drop", knight = "iron", rook = "ice"}[pc]
	ens.append({x = c.x, y = c.y, type = ty, pc = pc, hp = 1, max = 1, imm = "", weak = ""})
	take(c)

func build() -> bool:
	cells = []
	res = {}
	norock = {}
	ens = []
	balls = []
	sol = []
	sw_done = false
	door_done = false
	for i in W * H:
		cells.append({t = "f", push = false})
	boss_hits = 0
	leaves = []
	if bhp > 0 and not bpost:
		boss = Vector2i(W / 2 - 1 + randi() % 3, H / 2 - 1 + randi() % 3)
		take(boss)
	var p := Vector2i(randi() % W, randi() % H)
	if not isfree(p):
		fail[1] += 1; return false
	take(p)
	cells[key(p)].push = true
	var d := randi() % 8
	for _t in 8:
		if isfree(p + D8[d]) and isfree(p + D8[d] * 2):
			break
		d = randi() % 8
	sol.append({x = p.x, y = p.y, dir = d, k = "n"})
	var q := [[p + D8[d], d]]
	var guard := 0
	var n_en_target := min_en + randi() % 4
	while q.size() > 0:
		guard += 1
		if guard > 60:
			fail[2] += 1; return false
		var a = q.pop_front()
		var c: Vector2i = a[0]
		var v: int = a[1]
		var vv: Vector2i = D8[v]
		if not isfree(c):
			continue
		var r := randf()
		var dom_ok := sol.size() < dmax
		var want_more := ens.size() + q.size() < n_en_target
		# 보스 겨냥: 이 칸에서 곧게 가면 보스에 닿으면 도미노 줄이나 룩으로 침
		if bhp > 0 and not bpost and boss_hits < bhp and randf() < 0.95:
			var aimed := false
			for f in [v, (v + 1) % 8, (v + 7) % 8]:
				var kk := -1
				for j in range(1, 8):
					if c + D8[f] * j == boss:
						kk = j
						break
				if kk < 0:
					continue
				var okk := true
				for j in range(0, kk):
					if not isfree(c + D8[f] * j):
						okk = false
				if not okk:
					continue
				if kk >= 3 and randf() < 0.5:
					add_enemy(c, "rook")
					for j in range(1, kk):
						take(c + D8[f] * j)
				else:
					if sol.size() + kk > dmax:
						continue
					for j in range(0, kk):
						var cj: Vector2i = c + D8[f] * j
						take(cj)
						sol.append({x = cj.x, y = cj.y, dir = f, k = "n"})
				boss_hits += 1
				aimed = true
				break
			if aimed:
				continue
		# 2칸 도미노로 구멍 넘기
		if use_hole and dom_ok and randf() < 0.15:
			var hc: Vector2i = c + vv
			if isfree(hc) and isfree(hc + vv):
				take(c)
				sol.append({x = c.x, y = c.y, dir = v, k = "big"})
				cells[key(hc)].t = "hole"
				take(hc)
				q.append([hc + vv, v])
				continue
		if use_door and not sw_done and randf() < 0.35 and q.size() > 0:
			# 버튼: 이 갈래는 버튼을 치고 끝 (다른 갈래가 문을 넘음)
			cells[key(c)].t = "sw"
			take(c)
			sw_done = true
			continue
		# 문: 버튼이 이미 있으면 2칸 도미노로 열린 문을 넘기
		if use_door and sw_done and not door_done and dom_ok and randf() < 0.9:
			var f: int = v if v % 2 == 0 else (v + (1 if randf() < 0.5 else 7)) % 8
			var dc: Vector2i = c + D8[f]
			if isfree(dc) and isfree(dc + D8[f]):
				take(c)
				sol.append({x = c.x, y = c.y, dir = f, k = "big"})
				cells[key(dc)].t = "door"
				take(dc)
				door_done = true
				q.append([dc + D8[f], f])
				continue
		r = randf()
		if dom_ok and r < pdom:
			var f: int = (v + [0, 1, 7][randi() % 3]) % 8
			for _t in 4:
				if isfree(c + D8[f]) and isfree(c + D8[f] * 2):
					break
				f = (v + [0, 1, 7][randi() % 3]) % 8
			if bhp > 0 and not bpost and boss_hits < bhp and randf() < 0.6:
				var bd := 999
				for ff in [v, (v + 1) % 8, (v + 7) % 8]:
					var nc: Vector2i = c + D8[ff]
					var dd := maxi(absi(nc.x - boss.x), absi(nc.y - boss.y))
					if isfree(nc) and dd < bd and dd >= 1:
						bd = dd
						f = ff
			take(c)
			sol.append({x = c.x, y = c.y, dir = f, k = "n"})
			q.append([c + D8[f], f])
			continue
		r = randf()
		if use_ball and balls.size() < 2 and r < (0.7 if use_door and not sw_done else 0.4):
			var L := 2 + randi() % 4
			var ok := true
			for j in range(1, L + 1):
				if not isfree(c + vv * j):
					ok = false
			if ok:
				balls.append({x = c.x, y = c.y})
				take(c)
				for j in range(1, L + 1):
					take(c + vv * j)
				if use_door and not sw_done and randf() < 0.85:
					cells[key(c + vv * (1 + randi() % L))].t = "sw"
					sw_done = true
				q.append([c + vv * (L + 1), v])
				continue
		if not want_more:
			# 끝: 폰 하나 (앞 칸은 비워 둠)
			add_enemy(c, "pawn")
			if isfree(c + vv):
				take(c + vv)
				leaves.append([c + vv, v])
			continue
		var pc: String = {p = "pawn", b = "bishop", n = "knight", r = "rook"}[pcs[randi() % pcs.length()]]
		match pc:
			"pawn":
				add_enemy(c, "pawn")
				q.append([c + vv, v])
			"bishop":
				add_enemy(c, "bishop")
				for dd in [1, 7]:
					var nv: int = (v + dd) % 8
					q.append([c + D8[nv], nv])
			"knight":
				add_enemy(c, "knight")
				for o in Rules.knight_cells(vv):
					var step := Vector2i(signi(o.x), 0) if absi(o.x) == 2 else Vector2i(0, signi(o.y))
					for j in [1, 2]:
						norock[key(c + step * j)] = true
					var t2: Vector2i = c + o
					if inb(t2):
						q.append([t2, D8.find(Vector2i(signi(o.x), signi(o.y)))])
			"rook":
				var L := 1 + randi() % 4
				var ok := true
				for j in range(1, L + 1):
					if not isfree(c + vv * j):
						ok = false
				if not ok:
					add_enemy(c, "pawn")
					continue
				add_enemy(c, "rook")
				for j in range(1, L + 1):
					take(c + vv * j)
				if use_door and not sw_done and randf() < 0.7:
					cells[key(c + vv * (1 + randi() % L))].t = "sw"
					sw_done = true
				q.append([c + vv * (L + 1), v])
	if use_door and not door_done and bhp == 0:
		fail[3] += 1; fail[7] += int(sw_done); return false
	if use_ball and balls.is_empty() and bhp == 0:
		fail[4] += 1; return false
	if ens.size() < min_en:
		fail[5] += 1; return false
	if bhp > 0 and bpost and not attach_boss():
		fail[7] += 1
		return false
	if bhp > 0:
		if boss_hits < bhp:
			fail[6] += 1; return false
		ens.append({x = boss.x, y = boss.y, type = "boss", imm = "", weak = "", hp = bhp, max = bhp, kind = "boss"})
	# 바위·구멍 깔기 (정답 길은 피함)
	var fr := []
	for k in W * H:
		if not res.has(k) and not norock.has(k):
			fr.append(k)
	fr.shuffle()
	var nr := int(fr.size() * randf_range(0.08, 0.2))
	for j in nr:
		cells[fr[j]].t = "rock" if randf() < 0.6 else "hole"
	return true

# 보스 붙이기: 끝 폰들이 치는 칸에서 곧은 도미노 줄(또는 룩)을 뻗어 한 칸(보스)에 bhp 갈래가 모이게 함
func attach_boss() -> bool:
	lv_hist[mini(leaves.size(), 5)] += 1
	if leaves.size() < bhp:
		return false
	var best = null
	var bestscore := -1
	for k in W * H:
		var B := Vector2i(k % W, k / W)
		if not isfree(B):
			continue
		var plans := []
		for li in leaves.size():
			var t: Vector2i = leaves[li][0]
			var v: int = leaves[li][1]
			var bp = null
			for f in [v, (v + 1) % 8, (v + 7) % 8]:
				for j in range(1, 6):
					if t + D8[f] * j != B:
						continue
					var ok := true
					for i in range(1, j):
						if not isfree(t + D8[f] * i):
							ok = false
					if ok and (bp == null or j < bp[1]):
						bp = [f, j]
			if bp != null:
				plans.append([li, bp[0], bp[1]])
		if plans.size() >= bhp:
			plans.shuffle()
			var sc := plans.size() * 10 + randi() % 10
			if sc > bestscore:
				bestscore = sc
				best = [B, plans]
	if best == null:
		return false
	var B: Vector2i = best[0]
	take(B)
	var n := 0
	for pl in best[1]:
		if n >= bhp:
			break
		var t: Vector2i = leaves[pl[0]][0]
		var v: int = leaves[pl[0]][1]
		var f: int = pl[1]
		var j: int = pl[2]
		var ok := true
		for i in range(1, j):
			if not isfree(t + D8[f] * i):
				ok = false
		if not ok:
			continue
		if f == v and j >= 3 and randf() < 0.5:
			# 룩이 미끄러져 보스를 침
			ens.append({x = t.x, y = t.y, type = "ice", pc = "rook", hp = 1, max = 1, imm = "", weak = ""})
		elif f == v and j == 1 and randf() < 0.5:
			ens.append({x = t.x, y = t.y, type = "slime", pc = "pawn", hp = 1, max = 1, imm = "", weak = ""})
		else:
			for i in range(0, j):
				var cj: Vector2i = t + D8[f] * i
				sol.append({x = cj.x, y = cj.y, dir = f, k = "n"})
		for i in range(1, j):
			take(t + D8[f] * i)
		n += 1
	boss = B
	boss_hits = n
	return n >= bhp

func map_dict() -> Dictionary:
	return {W = W, H = H, cells = cells.duplicate(true), enemies = ens.duplicate(true), balls = balls.duplicate(true), doms = [], theme = "normal"}

func rows() -> Array:
	var g := []
	for k in W * H:
		var c: Dictionary = cells[k]
		g.append("P" if c.push else {f = ".", rock = "#", hole = "o", sw = "s", door = "D"}.get(c.t, "?"))
	for b in balls:
		g[b.y * W + b.x] = "O"
	for e in ens:
		g[e.y * W + e.x] = "B" if e.type == "boss" else {pawn = "p", bishop = "b", knight = "n", rook = "r"}[e.pc]
	var out := []
	for y in H:
		out.append("".join(g.slice(y * W, (y + 1) * W)))
	return out

func solve_count(m: Dictionary, hand: Array, n: int, lim: int) -> Array:
	var sv = Solver.new(m, hand)
	sv.limit_nodes = lim
	var c: int = sv.count(n, 2)
	return [c, sv.nodes, sv.nodes > lim]

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var s0 := int(a[0])
	var cnt := int(a[1])
	W = int(a[2])
	H = int(a[3])
	pcs = a[4]
	use_ball = a[5] == "1"
	use_door = a[6] == "1"
	dmax = int(a[7])
	bhp = int(a[8])
	use_hole = a[9] == "1"
	min_en = int(a[10])
	var stat := [0, 0, 0]
	for sd in range(s0, s0 + cnt):
		seed(sd)
		if not build():
			continue
		stat[0] += 1
		var m := map_dict()
		var hand := []
		for x in sol:
			hand.append(x.k)
		var sv = Solver.new(m, hand)
		if not sv.probe(sol)[0]:
			continue
		sv.limit_nodes = 200000
		var best = sv.solve(sol.size())
		if best == null:
			continue
		stat[1] += 1
		printerr("solved seed=%d min=%d en=%d nodes=%d" % [sd, best.size(), ens.size(), sv.nodes])
		var mn: int = best.size()
		if mn < 5:
			continue
		# 쓰는 종류만 가방에 (최소 풀이 기준)
		hand = []
		for x in best:
			hand.append(x.k)
		var cr := solve_count(m, hand, mn, CL)
		if cr[2]:
			stat[2] += 1
			continue
		var count: int = cr[0]
		printerr("count seed=%d c=%d nodes=%d t=%d" % [sd, count, cr[1], Time.get_ticks_msec()])
		if count > 1 and mn < 7:
			continue
		# 다듬기: 바위·구멍·가짜 밀기칸·가짜 구슬을 하나씩 더해 보고, 정답은 그대로 + 풀이 수가 늘지 않으면 남김
		var tries := 0
		while tries < HARD:
			tries += 1
			var k := randi() % (W * H)
			var x := k % W
			var y := k / W
			var c: Dictionary = cells[k]
			if c.t != "f" or c.push:
				continue
			var occ := false
			for e in ens:
				if e.x == x and e.y == y: occ = true
			for b in balls:
				if b.x == x and b.y == y: occ = true
			for s in best:
				if s.x == x and s.y == y: occ = true
			if occ:
				continue
			var r := randf()
			var undo: Callable
			if r < 0.35:
				c.t = "rock"
				undo = func(): c.t = "f"
			elif r < 0.6:
				c.t = "hole"
				undo = func(): c.t = "f"
			elif r < 0.8:
				c.push = true
				undo = func(): c.push = false
			elif balls.size() < 3:
				balls.append({x = x, y = y})
				undo = func(): balls.pop_back()
			else:
				continue
			var m2 := map_dict()
			var sv2 = Solver.new(m2, hand)
			if not sv2.probe(best)[0]:
				undo.call()
				continue
			var cr2 := solve_count(m2, hand, mn - 1, CL)
			if cr2[2] or cr2[0] > 0:
				undo.call()
				continue
			cr2 = solve_count(m2, hand, mn, CL)
			if cr2[2] or cr2[0] > count or (cr2[0] == count and r < 0.6 and randf() < 0.5):
				undo.call()
				continue
			count = cr2[0]
		var m3 := map_dict()
		var sv3 = Solver.new(m3, hand)
		sv3.limit_nodes = 400000
		var b3 = sv3.solve(mn)
		if b3 == null:
			continue
		var cr3 := solve_count(m3, hand, mn, CL)
		var nbig := hand.count("big")
		print("FOUND seed=%d W=%d H=%d en=%d min=%d big=%d count=%s nodes=%d sol=%s" % [sd, W, H, ens.size(), mn, nbig, str(cr3[0]) + ("+" if cr3[2] else ""), sv3.nodes, sv3.key_of(b3)])
		print("MAP " + "|".join(rows()))
	print("STAT built=%d solved=%d countlimit=%d" % stat, " fail=", fail, " lv=", lv_hist)
	quit()
