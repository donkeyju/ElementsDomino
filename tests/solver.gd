# 손으로 그린 스테이지를 컴퓨터가 직접 풀어 보는 도구 (시험용)
#  - 도미노를 1개, 2개, 3개 ... 순서로 늘려 가며 가능한 놓는 법을 모두 해 봐서
#    "가장 적은 도미노로 전멸시키는 방법"을 찾아요.
#  - 놓는 자리는 연쇄가 닿는 곳(넘어진 도미노 앞 칸, 구슬·룩이 지나간 칸, 쓰러진 말이 친 칸, 빈 밀기 칸)만 봐요.
#  - 가방에 든 종류(1칸 n, 2칸 big) 개수 안에서만 놓아요.
extends RefCounted

var m: Dictionary
var nodes := 0
var seen := {}
var limit_nodes := 3000000
var have := {}   # 가방: "n", "big", "n:water" 같은 종류 → 개수

func _init(map: Dictionary, hand: Array = []) -> void:
	m = map.duplicate(true)
	m.sol = []
	for h in hand:
		var k: String = h if h is String else (h.k + (":" + h.el if h.get("el", "") != "" else ""))
		have[k] = have.get(k, 0) + 1
	if hand.is_empty():
		have.n = 99

func stand_ok(x: int, y: int, occ: Dictionary) -> bool:
	if x < 0 or y < 0 or x >= m.W or y >= m.H:
		return false
	var k: int = y * m.W + x
	if Rules.NOSTAND.has(m.cells[k].t) or occ.has(k):
		return false
	return true

# 지금 놓인 도미노로 한 번 밀어 보고, [전멸했나, 다음에 놓을 수 있는 자리들, 쓸모없는 배치인가]
func probe(placed: Array) -> Array:
	var mm: Dictionary = m.duplicate(false)
	var doms: Array = m.doms.duplicate(true)
	for p in placed:
		doms.append({x = p.x, y = p.y, dir = p.dir, p = {k = p.get("k", "n"), el = p.get("el", "")}})
	mm.doms = doms
	var starts := []
	for i in doms.size():
		if m.cells[doms[i].y * m.W + doms[i].x].push:
			starts.append(i)
	var s = Rules.Sim.new(mm, {})
	var out: Dictionary = s.run(starts, false)
	nodes += 1
	# 놓은 도미노가 하나라도 안 넘어지면 쓸모없는 배치 (더 볼 필요 없음)
	for i in range(m.doms.size(), doms.size()):
		if not s.fallen.has(i):
			return [false, [], true]
	var win := true
	for v in s.hp:
		if v > 0:
			win = false
	var occ := {}
	for d in doms:
		occ[d.y * m.W + d.x] = true
	for b in m.balls:
		occ[b.y * m.W + b.x] = true
	for i in m.enemies.size():
		occ[m.enemies[i].y * m.W + m.enemies[i].x] = true
	var fr := []   # [x, y, 들어오는 방향(-1이면 아무 방향)]
	for f in out.falls:
		var d: Dictionary = doms[f.d]
		var v: Vector2i = Rules.D8[f.dir]
		var a := Vector2i(d.x, d.y) + v
		if stand_ok(a.x, a.y, occ):
			fr.append([a.x, a.y, f.dir])
		if d.p.k == "big" and not blocks(a, f.t + 1, s):
			var b := a + v
			if stand_ok(b.x, b.y, occ):
				fr.append([b.x, b.y, f.dir])
	for r in out.rolls:
		var path: Array = r.path
		var dv := -1
		for j in range(1, path.size()):
			var a: Dictionary = path[j - 1]
			var b: Dictionary = path[j]
			if float(b.x) != floor(b.x) or float(b.y) != floor(b.y):
				break
			var step := Vector2i(int(b.x) - int(a.x), int(b.y) - int(a.y))
			if step != Vector2i.ZERO:
				dv = Rules.D8.find(Vector2i(signi(step.x), signi(step.y)))
			if stand_ok(int(b.x), int(b.y), occ) and dv >= 0:
				fr.append([int(b.x), int(b.y), dv])
	# 쓰러진 말이 친 칸 (말 모양대로)
	for ef in out.efalls:
		if ef.v == null:
			continue
		var e: Dictionary = m.enemies[ef.e]
		for c in piece_cells(e, ef.v, s, ef.t):
			if stand_ok(c.x, c.y, occ):
				var dv := Vector2i(signi(c.x - e.x), signi(c.y - e.y))
				fr.append([c.x, c.y, Rules.D8.find(dv)])
	# 연쇄가 그은 선의 끝 칸 (물·용암 건너편, 전선, 물에 밀린 적 등)
	for ln in out.lines:
		if ln.k != "go":
			continue
		var bx: int = ln.x2
		var by: int = ln.y2
		if stand_ok(bx, by, occ):
			var dv := Vector2i(signi(ln.x2 - ln.x1), signi(ln.y2 - ln.y1))
			fr.append([bx, by, -1 if m.cells[by * m.W + bx].t == "wire" else Rules.D8.find(dv)])
	# 타는 나무 옆 칸 (불이 번져 침)
	for k in s.burnt:
		for a in Rules.DIRS:
			var c := Vector2i(k % m.W + a.x, k / m.W + a.y)
			if stand_ok(c.x, c.y, occ):
				fr.append([c.x, c.y, Rules.D8.find(a)])
	# 전기가 흐른 전선 칸 (위에 세운 도미노는 어느 방향이든 넘어짐)
	for k in s.zapped:
		if stand_ok(k % m.W, k / m.W, occ):
			fr.append([k % m.W, k / m.W, -1])
	for k in m.cells.size():
		if m.cells[k].push and not occ.has(k):
			fr.append([k % m.W, k / m.W, -1])
	return [win, fr, false]

