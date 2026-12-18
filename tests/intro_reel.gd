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

# 영화처럼 찍는 카메라: 처음엔 위에서 판 전체 → 밀기 칸으로 내려앉고,
# 연쇄 중엔 낮은 각도로 바짝 붙어 따라가며 천천히 돌고, 전멸 때는 마지막 말 둘레를 돎
var cf := Vector3.ZERO
var cyaw := -0.5
func cine() -> void:
	var W: float = main.map.W
	var H: float = main.map.H
	var start := Vector3(1.5, 0.3, 1.5)
	if t < 34:
		var q := smoothstep(4.0, 34.0, float(t))
		cf = Vector3(W / 2.0, 0.3, H / 2.0).lerp(start, q)
		main.cam_man = {focus = cf, size = lerpf(11.0, 3.2, q), yaw = lerpf(0.0, -0.5, q), pitch = lerpf(70.0, 30.0, q)}
		return
	if main.anim == null:
		return
	var at: float = main.anim.at
	var fc = main.chain_focus(at)
	var size := 3.0
	var pit := 28.0
	if main.anim.last_kill != null and at > main.anim.last_kill + 0.8:
		# 마지막: 뒤로 쭉 빠지며 쑥대밭이 된 판 전체를 보여 줌
		var q := smoothstep(main.anim.last_kill + 0.8, main.anim.last_kill + 2.0, at)
		fc = main.anim.last_kill_pos.lerp(Vector3(W / 2.0, 0.3, H / 2.0), q)
		size = lerpf(2.6, 10.5, q)
		pit = lerpf(24.0, 46.0, q)
		cf = fc
	elif main.anim.last_kill != null and at > main.anim.last_kill - 0.05:
		fc = main.anim.last_kill_pos
		size = 2.6
		pit = 24.0
		cyaw += 0.012   # 마지막 한 방: 둘레를 천천히 돎
	else:
		cyaw = lerpf(cyaw, 0.45, 0.004)
	if fc != null:
		cf = cf.lerp(fc, 0.09)
	main.cam_man = {focus = cf, size = size, yaw = cyaw, pitch = pit}

func _process(_d: float) -> void:
	t += 1
	# 영상엔 판만: 아래 줄·메뉴·일시정지·시점 버튼 숨김
	for n in [main.dock, main.side_btn, main.pause_btn, main.view_btn, main.cam_btn]:
		if n:
			n.visible = false
	if "--shots" in OS.get_cmdline_user_args() and t % 15 == 0:
		main.get_viewport().get_texture().get_image().save_png("/tmp/reel/s%03d.png" % t)
	cine()
	if t == 34:
		main.try_push()
		main.anim.step = 560.0 / 1.7   # 연쇄를 실제로 빠르게 (영상 배속 대신 → 끊김 없음)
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
