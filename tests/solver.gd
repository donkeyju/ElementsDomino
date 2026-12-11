# 손으로 그린 스테이지를 컴퓨터가 직접 풀어 보는 도구 (시험용)
#  - 도미노를 1개, 2개, 3개 ... 순서로 늘려 가며 가능한 놓는 법을 모두 해 봐서
#    "가장 적은 도미노로 전멸시키는 방법"을 찾아요.
#  - 놓는 자리는 연쇄가 닿는 곳(넘어진 도미노 앞 칸, 구슬이 굴러간 칸, 빈 밀기 칸)만 봐요.
extends RefCounted

var m: Dictionary
var nodes := 0
var seen := {}
var limit_nodes := 3000000

func _init(map: Dictionary) -> void:
	m = map.duplicate(true)
	m.sol = []

func stand_ok(x: int, y: int, occ: Dictionary) -> bool:
	if x < 0 or y < 0 or x >= m.W or y >= m.H:
		return false
	var k: int = y * m.W + x
	if Rules.NOSTAND.has(m.cells[k].t) or occ.has(k):
		return false
	return true

# 지금 놓인 도미노로 한 번 밀어 보고, [전멸했나, 다음에 놓을 수 있는 자리들]
func probe(placed: Array) -> Array:
	var mm: Dictionary = m.duplicate(false)
	var doms: Array = m.doms.duplicate(true)
	for p in placed:
		doms.append({x = p.x, y = p.y, dir = p.dir, p = {k = "n", el = ""}})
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
		var tx: int = d.x + v.x
		var ty: int = d.y + v.y
		if tx >= 0 and ty >= 0 and tx < m.W and ty < m.H and m.cells[ty * m.W + tx].t == "door" and s.door_open(f.t + 1):
			tx += v.x
			ty += v.y
		if stand_ok(tx, ty, occ):
			fr.append([tx, ty, f.dir])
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
		# 마지막 칸 다음 칸(굴러가다 멈춘 앞)에도 놓아 볼 수 있음
	# 쓰러진 말이 친 칸 (말 모양대로)
	for ef in out.efalls:
		if ef.v == null:
			continue
		var e: Dictionary = m.enemies[ef.e]
		for c in piece_cells(e, ef.v, s, ef.t):
			if stand_ok(c.x, c.y, occ):
				var dv := Vector2i(signi(c.x - e.x), signi(c.y - e.y))
				fr.append([c.x, c.y, Rules.D8.find(dv)])
	for k in m.cells.size():
		if m.cells[k].push and not occ.has(k):
			fr.append([k % m.W, k / m.W, -1])
	return [win, fr, false]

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
		a.append("%d,%d,%d" % [p.x, p.y, p.dir])
	a.sort()
	return " ".join(a)

func dfs(placed: Array, left: int) -> Variant:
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
			var kk := "%d,%d,%d" % [f[0], f[1], d]
			if tried.has(kk):
				continue
			tried[kk] = true
			placed.append({x = f[0], y = f[1], dir = d})
			var res = dfs(placed, left - 1)
			placed.pop_back()
			if res != null:
				return res
	return null

# 가장 적은 개수의 정답 (없으면 null). max_n 개까지 찾아봄
func solve(max_n: int) -> Variant:
	for n in range(0, max_n + 1):
		seen.clear()
		var r = dfs([], n)
		if r != null:
			return r
		if nodes > limit_nodes:
			return null
	return null