# 2칸 도미노의 첫 칸이 막는 칸인가 (바위·닫힌 문 등). 열린 문·빈 바닥은 안 막음
func blocks(a: Vector2i, t: float, s) -> bool:
	if a.x < 0 or a.y < 0 or a.x >= m.W or a.y >= m.H:
		return true
	var tt: String = m.cells[a.y * m.W + a.x].t
	if tt == "door":
		return not s.door_open(t)
	return tt in ["rock", "wood", "mir", "water", "lava"]

func piece_cells(e: Dictionary, v: Vector2i, s, t: float) -> Array:
	var p := Vector2i(e.x, e.y)
	var hi := Rules.D8.find(v)
	match e.get("pc", "pawn"):
		"pawn":
			return [p + v]
		"bishop":
			return [p + Rules.D8[(hi + 1) % 8], p + Rules.D8[(hi + 7) % 8]]
		"knight":
			var r := []
			for a in Rules.knight_cells(v):
				if not s.knight_blocked(p, a, t):
					r.append(p + a)
			return r
		"rook":
			# 룩: 빈 칸을 미끄러져 가다 처음 부딪힌 것을 침 → 지나가는 빈 칸 어디에 도미노를 놓아도 맞음
			var r := []
			var c := p
			var T := t
			for j in 20:
				var n := c + v
				if s.wall_at(n.x, n.y, T + 0.3) or s.live_at(n.x, n.y):
					break
				var tt: String = m.cells[n.y * m.W + n.x].t
				if tt == "hole" or Rules.LIQ.has(tt):
					break
				r.append(n)
				c = n
				T += 0.3
			return r
	return []

func key_of(placed: Array) -> String:
	var a := []
	for p in placed:
		a.append("%d,%d,%d%s" % [p.x, p.y, p.dir, Rules.sol_tag(p.get("k", "n"), p.get("el", ""))])
	a.sort()
	return " ".join(a)

func dfs(placed: Array, left: int, used: Dictionary) -> Variant:
	if nodes > limit_nodes:
		return null
	var k := key_of(placed)
	if seen.has(k) and seen[k] >= left:
		return null
	seen[k] = left
	var r := probe(placed)
	if r[0]:
		return placed.duplicate()
	if left == 0 or r[2]:
		return null
	var tried := {}
	for f in r[1]:
		var dirs := range(8) if f[2] < 0 else [f[2], (f[2] + 1) % 8, (f[2] + 7) % 8]
		for d in dirs:
			for kind in have:
				if used.get(kind, 0) >= have[kind]:
					continue
				var kk := "%d,%d,%d,%s" % [f[0], f[1], d, kind]
				if tried.has(kk):
					continue
				tried[kk] = true
				var kp: PackedStringArray = kind.split(":")
				placed.append({x = f[0], y = f[1], dir = d, k = kp[0], el = kp[1] if kp.size() > 1 else ""})
				used[kind] = used.get(kind, 0) + 1
				var res = dfs(placed, left - 1, used)
				used[kind] -= 1
				placed.pop_back()
				if res != null:
					return res
	return null

# 가장 적은 개수의 정답 (없으면 null). max_n 개까지 찾아봄
func solve(max_n: int) -> Variant:
	for n in range(0, max_n + 1):
		seen.clear()
		var r = dfs([], n, {})
		if r != null:
			return r
		if nodes > limit_nodes:
			return null
	return null

# n개 이하로 깨는 풀이가 몇 가지인지 (놓는 칸 묶음 기준, cap 개까지만 셈)
var wins := {}
func count(n: int, cap: int) -> int:
	seen.clear()
	wins.clear()
	cdfs([], n, {}, cap)
	return wins.size()

func cdfs(placed: Array, left: int, used: Dictionary, cap: int) -> void:
	if nodes > limit_nodes or wins.size() >= cap:
		return
	var k := key_of(placed)
	if seen.has(k):
		return
	seen[k] = left
	var r := probe(placed)
	if r[0]:
		var a := []
		for p in placed:
			a.append("%d,%d" % [p.x, p.y])
		a.sort()
		wins[" ".join(a)] = true
		return
	if left == 0 or r[2]:
		return
	var tried := {}
	for f in r[1]:
		var dirs := range(8) if f[2] < 0 else [f[2], (f[2] + 1) % 8, (f[2] + 7) % 8]
		for d in dirs:
			for kind in have:
				if used.get(kind, 0) >= have[kind]:
					continue
				var kk := "%d,%d,%d,%s" % [f[0], f[1], d, kind]
				if tried.has(kk):
					continue
				tried[kk] = true
				var kp: PackedStringArray = kind.split(":")
				placed.append({x = f[0], y = f[1], dir = d, k = kp[0], el = kp[1] if kp.size() > 1 else ""})
				used[kind] = used.get(kind, 0) + 1
				cdfs(placed, left - 1, used, cap)
				used[kind] -= 1
				placed.pop_back()
