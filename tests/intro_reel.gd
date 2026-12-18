# 인트로 영상용 연출 장면: 긴 도미노 줄이 불 → 물 → 전기로 이어지며 말들을 쓰러뜨리고 마지막에 전멸
# 찍기: xvfb-run godot --rendering-driver opengl3 --resolution 960x540 --write-movie /tmp/reel/f.png --fixed-fps 30 -- --reel
extends Node

var t := 0
var main

# 판 그림 (글자 뜻은 rules.gd parse_level): P 밀기 칸, % 장작, ~ 물, = 전선, , 웅덩이, ^ 용암, # 바위
const MAP := [
	"..................",
	".P.....%%.........",
	".......%%%........",
	"..................",
	"............=====.",
	"..............=...",
	"........^.....=...",
	"........^.....===.",
	"..............=...",
	".............==...",
]
# 내 도미노: x, y, 방향(0 동 1 남동 2 남 3 남서 4 서 5 북서 6 북 7 북동), 속성, 종류(n 1칸 / split Y자 / big 2칸)
const DOMS := [
	[1, 1, 0, "", "n"], [2, 1, 0, "fire", "n"], [3, 1, 0, "", "n"], [5, 1, 0, "", "n"], [6, 1, 0, "", "n"],
	[8, 3, 2, "", "n"], [8, 4, 2, "", "n"], [8, 5, 2, "", "n"], [8, 8, 1, "", "n"],
	[9, 9, 0, "", "n"], [10, 9, 0, "water", "n"], [11, 9, 0, "water", "n"], [12, 9, 0, "", "n"], [13, 9, 0, "elec", "n"],
	[12, 4, 6, "", "n"],
]
# 말: x, y, 종류(rules FOES)
const FOES := [
	[4, 1, "slime"], [7, 0, "spark"], [6, 2, "spark"], [10, 2, "ice"], [9, 3, "slime"],
	[16, 4, "iron"], [14, 6, "drop"], [16, 7, "slime"], [12, 3, "boss"],
]

func _ready() -> void:
	main = get_parent()
	main.prev = false   # 경로 미리보기 선 없이
	var L := {th = "mix", map = MAP}
	main.map = Rules.parse_level(L, [])
	main.map.sol = []
	var uid := 800
	for d in DOMS:
		main.map.doms.append({x = d[0], y = d[1], dir = d[2], p = {k = d[4], el = d[3], id = uid}})
		uid += 1
	for f in FOES:
		var fo: Dictionary = Rules.FOES[f[2]]
		var e := {x = f[0], y = f[1], type = f[2], pc = fo.get("pc", "pawn"), hp = fo.hp, max = fo.hp, imm = fo.imm, weak = fo.weak}
		if f[2] == "boss":
			e.hp = 2
			e.max = 2
			e.weak = "elec"
			e.kind = "boss"
		main.map.enemies.append(e)
	main.hand = []
	main.title.visible = false
	main.begin_map("")

func _process(_d: float) -> void:
	t += 1
	# 영상엔 판만: 아래 줄·메뉴·일시정지·시점 버튼 숨김
	for n in [main.dock, main.side_btn, main.pause_btn, main.view_btn, main.cam_btn]:
		if n:
			n.visible = false
	if "--shots" in OS.get_cmdline_user_args() and t % 15 == 0:
		main.get_viewport().get_texture().get_image().save_png("/tmp/reel/s%03d.png" % t)
	if t == 20:
		main.try_push()
	if t > 20 and main.phase == "result" and not has_meta("r"):
		set_meta("r", t)
		var left := 0
		for e in main.map.enemies:
			if e.hp > 0:
				left += 1
		print("REEL 결과 프레임 %d, 남은 적 %d" % [t, left])
		for e in main.map.enemies:
			if e.hp > 0:
				print("  남음 ", e.type, " ", e.x, ",", e.y)
		for d in main.map.doms:
			print("  도미노 ", d.x, ",", d.y, " 쓰러짐=", d.get("fallen", d.get("down", "?")))
	if has_meta("r") and t == get_meta("r") + 10:
		get_tree().quit()
	if t > 900:
		print("REEL 시간 초과")
		get_tree().quit()
