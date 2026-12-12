# 보스판 만들기 (시험용): 정답 하나뿐인 일반 맵에 보스를 붙여요.
# 정답 연쇄에서 '쓰러져서 빈 칸을 치는' 곳들을 찾아, 거기서 도미노 줄을 뻗어 bhp 갈래가 보스 한 칸에 모이게 함.
# 실행: godot --headless -s tests/bossify.gd -- 씨앗 bhp "맵|..." "정답"
extends SceneTree

const Solver = preload("res://tests/solver.gd")
const D8 := Rules.D8

# 정답 글자에서 가방 만들기 (넷째 칸 b=2칸, w/f/e=속성)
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
	seed(int(a[0]))
	var bhp := int(a[1])          # 보스 체력
	var nhit := int(a[4]) if a.size() > 4 else bhp   # 붙일 갈래 수
	var bweak: String = a[5] if a.size() > 5 else ""  # 보스 약점 속성 (약점으로 맞으면 2)
	var rows: Array = Array(a[2].split("|"))
	var sol: String = a[3]
	var W: int = rows[0].length()
	var H: int = rows.size()
	var L := {map = rows, sol = sol, th = "normal", bhp = bhp, kind = "boss", bweak = bweak}
	var hand := hand_of(sol)
	var m := Rules.parse_level(L, hand)
	var sv = Solver.new(m, hand)
	var given := []
	for s in m.sol[0]:
		given.append({x = s.x, y = s.y, dir = s.dir, k = s.p.k})
	# 정답대로 밀어 보기
	var mm: Dictionary = m.duplicate(true)
	for g in given:
		mm.doms.append({x = g.x, y = g.y, dir = g.dir, p = {k = g.k, el = g.el}})
	var starts := []
	for i in mm.doms.size():
		if m.cells[mm.doms[i].y * W + mm.doms[i].x].push:
			starts.append(i)
	var S = Rules.Sim.new(mm, {})
	var out: Dictionary = S.run(starts, false)
	var busy := {}
	for d in mm.doms:
		busy[d.y * W + d.x] = true
	for e in m.enemies:
		busy[e.y * W + e.x] = true
	for b in m.balls:
		busy[b.y * W + b.x] = true
	for r in out.rolls:
		for p in r.path:
			busy[int(round(p.y)) * W + int(round(p.x))] = true
	var leaves := []
	for f in out.falls:
		var d: Dictionary = mm.doms[f.d]
		var t: Vector2i = Vector2i(d.x, d.y) + D8[f.dir]
		if d.p.k == "big":
			t += D8[f.dir]
		leaves.append([t, f.dir])
	for ef in out.efalls:
		if ef.v == null:
			continue
		var e: Dictionary = m.enemies[ef.e]
		if e.get("pc", "") == "rook":
			for c in sv.piece_cells(e, ef.v, S, ef.t):
				busy[c.y * W + c.x] = true
			continue
		for c in sv.piece_cells(e, ef.v, S, ef.t):
			var dv := Vector2i(signi(c.x - e.x), signi(c.y - e.y))
			leaves.append([c, D8.find(dv)])
	var free := func(c: Vector2i) -> bool:
		return c.x >= 0 and c.y >= 0 and c.x < W and c.y < H and rows[c.y][c.x] == "." and not busy.has(c.y * W + c.x)
	var lv := []
	for l in leaves:
		if free.call(l[0]):
			lv.append(l)
	# 이미 보스가 있으면 그 자리만 (갈래 하나 더 붙이기)
	var fixedB = null
	for y in H:
		for x in W:
			if rows[y][x] == "B":
				fixedB = Vector2i(x, y)
	var cands := []
	for k in W * H:
		var B := Vector2i(k % W, k / W)
		if fixedB != null:
			if B != fixedB:
				continue
		elif not free.call(B):
			continue
		var plans := {}
		for l in lv:
			var t: Vector2i = l[0]
			var v: int = l[1]
			# 룩: 끝 칸에 룩을 두면 맞은 방향으로 미끄러져 보스를 침
			for j in range(2, 12):
				var cc: Vector2i = t + D8[v] * j
				if cc == B:
					var kr: int = t.y * W + t.x
					if not plans.has(kr):
						plans[kr] = [[t, -1]]
					break
				if not free.call(cc):
					break
			# 도미노 줄: 칸마다 방향을 ±1까지 꺾을 수 있음, 최대 5개
			var stack := []
			for f in [v, (v + 1) % 8, (v + 7) % 8]:
				stack.append([[t], f])
			while stack.size() > 0:
				var it = stack.pop_back()
				var path: Array = it[0]
				var f: int = it[1]
				var nx: Vector2i = path[-1] + D8[f]
				var dirs: Array = it[2] if it.size() > 2 else []
				if nx == B:
					var kk: int = t.y * W + t.x
					if not plans.has(kk) or plans[kk].size() > path.size():
						var pl := []
						for i in path.size():
							pl.append([path[i], (dirs + [f])[i]])
						plans[kk] = pl
					continue
				if path.size() >= 5 or not free.call(nx) or nx in path:
					continue
				for g in [f, (f + 1) % 8, (f + 7) % 8]:
					stack.append([path + [nx], g, dirs + [f]])
		var need: int = nhit if fixedB == null else 1
		if plans.size() >= need:
			cands.append([B, plans.values()])
	printerr("leaves=", leaves.size(), " free=", lv.size(), " cands=", cands.size())
	cands.shuffle()
	var tried := 0
	for cd in cands:
		if tried >= 5:
			break
		tried += 1
		var B: Vector2i = cd[0]
		var pls: Array = cd[1]
		pls.shuffle()
		var r2: Array = rows.duplicate()
		var extra := []
		var used := {}
		var n := 0
		var need: int = nhit if fixedB == null else 1
		for pl in pls:
			if n >= need:
				break
			var clash := false
			for st in pl:
				if used.has(st[0]):
					clash = true
			if clash:
				continue
			for st in pl:
				used[st[0]] = true
				if st[1] < 0:
					r2[st[0].y] = r2[st[0].y].substr(0, st[0].x) + "r" + r2[st[0].y].substr(st[0].x + 1)
					var rv: Vector2i = B - st[0]
					var rd := Vector2i(signi(rv.x), signi(rv.y))
					for jj in range(1, 12):
						var c3: Vector2i = st[0] + rd * jj
						if c3 == B:
							break
						used[c3] = true
				else:
					extra.append("%d,%d,%d" % [st[0].x, st[0].y, st[1]])
			n += 1
		if n < need:
			continue
		r2[B.y] = r2[B.y].substr(0, B.x) + "B" + r2[B.y].substr(B.x + 1)
		var sol2: String = (sol + " " + " ".join(extra)).strip_edges()
		var L2 := {map = r2, sol = sol2, th = "normal", bhp = bhp, kind = "boss", bweak = bweak}
		var hand2 := hand_of(sol2)
		var m2 := Rules.parse_level(L2, hand2)
		var sv2 = Solver.new(m2, hand2)
		var g2 := []
		for s in m2.sol[0]:
			g2.append({x = s.x, y = s.y, dir = s.dir, k = s.p.k, el = s.p.el})
		if not sv2.probe(g2)[0]:
			continue
		sv2.limit_nodes = 120000
		var best = sv2.solve(g2.size())
		if best == null:
			continue
		var hk := []
		for x in best:
			hk.append({k = x.k, el = x.get("el", "")})
		var sv3 = Solver.new(m2, hk)
		sv3.limit_nodes = 120000
		var c: int = sv3.count(best.size(), 3)
		print("BOSS bhp=%d min=%d count=%s nodes=%d sol=%s" % [bhp, best.size(), str(c) + ("+" if sv3.nodes > sv3.limit_nodes else ""), sv2.nodes, sv2.key_of(best)])
		print("BMAP " + "|".join(r2))
	quit()
