# 퍼즐 맵 캐기 (시험용 도구): 정답 연쇄를 먼저 무작위로 깔고 → 맵으로 만들고 → 컴퓨터가 풀어서
# 최소 도미노 수를 구해요. 적이 많고 도미노가 적고, 풀이를 찾기 어려운(탐색 횟수가 큰) 맵을 골라 씀.
# 실행: godot --headless -s tests/mine.gd -- 씨앗시작 개수 W H 말종류(pbnr) 구슬(0/1) 문(0/1) 최대도미노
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
	var p := Vector2i(randi() % W, randi() % H)
	take(p)
	cells[key(p)].push = true
	var d := randi() % 8
	sol.append({x = p.x, y = p.y, dir = d, k = "n"})
	var q := [[p + D8[d], d]]
	var guard := 0
	var n_en_target := 3 + randi() % 5
	while q.size() > 0:
		guard += 1
		if guard > 60:
			return false
		var a = q.pop_front()
		var c: Vector2i = a[0]
		var v: int = a[1]
		var vv: Vector2i = D8[v]
		if not isfree(c):
			return false
		var r := randf()
		var dom_ok := sol.size() < dmax
		var want_more := ens.size() + q.size() < n_en_target
		# 문: 버튼이 이미 있으면 2칸 도미노로 열린 문을 넘기
		if use_door and sw_done and not door_done and dom_ok and r < 0.35:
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
			take(c)
			sol.append({x = c.x, y = c.y, dir = f, k = "n"})
			q.append([c + D8[f], f])
			continue
		r = randf()
		if use_door and not sw_done and r < 0.25 and q.size() > 0:
			# 버튼: 이 갈래는 버튼을 치고 끝 (다른 갈래가 문을 넘음)
			cells[key(c)].t = "sw"
			take(c)
			sw_done = true
			continue
		if use_ball and balls.size() < 2 and r < 0.45:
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
				if use_door and not sw_done and randf() < 0.5:
					cells[key(c + vv * (1 + randi() % L))].t = "sw"
					sw_done = true
				q.append([c + vv * (L + 1), v])
				continue
		if not want_more:
			# 끝: 폰 하나 (앞 칸은 비워 둠)
			add_enemy(c, "pawn")
			if isfree(c + vv):
				take(c + vv)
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
					return false
				add_enemy(c, "rook")
				for j in range(1, L + 1):
					take(c + vv * j)
				q.append([c + vv * (L + 1), v])
	if use_door and not door_done:
		return false
	if use_ball and balls.is_empty():
		return false
	if ens.size() < 3:
		return false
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
		g[e.y * W + e.x] = {pawn = "p", bishop = "b", knight = "n", rook = "r"}[e.pc]
	var out := []
	for y in H:
		out.append("".join(g.slice(y * W, (y + 1) * W)))
	return out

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
	for sd in range(s0, s0 + cnt):
		seed(sd)
		if not build():
			continue
		var m := map_dict()
		var hand := []
		for x in sol:
			hand.append(x.k)
		var sv = Solver.new(m, hand)
		if not sv.probe(sol)[0]:
			continue
		sv.limit_nodes = 150000
		var best = sv.solve(sol.size())
		if best == null:
			continue
		var used_ball := false
		print("FOUND seed=%d W=%d H=%d en=%d dom=%d min=%d nodes=%d sol=%s" % [sd, W, H, ens.size(), sol.size(), best.size(), sv.nodes, sv.key_of(best)])
		print("MAP " + "|".join(rows()))
	quit()
