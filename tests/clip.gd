# 가이드용 짧은 장면 찍기: 작은 맵을 만들어 정답대로 놓고 밀어요.
# 실행: godot --write-movie /tmp/c.avi --fixed-fps 30 -- --clip=fire
# 맵 글자는 Rules.parse_level 과 같고, 지형은 ter 줄에 따로:  w 물  l 연잎  ~ 전선  u 물웅덩이  t 나무더미  v 용암
# foes 로 말의 종류를 바꿀 수 있어요 (x,y 순서로 적힌 말 차례대로)
extends Node

const CLIPS := {
	fire = {map = ["P......", "....p..", "......."], ter = ["...ttt.", ".......", "......."], hand = ["n:fire", "n:fire", "n:fire"], sol = "0,0,0 1,0,0 2,0,0", foes = ["ice"]},
	water = {map = ["P..p.p.", "......."], hand = ["n:water", "n:water", "n:water", "n"], sol = "0,0,0 1,0,0 2,0,0 4,0,0", foes = ["shell", "slime"]},
	elec = {map = ["P...p.p", "......."], ter = ["...~~~~", "......."], hand = ["n:elec", "n:elec", "n:elec"], sol = "0,0,0 1,0,0 2,0,0", foes = ["iron", "iron"]},
	plain = {map = ["P..p.", "....."], hand = ["n:fire", "n", "n"], sol = "0,0,0,f 1,0,0 2,0,0", foes = ["ice"]},
	steam = {map = ["P..p.", "....."], hand = ["n:fire", "n:water", "n"], sol = "0,0,0,f 1,0,0,w 2,0,0", foes = ["flame"]},
	shock = {map = ["P....", ".pp.."], hand = ["n:water", "n:water", "n:elec"], sol = "0,0,0,w 1,0,0,w 2,0,0,e", foes = ["slime", "slime"]},
	weak = {map = ["P.p..", "P.p.."], hand = ["n:fire", "n:fire", "n:fire", "n:fire"], sol = "0,0,0,f 1,0,0,f 0,1,0,f 1,1,0,f", foes = ["ice", "flame"]},
	pawn = {map = ["P.p..", ".....", "....p"], hand = ["n", "n"], sol = "0,0,0 1,0,0 3,0,0", foes = ["slime", "slime"]},
	bishop = {map = ["...p.", "P.b..", "...p."], hand = ["n", "n"], sol = "0,1,0 1,1,0", foes = ["slime", "drop", "slime"]},
	knight = {map = ["....p.", "P.n...", "....p."], hand = ["n", "n"], sol = "0,1,0 1,1,0", foes = ["slime", "iron:1", "slime"]},
	rook = {map = ["P.r...p", "......."], hand = ["n", "n"], sol = "0,0,0 1,0,0", foes = ["ice:1", "slime"]},
}
const TER := {"w": "water", "l": "lily", "~": "wire", "u": "puddle", "t": "wood", "v": "lava"}

var t := 0
const Z := 1.5   # 카메라를 멀리 (판이 작게 보여 그대로 잘라 쓰면 도트 크기가 같음)
var main
var name_ := ""

func _ready() -> void:
	main = get_parent()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--clip="):
			name_ = a.substr(7)
	var C: Dictionary = CLIPS[name_].duplicate(true)
	# 지형 글자는 바닥(.)으로 바꿔 읽은 뒤 따로 칠함
	var rows: Array = []
	var ter := {}
	for y in C.map.size():
		rows.append(C.map[y])
		if C.has("ter"):
			var s: String = C.ter[y]
			for x in s.length():
				if TER.has(s[x]):
					ter[Vector2i(x, y)] = TER[s[x]]
	var L := {n = "", th = "normal", map = rows, hand = C.hand, sol = C.sol}
	var hand := []
	for i in C.hand.size():
		var a: PackedStringArray = String(C.hand[i]).split(":")
		hand.append({k = a[0], el = a[1] if a.size() > 1 else "", id = i})
	var m: Dictionary = Rules.parse_level(L, hand)
	for k in ter:
		m.cells[k.y * m.W + k.x].t = ter[k]
	var i := 0
	for e in m.enemies:
		if i < C.foes.size():
			var fa: PackedStringArray = String(C.foes[i]).split(":")   # "iron:1" = 체력 1로
			var f: Dictionary = Rules.FOES[fa[0]]
			e.type = fa[0]
			e.hp = int(fa[1]) if fa.size() > 1 else f.hp
			e.max = e.hp
			e.imm = f.imm
			e.weak = f.weak
			e.pc = f.pc
		i += 1
	main.mode = "stage"
	main.level = 0
	main.title.visible = false
	main.screen = ""
	main.hand = hand
	main.uid = hand.size()
	main.map = m
	for tt in m.sol:
		for x in tt:
			if x.pi >= 0:
				x.p = hand[x.pi]
	main.cur_theme = "normal"
	main.follow = false
	main.no_final = true
	main.begin_map("")

func _process(_d: float) -> void:
	t += 1
	if t == 2:
		main.cam_zoom(float(Z))
	if t == 3:
		for turn in main.map.sol:
			for s in turn:
				main.hand.erase(s.p)
				main.map.doms.append({x = s.x, y = s.y, dir = s.dir, p = s.p})
		main.board.build_dynamic()
		main.ui()
	if t == 20:
		main.try_push()
	if t == 30:
		var c: Vector2 = main.board.to_screen(Vector3(main.map.W / 2.0, 0.3, main.map.H / 2.0))
		print("CENTER %d %d" % [c.x, c.y])
	if t > 20 and main.phase == "result":
		get_tree().quit()
	if t > 240:
		get_tree().quit()
