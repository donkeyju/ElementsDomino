# ===== 게임 본체 =====
# 판 진행(스테이지, 체력, 코인, 캡슐 뽑기), 화면 버튼, 터치 입력, 넘어짐 연출 시계를 맡아요.
#  - 규칙 계산은 rules.gd, 3D 그림은 board.gd, 소리는 sfx.gd에 있어요.
#  - 화면 버튼은 모두 코드로 만들어요(아래 build_ui). 그래서 main.tscn은 거의 비어 있어요.
extends Node

const STEP := 560.0    # 연쇄 1박자 = 0.56초
const COST := 4        # 블럭 더 뽑기 값
const HINT_COST := 2   # 도전 모드 힌트 값 (코인): 정답의 첫 도미노 하나를 보여 줌
const RUN_PATH := "user://run.save"   # 도전 모드 중간 저장 (앱을 꺼도 이어하기)
const RETRY_COST := 3  # 도전 모드 다시 하기 값 (코인). 체력은 판이 끝날 때 남은 적만큼만 줄어요
const NAV_BTN := Vector2(92, 26)   # 화면 위 이동 버튼(← 처음 화면 · ← 모드 고르기 · ← 테마 고르기 · ☰ 메뉴) 공통 크기
const MSG_H := 18      # 판 위 안내 띠 줄 높이 (띠가 판을 가리지 않게 판은 그 아래에 맞춤)
const LEFT_W := 112    # (예전 왼쪽 패널 너비: 결과 창 폭 등에 씀)
const DOCK_H := 38     # 아래 얇은 줄 높이: 손패 · 목표/체력 · PUSH (사용자 A안)
const SIDE_W := 220    # 오른쪽 메뉴 패널 너비
const CHAIN_SIZE := 4.2  # 연쇄 따라가기 때 화면 세로에 보이는 칸 수 (작을수록 크게 보임)

# ----- 게임 상태 -----
var hp := 5
var max_hp := 5
var coins := 0
var stage := 1
var hand := []           # 가방(손패) 도미노들 {k, el, id}
var relics := {}         # 가진 부적
var uid := 0
var map := {}            # 지금 판의 맵
var kills := 0
var phase := "place"     # place 배치 중 / anim 연출 중 / result 결과
var sel_key := ""        # 고른 도미노 종류 ("n|fire" 같은 글자)
var show_sol := false
var snap := {}
var pre_push := {}
var anim = null          # 연출 정보 (연출 중이 아니면 null)
var last_dir := 0
var view := 1            # 1 = 3/4 시점, 0 = 위에서 보기
var prev := true         # 경로 미리보기 (개발자 설정에서만 바꿈)
var dev_on := false
var fails := {}          # 판 번호 → 처음 깨기 전에 실패한 적 있음 (별 "한 번에"는 첫 클리어 전 실패가 없어야)
var follow := true       # 연쇄 따라가기 카메라
var down = null          # 손가락을 댄 곳
var drag_dir = null
var hover = null
var side_open := false
var side_t := 0.0
var dock_t := 1.0
var hud_t := 1.0
var coins_fly := []
var cap_th := "normal"
var clock := 0.0         # 게임 시계(밀리초). 프레임마다 흐른 시간을 더함
var msg_t := 0.0         # 안내 글이 나온 때 (몇 초 뒤 흐려짐)
# 직접 움직인 카메라 {focus 보는 곳, size 확대, yaw 좌우 회전, pitch 내려다보는 각도}. null이면 자동 카메라
var cam_man = null
var deny_c := Vector2i(-1, -1)   # 못 놓는 칸을 눌렀을 때: 그 칸에 빨간 X 잠깐
var deny_t := -1e9
var push_hint_t := -1e9   # PUSH를 눌렀는데 밀기 칸이 비었을 때: 밀기 칸 반짝임 시작 시각
var inspect_e = null      # 꾹 누르고 있는 적 (쓰러지는 모양 표를 보여 줌)
var no_final := false     # 시험용: 전멸 연출 끄기 (가이드 장면 찍을 때)
var touches := {}        # 화면에 닿은 손가락들 (번호 → 위치)
var gesture = null       # 두 손가락 제스처 직전 상태
var gesture_lock := false
var rdrag = null         # 한 손가락/오른쪽 버튼으로 카메라 돌리는 중
# 게임 모드: "stage" = 스테이지 모드(정해진 맵, 별 3개), "challenge" = 도전 모드(로그라이크)
var mode := "challenge"
var level := 0           # 스테이지 모드에서 지금 판 번호 (0부터)
var tries := 0           # 이번 스테이지에서 다시 한 횟수
var stars := {}          # 스테이지별로 얻은 별 (비트: 1=전멸, 2=한 번에, 4=도미노 목표)
var level_cache := {}    # 한 번 만든 스테이지 맵 (같은 번호는 항상 같은 맵)
var title: Control       # 처음 화면
var title_main: VBoxContainer   # (예전 모드 고르기, 지금은 안 씀)
var title_sel: VBoxContainer
var screen := ""         # 처음 화면 단계: menu 메인 / intro 영상 / modes 모드 고르기 / themes 테마 고르기 / levels 스테이지 고르기 / "" 게임 중
var title_bg: Control
var menu_box: Control
var intro_box: Control
var intro_player: VideoStreamPlayer
var modes_box: Control
var themes_box: Control  # 테마 고르기 화면
var themes_grid: GridContainer
var theme_art: Array[Control] = []
var theme_frame := 0
var theme_total: Label
var cur_theme := "normal"  # 스테이지 고르기에서 보고 있는 테마
var title_head: Label
var flash_rect: ColorRect
var flash_t := -1.0      # 하얗게 밝아지기 시작한 때
var menu_yaw := 0.0
var title_grid: HBoxContainer
var lv_strip: Control
var lv_board: Control
var lv_token: TextureRect
var lv_pos: Array = []       # 칸마다 판 안 위치(가운데)
var lv_cur := -1             # 내 말이 서 있는 칸 (판 안 순서)
var lv_last := {}            # 테마별로 마지막에 말이 서 있던 칸 (깨고 돌아오면 거기서 폴짝)
var lv_bob: Tween
const LV_T := 46             # 판 칸 크기
var lv_page := 0
var lv_drag := {}          # 넘기기: {x = 누른 곳, off = 그때 위치, moved = 끌었는지}
var lv_dots: Label
const LV_W := 96          # 스테이지 칸 크기
const LV_H := 116
const LV_GAP := 8
const LV_PER := 4          # 한 쪽에 보이는 칸 수
var title_info: Label

# ----- 노드 -----
var board: Board
var view3d: SubViewportContainer
var pixel := true        # 도트 느낌 (3D를 절반 해상도로 + 계단 명암 + 외곽선)
var sfx: Sfx
var ui_root: Control
var overlay: Control
var hud: VBoxContainer          # 왼쪽 패널 맨 위: 상태 칩들
var chip_top: VBoxContainer     # 첫 칩(스테이지 이름)은 한 줄 통째로
var chip_grid: GridContainer    # 나머지 칩은 두 칸씩
var msg: Label
var dock: PanelContainer
var hand_box: GridContainer
const HAND_SLOTS := 6   # 아래 줄 블럭 칸 수 (넘치면 ◀ ▶ 로 넘김). 도전 모드는 체력·코인 칸 때문에 5칸
var hand_off := 0
var hand_prev: Button
var hand_next: Button
var push_shine: Control
var dir_btn: Button
var view_btn: Button
var push_btn: Button
var side: PanelContainer
var side_btn: Button
var cam_btn: Button
var cam_box: VBoxContainer   # 판 오른쪽 아래에 떠 있는 시점 버튼들
var bag_list: GridContainer
var bag_sub: Label
var relic_lbl: Label
const RELIC_SHORT := {recycle = "도미노 1개 회수", fire = "불 피해 +1", lucky = "캡슐 4개", vital = "체력 +3", shock = "감전 대각선도", coin = "판마다 코인 +1"}   # 메뉴 한 줄 설명용
var relic_tip := ""   # 메뉴에서 마지막으로 누른 부적 (설명 유지용)
var relic_row: HBoxContainer   # 메뉴의 부적 아이콘 6칸
var shop_btn: Button
var tool_btns := {}
var res_panel: PanelContainer
# 결과 패널: 메뉴와 같은 크기로 오른쪽에서 밀려 나옴. 숨기면 오른쪽 끝 "◀ 결과" 탭만 남음
var res_hidden := false
var res_k := 0.0
var res_t0 := 0.0
var res_timed := []   # [노드, 나타날 시각(ms), 종류 show/pop/on, 켜질 글]
var res_coin := {}
var res_tab: Button
var modal: Control
var modal_panel: PanelContainer
var modal_box: VBoxContainer
var help: Control
var font: FontFile
var font_bold: FontFile   # 굵은 글씨 (제목, 밀기 버튼)
var font_big: FontFile    # 큰 글씨 (처음 화면 제목, 연쇄 숫자, 전멸!)
var coin_chip: Control
var _tex := {}

func _ready() -> void:
	randomize()
	get_tree().node_added.connect(_on_node_added)
	# 3D 판은 작은 화면(SubViewport)에 그려서 키워 보여줌 → 도트가 더 커 보임
	#  글씨·화살표·버튼은 원래 해상도 그대로라 또렷해요
	view3d = SubViewportContainer.new()
	view3d.stretch = true
	view3d.stretch_shrink = 1
	view3d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view3d.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(view3d)
	var sv := SubViewport.new()
	sv.msaa_3d = Viewport.MSAA_DISABLED
	sv.handle_input_locally = false
	view3d.add_child(sv)
	board = Board.new()
	sv.add_child(board)
	sfx = Sfx.new()
	add_child(sfx)
	build_ui()
	set_dir(0)
	load_save()
	board.skin_eq = skin_eq
	# 시험용: 실행할 때 -- --demo 를 붙이면 정답을 놓고 자동으로 밀어 봄
	if "--demo" in OS.get_cmdline_user_args():
		new_run()
		add_child(load("res://tests/demo.gd").new())
	elif "--reel" in OS.get_cmdline_user_args():   # 인트로 영상 장면 찍기 (tests/intro_reel.gd)
		add_child(load("res://tests/intro_reel.gd").new())
	elif "--shot" in OS.get_cmdline_user_args():
		# 시험용 화면 찍기: 처음 화면을 건너뛰고 도전 모드로 바로 시작 (--side 를 붙이면 메뉴를 연 채로)
		new_run()
		if "--foes" in OS.get_cmdline_user_args():   # 적 그림 확인용: 모든 종류를 판에 한 줄로 세움
			var base: Dictionary = map.enemies[0]
			var types := ["slime", "flame", "drop", "spark", "ice", "shell", "iron", "boss"]
			map.enemies = []
			for i in types.size():
				var e := base.duplicate(true)
				e.type = types[i]
				e.x = i % map.W
				e.y = 1 if i < map.W else 3
				map.enemies.append(e)
			map.doms = []
			begin_map("적 그림 확인")
			board.spin = "--spin" in OS.get_cmdline_user_args()
		if "--relics" in OS.get_cmdline_user_args():   # 부적 칸 모양 확인용: 부적 셋, 코인 5개
			for k in ["fire", "shock", "lucky"]:
				relics[k] = true
			coins = 5
			ui()
		if "--side" in OS.get_cmdline_user_args():
			toggle_side()
			if "--relics" in OS.get_cmdline_user_args():
				relic_tip = "fire"
				ui()
	else:
		show_screen("menu")
		var ua := OS.get_cmdline_user_args()
		if ua.is_empty() or "--logo" in ua:
			show_logo()
		for a in OS.get_cmdline_user_args():   # 시험용: -- --screen=modes 로 그 화면부터
			if a.begins_with("--screen="):
				show_screen(a.substr(9))
			if a == "--dev":   # 시험용: 개발자 버튼 보이기 (제목 10번 누른 것과 같음)
				dev_taps = 10
				unlock_dev()
			if a == "--skins":   # 시험용: 도미노 꾸미기 화면 열기
				open_skins()
			if a.begins_with("--guide="):   # 시험용: 가이드 N번 탭 열기
				open_guide()
				guide_tab(int(a.substr(8)))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--snap="):
			add_child(load("res://tests/snap.gd").new())
		if a.begins_with("--clip="):
			add_child(load("res://tests/clip.gd").new())

# =====================================================================
# 판 진행
# =====================================================================
static func pk(p: Dictionary) -> String:
	return p.k + "|" + p.el

func add_piece(k: String, el: String) -> void:
	hand.append({k = k, el = el, id = uid})
	uid += 1

func sort_hand() -> void:
	hand.sort_custom(func(a, b): return a.id < b.id)

# ----- 도전 모드 중간 저장 -----
#  판을 시작할 때, 캡슐을 뽑을 때, PUSH 할 때, 판이 끝나 캡슐 고르기 전에 저장
#  kind: "stage" = 판 시작 상태, "pushed" = 민 뒤(이어하면 다시 하기 값 냄), "between" = 판 끝나고 캡슐 고르기 전
func save_run(kind: String) -> void:
	if mode != "challenge" or snap.is_empty():
		return
	var between := kind == "between"
	var d := {kind = kind, stage = stage, hp = hp, max_hp = max_hp, coins = coins, relics = relics, run = run, uid = uid,
		hint = hint_list, map = map if between else snap.map, hand = hand if between else snap.hand}
	var f := FileAccess.open(RUN_PATH, FileAccess.WRITE)
	if f:
		f.store_var(d)

# ----- 힌트 (도전 모드만, 코인 HINT_COST개): 정답 도미노를 하나씩 반투명하게 보여 줌 -----
#  이미 맞게 놓은 칸은 건너뛰고 다음 정답 칸을 보여 줌. 한 번 산 힌트는 다시 하기·이어하기에도 남음
var hint_list := []
func buy_hint() -> void:
	if mode != "challenge" or phase != "place":
		return
	var nxt = null
	for ti in map.sol.size():
		for si in map.sol[ti].size():
			if nxt != null or hint_list.has([ti, si]):
				continue
			var s: Dictionary = map.sol[ti][si]
			var d = dom_at(s.x, s.y)
			if d != null and not d.get("fixed", false) and d.dir == s.dir and pk(d.p) == pk(s.p):
				continue   # 이미 맞게 놓음
			nxt = [ti, si]
	if nxt == null:
		return say("더 볼 힌트 없음")
	if coins < HINT_COST:
		return say("코인 부족 (힌트 %d)" % HINT_COST)
	coins -= HINT_COST
	hint_list.append(nxt)
	save_run("stage")
	show_hint()
	sfx.play("click", -4.0)
	say("힌트: 반투명 도미노 자리에 세우기")
	ui()

func show_hint() -> void:
	board.sol_only = hint_list.duplicate()
	show_sol = true
	board.show_solution(true)

func has_run_save() -> bool:
	return FileAccess.file_exists(RUN_PATH)

# 저장된 도전 한 줄 요약 (이어하기 묻는 창에 씀)
func run_save_info() -> String:
	var f := FileAccess.open(RUN_PATH, FileAccess.READ)
	var d = f.get_var() if f else null
	if not (d is Dictionary) or not d.has("stage"):
		return "이전 도전이 남아 있음"
	return "%s, 체력 %d/%d, 코인 %d" % [stage_name(d.stage), d.hp, d.max_hp, d.coins]

func clear_run_save() -> void:
	if has_run_save():
		DirAccess.remove_absolute(RUN_PATH)

func resume_run() -> void:
	var f := FileAccess.open(RUN_PATH, FileAccess.READ)
	var d = f.get_var() if f else null
	if not (d is Dictionary) or not d.has("map"):
		return new_run()
	mode = "challenge"
	title.visible = false
	screen = ""
	close_modal()
	stage = d.stage
	hp = d.hp
	max_hp = d.max_hp
	coins = d.coins
	relics = d.relics
	run = d.run
	uid = d.uid
	hand = d.hand.duplicate(true)
	map = d.map.duplicate(true)
	if d.kind == "between":
		phase = "result"
		anim = null
		res_panel.visible = false
		board.build_terrain(map)
		board.build_dynamic()
		board.build_trail([])
		ui()
		return gacha("free")
	for t in map.sol:
		for x in t:
			if x.pi >= 0:   # -1 = 가방에 없는 도미노 (도전 2바퀴부터)
				x.p = hand[x.pi]
	var note := stage_name() + " 이어하기"
	if d.kind == "pushed":
		# 민 뒤에 껐다 켜면 다시 하기와 같음: 다시 하기 값을 냄 (모자라면 있는 만큼)
		var c := mini(coins, RETRY_COST)
		coins -= c
		run.retries += 1
		note += ", 코인 -%d" % c
	begin_map(note)
	hint_list = d.get("hint", [])
	if not hint_list.is_empty():
		show_hint()

func new_run() -> void:
	ui_last_coins = -1
	ui_last_hp = -1
	clear_run_save()
	mode = "challenge"
	run = {kills = 0, coins = 0, chain = 0, retries = 0, bosses = 0}
	title.visible = false
	screen = ""
	hp = 5
	max_hp = 5
	coins = 0
	stage = 1
	hand = []
	relics = {}
	uid = 0
	for p in [["n", ""], ["n", ""], ["n", ""], ["n", ""], ["n", "fire"], ["n", "water"], ["n", "elec"], ["big", ""], ["split", ""]]:
		add_piece(p[0], p[1])
	start_stage()

# ----- 도전 모드는 끝없이: 9판(8판 + 보스)이 한 바퀴, 보스를 잡으면 다음 바퀴로 -----
#  stage 는 계속 올라가는 판 번호(1, 2, ... 10, 11 ...). 바퀴가 돌수록 판이 넓어지고 적이 세짐
func slot() -> int:   # 바퀴 안에서 몇째 판인지 (1~9, 9 = 보스)
	return (stage - 1) % 9 + 1

@warning_ignore("integer_division")
func lap() -> int:    # 몇째 바퀴인지 (0부터)
	return (stage - 1) / 9

func is_boss() -> bool:
	return slot() == 9

func stage_name(st: int = stage) -> String:
	if st == 9:
		return "BOSS"
	return "STAGE %d" % st + (" BOSS" if (st - 1) % 9 == 8 else "")

func sel_p():
	for p in hand:
		if pk(p) == sel_key:
			return p
	return null

func start_stage() -> void:
	var note := ""
	if hand.size() < 2:
		add_piece("n", "")
		add_piece("n", "")
		note = " 도미노 부족: 기본 도미노 2개 지원"
	if is_boss() and hand.size() < 8:
		while hand.size() < 8:
			add_piece("n", "")
		note += " 보스전: 기본 도미노 8개까지 채움"
	# 테마 판에는 테마 속성 도미노를 최소 1개 보장
	var th: String = Rules.STAGES[slot() - 1].th
	# 노말 테마는 기본 블럭만 쓰니까, 기본 블럭이 4개보다 적으면 채워 줌
	if th == "normal":
		var nb := hand.filter(func(p): return p.k == "n" and p.el == "").size()
		if nb < 4:
			for j in 4 - nb:
				add_piece("n", "")
			note += " 노말 테마: 기본 블럭 %d개 받음" % (4 - nb)
	var te: String = Rules.THE.get(th, "")
	if te != "" and not hand.any(func(p): return p.el == te):
		add_piece("n", te)
		note += " %s 테마: %s 도미노 1개 받음" % [Rules.TNAME[th], Rules.EL[te].n]
	sort_hand()
	# 필요 도미노 수는 스테이지 번호로 정함 (가방 + 지금 코인으로 살 수 있는 수를 넘지 않게)
	var need := Rules.need_for(stage, th, hand, coins, COST)
	map = Rules.gen(slot(), hand, relics, lap(), need)
	var bs = null
	for e in map.enemies:
		if e.type == "boss":
			bs = e
	if bs:
		var names := []
		for x in bs.cyc:
			names.append(Rules.EL[x].n)
		begin_map(("%d바퀴 " % (lap() + 1) if lap() > 0 else "") + "보스 등장! 체력 %d, 약점이 %s 순서로 바뀜%s" % [bs.hp, "→".join(names), note])
	else:
		begin_map((stage_name() + " " + note).strip_edges())   # 판 번호만 잠깐 (테마 설명 글은 뺌)

# 스테이지 모드: 정해진 맵과 정해진 가방으로 시작
var boss_entry: CanvasLayer

func enter_stage(i: int, icon: Control = null) -> void:
	if boss_entry != null: return
	if Rules.LEVELS[i].get("kind","") in ["mid","boss"]:
		boss_entry = preload("res://boss_entry.gd").new()
		add_child(boss_entry)
		boss_entry.begin(self,i,icon)
	elif icon:
		go(func(): start_level(i), "piece")
	else:
		start_level(i)

func start_level(i: int) -> void:
	mode = "stage"
	level = i
	tries = 0
	title.visible = false
	screen = ""
	close_modal()
	relics = {}
	hand = Rules.level_hand(i)
	uid = hand.size()
	if not level_cache.has(i):
		level_cache[i] = Rules.gen_level(i)
	map = level_cache[i].duplicate(true)
	for t in map.sol:
		for x in t:
			if x.pi >= 0:   # -1 = 가방에 없는 도미노 (도전 2바퀴부터)
				x.p = hand[x.pi]
	var L: Dictionary = Rules.LEVELS[i]
	cur_theme = Rules.group_of(i)
	map.decor = cur_theme  # 튜토리얼도 바닥 테마와 별개로 구분한다.
	# 판 이름은 시작할 때 잠깐만 (튜토리얼은 이름 뒤에 한 줄 안내)
	var nm := "%d. %s" % [i + 1, L.n]
	begin_map(nm + ", " + L.tip if L.get("tm", "") == "tutorial" else nm)

# 정답에 쓰인 내 도미노 수 (별 목표)
func par() -> int:
	var n := 0
	for t in map.get("sol", []):
		n += t.size()
	return n

# 맵을 화면에 올리고 배치를 시작
func begin_map(text: String) -> void:
	cam_man = null
	kills = 0
	phase = "place"
	show_sol = false
	anim = null
	res_panel.visible = false
	snap = {map = map.duplicate(true), hand = hand.duplicate(true), coins = coins}
	hint_list = []
	board.sol_only = []
	save_run("stage")
	board.build_terrain(map)
	board.build_dynamic()
	board.build_trail([])
	board.show_solution(false)
	snap_camera()
	say(text)
	ui()

func reset_stage() -> void:
	map = snap.map.duplicate(true)
	hand = snap.hand.duplicate(true)
	# 코인은 되돌리지 않음: 판 중에 뽑은 캡슐은 가챠라서 그대로 남고, 쓴 코인도 그대로 빠져 있음
	for t in map.sol:
		for x in t:
			if x.pi >= 0:   # -1 = 가방에 없는 도미노 (도전 2바퀴부터)
				x.p = hand[x.pi]
	kills = 0
	phase = "place"
	anim = null
	res_panel.visible = false
	board.build_terrain(map)
	board.build_dynamic()
	board.build_trail([])
	if mode == "stage":
		say("처음 상태로 되돌림")
	else:
		say("처음 상태로, 코인 -%d" % RETRY_COST)
	ui()

# 다시 하기 (스테이지 모드는 공짜, 도전 모드는 코인 RETRY_COST개)
#  지금 가진 코인에서 값을 냄. 판 중에 뽑은 캡슐(도미노·부적)은 그대로 가지고 다시 시작
func can_retry() -> bool:
	return mode == "stage" or coins >= RETRY_COST

func retry() -> void:
	if mode == "stage":
		tries += 1
		reset_stage()
		return
	reset_stage()
	coins -= RETRY_COST
	run.retries += 1
	save_run("stage")
	if not hint_list.is_empty():
		show_hint()
	ui()

func dom_at(x: int, y: int):
	for d in map.doms:
		if not d.get("fell", false) and d.x == x and d.y == y:
			return d
	return null

func take_back(d: Dictionary) -> void:
	map.doms.erase(d)
	hand.append(d.p)
	sort_hand()
	sel_key = pk(d.p)
	say(Rules.pname(d.p) + " 손패로 되돌림")
	board.build_dynamic()
	ui()

func set_dir(d: int) -> void:
	last_dir = d
	if dir_btn:
		dir_btn.text = ["→", "↘", "↓", "↙", "←", "↖", "↑", "↗"][d]

# 못 놓는 칸을 눌렀을 때: 칸에 빨간 X + 낮은 삑 + 짧은 진동 + 이유 한 줄
func deny(x: int, y: int, why: String) -> void:
	deny_c = Vector2i(x, y)
	deny_t = clock
	sfx.beep(160, 0.08, "square", 0.04)
	buzz(20, 0.3)
	say(why)

# 칸을 눌렀을 때. dir: null=그냥 누름, 0~3=끈 방향, "rot"=돌리기
func click_cell(x: int, y: int, dir) -> void:
	if phase != "place":
		return
	var c: Dictionary = map.cells[y * map.W + x]
	var d = dom_at(x, y)
	if d and d.get("fixed", false):
		return deny(x, y, "회색 도미노는 고정, 옮기기·돌리기 불가")
	if d:
		if typeof(dir) == TYPE_STRING:
			d.dir = (d.dir + 1) % 8
			set_dir(d.dir)
		elif dir != null:
			d.dir = dir
			set_dir(dir)
		else:
			take_back(d)
		return
	if typeof(dir) == TYPE_STRING:
		return
	if dir != null:
		set_dir(dir)
	match c.t:
		"hole": return deny(x, y, "구멍엔 세우기 불가, 2칸 도미노로 넘기")
		"rock": return deny(x, y, "바위 위엔 세우기 불가")
		"water": return deny(x, y, "물칸엔 세우기 불가, 연잎 위는 가능")
		"lava": return deny(x, y, "용암칸엔 세우기 불가, 불 연쇄만 건넘")
		"wood": return deny(x, y, "나무더미엔 세우기 불가, 불이 닿으면 번짐")
		"mir": return deny(x, y, "반사벽엔 세우기 불가, 구슬만 튕김")
		"door": return deny(x, y, "닫힌 문, 버튼이 눌리면 열림")
		"sw": return deny(x, y, "버튼 위엔 세우기 불가, 쳐서 누르기")
	for e in map.enemies:
		if not e.get("dead", false) and e.x == x and e.y == y:
			return deny(x, y, "적이 있는 칸")
	for b in map.balls:
		if not b.get("gone", false) and b.x == x and b.y == y:
			return deny(x, y, "구슬이 있는 칸")
	var p = sel_p()
	if p == null:
		return say("가방에 남은 도미노 없음")
	# 노말 테마: 속성 없는 1칸·2칸만 (2칸은 열린 문을 넘을 때 써요)
	if map.get("theme", "") == "normal" and (p.k == "split" or p.el != ""):
		return say("노말 테마는 흰색 도미노만 사용")
	if dir == null:
		var ad = auto_dir(x, y)
		if ad != null:
			set_dir(ad)
	map.doms.append({x = x, y = y, dir = last_dir, p = p})
	hand.erase(p)
	say(Rules.pname(p) + " 세움, 다시 누르면 회수")
	sfx.play("place", -3.0, randf_range(0.95, 1.08))
	buzz(12, 0.4)
	board.build_dynamic()
	board.play_placement(map.doms.size() - 1)
	ui()

# 자동 방향: 이 칸을 칠 도미노가 옆에 있으면 그 연쇄가 이어지는 쪽을 보게 함
#  (내 도미노가 이 칸을 향하고 있으면 같은 방향, 회색 도미노가 붙어 있으면 그 반대쪽)
func auto_dir(x: int, y: int):
	for d in map.doms:
		if d.get("fell", false) or d.get("fixed", false):
			continue
		for t in targets_of(d):
			if t.x == x and t.y == y:
				# Y자는 두 갈래가 45도씩 벌어져 있어서, 이 칸을 치는 갈래 쪽을 봐야 함 (Y자 방향 그대로면 대각선이 됨)
				if d.p.k == "split":
					return Rules.D8.find(Vector2i(x - d.x, y - d.y))
				return d.dir
	for i in 8:
		var n = dom_at(x - Rules.D8[i].x, y - Rules.D8[i].y)
		if n != null and n.get("fixed", false):
			return i
	return null

func push_starts() -> Array:
	return find_push_starts(map)

static func find_push_starts(m: Dictionary) -> Array:
	var a := []
	for i in m.doms.size():
		var d: Dictionary = m.doms[i]
		if not d.get("fell", false) and m.cells[d.y * m.W + d.x].push:
			a.append(i)
	return a

func try_push() -> void:
	if phase != "place":
		return
	var ds := push_starts()
	if ds.is_empty():
		# 밀 도미노가 없음: 글만으로는 놓치기 쉬워서, PUSH 버튼을 흔들고 밀기 칸을 반짝임
		# 돌리면 도트가 뭉개져서 좌우로 2점씩 흔듦
		var px0 := push_btn.position.x
		var tw := push_btn.create_tween()
		for k in 4:
			tw.tween_property(push_btn, "position:x", px0 + (2.0 if k % 2 == 0 else -2.0), 0.04)
		tw.tween_property(push_btn, "position:x", px0, 0.04)
		sfx.beep(180, 0.12, "square", 0.05)
		push_hint_t = clock
		return say("밀기 칸(금 테두리 판)에 도미노를 먼저 세우기")
	pre_push = map.duplicate(true)
	save_run("pushed")
	sfx.play("knock", -2.0, 0.75)   # PUSH: 묵직한 '쿵'
	show_sol = false
	board.show_solution(false)
	phase = "anim"
	run_chain(ds, false)
	say("")   # 밀 때는 안내 글 없음
	ui()

func replay() -> void:
	if pre_push.is_empty():
		return
	map = pre_push.duplicate(true)
	phase = "anim"
	res_panel.visible = false
	board.m = map
	board.build_dynamic()
	run_chain(push_starts(), true)
	say("느리게 다시보기")
	ui()

# 연쇄를 계산하고, 그 결과를 시간 순서대로 보여줄 연출 정보를 만듦
func run_chain(ds: Array, slow: bool) -> void:
	var o := Rules.simulate(map, ds, true, relics)
	# 앞 칸에 넘어진 도미노가 있으면, 이 도미노는 그 위에 기대어 멈춤
	for f in o.falls:
		var d: Dictionary = map.doms[f.d]
		d.lean = false
		for t in targets_of(d):
			var o2 = null
			for d2 in map.doms:
				if d2 != d and d2.x == t.x and d2.y == t.y and d2.get("fell", false):
					o2 = d2
			if o2 != null:
				d.lean = true
	board.build_dynamic()
	var step := STEP * (1.7 if slow else 1.0)
	var delay := 0.45
	var kill_fx := []
	var last_kill = null
	var last_kill_pos := Vector3.ZERO
	var all_dead = map.enemies.all(func(e): return e.get("dead", false))
	var brk_ev := []   # 말이 부서지는 순간 (소리용)
	for h in o.hits:
		var e: Dictionary = map.enemies[h.e]
		if e.get("dead", false) and e.deadT == h.t:
			# '쾅!'은 말이 쓰러져 다음 칸을 친 뒤 부서지는 때에 맞춤
			var brk: float = e.get("brk", h.t + Board.BREAK_T)
			var off: Vector2 = board.slide_off(e, brk)
			kill_fx.append({x = e.x + off.x, y = e.y + off.y, t = brk, txt = "쾅!"})
			brk_ev.append({t = brk, k = "break", pc = "boss" if e.type == "boss" else Rules.FOES.get(e.type, {}).get("pc", "pawn")})
			if all_dead and (last_kill == null or brk >= last_kill):
				last_kill = brk   # 전멸 연출은 마지막 말이 부서지는 순간
				last_kill_pos = Vector3(e.x + 0.5, 0.4, e.y + 0.55)
	var ev := brk_ev.duplicate()
	for i in o.falls.size():
		var f: Dictionary = o.falls[i]
		ev.append({t = f.t, k = "fall", f = f, n = i + 1})
		ev.append({t = f.t + 1, k = "land", f = f, n = i + 1})
	for h in o.hits:
		var e: Dictionary = map.enemies[h.e]
		ev.append({t = h.t, k = "hit", h = h, kill = e.get("dead", false) and e.deadT == h.t})
	# 글자 효과(딸깍!, 덜컹 등)에 맞춰 나는 소리
	for f in o.fx:
		if FX_SOUND.has(f.txt):
			ev.append({t = f.t, k = "fxs", s = FX_SOUND[f.txt]})
	for r in o.rolls:   # 구슬이 굴러가기 시작
		if r.path.size() > 1:
			ev.append({t = r.path[0].t, k = "fxs", s = ["roll", -4.0, 1.0]})
	if no_final:   # 가이드 장면 찍기: 전멸 연출 없이
		last_kill = null
	if last_kill != null:
		ev.append({t = last_kill + 0.02, k = "final"})
	ev.sort_custom(func(a, b): return a.t < b.t)
	var now := clock
	anim = {at = -delay * 1000.0 / step, last = now, stop = 0.0, ev = ev, ei = 0, combo = [], flash = 0.0, banner = 0.0,
		last_kill = last_kill, last_kill_pos = last_kill_pos, end = o.maxT + (4.2 if last_kill != null else 3.5), maxT = o.maxT,
		fx = o.fx + kill_fx, hits = o.hits, falls = o.falls, rolls = o.rolls, step = step, focus = null}
	var tr := []
	for f in o.falls:
		if f.el != "":
			var d: Dictionary = map.doms[f.d]
			tr.append({x = d.x, y = d.y, el = f.el, t = f.t})
	for l in o.lines:
		if l.el != "" and l.k != "rock" and l.k != "out":
			tr.append({x = l.x2, y = l.y2, el = l.el, t = l.t + 0.6})
	board.build_trail(tr)
	board.set_ghost(null, 0, null)

# 글자 효과 → [소리 이름, 크기(dB), 높낮이]
const FX_SOUND := {
	"딸깍!": ["switch", -2.0, 1.0], "덜컹": ["door", -3.0, 1.0], "툭": ["knock", -8.0, 1.25],
	"팅!": ["ting", -10.0, 1.6], "퐁당!": ["water", -10.0, 1.3], "첨벙!": ["water", -10.0, 1.2],
	"치익!": ["fire", -8.0, 1.2], "지글!": ["fire", -8.0, 1.2],
}

# 연출 사건 하나가 일어날 때 (소리, 콤보 숫자, 히트스톱, 전멸 연출)
func fire_event(e: Dictionary, now: float) -> void:
	match e.k:
		"fxs":
			sfx.play(e.s[0], e.s[1], e.s[2])
		"fall":
			var d: Dictionary = map.doms[e.f.d]
			anim.combo.append({x = d.x, y = d.y, t = e.t, n = e.n})
		"land":
			if mode == "challenge":
				run.chain = maxi(run.chain, e.n)
			buzz(12, 0.25)   # 도미노가 넘어져 닿을 때마다 약하게
			# 연쇄가 길어질수록 조금씩 높아지고(신나게), 매번 살짝 다르게(기계음 같지 않게)
			sfx.play("domino", -4.0, 0.95 + mini(e.n, 16) * 0.015 + randf_range(-0.06, 0.06))
			# 부딪힌 자리에 파편 (꾸밈 단계가 높을수록 화려하게)
			var ld: Dictionary = map.doms[e.f.d]
			var fv2: Vector2i = Rules.D8[ld.dir]
			board.debris(Vector3(ld.x + 0.5 + fv2.x * 0.55, 0.55, ld.y + 0.5 + fv2.y * 0.55), Board.FIXED_COL if ld.get("fixed", false) else Rules.EL[ld.p.el].c, ld.p.el, int(ld.p.get("skin", 0)))
		"hit":
			if e.h.dmg and not e.kill:
				sfx.play("enemy_crack", -2.0, randf_range(0.95, 1.05))   # 체력이 남은 말: 금 가는 소리
			else:
				sfx.play("enemy_hit", 0.0 if e.h.dmg else -8.0, randf_range(0.95, 1.05))
			match e.h.get("el", ""):
				"fire":
					sfx.play("fire", -3.0)
				"elec":
					sfx.play("elec", -4.0)
				"water":
					sfx.play("water", -5.0)
			buzz(70 if e.kill else 25, 1.0 if e.kill else 0.5)   # 처치는 크게
			if e.kill:   # 스킨 '강화' 조건: 속성별 처치 수 (판이 끝날 때 저장)
				var sk := skey(e.h.get("el", ""))
				skin_kills[sk] += 1
			if e.h.dmg:
				anim.stop = now + (140 if e.kill else 80)   # 히트스톱: 맞는 순간 잠깐 멈춤
		"break":
			# 말 모양마다 다른 부서짐 소리
			sfx.play("break_" + e.pc, -1.0, randf_range(0.95, 1.05))
		"final":
			anim.flash = now
			anim.banner = now
			sfx.play("fanfare", -2.0, 1.0, 0.1)
			buzz(350, 1.0)   # 전멸은 가장 크고 길게
			if mode == "challenge":
				coin_burst(now)

func coin_burst(now: float) -> void:
	var i := 0
	for e in map.enemies:
		if e.get("dead", false):
			var from = board.to_screen(Vector3(e.x + 0.5, 0.6, e.y + 0.5))
			for j in (5 if e.type == "boss" else 2):
				coins_fly.append({from = from, jx = randf_range(-35, 35), t0 = now + 600 + i * 90 + j * 60})
			i += 1

func end_stage() -> void:
	write_save()   # 처치 수(스킨 조건) 저장 + 새로 열린 스킨 알림
	if mode == "stage":
		return end_level()
	var alive = map.enemies.filter(func(e): return not e.get("dead", false))
	kills = map.enemies.size() - alive.size()
	var left := 0
	for e in alive:
		left += 3 if e.type == "boss" else 1
	phase = "result"
	ui()
	var gain := kills + (0 if left else 2) + (1 if relics.has("coin") else 0)
	# 결과 창이 왼쪽 좁은 칸에 뜨므로 짧은 줄로 나눠 씀 (쓰러진 도미노가 사라지는 규칙은 설명 창에)
	if left:
		say("남은 적 %d" % alive.size())
		var btns := [["결과 받기", func(): settle(left, gain)]]
		if can_retry():
			btns.append(["다시 하기 (코인 %d)" % RETRY_COST, retry])
		btns.append(["다시보기", replay])
		result_card({title = "적 %d 남음" % alive.size(), sub = stage_name(), progress = slot(),
			rows = [["처치 %d" % kills, "+%d" % kills], ["남은 적", "체력 -%d" % left, Color("#e8323c")]],
			coin = coins + gain, coin_from = coins, note = "다시 하기: 코인 -%d" % RETRY_COST if can_retry() else "코인 부족"}, btns)
		return
	say("적 전멸!")
	var rws := [["처치 %d" % kills, "+%d" % kills], ["전멸 보너스", "+2"]]
	if relics.has("coin"):
		rws.append([Rules.RELICS.coin.n, "+1"])
	result_card({title = "클리어!", sub = stage_name(), progress = slot(), rows = rws, coin = coins + gain, coin_from = coins},
		[["캡슐 받고 다음", func(): settle(0, gain)], ["다시보기", replay]])

func settle(left: int, gain: int) -> void:
	var fell = map.doms.filter(func(d): return d.get("fell", false))
	hp -= left
	coins += gain
	run.kills += kills
	run.coins += gain
	for d in map.doms:
		if not d.get("fell", false) and not d.get("fixed", false):
			hand.append(d.p)
	map.doms = []
	if relics.has("recycle") and fell.size() > 0:
		var p: Dictionary = Rules.pick(fell).p
		add_piece(p.k, p.el)
	sort_hand()
	board.build_dynamic()
	ui()
	var boss_alive = map.enemies.any(func(e): return e.type == "boss" and not e.get("dead", false))
	if hp <= 0:
		return run_over(false)
	save_run("between")
	if is_boss() and not boss_alive:
		# 끝없이 이어짐: 보스를 잡으면 체력 2 회복하고 다음 바퀴로 (판이 넓어지고 적이 세짐)
		best.clears += 1
		run.bosses += 1
		write_save()
		var heal := mini(2, max_hp - hp)
		hp += heal
		save_run("between")
		ui()
		# 한 바퀴 깨도 따로 창 없이 바로 캡슐로 (사용자 요청 12-17). 회복만 안내 띠에 짧게
		if heal > 0:
			say("보스 처치, 체력 +%d" % heal)
		return gacha("free")
	if is_boss():
		return show_modal("보스 생존", "체력 -%d, 남은 체력 %d\n캡슐 하나 받고 보스판 재도전" % [left, hp], [["계속", func(): gacha("free")]])
	gacha("free")

# ----- 스테이지 모드 결과: 별 3개 -----
#  ★ 전멸  ★ 처음 도전에 바로(첫 클리어 전 실패 없음)  ★ 도미노 목표 개수 이하로 전멸 (가방엔 여유 2개)
func end_level() -> void:
	phase = "result"
	ui()
	var alive = map.enemies.filter(func(e): return not e.get("dead", false))
	var used = map.doms.filter(func(d): return not d.get("fixed", false)).size()
	var pr := par()
	var btn_list := []
	if alive.size() > 0:
		say("남은 적 %d" % alive.size())
		if not cleared(level):   # 처음 깨기 전 실패 기록 → 이 판의 "한 번에" 별은 더 못 얻음
			fails[level] = true
			write_save()
		result_card({title = "적 %d 남음" % alive.size(), sub = "%d. %s" % [level + 1, Rules.LEVELS[level].n],
			stars = 0, conds = [["전멸", 1], ["%d개 이하로" % pr, 4], ["처음 도전에 바로", 2]]},
			[["다시 하기", retry], ["다시보기", replay], ["스테이지 목록", func(): show_title(true)]])
		return
	var got := 1
	var before0: int = stars.get(level, 0)
	if before0 == 0 and not fails.get(level, false):   # 처음 깰 때, 그 전에 한 번도 실패 안 했으면
		got |= 2
	if used <= pr:
		got |= 4
	var before: int = stars.get(level, 0)
	stars[level] = before | got
	write_save()
	ui()
	say("전멸! 별 %d개" % star_n(got))
	var has_next: bool = level + 1 < Rules.LEVELS.size() and Rules.group_of(level + 1) == Rules.group_of(level)
	if has_next:
		btn_list.append(["다음 스테이지", func(): enter_stage(level + 1)])
	else:
		btn_list.append(["스테이지 목록", func(): show_title(true)])
	btn_list.append(["다시 하기", retry])
	btn_list.append(["다시보기", replay])
	if has_next:
		btn_list.append(["목록", func(): show_title(true)])
	result_card({title = "전멸!", sub = "%d. %s" % [level + 1, Rules.LEVELS[level].n], stars = got,
		new_bits = (got & ~before) if before != 0 else 0,
		conds = [["전멸", 1], ["%d개 이하로 (이번 %d개)" % [pr, used], 4], ["처음 도전에 바로", 2]]}, btn_list)

func star(mask: int, bit: int) -> String:
	return "★" if mask & bit else "☆"

func star_n(mask: int) -> int:
	return (mask & 1) + ((mask >> 1) & 1) + ((mask >> 2) & 1)

# =====================================================================
# 손맛: 버튼 눌림, 폰 진동, 음량, 일시정지
# =====================================================================
var volume := 0.8      # 전체 음량 0~1
var vib_on := true     # 진동 켜기
var paused := false    # 연출 일시정지
var pause_btn: Button
var pause_box: Control

# 폰 진동 (안드로이드·안드로이드 웹. 아이폰 웹은 지원 안 함)
func buzz(ms: int, amp := 0.5) -> void:
	if vib_on and not sfx.mute:
		Input.vibrate_handheld(ms, amp)

func apply_volume() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.0001)))
	AudioServer.set_bus_mute(0, volume <= 0.001)

# 모든 버튼: 누르면 살짝 눌려 작아졌다가, 떼면 통 튀어 돌아옴 + 딸깍 + 짧은 진동
func _on_node_added(n: Node) -> void:
	if n is ScrollContainer:
		scrolls.append(n)
	if n is BaseButton and not n.has_meta("pop"):
		n.set_meta("pop", true)
		n.button_down.connect(_btn_down.bind(n))
		n.button_up.connect(_btn_up.bind(n))

func _btn_down(b: Control) -> void:
	if b is BaseButton and b.disabled:
		return
	b.pivot_offset = b.size / 2
	var tw := b.create_tween()
	tw.tween_property(b, "scale", Vector2(0.9, 0.9), 0.05)
	sfx.play("click", -4.0, randf_range(0.97, 1.03))   # 버튼 딸깍
	buzz(8, 0.3)

func _btn_up(b: Control) -> void:
	b.pivot_offset = b.size / 2
	var tw := b.create_tween()
	tw.tween_property(b, "scale", Vector2(1.08, 1.08), 0.06)
	tw.tween_property(b, "scale", Vector2.ONE, 0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func build_pause() -> void:
	pause_btn = mk_btn("", func(): set_paused(true), ui_root)
	pause_btn.custom_minimum_size = Vector2(24, 20)
	# 일시정지 모양: 세로 막대 두 개를 도트로 직접 그림 (글꼴에 기호가 없어서)
	var ic := Control.new()
	ic.set_anchors_preset(Control.PRESET_FULL_RECT)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.draw.connect(func():
		var c := (ic.size / 2).floor()
		for dx in [-5, 1]:
			ic.draw_rect(Rect2(c + Vector2(dx - 1, -6), Vector2(6, 12)), Color("#301a0b"))
			ic.draw_rect(Rect2(c + Vector2(dx, -5), Vector2(4, 10)), Color("#faf0ce")))
	pause_btn.add_child(ic)
	pause_btn.anchor_left = 1.0
	pause_btn.anchor_right = 1.0
	pause_btn.offset_left = -28
	pause_btn.offset_right = -4
	pause_btn.offset_top = 4
	pause_btn.visible = false
	pause_box = ColorRect.new()
	(pause_box as ColorRect).color = Color(0, 0, 0, 0.55)
	pause_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_box.mouse_filter = Control.MOUSE_FILTER_STOP
	pause_box.visible = false
	ui_root.add_child(pause_box)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_box.add_child(cc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	cc.add_child(v)
	var t := shadow_label("일시정지", Color("#facb42"))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	mk_btn("▶ 계속", func(): set_paused(false), v).custom_minimum_size = Vector2(120, 24)
	mk_btn("결과로 건너뛰기", skip_anim, v).custom_minimum_size = Vector2(120, 24)

# ----- 안드로이드: 뒤로가기 버튼, 앱이 내려갈 때 -----
# 뒤로가기: 열린 창 닫기 → 연출 중이면 일시정지/계속 → 게임 중이면 메뉴 열고 닫기
#           → 처음 쪽 화면은 한 단계 뒤로 → 맨 처음 화면에선 "게임 끄기?" 확인
# 앱이 뒤로 숨겨지면(홈 버튼·전화 등) 연출을 일시정지
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		back_pressed()
	elif what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if anim != null and not paused:
			set_paused(true)

var quit_open := false

func back_pressed() -> void:
	if boss_entry != null:
		boss_entry.finish()
		return
	if logo_layer and logo_layer.visible:
		return
	if quit_open:
		quit_open = false
		close_modal()
		return
	if guide and guide.visible:
		guide.visible = false
		return
	if skins_box and skins_box.visible:
		skins_box.visible = false
		return
	if settings and settings.visible:
		settings.visible = false
		return
	if final_box and final_box.visible:
		return
	if title.visible:
		match screen:
			"levels":
				show_screen("themes")
			"themes":
				show_screen("modes")
			"modes":
				show_screen("menu")
			"menu":
				quit_open = true
				show_modal("게임 종료", "게임 끄기", [["끄기", func(): get_tree().quit()], ["취소", func():
					quit_open = false
					close_modal()]])
		return
	if modal.visible:
		return   # 캡슐 고르기 같은 창은 버튼으로만
	if anim != null:
		set_paused(not paused)
		return
	toggle_side()

func set_paused(on: bool) -> void:
	paused = on and anim != null
	pause_box.visible = paused
	if anim != null:
		anim.last = clock

# 연출을 끝까지 건너뜀 (남은 소리·연출은 생략하고 결과로)
func skip_anim() -> void:
	set_paused(false)
	if anim == null:
		return
	anim.at = anim.end + 0.01
	anim.stop = 0.0
	anim.ei = anim.ev.size()

# =====================================================================
# 도전 모드 최종 결과: 화면 가운데 큰 판에 이번 도전 기록을 한 줄씩 보여 줌
#  숫자는 0부터 올라가고, 최고 기록을 넘으면 "최고 기록!" 딱지. 끝나면 버튼 두 개
# =====================================================================
var run := {kills = 0, coins = 0, chain = 0, retries = 0, bosses = 0}
var best := {stage = 0, kills = 0, chain = 0, clears = 0}
var final_box: Control

func run_over(won: bool) -> void:
	clear_run_save()
	res_panel.visible = false
	var reach := stage   # 끝난 판 = 이번 도전의 기록 (끝없이 이어지므로 체력이 0이 된 판)
	var news := {}
	if reach > best.stage:
		news.stage = true
		best.stage = reach
	if run.kills > best.kills:
		news.kills = true
		best.kills = run.kills
	if run.chain > best.chain:
		news.chain = true
		best.chain = run.chain
	write_save()
	if final_box != null:
		final_box.queue_free()
	final_box = dim_layer()
	final_box.visible = true
	(final_box.get_child(0) as ColorRect).color = Color(0, 0, 0, 0.0)
	final_box.create_tween().tween_property(final_box.get_child(0), "color:a", 0.8, 0.4)
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", pix_box(WSLAB, Vector2(14, 8)))
	pc.custom_minimum_size = Vector2(300, 0)
	final_box.get_child(1).add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	pc.add_child(v)
	# 제목: 크게 쿵 박힘
	var tl := shadow_label("도전 끝", Color("#e8323c"))
	tl.add_theme_font_size_override("font_size", 24)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(tl)
	# 핵심 기록: 몇 스테이지까지 갔나 (가장 크게, 최고 기록이면 딱지)
	var rec := HBoxContainer.new()
	rec.alignment = BoxContainer.ALIGNMENT_CENTER
	rec.add_theme_constant_override("separation", 6)
	v.add_child(rec)
	var rl := shadow_label("STAGE %d" % reach, Color("#facb42"))
	rl.add_theme_font_size_override("font_size", 24)
	rec.add_child(rl)
	if news.has("stage"):
		var nb := res_label("최고 기록!", Color("#ea8c2c"))
		rec.add_child(nb)
	var lp := floori((reach - 1) / 9.0)
	var sl := (reach - 1) % 9 + 1
	var sub := res_label("%d바퀴, 보스 %d번 처치" % [lp + 1, run.bosses], Color("#a3827c"))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	# 진행 막대: 이번 바퀴의 1~8판 + 보스, 지난 판 금색, 멈춘 판 빨강
	var bar := Control.new()
	bar.custom_minimum_size = Vector2(0, 12)
	bar.draw.connect(func():
		var n := 9
		var w := 24.0
		var x0 := roundf((bar.size.x - n * (w + 2)) / 2)
		for i in n:
			var on := i + 1 < sl
			var cur := i + 1 == sl
			var col := Color("#facb42") if on else (Color("#e8323c") if cur else Color("#3e3541"))
			var r := Rect2(x0 + i * (w + 2), 2, w if i < 8 else w + 6, 8)
			bar.draw_rect(r.grow(1), Color("#18101d"))
			bar.draw_rect(r, col))
	v.add_child(bar)
	var line := ColorRect.new()
	line.color = Color("#6c473e")
	line.custom_minimum_size = Vector2(0, 1)
	v.add_child(line)
	var rows := [
		["쓰러뜨린 적", run.kills, "", news.has("kills")],
		["모은 코인", run.coins, "", false],
		["최고 연쇄", run.chain, "", news.has("chain")],
		["다시 하기", run.retries, "번", false],
	]
	var t := 0.45
	for rw in rows:
		var r := HBoxContainer.new()
		r.modulate.a = 0.0
		v.add_child(r)
		var a := res_label(rw[0], INK)
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(a)
		if rw[3]:
			var nw := res_label("최고 기록!", Color("#ea8c2c"))
			nw.modulate.a = 0.0
			r.add_child(nw)
			var tw0 := nw.create_tween()
			tw0.tween_interval(t + 0.5)
			tw0.tween_property(nw, "modulate:a", 1.0, 0.05)
			tw0.tween_callback(func(): sfx.play("ting", -3.0, 1.3))
		var val := res_label("0" + rw[2], Color("#f5c542"))
		val.custom_minimum_size = Vector2(44, 0)
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		r.add_child(val)
		var tw := r.create_tween()
		tw.tween_interval(t)
		tw.tween_property(r, "modulate:a", 1.0, 0.12)
		tw.tween_callback(func(): sfx.play("coin", -8.0, 0.9))
		var target: int = rw[1]
		var suf: String = rw[2]
		tw.tween_method(func(x: float): val.text = str(int(round(x))) + suf, 0.0, float(target), 0.4)
		t += 0.35
	# 마지막 가방: 도미노 그림 한 줄
	var bag := HBoxContainer.new()
	bag.alignment = BoxContainer.ALIGNMENT_CENTER
	bag.add_theme_constant_override("separation", 2)
	bag.modulate.a = 0.0
	v.add_child(bag)
	var bl := res_label("가방 ", Color("#a3827c"))
	bag.add_child(bl)
	for i in mini(hand.size(), 14):
		var ic := TextureRect.new()
		ic.texture = piece_tex(hand[i])
		bag.add_child(ic)
	bag.create_tween().tween_interval(t).finished.connect(func(): bag.modulate.a = 1.0)
	t += 0.3
	# 최고 기록 한 줄
	var bst := res_label("최고: STAGE %d, 연쇄 %d, 보스 %d번" % [best.stage, best.chain, best.clears], Color("#a3827c"))
	bst.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bst.modulate.a = 0.0
	v.add_child(bst)
	bst.create_tween().tween_interval(t).finished.connect(func(): bst.modulate.a = 1.0)
	# 버튼: 마지막에 나타남
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	row.modulate.a = 0.0
	v.add_child(row)
	var b1 := mk_btn("다시 도전", func():
		final_box.queue_free()
		final_box = null
		go(new_run, "piece"), row)
	b1.custom_minimum_size = Vector2(100, 24)
	for st in ["normal", "hover", "pressed"]:
		b1.add_theme_stylebox_override(st, pix_box(GOLD))
	for fc in ["font_color", "font_hover_color", "font_pressed_color"]:
		b1.add_theme_color_override(fc, Color("#301a0b"))
	var to_menu := func(): show_screen("menu")
	var b2 := mk_btn("처음 화면", func():
		final_box.queue_free()
		final_box = null
		go(to_menu), row)
	b2.custom_minimum_size = Vector2(100, 24)
	row.create_tween().tween_interval(t + 0.3).finished.connect(func(): row.modulate.a = 1.0)
	# 제목 쿵: 크게 시작해서 줄어들며 박힘 + 소리
	tl.pivot_offset = Vector2(150, 20)
	# 크기는 정수배(2배→1배)로만 바꿔 점이 뭉개지지 않게
	tl.scale = Vector2(2, 2)
	tl.modulate.a = 0.0
	var tt := tl.create_tween()
	tt.tween_property(tl, "modulate:a", 1.0, 0.08)
	tt.tween_interval(0.06)
	tt.tween_callback(func(): tl.scale = Vector2.ONE)
	if won:
		sfx.play("fanfare", -1.0)
		buzz(160, 1.0)
	else:
		sfx.play("box_thud", -3.0)
		sfx.play("fail", -3.0, 1.0, 0.25)
		buzz(220, 0.8)

# ----- 저장 (기기 안에 별 기록을 남김. 웹에서는 브라우저 저장소) -----
const SAVE_PATH := "user://save.cfg"
# 별은 판 이름표(예: normal_3)로 저장해서, 판 순서가 바뀌어도 기록이 섞이지 않아요
func load_save() -> void:
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) != OK:
		return
	for i in Rules.LEVELS.size():
		stars[i] = int(cf.get_value("stars2", Rules.level_id(i), 0))
		if cf.get_value("fails", Rules.level_id(i), false):
			fails[i] = true
	for k in best:
		best[k] = int(cf.get_value("best", k, 0))
	volume = float(cf.get_value("settings", "volume", 0.8))
	vib_on = bool(cf.get_value("settings", "vibrate", true))
	sfx.mute = bool(cf.get_value("settings", "mute", false))
	sfx.music_on = bool(cf.get_value("settings", "music", true))
	for k in SKIN_KEYS:
		skin_kills[k] = int(cf.get_value("skin_kills", k, 0))
		skin_eq[k] = int(cf.get_value("skin_eq", k, 0))
		skin_seen[k] = int(cf.get_value("skin_seen", k, 0))
	apply_volume()

func write_save() -> void:
	var cf := ConfigFile.new()
	for k in stars:
		if stars[k] != 0:
			cf.set_value("stars2", Rules.level_id(k), stars[k])
	for k in fails:
		cf.set_value("fails", Rules.level_id(k), true)
	for k in best:
		cf.set_value("best", k, best[k])
	cf.set_value("settings", "volume", volume)
	cf.set_value("settings", "vibrate", vib_on)
	cf.set_value("settings", "mute", sfx.mute)
	cf.set_value("settings", "music", sfx.music_on)
	check_skin_unlocks()
	for k in SKIN_KEYS:
		cf.set_value("skin_kills", k, skin_kills[k])
		cf.set_value("skin_eq", k, skin_eq[k])
		cf.set_value("skin_seen", k, skin_seen[k])
	cf.save(SAVE_PATH)

func preview_on() -> bool:
	if dev_on:
		return prev
	# 튜토리얼 판 전부 + 각 테마의 첫 판(스테이지 1)에서만 (사용자 결정 12-13)
	if mode != "stage":
		return false
	if Rules.LEVELS[level].get("tm", "") == "tutorial":
		return true
	var ls: Array = Rules.theme_levels(Rules.group_of(level))
	return ls.size() > 0 and ls[0] == level

func cleared(i: int) -> bool:
	return (int(stars.get(i, 0)) & 1) != 0

# 테마가 열렸는지: 노말은 처음부터, 다음 테마는 앞 테마의 마지막 판(보스)을 깨면 열려요
func theme_open(th: String) -> bool:
	var k: int = Rules.THEME_ORDER.find(th)
	if k <= 0:
		return true
	var prev: Array = Rules.theme_levels(Rules.THEME_ORDER[k - 1])
	return prev.size() > 0 and cleared(prev[-1])

# 판이 열렸는지: 테마가 열렸고, 같은 테마의 앞 판을 깼으면
func unlocked(i: int) -> bool:
	var th: String = Rules.group_of(i)
	if not theme_open(th):
		return false
	var ls: Array = Rules.theme_levels(th)
	var k := ls.find(i)
	return k <= 0 or cleared(ls[k - 1])

# ----- 처음 화면 흐름 -----
#  메인(왼쪽 버튼 3개, 뒤에 판이 천천히 돎) → [Game Start] → 게임 영상 2초 → 하얗게 밝아짐 → 모드 고르기(좌우 두 칸)
#  → 스테이지 모드면 스테이지 고르기
func show_title(select: bool) -> void:
	show_screen("levels" if select else "menu")

func show_screen(n: String) -> void:
	anim = null
	close_modal()
	res_panel.visible = false
	side_open = false
	screen = n
	title.visible = true
	title_bg.visible = n not in ["menu", "modes", "themes"]
	menu_box.visible = n == "menu"
	intro_box.visible = n == "intro"
	modes_box.visible = n == "modes"
	themes_box.visible = n == "themes"
	title_sel.visible = n == "levels"
	if levels_head:
		levels_head.visible = n == "levels"
	if n == "menu":
		title_time = 0.0
		load_showcase()
	if n == "intro":
		curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE  # 전환이 열리는 중에도 건너뛰기
		intro_player.volume_db = -80.0 if sfx.mute else 0.0
		intro_player.play()
	else:
		intro_player.stop()
	if n == "levels":
		refresh_levels()
	if n == "themes":
		refresh_themes()
	if n == "modes":
		refresh_modes()

# 모드 칸의 내 기록: 스테이지 = 모은 별 / 전체 별, 도전 = 최고 도달 STAGE
func refresh_modes() -> void:
	if mode_rec.has("stage"):
		var got := 0
		for k in stars:
			got += star_n(int(stars[k]))
		mode_rec.stage[0].texture = icon_tex("star")
		mode_rec.stage[1].text = "별 %d / %d" % [got, Rules.LEVELS.size() * 3]
	if mode_rec.has("challenge"):
		mode_rec.challenge[0].texture = icon_tex("flag")
		var has_rec: bool = best.stage > 0
		mode_rec.challenge[1].text = "최고 %d단계" % best.stage if has_rec else "첫 도전"
		if has_run_save():
			mode_rec.challenge[1].text = "이어하기 가능"
			has_rec = true
		mode_rec.challenge[1].add_theme_color_override("font_color", Color("#facb42") if has_rec else Color("#e5cfa1"))

# 메인 화면 뒤에 보이는 판: 마지막 스테이지 맵에 정답 도미노를 세워 둔 모습
func load_showcase() -> void:
	var i := Rules.LEVELS.size() - 1
	if not level_cache.has(i):
		level_cache[i] = Rules.gen_level(i)
	map = level_cache[i].duplicate(true)
	for t in map.sol:
		for x in t:
			map.doms.append({x = x.x, y = x.y, dir = x.dir, p = x.p})
	phase = "place"
	show_sol = false
	board.build_terrain(map)
	board.build_dynamic()
	board.build_trail([])
	board.show_solution(false)
	snap_camera()
	menu_yaw = 0.0
	cam_man = null

# 메인 화면: 판이 천천히 돌아가는 카메라 (오른쪽 빈 곳에 판이 보이게 살짝 옆으로)
func menu_camera(delta: float) -> void:
	menu_yaw += delta * 0.12
	var vp := get_viewport().get_visible_rect().size
	var full = board.fit_params(Rect2(vp.x * 0.36, 10, vp.x * 0.62, vp.y - 20), vp, 38.0)
	var sz: float = maxf(map.W, map.H) * 1.05 * vp.y / (vp.x * 0.6)
	var shift: float = (vp.x * 0.68 - vp.x / 2.0) * sz / vp.y   # 판을 화면 오른쪽에 두려면 카메라가 보는 곳을 왼쪽으로
	var bx := Vector3(cos(menu_yaw), 0, -sin(menu_yaw))
	cam_man = {focus = Vector3(map.W / 2.0, 0.3, map.H / 2.0) - bx * shift, size = sz, yaw = menu_yaw, pitch = 38.0}

func intro_done() -> void:
	if screen != "intro" or flash_t >= 0:
		return
	flash_t = clock

# 하얗게 밝아졌다가(0.25초) 모드 고르기 화면이 나타나며 다시 맑아짐(0.6초)
func update_flash() -> void:
	if flash_t < 0:
		flash_rect.visible = false
		return
	var q := clock - flash_t
	flash_rect.visible = true
	if q < 250.0:
		flash_rect.color.a = q / 250.0
	else:
		if screen == "intro":
			show_screen("modes")
		flash_rect.color.a = maxf(0.0, 1.0 - (q - 250.0) / 600.0)
		if q > 850.0:
			flash_t = -1.0

# 숨은 개발자 버튼: 처음 화면 제목을 10번 누르면 이번 실행 동안 보임
var dev_taps := 0
var dev_btn: Button
var dev_side_btn: Button
func unlock_dev() -> void:
	dev_on = true
	if tool_btns.has("prev"):
		tool_btns.prev.get_parent().visible = true
	if dev_btn:
		dev_btn.visible = true
	if dev_side_btn:
		dev_side_btn.visible = true

func open_dev() -> void:
	clear_modal("개발자")
	add_text("시험용 도구", true)
	var row := HBoxContainer.new()
	modal_box.add_child(row)
	var opt := OptionButton.new()
	# 도전 모드 STAGE 고르기 (끝없는 모드라 5바퀴, STAGE 45까지)
	for i in range(1, 46):
		opt.add_item("도전, " + stage_name(i), i)
	row.add_child(opt)
	mk_btn("이동", func():
		close_modal()
		new_run()
		stage = opt.get_selected_id()
		dev_fill()
		start_stage(), row)
	var r2 := HBoxContainer.new()
	modal_box.add_child(r2)
	mk_btn("스테이지 전부 열기", func():
		for i in Rules.LEVELS.size():
			stars[i] = int(stars.get(i, 0)) | 1
		write_save()
		say("스테이지 모두 열림"), r2)
	mk_btn("별 기록 지우기", func():
		stars.clear()
		write_save(), r2)
	mk_btn("닫기", close_modal, modal_box)
	modal.visible = true

func refresh_levels() -> void:
	for c in lv_board.get_children():
		if c != lv_token and c != title_grid:
			c.queue_free()
	var total := 0
	var ls: Array = Rules.theme_levels(cur_theme)
	title_head.text = Rules.TNAME[cur_theme]
	# 뱀 모양 길: 윗줄 왼→오, 아랫줄 오→왼 (끝 칸이 보스)
	var n := ls.size()
	lv_pos = [Vector2(50,32),Vector2(131,59),Vector2(211,38),Vector2(295,65),Vector2(382,42),Vector2(390,137),Vector2(304,147),Vector2(218,134),Vector2(137,148),Vector2(55,144)]
	match cur_theme:
		"tutorial": lv_pos=[Vector2(55,44),Vector2(162,55),Vector2(266,39),Vector2(375,59),Vector2(373,144),Vector2(265,134),Vector2(159,148),Vector2(54,142)]
		"normal": lv_pos=[Vector2(50,33),Vector2(132,43),Vector2(214,43),Vector2(296,43),Vector2(380,43),Vector2(380,140),Vector2(296,140),Vector2(214,140),Vector2(137,147),Vector2(55,147)]
		"elec": lv_pos=[Vector2(54,33),Vector2(138,48),Vector2(218,48),Vector2(296,48),Vector2(381,33),Vector2(381,144),Vector2(297,144),Vector2(214,144),Vector2(135,144),Vector2(55,147)]
		"lava": lv_pos=[Vector2(54,33),Vector2(134,57),Vector2(211,34),Vector2(301,52),Vector2(388,39),Vector2(382,142),Vector2(298,132),Vector2(215,150),Vector2(136,140),Vector2(55,147)]
		"mix": lv_pos=[Vector2(55,33),Vector2(136,48),Vector2(215,56),Vector2(293,48),Vector2(378,34),Vector2(378,147),Vector2(295,139),Vector2(215,132),Vector2(135,147),Vector2(55,147)]
	lv_cur = -1
	for k in n:
		var i: int = ls[k]
		var L: Dictionary = Rules.LEVELS[i]
		var m: int = stars.get(i, 0)
		total += star_n(m)
		var ok := unlocked(i)
		if ok and (m & 1) == 0 and lv_cur < 0:
			lv_cur = k
		var kind: String = L.get("kind", "")
		var sz := LV_T + (8 if kind != "" else 0)
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.size = Vector2(sz, sz)
		b.position = lv_pos[k] - b.size / 2.0
		b.disabled = not ok
		for state in ["disabled","hover","pressed","normal"]:
			b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		b.accessibility_name = "%d. %s" % [k+1,L.n]
		lv_board.add_child(b)
		if kind != "":   # 보스 칸: 체스 말 그림
			var ic := TextureRect.new()
			var sheet := AtlasTexture.new()
			sheet.atlas = preload("res://art/title/boss_map.png")
			var row := maxi(0, ["","water","elec","fire"].find(L.get("bweak","")))
			var column := (2 if kind=="boss" else 0) + int(ok)
			sheet.region = Rect2(column*64,row*64,64,64)
			ic.texture = sheet
			ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			ic.size = ic.texture.get_size()
			ic.position = Vector2(floor((sz-ic.size.x)/2), sz/2+14-52)
			ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(ic)
		else:
			var num := shadow_label(str(k + 1), (Color("#fff1cc") if m != 0 else Color("#301a0b")) if ok else Color("#918698"))
			num.add_theme_font_size_override("font_size", 24)
			if m == 0 and ok:
				num.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
			num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			num.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			num.size = b.size
			num.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(num)
		if ok and m!=0:   # 칸 아래 별 세 개: 얻은 별은 금색, 아직 못 얻은 별은 빈 별
			var bits := [1, 4, 2]
			for j in 3:
				var st := TextureRect.new()
				st.texture = icon_tex("star" if m & bits[j] else "star_e")
				st.position = lv_pos[k] + Vector2(-23 + j * 16, 24)
				st.mouse_filter = Control.MOUSE_FILTER_IGNORE
				lv_board.add_child(st)
		var idx := i
		var kk := k
		b.pressed.connect(func():
			lv_last[cur_theme] = kk
			enter_stage(idx, b.get_child(0)))
	title_head.text = Rules.TNAME[cur_theme]+"  ·  "+Rules.LEVELS[ls[lv_cur]].n if lv_cur>=0 else Rules.TNAME[cur_theme]
	title_head.add_theme_font_size_override("font_size",16 if title_head.text.length()>13 else (20 if title_head.text.length()>10 else 24))
	lv_token.visible = false   # 사용자 요청: 판 위 내 말 표시 뺌 (다음 판은 열린 칸으로 보임)
	lv_board.queue_redraw()
	title_info.text = "%d / %d" % [total, n * 3]
	lv_dots.text = ""

# 내 말: 지난번 칸에서 지금 칸까지 한 칸씩 폴짝폴짝 이동한 뒤, 제자리에서 살짝 들썩임
func lv_tok_at(k: int) -> Vector2:
	return lv_pos[k] + Vector2(-13.5, -LV_T / 2.0 - 27)

func lv_place_token() -> void:
	if lv_bob:
		lv_bob.kill()
	var from: int = clampi(lv_last.get(cur_theme, lv_cur), 0, lv_pos.size() - 1)
	lv_last[cur_theme] = lv_cur
	lv_token.position = lv_tok_at(from)
	var tw := create_tween()
	lv_bob = tw
	if from < lv_cur:
		tw.tween_interval(0.35)
		for k in range(from + 1, lv_cur + 1):
			var a := lv_tok_at(k - 1)
			var b := lv_tok_at(k)
			tw.tween_method(func(t: float): lv_token.position = a.lerp(b, t) + Vector2(0, -16 * sin(PI * t)), 0.0, 1.0, 0.28)
	tw.tween_callback(func():
		var bt := create_tween().set_loops()
		lv_bob = bt
		var p := lv_tok_at(lv_cur)
		bt.tween_property(lv_token, "position", p + Vector2(0, -3), 0.45).set_trans(Tween.TRANS_SINE)
		bt.tween_property(lv_token, "position", p, 0.45).set_trans(Tween.TRANS_SINE))

# 판 그림: 바탕 체스판 무늬 + 칸 사이를 잇는 점선 길

func px(x,y,w,h,c):
	var r := Rect2(round(x),round(y),w,h).intersection(Rect2(0,0,440,196))
	if r.has_area(): lv_board.draw_rect(r,Color(c))

func slab_px(x,y,w,h,c):
	if w<11 or h<11:
		px(x-w/2+2,y-h/2,w-4,h,c)
		px(x-w/2,y-h/2+2,w,h-4,c)
		return
	px(x-w/2+5,y-h/2,w-10,h,c)
	px(x-w/2+2,y-h/2+2,w-4,h-4,c)
	px(x-w/2,y-h/2+5,w,h-10,c)

func reeds(x,y):
	for j in 3:
		var h = [13,21,16][j]
		px(x+4*j,y-h,2,h,"588644")
		px(x+4*j,y-h,1,h,"bbca60")
		px(x+4*j-1,y-h-5,4,8,"854524")
		px(x+4*j-1,y-h-5,3,6,"eda749")
	for j in 4:
		px(x-4+j,y-10+2*j,2,6,"8cad4e")
		px(x+13-j,y-10+2*j,2,6,"658c3a")

func lotus(x,y,flower):
	slab_px(x,y+2,22,11,"0e4451")
	slab_px(x,y,22,11,"40915d")
	px(x-7,y-5,12,2,"93bf57")
	px(x+5,y,6,2,"17576b")
	if flower:
		px(x-5,y-6,10,5,"d45b8c")
		px(x-2,y-10,4,8,"ffb5bf")
		px(x-6,y-8,3,4,"fff2d3")
		px(x+3,y-8,3,4,"fff2d3")
		px(x-2,y-5,4,3,"ffd773")

func pillar(x,y,h):
	slab_px(x,y+3,24,10,"0f4457")
	px(x-10,y-4,20,8,"37394d")
	px(x-8,y-h,16,h,"4b5263")
	px(x-8,y-h,10,h,"838493")
	px(x-5,y-h,2,h-2,"b0ab9f")
	px(x-10,y-h-2,20,6,"434259")
	px(x-10,y-h-4,20,5,"bbb29b")
	px(x-9,y-h-5,9,4,"8da855")
	px(x-9,y-h-2,4,6,"607b44")

const REGIONS={
	"tutorial":["435f41","517447","978353","e9c48a","587b40","d5d690"],
	"normal":["343040","403949","827473","c7b59a","805541","e2b77f"],
	"elec":["1e2638","293449","6c7589","9aaec0","35626b","78cacf"],
	"lava":["542338","762f35","443546","a87a69","864233","e77943"],
	"mix":["281e39","352747","932a48","ffbd56","8b304f","ffd675"],
	"pond":["18466a","1b5074","ae683c","ffc36d","537b71","bfd8ac"]}
func evergreen(x,y):
	slab_px(x,y,24,9,"304637")
	px(x-2,y-12,5,13,"643c2e")
	for j in 3:
		for i in 5:
			var w=10-j*2-i
			px(x-w,y-9-j*7-i*2,w*2,3,"203e39")
			px(x-w,y-10-j*7-i*2,w+3,2,"72a548" if j<2 else "94b949")

func cog(x,y,r):
	for j in 8:
		var a=clock*.0006+j*PI/4
		px(x+cos(a)*r-3,y+sin(a)*r-3,6,6,"918075")
	for i in [1.0,.84,.55,.24]:
		var c= "323345" if i==1.0 or i==.55 else "ba894e"
		lv_board.draw_circle(Vector2(x,y),r*i,Color(c))
	px(x-2,y-2,4,4,"f6ca6b")

func torch_at(x,y):
	px(x-2,y-11,5,12,"402331")
	px(x-5,y-14,10,5,"c28649")
	var dy=round(2*sin(clock*.008+x))
	px(x-4,y-22+dy,8,9,"ef542b")
	px(x-1,y-26+dy,4,13,"ff962d")
	px(x-2,y-19,4,6,"ffe887")

func arch():
	var palace=cur_theme=="mix"
	var forge=cur_theme=="lava"
	var metal=cur_theme=="elec"
	var stone="463141" if forge else ("645686" if palace else "66617a")
	var trim="efbc62" if palace else ("c66232" if forge else "b7a797")
	for x in [19,91]:
		px(x-10,88,20,65,"282134")
		px(x-8,88,16,61,stone)
		px(x-6,93,4,49,trim)
		for y in [90,135,145]:
			px(x-11,y,22,5,"372434")
			px(x-11,y,22,3,trim)
		if metal:
			px(x-6,80,12,9,"ffc031")
			px(x-4,77,8,6,"a4fcff")
		elif palace:
			for j in 5: px(x-10+j*2,85-j*3,20-j*4,3,trim)
		elif forge: torch_at(x,90)
		else:
			for j in [-1,0,1]: px(x+j*8-3,79,6,10,stone)
	px(9,87,92,12,"241729")
	px(9,85,92,10,stone)
	px(9,85,92,3,trim)
	for x in [30,72]:
		px(x,95,8,21,"b63243" if not metal else "d59732")
		px(x,111,8,2,"ffd26b")
	slab_px(55,89,22,16,"392038")
	px(49,89,12,4,"ffc248")
	for x in [49,54,59]: px(x,86,2,5,"ffe480")

func landscape():
	var pal=REGIONS[cur_theme]
	px(0,0,440,196,pal[0])
	match cur_theme:
		"tutorial":
			for i in 220:
				var x=(i*71)%440
				var y=(i*i*13+i*29)%193
				px(x,y,11,3,pal[1])
				px(x+3,y-2,2,3,"86a650")
				if i%8==0: px(x+5,y-3,3,3,"f7d47a")
			for p in [[13,43],[33,27],[112,30],[218,103],[314,35],[420,57],[405,29],[19,180],[110,189],[321,192],[421,184],[182,98]]:
				evergreen(p[0],p[1])
			for x in [5,85,188,270,393]:
				px(x,10,42,4,"8b5634")
				for j in 3: px(x+j*20,5,4,11,"c89961")
			for x in [16,91]:
				px(x,85,4,65,"543728")
				px(x,81,4,4,"ffdf64")
				for j in range(13): px(x+4,86+j,19-abs(6-j),1,"ffcd42" if j==6 else "bd413b")
		"normal":
			for j in 13:
				for i in 16: px(i*32-16*(j%2),16*j,30,14,pal[1] if (i+j)%4 else "49414e")
			for y in [0,184]:
				px(0,y,440,12,"231e30")
				for i in 22:
					px(i*20,y,18,9,"776674")
					px(i*20,y,18,2,"b49a82")
			for x in [14,172,257,423]:
				pillar(x,106,20)
				torch_at(x,84)
		"elec":
			for x in range(0,440,44):
				for y in range(0,196,40):
					px(x,y,42,38,pal[1])
					px(x+3,y+3,2,2,"59637a")
			for y in [9,99,189]:
				px(0,y-4,440,9,"101827")
				px(0,y-2,440,2,"a76537")
				px(0,y+2,440,1,"ba8758")
				for i in 5: px(fmod(i*93+clock*.075,440),y,11,2,"77e4f0")
			for p in [[18,48,10],[161,107,10],[190,104,15],[333,92,12],[422,49,12],[266,178,8]]:
				cog(p[0],p[1],p[2])
		"lava":
			for i in 85:
				var x=(i*53)%440
				var y=(i*37)%196
				slab_px(x,y,50,21,pal[1])
				px(x,y,15,2,"be4731")
			for i in 110:
				var x=i*4
				if x<105: continue
				var y=round(93+7*sin(x*.046)+3*cos(x*.18))
				px(x,y,4,13,"ee5623")
				px(x,y+3,4,5,"ffae32")
				if i%4==0: px(x,y+3,4,2,"ffef7d")
			for i in 36:
				var x=(i*71)%440
				var h=7+(i*37)%22
				var y=0 if i%2 else 196-h
				px(x,y,25,h,"281c2e")
				px(x+3,y,18,h-4,"453041")
			for i in 40: px(i*83%440,192-fmod(clock*.025+i*49,192),2,3,"ffb344")
		"mix":
			for i in 23:
				for j in 11:
					if (i+j)%2: px(i*20,j*20,20,20,pal[1])
			for y in [5,184]:
				px(0,y,440,6,"6e4b54")
				px(0,y,440,2,"cc964e")
			for x in [12,173,260,427]:
				for j in 4:
					px(x-11+j*2,107-j*4,22-j*4,4,"966152" if j%2 else "eec672")
				px(x-4,76,8,23,"e1c9b3")
				px(x,76,4,23,"9c8385")
				px(x-7,74,14,5,"e4b158")
				torch_at(x,75)
			for x in [107,214,325]:
				px(x,7,16,22,"a42950")
				px(x,25,16,2,"ffd172")
				px(x+6,13,4,7,"ffd172")
	if cur_theme!="tutorial": arch()

func pond_scene():
	px(0,0,440,196,"18466a")
	for y in 14:
		for x in 15:
			var dx = (x*31+y*13)%440
			var dy = y*14 + (x*37+y*13)%10
			px(dx,dy,16+(x*13+y)%19,5,"1b5074")
			if (x+y)%3==0:
				px(dx+round(2*sin(clock*.002+x)),dy,5+(x*y)%9,1,"418ba2")
				px(dx+10,dy-2,3,1,"639bac")
	for x in 44:
		var depth = roundi(6+4*sin(x*.6)+5*cos(x*.29))
		for side in 2:
			var d=maxi(1,depth+int(abs(x-22)*.4)-4)
			for j in 4:
				var h=maxi(0,d-[0,3,6,9][j])
				px(x*10,0 if side==0 else 196-h,10,h,["112f47","345758","547741","91a552"][j])
	for p in [[8,35],[414,27],[11,182],[417,176],[255,22]]:
		reeds(p[0],p[1])
	for p in [[16,65],[93,23],[185,100],[333,97],[317,181],[423,106],[184,172]]:
		lotus(p[0],p[1],p[0]%2==0)
	pillar(162,111,16)
	pillar(240,108,14)
	pillar(325,42,24)
	# 왕의 수문
	for x in [19,91]: pillar(x,150,54)
	px(11,90,89,10,"39364c")
	px(9,87,93,6,"998e86")
	px(14,85,83,3,"d1b890")
	px(18,85,22,4,"809745")
	px(22,88,6,8,"51703d")
	px(43,82,24,16,"524459")
	px(45,83,20,12,"8f6851")
	px(49,87,12,5,"ffc94c")
	for x in [49,54,59]: px(x,84,2,5,"ffe480")
	for x in [28,76]:
		px(x,100,7,16,"762545")
		px(x+1,100,5,13,"c54d45")
		px(x,111,7,2,"ffc056")
func roads():
	var colors=REGIONS[cur_theme]
	for k in range(1,lv_pos.size()):
		var a:Vector2=lv_pos[k-1]
		var b:Vector2=lv_pos[k]
		var cleared_path = k<=lv_cur or lv_cur<0
		if cur_theme=="mix":
			for j in 3:
				lv_board.draw_line(a,b,[Color("#26172e"),Color("#d49c54"),Color("#9c294a") if cleared_path else Color("#562440")][j],[23,20,16][j])
			for j in range(1,6):
				var center=a.lerp(b,j/6.0)
				for dy in range(-3,4):
					var width=7-abs(dy)*2
					px(center.x-width*.5,center.y+dy,width,1,"de864b" if cleared_path else "80415a")
			continue
		var steps=roundi(a.distance_to(b)/8)
		for j in range(1,steps):
			var p=a.lerp(b,float(j)/steps)
			var w=17 if k==lv_pos.size()/2 else 7
			var h=7 if k==lv_pos.size()/2 else 15
			if cur_theme=="lava":
				slab_px(p.x,p.y,13,13,"231826")
				slab_px(p.x,p.y,11,10,"f2a434" if cleared_path else "93666a")
				slab_px(p.x,p.y,7,6,"442638")
				continue
			if cur_theme=="tutorial":
				slab_px(p.x,p.y,10,10,"815938" if cleared_path else "48503d")
				slab_px(p.x,p.y-2,9,8,"ffdf8c" if cleared_path else "af9c78")
				continue
			px(p.x-w/2,p.y-h/2+3,w,h,"182b40")
			px(p.x-w/2,p.y-h/2,w,h,colors[2] if cleared_path else "585568")
			px(p.x-w/2,p.y-h/2,w,2,colors[3] if cleared_path else "93818a")
			if cur_theme=="elec":
				px(p.x-2,p.y-2,4,4,"ffda61" if cleared_path else "192931")
			elif cur_theme=="pond": px(p.x-1,p.y-h/2+3,2,2,"543848")
	for k in lv_pos.size():
		var p:Vector2=lv_pos[k]
		var done=k<lv_cur or lv_cur<0
		var focus=k==lv_cur
		var w=56 if k>7 else 48
		if k>=8:
			var king := k==9
			var w2 := 56 if king else 48
			if focus:
				for j in range(3,0,-1):
					var glow := Color("#ffc74d",.10)
					lv_board.draw_circle(p+Vector2(0,-9),16+4*j,glow)
			if not king:
				for side in [-1,1]:
					px(p.x+side*18-1,p.y-18,2,25,"383349")
					px(p.x+side*18-2,p.y-21,4,4,"ffc758" if focus else "898b92")
					px(p.x+side*18-4,p.y-16,8,11,"c4782c" if focus else "596878")
					px(p.x+side*18-4,p.y-15,8,7,"ffe09d" if focus else "bec6b9")
			slab_px(p.x,p.y+12,w2+4,24,"102c42")
			slab_px(p.x,p.y+9,w2,24,"241d32")
			slab_px(p.x,p.y+7,w2-2,22,"bd6928" if focus else "58516a")
			slab_px(p.x,p.y+4,w2-2,22,"ffe068" if focus else ("e4ae55" if king else "a6b8c0"))
			slab_px(p.x,p.y+4,w2-8,17,"923846" if king else "354f65")
			if done: slab_px(p.x,p.y+31,48,16,"172237")
			continue
		slab_px(p.x,p.y+6,w+8,48,"102e45")
		slab_px(p.x,p.y+3,w+4,46,"252536")
		slab_px(p.x,p.y+3,w,43,"92552e" if focus else "414456")
		slab_px(p.x,p.y-2,w,42,"ffdf72" if focus else (colors[5] if done else "7f8993"))
		slab_px(p.x,p.y-1,w-4,38,"ffb837" if focus else (colors[4] if done else "39445b"))
		if not focus and cur_theme in ["tutorial","pond"]:
			px(p.x-w/2+4,p.y-22,9,3,"88ad52")
			px(p.x-w/2+3,p.y-20,4,6,"648544")
		if not done: continue
		slab_px(p.x,p.y+31,48,16,"172237")

func lv_draw() -> void:
	if cur_theme=="pond": pond_scene()
	else: landscape()
	roads()
	if lv_cur >= 8:
		var p:Vector2 = lv_pos[lv_cur]
		var py:float = p.y- (44 if lv_cur==9 else 39) + roundf(sin(clock/270.0))
		for j in 4:
			px(p.x-7+j*2,py+j*2,14-j*4,2,"ffda62")
	elif lv_cur >= 0:
		var point: Vector2 = lv_pos[lv_cur].round() - Vector2(0,(38 if lv_cur >= lv_pos.size()-2 and cur_theme != "tutorial" else (29 if lv_cur==0 else 34))+round(1.5*sin(clock/290.0)))
		for j in 4:
			lv_board.draw_rect(Rect2(point+Vector2(-7+j*2,j*2),Vector2(14-j*4,2)),Color("#ffda62"))

# 스테이지 칸 줄 넘기기
func lv_pages() -> int:
	return maxi(1, ceili(title_grid.get_child_count() / float(LV_PER)))

func lv_go(p: int, instant := false) -> void:
	lv_page = clampi(p, 0, lv_pages() - 1)
	var maxoff := maxf(0.0, title_grid.get_child_count() * (LV_W + LV_GAP) - LV_GAP - lv_strip.custom_minimum_size.x)
	var x := -minf(lv_page * LV_PER * (LV_W + LV_GAP), maxoff)
	if instant:
		title_grid.position.x = x
	else:
		create_tween().tween_property(title_grid, "position:x", x, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var dots := ""
	for i in lv_pages():
		dots += "●" if i == lv_page else "○"
	lv_dots.text = dots if lv_pages() > 1 else ""

func lv_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			lv_drag = {x = ev.position.x, off = title_grid.position.x, moved = false}
		elif not lv_drag.is_empty():
			var dx: float = ev.position.x - lv_drag.x
			if lv_drag.moved:
				lv_go(lv_page + (1 if dx < -30 else (-1 if dx > 30 else 0)))
			# moved 표시는 이번 놓기(눌림 판정)가 끝난 뒤 지움
			var was: bool = lv_drag.moved
			lv_drag = {moved = was}
			get_tree().process_frame.connect(func(): lv_drag = {}, CONNECT_ONE_SHOT)
	elif ev is InputEventMouseMotion and lv_drag.has("x"):
		var dx: float = ev.position.x - lv_drag.x
		if absf(dx) > 6:
			lv_drag.moved = true
		if lv_drag.moved:
			title_grid.position.x = lv_drag.off + dx
	elif ev is InputEventScreenDrag and lv_drag.has("x"):
		lv_drag.moved = true

# 테마 고르기: 테마마다 카드 한 장 (모은 별, 잠김 표시)
const THEME_COL := {tutorial = Color("#a8dbc6"), normal = Color("#faf0ce"), pond = Color("#3aa0ff"), elec = Color("#facb42"), lava = Color("#ff6b3d"), mix = Color("#a3827c")}

func select_theme(th: String) -> void:
	if theme_open(th):
		cur_theme = th
		go(func(): show_screen("levels"))
		return
	var prev_theme: String = Rules.THEME_ORDER[Rules.THEME_ORDER.find(th) - 1]
	var count := Rules.theme_levels(prev_theme).size()
	show_modal(Rules.TNAME[th] + " 잠김", "%s %d단계를 클리어하면 열려요." % [Rules.TNAME[prev_theme], count], [["확인",close_modal]])

func refresh_themes() -> void:
	theme_art.clear()
	for c in themes_grid.get_children():
		themes_grid.remove_child(c)
		c.queue_free()
	var total := 0
	var highlighted := false
	for k in Rules.THEME_ORDER.size():
		var th: String = Rules.THEME_ORDER[k]
		var score := theme_star_count(th)
		total += score.x
		var open := theme_open(th)
		var current := open and not highlighted and not cleared(Rules.theme_levels(th)[-1])
		highlighted = highlighted or current
		var card := mk_btn("",select_theme.bind(th),themes_grid)
		card.custom_minimum_size = Vector2(144,98)
		card.accessibility_name = Rules.TNAME[th] + (" 별 %d/%d" % [score.x,score.y] if open else " 잠김")
		var rim := GOLD if current else (WOOD if open else STONE_D)
		card.add_theme_stylebox_override("normal",pix_box(rim))
		card.add_theme_stylebox_override("hover",pix_box(GOLD_H if open else STONE_H))
		card.add_theme_stylebox_override("pressed",pix_box(GOLD_P if open else STONE_P))
		var art := Control.new()
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		art.set_anchors_preset(Control.PRESET_FULL_RECT)
		art.draw.connect(draw_theme.bind(art,k,open,current,score))
		card.add_child(art)
		theme_art.append(art)
	theme_total.text = "%d / %d" % [total,Rules.LEVELS.size()*3]

func draw_theme(art: Control, k: int, open: bool, current: bool, score: Vector2i) -> void:
	var th: String = Rules.THEME_ORDER[k]
	var tint: Color = THEME_COL[th]
	var sky := Color("#201b29").lerp(tint,0.16 if open else 0.08)
	art.draw_rect(Rect2(3,3,138,65),sky)
	art.draw_texture_rect_region(preload("res://art/title/themes.png"),Rect2(4,3,136,64),Rect2(136 * theme_frame,k*64,136,64),Color.WHITE if open else Color(0.82,0.82,0.86))
	var ink := Color("#301a0b") if current else Color("#fff1cc")
	var name_: String = Rules.TNAME[th]
	art.draw_string(font_bold,Vector2(12,86),name_,HORIZONTAL_ALIGNMENT_LEFT,-1,12,ink)
	if open:
		art.draw_texture(icon_tex("star"),Vector2(74,75))
		art.draw_string(font_bold,Vector2(90,86),"%d/%d"%[score.x,score.y],HORIZONTAL_ALIGNMENT_RIGHT,44,12,ink)
	else:
		art.draw_texture(icon_x("lock",2),Vector2(112,72))

# =====================================================================
# 화면 전환 (저주받은 보드게임 컨셉), 세 가지:
#  "flip"  평소: 누른 곳부터 체스판 칸이 물결처럼 뒤집히며 덮었다가, 다시 뒤집히며 새 화면이 드러남
#  "box"   Game Start: 낡은 보드게임 상자 뚜껑이 '쿵' 닫혔다가 위로 열림
#  "piece" 스테이지 입장: 거대한 체스말 그림자가 화면 쪽으로 '쿵' 쓰러져 덮고, 먼지가 걷히며 판이 나타남
# 공통 흐름: 덮기(tr_cover ms) → 다음 화면으로 바꾸기(cb) → 걷기(tr_open ms)
# =====================================================================
const TR_CELL := 30.0            # 체스판 한 칸 크기 (480x270 화면이 16x9칸)
const TR_FLIP := 110.0           # 칸 하나가 뒤집히는 시간(ms)
const TR_WAVE := 16.0            # 물결이 한 칸 퍼지는 데 걸리는 시간(ms)
const TR_DARK := Color(0.10, 0.075, 0.06)
const TR_LIGHT := Color(0.24, 0.18, 0.13)
const TR_GOLD := Color(0.66, 0.52, 0.30)
var curtain: Control
var tr_t0 := -1.0
var tr_cb = null
var tr_kind := "flip"
var tr_org := Vector2.ZERO       # 물결이 시작되는 곳(누른 자리)
var tr_cover := 360.0
var tr_open := 360.0
var tr_sounds := {}              # 이미 낸 소리 (한 번씩만)

func go(cb: Callable, kind := "flip") -> void:
	if tr_t0 >= 0:
		return
	tr_t0 = clock
	tr_cb = cb
	tr_kind = kind
	tr_sounds = {}
	tr_org = curtain.get_local_mouse_position()
	match kind:
		"flip":
			# 가장 먼 칸까지 물결이 닿는 시간 + 뒤집히는 시간
			var far := 0.0
			for c in [Vector2.ZERO, Vector2(curtain.size.x, 0), Vector2(0, curtain.size.y), curtain.size]:
				far = maxf(far, tr_org.distance_to(c) / TR_CELL)
			tr_cover = far * TR_WAVE + TR_FLIP
			tr_open = tr_cover
		"box":
			tr_cover = 330.0 + 180.0     # 떨어져 닫힘 + 쿵 하고 잠깐 멈춤
			tr_open = 420.0
		"piece":
			tr_cover = 520.0 + 140.0
			tr_open = 650.0
	curtain.visible = true
	curtain.mouse_filter = Control.MOUSE_FILTER_STOP

# =====================================================================
# 개발사 로고 화면: 어두운 바탕에 로고가 서서히 나타났다가 (0.8초), 잠시 머문 뒤
# 체스판 칸 뒤집기 전환으로 메인 화면으로 넘어감. 아무 데나 누르면 바로 넘어감
# =====================================================================
const LOGO_IN := 800.0
const LOGO_HOLD := 2200.0
const LOGO_BG := Color8(253, 253, 253)   # 로고 그림 바탕색과 똑같이
var logo_layer: CanvasLayer
var logo_img: TextureRect
var logo_t0 := 0.0
var logo_left := false

func show_logo() -> void:
	logo_layer = CanvasLayer.new()
	logo_layer.layer = 45          # 메뉴보다 위, 화면 전환(50)보다 아래
	add_child(logo_layer)
	var bg := ColorRect.new()
	bg.color = LOGO_BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	bg.gui_input.connect(func(ev):
		if (ev is InputEventMouseButton or ev is InputEventScreenTouch) and ev.pressed:
			leave_logo())
	logo_layer.add_child(bg)
	logo_img = TextureRect.new()
	logo_img.texture = load("res://art/brand/logo.png")
	logo_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo_img.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS   # 로고는 도트 그림이 아니라 부드럽게
	logo_img.set_anchors_preset(Control.PRESET_FULL_RECT)
	logo_img.offset_top = 68
	logo_img.offset_bottom = -68
	logo_img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	logo_img.modulate.a = 0.0
	logo_layer.add_child(logo_img)
	logo_t0 = clock

func update_logo() -> void:
	if logo_layer == null or logo_left:
		return
	var q := clock - logo_t0
	var r := clampf(q / LOGO_IN, 0.0, 1.0)
	logo_img.modulate.a = r * r * (3.0 - 2.0 * r)
	if q > LOGO_IN + LOGO_HOLD:
		leave_logo()

func leave_logo() -> void:
	if logo_left:
		return
	logo_left = true
	logo_img.modulate.a = 1.0
	go(func():
		logo_layer.queue_free()
		logo_layer = null)
	tr_org = curtain.size / 2   # 물결은 화면 가운데서 퍼짐
	# 가운데서 퍼지면 덮는 시간이 짧아지므로 다시 계산
	var far := 0.0
	for c in [Vector2.ZERO, Vector2(curtain.size.x, 0), Vector2(0, curtain.size.y), curtain.size]:
		far = maxf(far, tr_org.distance_to(c) / TR_CELL)
	tr_cover = far * TR_WAVE + TR_FLIP
	tr_open = tr_cover

func build_curtain() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	curtain = Control.new()
	curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
	curtain.visible = false
	curtain.draw.connect(_draw_curtain)
	layer.add_child(curtain)

func tr_sound(key: String, f: Callable) -> void:
	if not tr_sounds.has(key):
		tr_sounds[key] = true
		f.call()

func tr_thud() -> void:
	sfx.play("box_thud", -2.0)

# 매 프레임: 소리, 덮기가 끝나면 화면 바꾸기, 다 걷히면 끝
func update_curtain() -> void:
	if tr_t0 < 0:
		return
	var q := clock - tr_t0
	match tr_kind:
		"flip":
			# 물결이 퍼지는 동안 '타닥타닥' (칸 수만큼 다 내면 시끄러워서 몇 번만)
			for i in 5:
				if q > i * tr_cover / 5.0:
					tr_sound("f%d" % i, func(): sfx.play("domino", -8.0, 1.0 + i * 0.06))
			if q > tr_cover + 40:
				for i in 3:
					if q > tr_cover + 40 + i * tr_open / 4.0:
						tr_sound("o%d" % i, func(): sfx.play("domino", -10.0, 1.25 - i * 0.06))
		"box":
			if q > 120:   # 소리 파일의 '쿵'이 0.2초쯤 뒤에 나서 미리 틀어 뚜껑 닫히는 때(330)에 맞춤
				tr_sound("thud", tr_thud)
			if q > tr_cover + 60:
				tr_sound("creak", func(): sfx.play("creak", -8.0, 1.1))
		"piece":
			if q > 60:
				tr_sound("creak", func(): sfx.play("creak", -6.0, 0.9))
			if q > 320:   # 킹이 쓰러지는 '쿠웅' (소리 앞부분이 0.2초쯤 깔려서 미리 틂)
				tr_sound("thud", func(): sfx.play("break_boss", -3.0))
	if q >= tr_cover and tr_cb != null:
		var cb: Callable = tr_cb
		tr_cb = null
		cb.call()
	if q > tr_cover + tr_open:
		tr_t0 = -1.0
		curtain.visible = false
		curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	curtain.queue_redraw()

func _draw_curtain() -> void:
	if tr_t0 < 0:
		return
	var q := clock - tr_t0
	match tr_kind:
		"flip": _draw_flip(q)
		"box": _draw_box(q)
		"piece": _draw_piece(q)

# 흔들림: 쿵 한 뒤 잠깐 화면이 덜컹 (정수 칸으로 움직여 도트가 번지지 않게)
func tr_shake(q: float, at: float, amp: float) -> Vector2:
	var r := (q - at) / 220.0
	if r < 0.0 or r > 1.0:
		return Vector2.ZERO
	var k := amp * (1.0 - r)
	return Vector2(roundf(sin(q * 0.11) * k), roundf(cos(q * 0.083) * k * 0.6))

# --- 체스판 칸 뒤집기 ---
func _draw_flip(q: float) -> void:
	var vp := curtain.size
	var nx := int(ceilf(vp.x / TR_CELL))
	var ny := int(ceilf(vp.y / TR_CELL))
	var opening := q >= tr_cover
	var qq := q - tr_cover if opening else q
	for j in ny:
		for i in nx:
			var p := Vector2(i * TR_CELL, j * TR_CELL)
			var d := (p + Vector2(TR_CELL, TR_CELL) / 2).distance_to(tr_org) / TR_CELL
			var r := clampf((qq - d * TR_WAVE) / TR_FLIP, 0.0, 1.0)
			# 덮을 땐 0→1 (칸이 뒤집혀 나타남), 걷을 땐 1→0 (다시 뒤집혀 사라짐)
			var s := r if not opening else 1.0 - r
			if s <= 0.0:
				continue
			# 카드처럼 가로로 납작해졌다 펴짐: 폭을 정수로 맞춤
			var w := roundf(TR_CELL * s)
			if w < 2:
				continue
			var x := p.x + roundf((TR_CELL - w) / 2)
			var dark := (i + j) % 2 == 0
			var col := TR_DARK if dark else TR_LIGHT
			if s < 0.999:
				col = col.lightened(0.25 * (1.0 - s))   # 뒤집히는 중엔 옆면이 빛을 받음
			curtain.draw_rect(Rect2(x, p.y, w, TR_CELL), col)
			if s >= 0.999:
				# 칸 테두리 한 점 (아래·오른쪽 어둡게, 위·왼쪽 밝게) 로 돌판 느낌
				curtain.draw_rect(Rect2(x, p.y, w, 1), col.lightened(0.12))
				curtain.draw_rect(Rect2(x, p.y + TR_CELL - 1, w, 1), col.darkened(0.35))
				if not dark:
					curtain.draw_rect(Rect2(x + 13, p.y + 13, 4, 4), col.darkened(0.2))

# --- 보드게임 상자 뚜껑 ---
func _draw_lid(r: Rect2) -> void:
	var o := Color(0.05, 0.035, 0.03)
	curtain.draw_rect(r, o)
	var inner := r.grow(-3)
	curtain.draw_rect(inner, Color(0.20, 0.13, 0.09))
	# 닳은 결: 가로 줄무늬 몇 개
	for k in 9:
		var y := inner.position.y + 14 + k * 28
		curtain.draw_rect(Rect2(inner.position.x, y, inner.size.x, 1), Color(0.16, 0.10, 0.07))
	# 금색 테두리 띠와 모서리 쇠장식
	curtain.draw_rect(Rect2(inner.position + Vector2(8, 8), inner.size - Vector2(16, 16)), TR_GOLD, false, 2)
	curtain.draw_rect(Rect2(inner.position + Vector2(13, 13), inner.size - Vector2(26, 26)), TR_GOLD.darkened(0.5), false, 1)
	for c in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
		var cp: Vector2 = inner.position + (inner.size - Vector2(18, 18)) * c
		curtain.draw_rect(Rect2(cp, Vector2(18, 18)), Color(0.36, 0.30, 0.24))
		curtain.draw_rect(Rect2(cp + Vector2(7, 7), Vector2(4, 4)), Color(0.12, 0.10, 0.08))
	# 가운데: 체스판 문양 + 제목
	var mid := r.get_center()
	for j in 4:
		for i in 4:
			var cc := TR_GOLD if (i + j) % 2 == 0 else Color(0.12, 0.08, 0.06)
			curtain.draw_rect(Rect2(mid + Vector2(-24 + i * 12, -88 + j * 12), Vector2(12, 12)), cc)
	var font: Font = font_bold
	for k in 2:
		var txt: String = ["Elements", "Domino"][k]
		var fs := 36
		var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var pos := Vector2(roundf(mid.x - tw / 2), roundf(mid.y + 2 + k * 40))
		curtain.draw_string(font, pos + Vector2(0, 2), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, 0.8))
		curtain.draw_string(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, TR_GOLD.lightened(0.2))

func _draw_box(q: float) -> void:
	var vp := curtain.size
	var full := Rect2(Vector2(-6, -6), vp + Vector2(12, 12))
	if q < 330:
		# 위에서 크게 내려오며 닫힘 (점점 작아져 화면에 딱 맞음) + 아래 그림자가 짙어짐
		var r := q / 330.0
		var e := r * r
		curtain.draw_rect(Rect2(Vector2.ZERO, vp), Color(0, 0, 0, 0.55 * e))
		var sc := 1.35 - 0.35 * e
		var sz := full.size * sc
		var lr := Rect2((vp - sz) / 2 + Vector2(0, -vp.y * 0.25 * (1.0 - e)), sz)
		lr.position = lr.position.round()
		lr.size = lr.size.round()
		_draw_lid(lr)
	elif q < tr_cover:
		var sh := tr_shake(q, 330, 4)
		_draw_lid(Rect2(full.position + sh, full.size))
		# 쿵 할 때 가장자리에서 먼지가 퍼짐
		_draw_dust(q - 330, vp, 0.6)
	else:
		# 뚜껑이 위로 열리며 살짝 기울어짐
		var r2 := clampf((q - tr_cover) / tr_open, 0.0, 1.0)
		var e2 := r2 * r2
		curtain.draw_rect(Rect2(Vector2.ZERO, vp), Color(0, 0, 0, 0.55 * (1.0 - r2)))
		curtain.draw_set_transform(Vector2(0, roundf(-vp.y * 1.15 * e2)), -0.12 * e2, Vector2.ONE)
		_draw_lid(full)
		curtain.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

# 먼지: 화면 아래쪽에서 도트 알갱이가 퍼지며 사라짐 (같은 순서로 나오게 정해진 난수)
func _draw_dust(t: float, vp: Vector2, amount: float) -> void:
	var r := clampf(t / 600.0, 0.0, 1.0)
	if r >= 1.0:
		return
	var n := int(70 * amount)
	for k in n:
		var h1 := fposmod(sin(k * 12.9898) * 43758.5453, 1.0)
		var h2 := fposmod(sin(k * 78.233) * 12543.137, 1.0)
		var h3 := fposmod(sin(k * 39.425) * 24634.633, 1.0)
		var x0 := h1 * vp.x
		var y0 := vp.y - h2 * 30.0
		var dir := Vector2((h1 - 0.5) * 2.0, -0.4 - h3)
		var p := Vector2(x0, y0) + dir * 70.0 * (1.0 - (1.0 - r) * (1.0 - r))
		var sz := 2.0 + floorf(h3 * 3.0)
		curtain.draw_rect(Rect2(p.round(), Vector2(sz, sz)), Color(0.55, 0.50, 0.44, 0.75 * (1.0 - r)))

# --- 거대한 체스말(킹) 그림자: 네모 블록을 쌓아 만든 실루엣 ---
# 단위 하나 = 1, 바닥 가운데가 (0,0), 위가 -y
const KING_SHAPE := [
	Rect2(-9, -2, 18, 2), Rect2(-8, -4, 16, 2), Rect2(-6, -6, 12, 2),     # 받침
	Rect2(-4, -16, 8, 10), Rect2(-5, -18, 10, 2),                          # 몸통, 띠
	Rect2(-3, -22, 6, 4), Rect2(-5, -24, 10, 2), Rect2(-6, -26, 12, 2),    # 목, 왕관
	Rect2(-1, -31, 2, 5), Rect2(-3, -29.5, 6, 2),                          # 십자가
]

func _draw_king(base: Vector2, unit: float, col: Color, rim: Color) -> void:
	for rr in KING_SHAPE:
		var r: Rect2 = rr
		var a := Rect2(base + r.position * unit, r.size * unit)
		a.position = a.position.round()
		a.size = a.size.round()
		curtain.draw_rect(a.grow(1), rim)
	for rr in KING_SHAPE:
		var r: Rect2 = rr
		var a := Rect2(base + r.position * unit, r.size * unit)
		a.position = a.position.round()
		a.size = a.size.round()
		curtain.draw_rect(a, col)

func _draw_piece(q: float) -> void:
	var vp := curtain.size
	var col := Color(0.035, 0.03, 0.04)
	if q < 520:
		# 1) 화면 안쪽 멀리 서 있던 말이 흔들리다 (0~200ms)
		# 2) 화면 쪽으로 쓰러짐: 위쪽이 다가오며 점점 커져 화면을 덮음
		var dim := clampf(q / 300.0, 0.0, 1.0)
		curtain.draw_rect(Rect2(Vector2.ZERO, vp), Color(0, 0, 0, 0.35 * dim))
		var r := clampf((q - 160.0) / 360.0, 0.0, 1.0)
		var e := r * r * r
		var wob := sin(q * 0.05) * 0.06 * (1.0 - r) * (1.0 if q < 200 else 0.4)
		var unit := 4.0 * pow(18.0, e)                     # 다가올수록 기하급수로 커짐
		var base := Vector2(vp.x / 2, vp.y - 6 + e * vp.y * 1.4)  # 쓰러지며 아래로 내려감(머리가 화면 쪽으로)
		curtain.draw_set_transform(base, wob, Vector2.ONE)
		_draw_king(Vector2.ZERO, unit, col, TR_GOLD.darkened(0.45))
		curtain.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		if r > 0.8:
			curtain.draw_rect(Rect2(Vector2.ZERO, vp), Color(col, (r - 0.8) / 0.2))
	elif q < tr_cover:
		var sh := tr_shake(q, 520, 5)
		curtain.draw_rect(Rect2(sh - Vector2(8, 8), vp + Vector2(16, 16)), col)
	else:
		# 먼지가 걷히며 판이 나타남: 어둠이 옅어지고 먼지 알갱이가 흩어짐
		var t := q - tr_cover
		var r2 := clampf(t / tr_open, 0.0, 1.0)
		curtain.draw_rect(Rect2(Vector2.ZERO, vp), Color(col, 1.0 - r2 * r2 * (3.0 - 2.0 * r2)))
		var n := 90
		for k in n:
			var h1 := fposmod(sin(k * 12.9898) * 43758.5453, 1.0)
			var h2 := fposmod(sin(k * 78.233) * 12543.137, 1.0)
			var h3 := fposmod(sin(k * 39.425) * 24634.633, 1.0)
			var p := Vector2(h1 * vp.x, h2 * vp.y) + Vector2((h3 - 0.5) * 60.0, -30.0 - h3 * 40.0) * r2
			var sz := 2.0 + floorf(h3 * 3.0)
			var a := clampf(1.0 - r2 * 1.1, 0.0, 1.0) * (0.4 + 0.5 * h2)
			curtain.draw_rect(Rect2(p.round(), Vector2(sz, sz)), Color(0.62, 0.56, 0.48, a))

# =====================================================================
# 게임 가이드: 탭 3개 (조작 / 속성 / 적)
# =====================================================================
var guide: Control
var guide_pages := []
var guide_tabs := []

# 첫 화면은 가로 480, 세로 270 기준으로 가운데를 고정하고 양옆 궁전을 더 보여 준다.
var title_stage: Control
var title_chain: Sprite2D
var title_settings: Button
var title_time := 0.0

func layout_title() -> void:
	var area := menu_box.size
	if area.x <= 0 or area.y <= 0:
		return
	var k := minf(area.x / 480.0, area.y / 270.0)
	title_stage.scale = Vector2.ONE * k
	title_stage.position = ((area - title_stage.size * k) / 2).round()
	title_settings.position.x = floorf(480 + title_stage.position.x / k - title_settings.size.x - 16)

func update_title_fx(delta: float) -> void:
	if not menu_box.is_visible_in_tree() or logo_layer != null:
		return
	# 20fps로 그린 5초 동작 뒤에는 가만히 두어 메뉴를 고를 시간을 준다.
	title_time = fmod(title_time + delta, 9.0)
	title_chain.frame = mini(99, int(title_time * 20.0))

func build_home() -> void:
	menu_box = Control.new()
	menu_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	title.add_child(menu_box)
	var backing := ColorRect.new()
	backing.color = Color("#18101d")
	backing.set_anchors_preset(Control.PRESET_FULL_RECT)
	backing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_box.add_child(backing)
	title_stage = Control.new()
	title_stage.size = Vector2(480, 270)
	title_stage.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	menu_box.add_child(title_stage)
	var room := Sprite2D.new()
	room.texture = preload("res://art/title/court.png")
	room.position = Vector2(240, 135)
	room.scale = Vector2(2, 2)
	title_stage.add_child(room)
	title_chain = Sprite2D.new()
	title_chain.texture = preload("res://art/title/cascade.png")
	title_chain.hframes = 10
	title_chain.vframes = 10
	# 크기를 바꿔도 발밑 그림자는 체스판의 같은 줄에 두기
	var chain_scale := 1.6
	title_chain.position = Vector2(240, roundf(195 - 35 * chain_scale))
	title_chain.scale = Vector2.ONE * chain_scale
	title_stage.add_child(title_chain)
	if "--livebg" in OS.get_cmdline_user_args():
		backing.hide()
		room.hide()
		title_chain.hide()
	else:
		# 궁전으로 덮인 동안에는 뒤의 3D 뷰포트를 렌더링하지 않는다.
		menu_box.visibility_changed.connect(func(): view3d.visible = not menu_box.is_visible_in_tree())
		view3d.visible = not menu_box.is_visible_in_tree()
	var wordmark := Label.new()
	wordmark.text = "도미노 메이트"
	wordmark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wordmark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	wordmark.add_theme_font_override("font", font_bold)
	wordmark.add_theme_font_size_override("font_size", 36)
	wordmark.add_theme_color_override("font_color", Color("#fff1cc"))
	wordmark.add_theme_color_override("font_shadow_color", Color("#140f1b"))
	wordmark.add_theme_constant_override("shadow_offset_y", 3)
	wordmark.mouse_filter = Control.MOUSE_FILTER_STOP
	wordmark.position = Vector2(89, 13)
	wordmark.size = Vector2(302, 52)
	wordmark.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.pressed:
			dev_taps += 1
			if dev_taps >= 10:
				unlock_dev())
	title_stage.add_child(wordmark)
	var sub := Label.new()
	sub.text = "D O M I N O   M A T E"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_override("font", font_bold)
	sub.add_theme_font_size_override("font_size", 12)
	sub.add_theme_color_override("font_color", Color("#facb42"))
	sub.add_theme_color_override("font_outline_color", Color("#18101d"))
	sub.add_theme_constant_override("outline_size", 3)
	sub.position = Vector2(0, 65)
	sub.size = Vector2(480, 18)
	title_stage.add_child(sub)
	var guide := menu_btn("가이드", true, open_guide, title_stage)
	guide.icon = preload("res://art/title/book.png")
	guide.position = Vector2(40, 215)
	var skins := menu_btn("꾸미기", true, open_skins, title_stage)
	skins.icon = preload("res://art/title/tiles.png")
	skins.position = Vector2(344, 215)
	for b in [guide, skins]:
		b.size = Vector2(96, 44)
		b.add_theme_font_override("font", font_bold)
		b.add_theme_font_size_override("font_size", 12)
		b.add_theme_constant_override("h_separation", 7)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		for state in ["normal", "hover", "pressed"]:
			var face: StyleBox = b.get_theme_stylebox(state)
			face.content_margin_left = 17
			face.content_margin_right = 17
	var start := menu_btn("게임 시작", false, func(): go(func(): show_screen("intro"), "box"), title_stage)
	start.add_theme_font_override("font", font_bold)
	start.add_theme_font_size_override("font_size", 24)
	start.position = Vector2(150, 210)
	start.size = Vector2(180, 52)
	title_settings = menu_btn("", true, open_settings, title_stage)
	title_settings.icon = preload("res://art/title/gear.png")
	title_settings.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_settings.accessibility_name = "설정"
	title_settings.position.y = 12
	title_settings.add_theme_constant_override("icon_max_width", 15)
	title_settings.size = Vector2(34, 34)
	menu_box.resized.connect(layout_title)
	layout_title()

# ----- 설정 창 (시작 화면에서 엶): 언어 · 음량 · 배경음악 · 효과음 · 진동 -----
# 언어는 시안: 처음 켤 땐 폰 언어(한국어면 한국어, 아니면 English)로 자동, 여기서 바꿈. 번역은 아직 없음
var settings: Control
var lang := "ko"

func open_settings() -> void:
	if settings == null:
		build_settings()
	refresh_settings()
	settings.visible = true

var set_btns := {}

func build_settings() -> void:
	settings = dim_layer()
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", pix_box(WSLAB, Vector2(12, 8)))
	pc.custom_minimum_size = Vector2(250, 0)
	settings.get_child(1).add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 7)
	pc.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	var t := shadow_label("설정", Color("#facb42"))
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	icon_btn("close", func(): settings.visible = false, head)
	# 언어: 두 칸 중 고른 쪽이 금색
	var lr := set_row(v, "언어 / Language")
	lr.visible = false   # 번역표 만들기 전까지 숨김 (사용자 결정)
	for k in [["ko", "한국어"], ["en", "English"]]:
		var b := mk_btn(k[1], func():
			lang = k[0]
			refresh_settings(), lr)
		b.custom_minimum_size = Vector2(64, 22)
		set_btns["lang_" + k[0]] = b
	# 음량
	var vr := set_row(v, "음량")
	var sl := HSlider.new()
	sl.min_value = 0
	sl.max_value = 10
	sl.step = 1
	sl.value = round(volume * 10)
	sl.custom_minimum_size = Vector2(131, 22)
	sl.focus_mode = Control.FOCUS_NONE
	pix_slider(sl)
	sl.value_changed.connect(func(x):
		volume = x / 10.0
		apply_volume()
		sfx.play("domino", -4.0, 1.2))
	sl.drag_ended.connect(func(_c): write_save())
	vr.add_child(sl)
	set_btns.music = set_toggle(v, "배경음악", func():
		sfx.music_on = not sfx.music_on
		write_save())
	set_btns.sound = set_toggle(v, "효과음", func():
		sfx.mute = not sfx.mute
		write_save())
	set_btns.vib = set_toggle(v, "진동", func():
		vib_on = not vib_on
		write_save()
		buzz(30, 0.6))

func set_row(parent: Node, label: String) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 3)
	parent.add_child(r)
	var l := Label.new()
	l.text = label
	l.custom_minimum_size = Vector2(100, 0)
	l.add_theme_color_override("font_color", Color("#e5cfa1"))
	r.add_child(l)
	return r

func set_toggle(parent: Node, label: String, cb: Callable) -> Button:
	var r := set_row(parent, label)
	var b := mk_btn("", func():
		cb.call()
		refresh_settings(), r)
	b.custom_minimum_size = Vector2(64, 22)
	return b

func refresh_settings() -> void:
	for k in ["ko", "en"]:
		var b: Button = set_btns["lang_" + k]
		var on: bool = lang == k
		for st in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, pix_box(GOLD if on else WOOD))
		for fc in ["font_color", "font_hover_color", "font_pressed_color"]:
			b.add_theme_color_override(fc, Color("#301a0b") if on else Color("#faf0ce"))
	for k in [["music", sfx.music_on], ["sound", not sfx.mute], ["vib", vib_on]]:
		set_pill(set_btns[k[0]], k[1])

# =====================================================================
#  도미노 꾸밈(스킨): 속성마다 따로 3단계 (사용자 결정 12-15)
#   0 기본 = 처음부터
#   1 강화 = 그 속성 도미노로 적 30마리 처치
#   2 최종 = 스테이지 모드 그 속성 테마 판 별 전부(무속성=노말, 불=용암, 물=연못, 전기=공장)
#            또는 도전 모드 STAGE 18 도달
#   얻은 단계 중 하나를 골라 끼움 → 내 도미노 모양이 바뀜 (그림: art/skins, tools/skins/make_skins.py)
# =====================================================================
const SKIN_KEYS := ["none", "fire", "water", "elec"]
const SKIN_THEME := {none = "normal", fire = "lava", water = "pond", elec = "elec"}
const SKIN_KILLS := 30
const SKIN_STAGE := 18
# 단계 이름 (속성마다 다름)
const SKIN_NAMES := {none = ["석판", "금장", "왕관"], fire = ["불씨", "화염", "업화"], water = ["물방울", "물결", "심해"], elec = ["섬광", "번개", "뇌전"]}
var skin_kills := {none = 0, fire = 0, water = 0, elec = 0}
var skin_eq := {none = 0, fire = 0, water = 0, elec = 0}     # 끼운 단계
var skin_seen := {none = 0, fire = 0, water = 0, elec = 0}   # 알림을 이미 띄운 가장 높은 단계
var skins_box: Control
var skins_tab := "none"

func skey(el: String) -> String:
	return "none" if el == "" else el

# 테마의 별: [얻은 수, 전체 수]
func theme_star_count(th: String) -> Vector2i:
	var got := 0
	var ls: Array = Rules.theme_levels(th)
	for i in ls:
		var b: int = int(stars.get(i, 0))
		got += (b & 1) + ((b >> 1) & 1) + ((b >> 2) & 1)
	return Vector2i(got, ls.size() * 3)

func skin_open(k: String, tier: int) -> bool:
	match tier:
		0:
			return true
		1:
			return skin_kills[k] >= SKIN_KILLS
		_:
			var sc := theme_star_count(SKIN_THEME[k])
			return (sc.y > 0 and sc.x >= sc.y) or best.stage >= SKIN_STAGE

# 새로 열린 단계가 있으면 한 번만 알림
func check_skin_unlocks() -> void:
	for k in SKIN_KEYS:
		for tier in [1, 2]:
			if skin_open(k, tier) and skin_seen[k] < tier:
				skin_seen[k] = tier
				say("새 꾸밈: %s 도미노 '%s', 도미노 꾸미기에서 끼우기" % [Rules.EL["" if k == "none" else k].n, SKIN_NAMES[k][tier]])

func open_skins() -> void:
	if skins_box == null:
		skins_box = dim_layer()
	refresh_skins()
	skins_box.visible = true

func refresh_skins() -> void:
	var cc: Node = skins_box.get_child(1)
	for n in cc.get_children():
		n.queue_free()
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", pix_box(WSLAB, Vector2(10, 7)))
	pc.custom_minimum_size = Vector2(420, 0)
	cc.add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	pc.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	var t := shadow_label("도미노 꾸미기", Color("#facb42"))
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	icon_btn("close", func(): skins_box.visible = false, head)
	# 속성 탭
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 4)
	v.add_child(tabs)
	for k in SKIN_KEYS:
		var on: bool = k == skins_tab
		var b := mk_btn(Rules.EL["" if k == "none" else k].n, func():
			skins_tab = k
			sfx.play("click", -6.0)
			refresh_skins(), tabs)
		b.custom_minimum_size = Vector2(0, 24)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for st in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, pix_box(GOLD if on else WOOD))
		for fc in ["font_color", "font_hover_color", "font_pressed_color"]:
			b.add_theme_color_override(fc, Color("#301a0b") if on else Color("#faf0ce"))
	# 단계 카드 3장
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	var k: String = skins_tab
	for tier in 3:
		var open := skin_open(k, tier)
		var eq: bool = skin_eq[k] == tier
		var card := Button.new()
		card.focus_mode = Control.FOCUS_NONE
		card.custom_minimum_size = Vector2(130, 150)
		# 고른 단계는 금색 테두리로만 표시 (바탕은 모두 같은 돌판)
		var st_sel := StyleBoxFlat.new()
		st_sel.bg_color = Color("#2b252f")
		st_sel.border_color = Color("#facb42")
		st_sel.set_border_width_all(2)
		for stn in ["normal", "hover", "pressed"]:
			card.add_theme_stylebox_override(stn, st_sel if eq else pix_box(PAPER2, Vector2(4, 4)))
		row.add_child(card)
		var cv := VBoxContainer.new()
		cv.set_anchors_preset(Control.PRESET_FULL_RECT)
		cv.offset_left = 4
		cv.offset_right = -4
		cv.offset_top = 4
		cv.offset_bottom = -4
		cv.add_theme_constant_override("separation", 0)
		cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(cv)
		# 잠긴 단계는 이름도 가림 (신비감)
		var nm := res_label(SKIN_NAMES[k][tier] if open else "? ? ?", Color("#facb42") if open else Color("#817783"))
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cv.add_child(nm)
		# 미리보기: 게임 속 도미노를 그대로 만들어 작은 3D 화면에서 천천히 돌려 보여 줌 (점 크기도 게임과 같음)
		var svc := SubViewportContainer.new()
		svc.stretch = true
		svc.custom_minimum_size = Vector2(122, 104)
		svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cv.add_child(svc)
		var svp := SubViewport.new()
		svp.own_world_3d = true
		svp.transparent_bg = true
		svp.msaa_3d = Viewport.MSAA_DISABLED
		svc.add_child(svp)
		var cam3 := Camera3D.new()
		cam3.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam3.size = 2.25
		svp.add_child(cam3)
		cam3.look_at_from_position(Vector3(0, 1.45, 2.6), Vector3(0, 0.62, 0))
		var turn := Node3D.new()
		svp.add_child(turn)
		var dm := board.make_domino(turn, {k = "n", el = "" if k == "none" else k, id = -1, skin = tier}, false)
		dm.rotation.y = PI / 2   # 앞면이 화면 쪽
		dm.position = Vector3(0, 0, 0)
		var tw := turn.create_tween().set_loops()
		tw.tween_property(turn, "rotation:y", 0.55, 1.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(turn, "rotation:y", -0.55, 1.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		if not open:
			# 잠긴 단계: 새까만 그림자만 천천히 돌고, 가운데 큰 물음표
			svc.self_modulate = Color(0.0, 0.0, 0.0, 0.92)   # 자식(물음표)은 그대로 보이게 self_modulate
			var q := Label.new()
			q.text = "?"
			q.add_theme_font_size_override("font_size", 24)
			q.add_theme_color_override("font_color", Color("#facb42"))
			q.add_theme_color_override("font_outline_color", Color("#18101d"))
			q.add_theme_constant_override("outline_size", 6)
			q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			q.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			q.set_anchors_preset(Control.PRESET_FULL_RECT)
			q.mouse_filter = Control.MOUSE_FILTER_IGNORE
			svc.add_child(q)
			var qt := q.create_tween().set_loops()
			qt.tween_property(q, "modulate:a", 0.55, 1.1).set_trans(Tween.TRANS_SINE)
			qt.tween_property(q, "modulate:a", 1.0, 1.1).set_trans(Tween.TRANS_SINE)
		var st := res_label("장착 중" if eq else ("잠김" if not open else "누르면 장착"), Color("#facb42") if eq else (Color("#ff6b3d") if not open else INK))
		st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cv.add_child(st)
		card.pressed.connect(func():
			if not open:
				sfx.play("fail", -10.0, 1.4)
				return
			skin_eq[k] = tier
			board.skin_eq = skin_eq
			write_save()
			sfx.play("get_item", -6.0)
			refresh_skins())

func open_guide() -> void:
	if guide == null:
		build_guide()
	guide.visible = true
	guide_tab(0)

func guide_tab(i: int) -> void:
	for k in guide_pages.size():
		guide_pages[k].visible = k == i
		for st in ["normal", "hover", "pressed"]:
			guide_tabs[k].add_theme_stylebox_override(st, pix_box(GOLD if k == i else WOOD))
		for fc in ["font_color", "font_hover_color", "font_pressed_color"]:
			guide_tabs[k].add_theme_color_override(fc, Color("#301a0b") if k == i else Color("#faf0ce"))

func build_guide() -> void:
	guide = dim_layer()
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", pix_box(WSLAB, Vector2(8, 6)))
	pc.custom_minimum_size = Vector2(456, 252)
	guide.get_child(1).add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	pc.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 3)
	v.add_child(head)
	var names := ["조작", "모드", "속성", "적", "부적"]
	for i in names.size():
		var b := mk_btn(names[i], func(): guide_tab(i), head)
		b.custom_minimum_size = Vector2(52, 22)
		guide_tabs.append(b)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	mk_btn("닫기", func(): guide.visible = false, head).custom_minimum_size = Vector2(48, 22)
	# 조작
	var p1 := guide_scroll(v)
	p1.add_child(guide_text(HELP))
	# 모드: 스테이지 모드 / 도전 모드 규칙
	var pm := guide_scroll(v)
	pm.add_child(guide_text(HELP_MODE))
	# 속성: 왼쪽에서 고르면 오른쪽에 실제 게임 장면이 움직임
	var p2 := guide_scroll(v)
	clip_view(p2, [
		["fire", "불 = 번짐", Rules.EL.fire.c, "장작 타고 번짐, 옆 말도 태움"],
		["water", "물 = 밀기", Rules.EL.water.c, "맞은 말 1칸 밀림, 지나간 칸 젖음"],
		["elec", "전기 = 한 번에", Rules.EL.elec.c, "전선·젖은 길 전체에 번개"],
		["plain", "무속성 = 전달", Color("#faf0ce"), "앞 도미노 속성 그대로 전달, 장면: 불 → 무속성 → 전기 룩(불 약점) 처치"],
	])
	p2.add_child(guide_text("[color=#f5c542]속성 섞임[/color]"))
	clip_view(p2, [
		["steam", "불 + 물 = 증기", Color("#e5cfa1"), "불과 물이 만나면 속성 사라짐, 장면: 불 면역 불 폰도 보통 피해로 처치"],
		["shock", "물 → 전기 = 감전", Rules.EL.elec.c, "물 연쇄가 전기 도미노 치면 젖은 길 전체 + 바로 옆 말 감전"],
	])
	p2.add_child(guide_text("[color=#f5c542]약점과 면역[/color]"))
	clip_view(p2, [
		["weak", "약점 2, 면역 0", Color("#ff6b3d"), "약점 속성에 맞으면 피해 2, 면역 속성은 피해 0\n장면 위: 전기 룩(불 약점) 한 번에 처치\n장면 아래: 불 폰(불 면역) 버팀"],
	])
	p2.add_child(guide_text("[color=#f5c542]말 색 = 속성[/color]\n- 흰색: 약점·면역 없음\n- 빨강(불): 불 면역, 물 약점\n- 파랑(물): 물 면역, 전기 약점\n- 노랑(전기): 전기 면역, 불 약점"))
	# 적: 쓰러지는 모양 장면 + 적 카드
	var p3 := guide_scroll(v)
	clip_view(p3, [
		["pawn", "폰", Color("#faf0ce"), "맞은 쪽 앞 1칸"],
		["bishop", "비숍", Color("#faf0ce"), "쪼개져 앞 대각선 2칸"],
		["knight", "나이트", Color("#faf0ce"), "쪼개져 L자 2칸, 벽·구멍 못 넘음"],
		["rook", "룩", Color("#faf0ce"), "미끄러져 처음 닿은 것"],
	])
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	p3.add_child(grid)
	# 말 모양: 모든 속성에 같은 모양이 있고, 모양마다 쓰러지는 방향이 같음
	var gold := Color("#facb42")
	var tan := Color("#e5cfa1")
	for k in ["pawn", "bishop", "knight", "rook"]:
		var nm_pc: String = PC_NAME[k]
		guide_piece(grid, k + "_none", nm_pc.split(":")[0], [[nm_pc.split(": ")[1], gold]], k)
	guide_piece(grid, "queen_none", "퀸  (중간보스)", [["체력 여러 칸", gold], ["색 = 약점 속성", tan]])
	guide_piece(grid, "king_none", "킹  (보스)", [["체력 여러 칸", gold], ["색 = 약점 속성", tan]])
	p3.add_child(guide_text("- 말 색 = 속성 (속성 탭)\n- 머리 위 하트 = 체력"))
	# 부적: 도전 모드 캡슐에서 나오는 지속 효과
	var pr := guide_scroll(v)
	pr.add_child(guide_text("[color=#f5c542]부적[/color]\n- 도전 모드 캡슐에서 획득, 그 도전 끝까지 효과 유지\n- 최대 6개, 아래 줄 메뉴의 부적 칸에서 확인"))
	var rg := VBoxContainer.new()
	rg.add_theme_constant_override("separation", 4)
	pr.add_child(rg)
	for k in Rules.RELICS:
		guide_relic(rg, k)
	guide_pages = [p1.get_parent(), pm.get_parent(), p2.get_parent(), p3.get_parent(), pr.get_parent()]

func guide_text(t: String) -> RichTextLabel:
	var rt := RichTextLabel.new()
	rt.bbcode_enabled = true
	rt.fit_content = true
	rt.scroll_active = false
	rt.mouse_filter = Control.MOUSE_FILTER_PASS
	rt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# 줄머리 "- " → 금색 작은 네모 (글 목록이 문서처럼 보이지 않게)
	var ls := t.split("\n")
	for i in ls.size():
		if ls[i].begins_with("- "):
			ls[i] = "[color=#c9921f]•[/color] " + ls[i].substr(2)
	rt.text = "\n".join(ls)
	return rt

# 부적 카드: 아이콘 + 이름 + 효과
func guide_relic(parent: Node, k: String) -> void:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", pix_box(WSLAB, Vector2(5, 3)))
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(pc)
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 6)
	pc.add_child(r)
	var ic := TextureRect.new()
	ic.texture = icon_tex("r_" + k)
	ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.custom_minimum_size = Vector2(24, 24)
	r.add_child(ic)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 0)
	r.add_child(v)
	var n := Label.new()
	n.text = Rules.RELICS[k].n
	n.add_theme_color_override("font_color", Color("#facb42"))
	v.add_child(n)
	var l := small_wide(Rules.RELICS[k].d)
	l.add_theme_color_override("font_color", Color("#e5cfa1"))
	v.add_child(l)

# 가이드 장면: art/guide/<이름>.png (240x120 칸 8열, 초당 15장, tests/clip.gd 로 찍음)
const CLIP_W := 240
const CLIP_H := 120
const CLIP_N := {fire = 70, water = 54, elec = 61, plain = 64, steam = 64, shock = 55, weak = 60, pawn = 58, bishop = 63, knight = 63, rook = 67}
var guide_clips := []   # [TextureRect, 이름, 시작 시각]

func clip_view(parent: Node, items: Array) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	parent.add_child(row)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 3)
	left.custom_minimum_size = Vector2(176, 0)
	row.add_child(left)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 2)
	row.add_child(right)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", pix_box(STONE, Vector2(2, 2)))
	right.add_child(frame)
	var tr := TextureRect.new()
	tr.custom_minimum_size = Vector2(CLIP_W, CLIP_H)
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.stretch_mode = TextureRect.STRETCH_KEEP
	var at := AtlasTexture.new()
	tr.texture = at
	frame.add_child(tr)
	var desc := Label.new()
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(176, 0)
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desc.add_theme_color_override("font_color", Color("#e5cfa1"))
	var entry := [tr, "", 0.0]
	guide_clips.append(entry)
	var btns := []
	var pick := func(i: int):
		var it: Array = items[i]
		at.atlas = load("res://art/guide/%s.png" % it[0])
		entry[1] = it[0]
		entry[2] = clock
		desc.text = it[3]
		for k in btns.size():
			for st in ["normal", "hover", "pressed"]:
				btns[k].add_theme_stylebox_override(st, pix_box(GOLD if k == i else WOOD))
			for fc in ["font_color", "font_hover_color", "font_pressed_color"]:
				btns[k].add_theme_color_override(fc, Color("#301a0b") if k == i else Color("#faf0ce"))
	for i in items.size():
		var b := mk_btn(items[i][1], func(): pick.call(i), left)
		b.custom_minimum_size = Vector2(176, 22)
		btns.append(b)
	left.add_child(desc)
	pick.call(0)

func update_guide_clips() -> void:
	if guide == null or not guide.visible:
		return
	for c in guide_clips:
		if c[1] == "":
			continue
		var n: int = CLIP_N.get(c[1], 60)
		# 끝 장면에서 1초 멈췄다가 처음부터 다시
		var f := int((clock - c[2]) / 1000.0 * 15.0) % (n + 15)
		f = mini(f, n - 1)
		(c[0].texture as AtlasTexture).region = Rect2((f % 8) * CLIP_W, (f / 8) * CLIP_H, CLIP_W, CLIP_H)

func guide_scroll(parent: Node) -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(sc)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 6)
	sc.add_child(v)
	return v

func small_wide(t: String) -> Label:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_color_override("font_color", Color("#e5cfa1"))
	return l

# 속성 한 줄: 도미노 그림 + 이름(속성 색) + 설명
func guide_el(parent: Node, el: String, name_: String, desc: String) -> void:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 8)
	parent.add_child(r)
	var ic := TextureRect.new()
	ic.texture = piece_tex({k = "n", el = el})
	ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	ic.custom_minimum_size = Vector2(20, 26)
	r.add_child(ic)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 0)
	r.add_child(v)
	var n := Label.new()
	n.text = name_
	n.add_theme_color_override("font_color", Rules.EL[el].c if el != "" else Color("#faf0ce"))
	v.add_child(n)
	v.add_child(small_wide(desc))

const PC_NAME := {pawn = "폰: 앞 1칸", bishop = "비숍: 앞 대각 2칸", knight = "나이트: L자 2칸", rook = "룩: 미끄러져 첫 대상"}

# 적 카드: 그림 + 이름·체력 + 약점/면역 + 쓰러지는 모양
# 적 카드: 말 그림 + 이름 + 설명 줄 (pcn 을 주면 쓰러지는 모양 그림도)
#  말은 모양(폰·비숍·나이트·룩·퀸·킹)이 같으면 하는 일이 같고, 속성(색)은 약점·면역만 정함
func guide_piece(parent: Node, icon: String, title: String, lines: Array, pcn := "") -> void:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", pix_box(WSLAB, Vector2(5, 4)))
	pc.custom_minimum_size = Vector2(214, 0)
	parent.add_child(pc)
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 6)
	pc.add_child(r)
	var ic := TextureRect.new()
	if ResourceLoader.exists("res://art/pieces/%s.png" % icon):
		ic.texture = load("res://art/pieces/%s.png" % icon)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ic.custom_minimum_size = Vector2(24, 48)
	r.add_child(ic)
	if pcn != "":
		# 쓰러지는 모양 그림 (회색 = 말, 노랑 = 칠 칸, 아래에서 맞았을 때)
		var gl := Control.new()
		gl.custom_minimum_size = Vector2(22, 22)
		gl.draw.connect(func():
			var c := 5.0
			var o := Vector2(c + 1, 2 * (c + 1)) + Vector2(1, 1)
			gl.draw_rect(Rect2(Vector2.ZERO, Vector2(3 * (c + 1) + 1, 3 * (c + 1) + 1)), Color(0.08, 0.09, 0.12, 0.9))
			gl.draw_rect(Rect2(o, Vector2(c, c)), Color("#a3827c"))
			for q in GLYPH[pcn]:
				gl.draw_rect(Rect2(o + Vector2(q) * (c + 1), Vector2(c, c)), Color("#facb42")))
		r.add_child(gl)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 0)
	r.add_child(v)
	var n := Label.new()
	n.text = title
	n.add_theme_color_override("font_color", Color("#faf0ce"))
	v.add_child(n)
	for ln in lines:
		var l := Label.new()
		l.text = ln[0]
		l.add_theme_color_override("font_color", ln[1])
		v.add_child(l)

func selection_backdrop(parent: Control) -> void:
	var court := TextureRect.new()
	court.texture = preload("res://art/title/court.png")
	court.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	court.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	court.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	court.set_anchors_preset(Control.PRESET_FULL_RECT)
	court.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(court)

func selection_header(parent: Control, caption: String, back_text: String, target: String) -> Label:
	var back := menu_btn(back_text, true, func(): show_screen(target), parent)
	back.icon = icon_tex("arrow_l")
	back.position = Vector2(10, 8)
	back.size = Vector2(90, 34)
	var heading := shadow_label(caption, Color("#fff1cc"))
	heading.add_theme_font_size_override("font_size", 24)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.anchor_right = 1.0
	heading.offset_top = 12
	heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(heading)
	return heading

# 3x5 점 글씨 (숫자·점·v만): 버전 번호처럼 아주 작게 보일 글에 씀
const TINY := {
	"0": "111101101101111", "1": "010110010010111", "2": "111001111100111", "3": "111001111001111",
	"4": "101101111001001", "5": "111100111001111", "6": "111100111101111", "7": "111001001001001",
	"8": "111101111101111", "9": "111101111001111", ".": "000000000000100", "v": "000000101101010",
}
func tiny_text(c: CanvasItem, t: String, col: Color) -> void:
	var x := 0.0
	for ch in t:
		var g: String = TINY.get(ch, "")
		for k in g.length():
			if g[k] == "1":
				c.draw_rect(Rect2(x + k % 3, k / 3, 1, 1), col)
		x += 2.0 if ch == "." else 4.0

func build_title() -> void:
	title = Control.new()
	title.set_anchors_preset(Control.PRESET_FULL_RECT)
	title.mouse_filter = Control.MOUSE_FILTER_STOP
	ui_root.add_child(title)
	# 모드 고르기·스테이지 고르기 배경: 시작화면 그림을 어둡게 깔아 같은 분위기로
	title_bg = Control.new()
	title_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	title_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.add_child(title_bg)
	var tbg := TextureRect.new()
	tbg.texture = load("res://art/title/title_bg.png")
	tbg.set_anchors_preset(Control.PRESET_FULL_RECT)
	tbg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tbg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tbg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tbg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_bg.add_child(tbg)
	var dim := ColorRect.new()
	dim.color = Color(0.07, 0.05, 0.08, 0.68)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_bg.add_child(dim)
	build_home()
	dev_btn = mk_btn("개발자", open_dev, menu_box)
	dev_btn.anchor_left = 1.0
	dev_btn.anchor_right = 1.0
	dev_btn.anchor_top = 1.0
	dev_btn.anchor_bottom = 1.0
	dev_btn.offset_left = -64
	dev_btn.offset_right = -6
	dev_btn.offset_top = -76
	dev_btn.offset_bottom = -56
	dev_btn.visible = dev_on
	# 버전 표시 (왼쪽 위, 3x5 점 글씨로 아주 작게): 메인에 올릴 때마다 웹 배포가 번호를 올림
	var bid: String = preload("res://build_info.gd").VERSION
	var ver := Control.new()
	ver.position = Vector2(4, 3)
	ver.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ver.draw.connect(func(): tiny_text(ver, "v" + bid, Color(0.98, 0.94, 0.81, 0.5)))
	menu_box.add_child(ver)
	# --- 시작 영상 (누르면 건너뛰기) ---
	intro_box = Control.new()
	intro_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	title.add_child(intro_box)
	intro_player = VideoStreamPlayer.new()
	intro_player.stream = load("res://intro/intro.ogv")
	intro_player.expand = true
	intro_player.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST   # 영상은 480x270 도트 그대로, 키울 때 뭉개지지 않게
	var cinema := ColorRect.new()
	cinema.color = Color("#100d15")
	cinema.set_anchors_preset(Control.PRESET_FULL_RECT)
	cinema.mouse_filter = Control.MOUSE_FILTER_IGNORE
	intro_box.add_child(cinema)
	var frame := AspectRatioContainer.new()
	frame.ratio = 16.0 / 9.0
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	intro_box.add_child(frame)
	intro_player.mouse_filter = Control.MOUSE_FILTER_IGNORE
	intro_player.finished.connect(intro_done)
	frame.add_child(intro_player)
	intro_box.gui_input.connect(func(ev):
		if (ev is InputEventMouseButton or ev is InputEventScreenTouch) and ev.pressed:
			intro_done())
	var skip := shadow_label("탭하여 건너뛰기", Color("#fff1cc"))
	skip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	skip.add_theme_constant_override("outline_size", 3)
	skip.add_theme_color_override("font_outline_color", Color("#18101d"))
	skip.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	skip.offset_left = -104
	skip.offset_top = -26
	intro_box.add_child(skip)
	# --- 모드 고르기: 화면을 좌우 두 칸으로 ---
	modes_box = Control.new()
	modes_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	title.add_child(modes_box)
	selection_backdrop(modes_box)
	var mcc := CenterContainer.new()   # 두 칸을 가운데에 모아, 둘레로 배경 그림이 보이게
	mcc.set_anchors_preset(Control.PRESET_FULL_RECT)
	mcc.offset_top = 32
	mcc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	modes_box.add_child(mcc)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	mcc.add_child(hb)
	mode_card(hb, "스테이지", "테마별 퍼즐과 별 모으기", [
		"테마별 정해진 퍼즐",
		"튜토리얼 뒤 테마마다 판 10개",
		"별 3개: 전멸, 목표 개수 이하, 처음 도전에 바로",
		"다시 하기는 공짜",
	], func(): go(func(): show_screen("themes")), "stage")
	mode_card(hb, "도전", "무작위 8판과 보스전", [
		"무작위 맵 8판 + 보스",
		"체력 5, 남은 적만큼 감소",
		"코인으로 캡슐 뽑아 가방 키우기",
		"매번 다른 판",
	], func():
		# 끝나지 않은 도전이 저장돼 있으면 이어하기 / 새로 시작 고르기
		if has_run_save():
			show_modal("진행 중인 도전", "%s\n새로 시작하면 이전 도전은 사라짐" % run_save_info(), [
				["이어하기", func():
					close_modal()
					go(resume_run, "piece")],
				["새로 시작", func():
					close_modal()
					go(new_run, "piece")]])
		else:
			go(new_run, "piece"), "challenge")
	selection_header(modes_box,"모드 선택","처음 화면","menu")
	themes_box = Control.new()
	themes_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	title.add_child(themes_box)
	selection_backdrop(themes_box)
	selection_header(themes_box,"테마 선택","모드 선택","modes")
	var totals := HBoxContainer.new()
	totals.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	totals.offset_left = -94
	totals.offset_top = 11
	totals.offset_right = -14
	totals.offset_bottom = 37
	totals.alignment = BoxContainer.ALIGNMENT_END
	themes_box.add_child(totals)
	var star_icon := TextureRect.new()
	star_icon.texture = icon_tex("star")
	star_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	totals.add_child(star_icon)
	theme_total = shadow_label("",Color("#fff1cc"))
	totals.add_child(theme_total)
	var grid_center := CenterContainer.new()
	grid_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	grid_center.offset_top = 42
	themes_box.add_child(grid_center)
	themes_grid = GridContainer.new()
	themes_grid.columns = 3
	themes_grid.add_theme_constant_override("h_separation",8)
	themes_grid.add_theme_constant_override("v_separation",8)
	grid_center.add_child(themes_grid)
	# --- 스테이지 고르기 ---
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.add_child(cc)
	title_sel = VBoxContainer.new()
	title_sel.add_theme_constant_override("separation", 6)
	cc.add_child(title_sel)
	cc.offset_top = 44
	levels_head = Control.new()
	levels_head.set_anchors_preset(Control.PRESET_FULL_RECT)
	levels_head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.add_child(levels_head)
	title.move_child(levels_head,cc.get_index())
	selection_backdrop(levels_head)
	title_head = selection_header(levels_head, "", "테마 선택", "themes")
	# 보드게임 판: 칸들이 뱀 모양 길로 이어지고, 내 말이 지금 칸 위에 서 있음
	lv_board = Control.new()
	lv_board.custom_minimum_size = Vector2(440, 196)
	lv_board.draw.connect(lv_draw)
	title_sel.add_child(slab(lv_board, Vector2(4, 4)))
	title_grid = HBoxContainer.new()   # (안 씀: 예전 이름 유지용)
	title_grid.hide()
	lv_board.add_child(title_grid)
	lv_token = TextureRect.new()
	lv_token.texture = icon_tex("token")
	lv_token.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	lv_token.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	lv_token.size = Vector2(27, 27)
	lv_token.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lv_board.add_child(lv_token)
	var foot := HBoxContainer.new()
	levels_head.add_child(foot)
	foot.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	foot.offset_left = -94
	foot.offset_top = 11
	foot.offset_right = -14
	foot.offset_bottom = 37
	foot.alignment = BoxContainer.ALIGNMENT_END
	var fst := TextureRect.new()
	fst.texture = icon_tex("star")
	fst.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	foot.add_child(fst)
	foot.add_theme_constant_override("separation", 4)
	title_info = shadow_label("", Color("#e5cfa1"))
	title_info.add_theme_color_override("font_color",Color("#fff1cc"))
	foot.add_child(title_info)
	lv_dots = shadow_label("", Color("#facb42"))
	foot.add_child(lv_dots)
	# 하얗게 밝아지는 막 (맨 위)
	flash_rect = ColorRect.new()
	flash_rect.color = Color(1, 1, 1, 0)
	flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash_rect.visible = false
	title.add_child(flash_rect)

# 고르기 화면 공통 머리: 왼쪽 위 뒤로 가기 버튼 + 가운데 어두운 나무 명패에 금색 제목
# (모드·테마·스테이지 고르기 세 화면이 같은 자리·같은 모양, 화면 통일 12-18)
var levels_head: Control
func screen_head(parent: Node, title_t: String, back_t: String, back_cb: Callable) -> Label:
	var back := mk_btn(back_t.trim_prefix("← "), back_cb, parent)
	back.icon = icon_tex("arrow_l")
	back.add_theme_constant_override("h_separation", 4)
	back.custom_minimum_size = NAV_BTN
	back.position = Vector2(8, 5)
	var cc := CenterContainer.new()
	cc.anchor_right = 1.0
	cc.offset_top = 5
	cc.offset_bottom = 31
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(cc)
	var plate := PanelContainer.new()
	plate.add_theme_stylebox_override("panel", pix_box(DARKWOOD, Vector2(3, 3)))
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cc.add_child(plate)
	var inner := PanelContainer.new()
	inner.add_theme_stylebox_override("panel", pix_box(PAPER, Vector2(14, 2)))
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_child(inner)
	var l := shadow_label(title_t, HEAD_GOLD)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(l)
	return l

# 모드 소개 칸 하나 (칸 어디를 눌러도 들어감)
var mode_rec := {}   # 모드 칸 아래 내 기록 줄: "stage"/"challenge" → [아이콘, 글]
func mode_card(parent: Node, name_: String, caption: String, lines: Array, cb: Callable, rec: String) -> void:
	var stage_mode := rec == "stage"
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pc := slab(v, Vector2(9, 6))
	pc.custom_minimum_size = Vector2(200, 190)
	parent.add_child(pc)
	var art := Control.new()
	art.custom_minimum_size.y = 72
	art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.draw.connect(func():
		var mid := floorf(art.size.x / 2)
		for i in range(-4, 4):
			var tile := Color("#6d6271") if i % 2 else Color("#514959")
			art.draw_rect(Rect2(mid + i * 17, 60, 17, 6), tile)
			art.draw_rect(Rect2(mid + i * 17, 66, 17, 3), tile.darkened(0.45))
		# 메인 연쇄 애니메이션 첫 프레임에서 같은 도미노와 킹을 사용
		var atlas := preload("res://art/title/cascade.png")
		if stage_mode:
			art.draw_texture_rect_region(atlas, Rect2(mid - 45, 26, 86, 40), Rect2(3, 38, 86, 40))
			for i in range(-1, 2):
				art.draw_texture(icon_tex("star"), Vector2(mid + 19 * i - 6, 4 + abs(i) * 6))
		else:
			art.draw_texture_rect_region(atlas, Rect2(mid - 23, 6, 48, 60), Rect2(145, 18, 48, 60))
			for i in [-1, 1]:
				art.draw_texture(icon_x("r_fire", 2), Vector2(mid + 49 * i - 9, 43)))
	v.add_child(art)
	var label := shadow_label(caption, Color("#fff1cc"))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(label)
	# 내 기록: 어두운 홈 안에 아이콘 + 한 줄 (모드 화면을 열 때마다 새로 채움)
	var rp := PanelContainer.new()
	rp.add_theme_stylebox_override("panel", pix_box(WSLAB_D, Vector2(6, 2)))
	rp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rp.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(rp)
	var rh := HBoxContainer.new()
	rh.add_theme_constant_override("separation", 4)
	rh.alignment = BoxContainer.ALIGNMENT_CENTER
	rh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rp.add_child(rh)
	var ic := TextureRect.new()
	ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rh.add_child(ic)
	var rl := res_label("", Color("#facb42"))
	rl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rh.add_child(rl)
	mode_rec[rec] = [ic, rl]
	var action := menu_btn(name_, not stage_mode, cb, v)
	action.add_theme_font_size_override("font_size", 24)
	action.custom_minimum_size.y = 44
	# 설명 및 버튼 외의 빈 공간을 눌러도 입장
	pc.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed:
			cb.call())
	# 오른쪽 위 [?]: 누르면 설명 창 (설명 글은 여기에만)
	var q := Button.new()
	q.text = "?"
	q.focus_mode = Control.FOCUS_NONE
	q.custom_minimum_size = Vector2(20, 20)
	q.pressed.connect(func(): show_modal(name_, "\n".join(lines), [["닫기", close_modal]]))
	var qa := Control.new()   # 칸 안쪽 오른쪽 위에 겹쳐 놓기
	qa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	qa.set_anchors_preset(Control.PRESET_FULL_RECT)
	pc.add_child(qa)
	q.anchor_left = 1.0
	q.anchor_right = 1.0
	q.offset_left = -32
	q.offset_right = -5
	q.offset_top = 5
	q.offset_bottom = 32
	qa.add_child(q)

# 나무 테두리 안에 어두운 돌판 (시작화면 그림의 돌바닥·나무 상자 느낌)
func slab(inner: Control, pad: Vector2) -> PanelContainer:
	var outer := PanelContainer.new()
	outer.add_theme_stylebox_override("panel", pix_box(DARKWOOD, Vector2(3, 3)))
	var stone := PanelContainer.new()
	stone.add_theme_stylebox_override("panel", pix_box(PAPER, pad))
	stone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outer.add_child(stone)
	stone.add_child(inner)
	return outer

# 그림자 진 글씨 (어두운 배경 위 제목용)
func shadow_label(t: String, col: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", font_bold)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color("#170d0e"))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 1)
	return l

# =====================================================================
# 캡슐 기계 뽑기
# =====================================================================
# 캡슐 속 도미노 속성: 일반(무속성)이 70%. 속성은 섞어서 효과만 주는 용도 (사용자 요청 12-17)
func r_el() -> String:
	if cap_th == "normal" or randf() < 0.7:
		return ""
	return r_el3()

func r_el3() -> String:
	if cap_th == "normal":
		return ""
	if Rules.THE.has(cap_th) and randf() < 0.45:
		return Rules.THE[cap_th]
	return Rules.pick(["fire", "water", "elec"])

var gacha_force := ""   # 시험용: "relic" 이면 부적만
func roll_cap() -> Dictionary:
	var r := randf()
	if gacha_force == "relic":
		r = 0.0
	if r < 0.12:
		var left := Rules.RELICS.keys().filter(func(k): return not relics.has(k))
		if left.size() > 0:
			return {relic = Rules.pick(left), rar = "부적", cc = Color("#a3827c")}
	if r < 0.2:
		return {heal = 3, rar = "회복", cc = Color("#e2a940")}
	if r < 0.45:
		return {items = [["big", r_el()], ["n", ""], ["n", ""]], rar = "2칸 꾸러미", cc = Color("#3aa0ff")}
	if r < 0.6:
		return {items = [["split", r_el()], ["n", ""], ["n", ""]], rar = "갈래 꾸러미", cc = Color("#facb42")}
	# 1칸 꾸러미: 일반 4개 + 속성 하나 섞일 수 있음
	return {items = [["n", ""], ["n", ""], ["n", ""], ["n", ""], ["n", r_el3()]], rar = "1칸 꾸러미", cc = Color("#a8dbc6")}

func gacha(mode: String) -> void:
	if mode == "shop":
		if coins < COST:
			return
		coins -= COST
		ui()
	# 다음에 할 판의 테마 (보스가 살아 있으면 같은 판 다시)
	var nxt := stage + 1 if mode == "free" and not (is_boss() and map.enemies.any(func(e): return e.type == "boss" and not e.get("dead", false))) else stage
	var idx := (nxt - 1) % 9
	cap_th = Rules.STAGES[idx].th
	gacha_tws.clear()
	var opts := []
	for i in (4 if relics.has("lucky") else 3):
		# 같은 부적이 두 장 나오지 않게 (겹치면 다시 뽑기)
		var o := roll_cap()
		for tries in 8:
			if not (o.has("relic") and opts.any(func(q): return q.get("relic", "") == o.relic)):
				break
			o = roll_cap()
		if o.has("relic") and opts.any(func(q): return q.get("relic", "") == o.relic):
			o = {items = [["n", r_el()], ["n", r_el()], ["n", r_el()], ["n", r_el()]], rar = "1칸 꾸러미", cc = Color("#a8dbc6")}
		opts.append(o)
	clear_modal("판 보상 캡슐" if mode == "free" else "블럭 더 뽑기")
	add_text("캡슐 등장! 하나 고르면 다음 스테이지로" if mode == "free" else "%d코인 사용, 하나 고르면 가방에 추가" % COST)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	modal_box.add_child(row)
	gacha_lock = true
	var n_opt := opts.size()
	for i in n_opt:
		var o: Dictionary = opts[i]
		var b := Button.new()
		b.custom_minimum_size = Vector2(118 if n_opt < 4 else 92, 124)
		b.focus_mode = Control.FOCUS_NONE
		b.clip_contents = true   # 캡슐은 카드 위 가장자리에서 떨어져 들어옴
		b.add_theme_stylebox_override("normal", pix_box(WSLAB, Vector2(4, 6)))
		b.add_theme_stylebox_override("hover", pix_box(WSLAB_H, Vector2(4, 6)))
		b.add_theme_stylebox_override("pressed", pix_box(WSLAB_D, Vector2(4, 6)))
		# 카드 글: 첫 줄 이름(캡슐 색), 아래는 같은 도미노끼리 묶어 "1칸 ×3" 처럼 짧게
		var t := ""
		if o.has("relic"):
			t = Rules.RELICS[o.relic].n + "\n" + RELIC_SHORT.get(o.relic, "")
		elif o.has("heal"):
			t = "체력 +3"
		else:
			# 종류(1칸·2칸·갈래) → 속성(일반·불·물·전기) 순으로 정렬, 일반도 "일반"을 붙여 글자 줄을 맞춤
			var kord := ["n", "big", "split"]
			var eord := ["", "fire", "water", "elec"]
			var its: Array = o.items.duplicate()
			its.sort_custom(func(a, b2): return kord.find(a[0]) * 10 + eord.find(a[1]) < kord.find(b2[0]) * 10 + eord.find(b2[1]))
			var cnt := {}
			var order := []
			for it in its:
				var nm: String = ("일반" if it[1] == "" else Rules.EL[it[1]].n) + " " + Rules.KIND[it[0]].n
				if not cnt.has(nm):
					order.append(nm)
				cnt[nm] = cnt.get(nm, 0) + 1
			var names := []
			for nm in order:
				names.append(nm if cnt[nm] == 1 else "%s ×%d" % [nm, cnt[nm]])
			t = "\n".join(names)
		build_capsule_card(b, o, t, i)
		b.pressed.connect(func():
			if gacha_lock:
				gacha_skip()
				return
			gacha_lock = true
			sfx.play("get_item", -3.0)
			# 고른 카드: 금빛으로 번쩍 커짐, 나머지는 흐려짐 → 잠깐 뒤 받기
			for c in row.get_children():
				var tw0 := c.create_tween()
				tw0.tween_property(c, "modulate", Color(1.6, 1.4, 0.8) if c == b else Color(0.35, 0.35, 0.4), 0.18)
			b.pivot_offset = b.size / 2.0
			var tw1 := b.create_tween()
			tw1.tween_property(b, "position:y", b.position.y - 4.0, 0.08)   # 크기 대신 위로 톡 (점 크기 유지)
			tw1.tween_interval(0.3)
			tw1.tween_callback(func():
				gacha_lock = false
				if o.has("relic"):
					relics[o.relic] = 1
					if o.relic == "vital":
						max_hp += 3
						hp += 3
				elif o.has("heal"):
					hp = mini(max_hp, hp + 3)
				else:
					for it in o.items:
						add_piece(it[0], it[1])
						# 판 중에 뽑은 도미노는 다시 하기 때도 가방에 남게 시작 상태에도 넣어 둠
						if mode == "shop" and not snap.is_empty():
							snap.hand.append(hand[-1].duplicate(true))
				sort_hand()
				close_modal()
				if mode == "free":
					var boss_alive: bool = is_boss() and map.enemies.any(func(e): return e.type == "boss" and not e.get("dead", false))
					if not boss_alive:
						stage += 1
					start_stage()
				else:
					say("캡슐 획득: %s" % o.rar)
					save_run("stage" if phase == "place" else "pushed")
					ui()))
		row.add_child(b)
	# 다 열리면 고를 수 있음 (누르면 바로 다 열림)
	get_tree().create_timer(0.35 + 0.22 * n_opt + 0.75).timeout.connect(func(): gacha_lock = false)
	if Rules.THE.has(cap_th):
		add_text("%s 테마 캡슐: %s 도미노 확률 높음" % [Rules.TNAME[cap_th], Rules.EL[Rules.THE[cap_th]].n], true)
	elif cap_th == "normal":
		add_text("노말 테마 캡슐: 무속성 도미노만", true)
	add_text("가방 %d개, 체력 %d/%d, 코인 %d" % [hand.size(), hp, max_hp, coins], true)
	modal.visible = true
	sfx.play("click", -4.0)

# ----- 캡슐 연출 -----
# 카드마다: 캡슐이 위에서 떨어져 통통 튐 → 덜덜 떨림 → 뚜껑이 튀어 열리며 캡슐 색 빛줄기 → 내용물 아이콘이 솟고 글이 나타남
var gacha_lock := false
var gacha_tws := []

func build_capsule_card(b: Button, o: Dictionary, t: String, i: int) -> void:
	var W: float = b.custom_minimum_size.x
	var cc: Color = o.cc
	var stg := Control.new()
	stg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stg.set_anchors_preset(Control.PRESET_FULL_RECT)
	b.add_child(stg)
	var cx := W / 2.0
	# 빛줄기 (열릴 때)
	var rays := TextureRect.new()
	rays.texture = rays_tex(cc)
	rays.size = Vector2(64, 64)
	rays.position = Vector2(cx - 32, -4)
	rays.pivot_offset = Vector2(32, 32)
	rays.modulate.a = 0.0
	var addm := CanvasItemMaterial.new()
	addm.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD   # 빛이 더해져 환하게
	rays.material = addm
	rays.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stg.add_child(rays)
	# 내용물 아이콘
	var item := TextureRect.new()
	item.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	item.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	if o.has("relic"):
		item.texture = icon_x("r_" + o.relic, 2)
	elif o.has("heal"):
		item.texture = icon_x("heart", 2)
	else:
		item.texture = piece_x({k = o.items[0][0], el = o.items[0][1]}, 2)
	item.size = Vector2(44, 46)
	item.position = Vector2(cx - 22, 20)
	item.modulate.a = 0.0
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stg.add_child(item)
	# 캡슐 (아래 쇠 반쪽 + 위 유리 뚜껑)
	var cap := Control.new()
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap.size = Vector2(40, 48)
	cap.pivot_offset = Vector2(20, 44)
	cap.position = Vector2(cx - 20, -52)
	stg.add_child(cap)
	var bot := TextureRect.new()
	bot.texture = cap_half(cc, false)
	bot.position = Vector2(0, 24)
	bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap.add_child(bot)
	var top := TextureRect.new()
	top.texture = cap_half(cc, true)
	top.position = Vector2(0, 0)
	top.pivot_offset = Vector2(4, 24)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap.add_child(top)
	# 이름 + 내용 글
	var nm := res_label(o.rar, cc.lightened(0.25))
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.position = Vector2(0, 52)
	nm.size = Vector2(W, 14)
	nm.modulate.a = 0.0
	stg.add_child(nm)
	# 내용 글: 두 칸 표(속성 | 종류·개수)로 줄을 맞춰 카드 가운데 위쪽에
	var body := HBoxContainer.new()
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	body.position = Vector2(0, 68)
	body.size = Vector2(W, 0)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.modulate.a = 0.0
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 0)
	body.add_child(grid)
	for ln in t.split("\n"):
		var sp := ln.find(" ")
		if sp > 0 and not o.has("relic") and not o.has("heal"):
			var a1 := res_label(ln.substr(0, sp), INK)
			a1.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			a1.size_flags_horizontal = Control.SIZE_FILL
			grid.add_child(a1)
			grid.add_child(res_label(ln.substr(sp + 1), INK))
		else:
			grid.columns = 1
			var one := res_label(ln, INK if grid.get_child_count() == 0 else Color("#a3827c"))   # 부적: 이름 아래 효과는 흐린 글씨
			one.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			grid.add_child(one)
	stg.add_child(body)
	var d := 0.05 + 0.22 * i
	var tw := stg.create_tween()
	gacha_tws.append([tw, cap, top, rays, item, nm, body, cx])
	tw.tween_interval(d)
	tw.tween_callback(func(): sfx.play("click", -10.0, 0.7 + 0.1 * i))
	tw.tween_property(cap, "position:y", 4.0, 0.42).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	# 덜덜: 돌리면 도트가 뭉개져서 좌우로 2점씩 흔듦
	for k in 4:
		tw.tween_property(cap, "position:x", cx - 20 + (2.0 if k % 2 == 0 else -2.0), 0.05)
	tw.tween_property(cap, "position:x", cx - 20, 0.04)
	tw.tween_callback(func():
		sfx.play("get_item", -12.0, 1.2)
		buzz(15, 0.3))
	tw.set_parallel(true)
	tw.tween_property(top, "position", Vector2(-10, -14), 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(top, "modulate:a", 0.0, 0.3).set_delay(0.12)
	tw.tween_property(rays, "modulate:a", 1.0, 0.12)
	tw.tween_property(rays, "modulate", Color(1.6, 1.6, 1.6, 1.0), 0.06)
	tw.tween_property(item, "modulate:a", 1.0, 0.15)
	tw.tween_property(item, "position:y", 5.0, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(cap, "modulate:a", 0.0, 0.25).set_delay(0.1)
	tw.tween_property(nm, "modulate:a", 1.0, 0.2).set_delay(0.15)
	tw.tween_property(body, "modulate:a", 1.0, 0.2).set_delay(0.25)
	tw.chain().tween_property(rays, "modulate", Color(1, 1, 1, 0.7), 0.4)
	# 빛줄기는 돌리지 않고(도트가 뭉개짐) 천천히 밝아졌다 어두워짐
	var pulse := rays.create_tween().set_loops()
	pulse.tween_interval(d + 1.2)
	pulse.tween_property(rays, "modulate:a", 1.0, 0.7).set_trans(Tween.TRANS_SINE)
	pulse.tween_property(rays, "modulate:a", 0.6, 0.7).set_trans(Tween.TRANS_SINE)

# 누르면 모든 캡슐을 바로 열린 모습으로
func gacha_skip() -> void:
	for g in gacha_tws:
		if not is_instance_valid(g[1]):
			continue
		g[0].kill()
		g[1].modulate.a = 0.0
		g[2].modulate.a = 0.0
		g[3].modulate.a = 0.7
		g[4].modulate.a = 1.0
		g[4].position.y = 5.0
		g[5].modulate.a = 1.0
		g[6].modulate.a = 1.0
	gacha_tws.clear()
	gacha_lock = false

# 캡슐 반쪽 그림 (20x12 도트를 2배): 위 = 캡슐 색 유리 뚜껑(빛 반사), 아래 = 어두운 쇠 그릇 + 금띠 + 징
func cap_half(c: Color, top: bool) -> ImageTexture:
	var key := "cap%s%s" % [c.to_html(), top]
	if _tex.has(key):
		return _tex[key]
	var w := 20
	var h := 12
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var ol := Color("#170d0e")
	for y in h:
		for x in w:
			var fx := (x + 0.5 - w / 2.0) / (w / 2.0)
			var fy := (y + 0.5) / float(h) if not top else (h - y - 0.5) / float(h)
			var r := fx * fx + fy * fy * 0.92
			if r > 1.0:
				continue
			var edge := r > 0.72 or (top and y == h - 1) or (not top and y == 0)
			var col: Color
			if top:
				col = c.darkened(0.25) if fx > 0.35 else c
				if fx < -0.2 and fy > 0.35 and fy < 0.75 and fx > -0.65:
					col = c.lightened(0.45)   # 빛 반사
				if fx < -0.45 and fy > 0.45 and fy < 0.6:
					col = Color("#faf0ce")
				if y >= h - 2:
					col = Color("#f5c542") if y == h - 2 else Color("#ea8c2c")   # 금띠 윗쪽
			else:
				col = Color("#3e3541") if fx < 0.2 else Color("#3e3541")
				if fx < -0.4 and fy > 0.25 and fy < 0.6:
					col = Color("#5c5560")
				if y <= 1:
					col = Color("#ea8c2c") if y == 0 else Color("#a2642f")   # 금띠 아래쪽
			img.set_pixel(x, y, ol if edge and r > 0.8 else col)
	if not top:
		img.set_pixel(w / 2, 0, Color("#fff0a0"))   # 가운데 징
	img.resize(w * 2, h * 2, Image.INTERPOLATE_NEAREST)
	var tx := ImageTexture.create_from_image(img)
	_tex[key] = tx
	return tx

# 빛줄기 (32x32 도트를 2배): 가운데 둥근 빛 + 위아래좌우 긴 빛줄기 + 대각선 짧은 빛줄기 (계단 3단 밝기)
func rays_tex(c: Color) -> ImageTexture:
	var key := "rays" + c.to_html()
	if _tex.has(key):
		return _tex[key]
	var n := 32
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var hi := c.lightened(0.55)
	var mid := c.lightened(0.15)
	var lo := c.darkened(0.25)
	var put := func(x: int, y: int, col: Color) -> void:
		if x >= 0 and y >= 0 and x < n and y < n and img.get_pixel(x, y).a < col.a + 0.01:
			img.set_pixel(x, y, col)
	var cx := 16
	for y in n:
		for x in n:
			var d := Vector2(x + 0.5 - cx, y + 0.5 - cx).length()
			if d < 4.0:
				put.call(x, y, Color(hi, 0.9))
			elif d < 6.5:
				put.call(x, y, Color(mid, 0.55))
			elif d < 8.5:
				put.call(x, y, Color(lo, 0.3))
	# 곧은 빛줄기 4개 (폭 2, 끝으로 갈수록 어둡게)
	for k in range(6, 16):
		var col := Color(hi, 0.85) if k < 10 else (Color(mid, 0.6) if k < 13 else Color(lo, 0.35))
		for w in [-1, 0]:
			put.call(cx + w, cx - k, col)
			put.call(cx + w, cx + k - 1, col)
			put.call(cx - k, cx + w, col)
			put.call(cx + k - 1, cx + w, col)
	# 대각선 짧은 빛줄기 4개
	for k in range(5, 11):
		var col2 := Color(mid, 0.6) if k < 8 else Color(lo, 0.35)
		put.call(cx + k - 1, cx + k - 1, col2)
		put.call(cx - k, cx - k, col2)
		put.call(cx + k - 1, cx - k, col2)
		put.call(cx - k, cx + k - 1, col2)
	img.resize(n * 2, n * 2, Image.INTERPOLATE_NEAREST)
	var tx := ImageTexture.create_from_image(img)
	_tex[key] = tx
	return tx

# =====================================================================
# 매 프레임: 연출 시계, 카메라, 그림
# =====================================================================
func _process(delta: float) -> void:
	clock += delta * 1000.0
	update_curtain()
	update_logo()
	update_guide_clips()
	update_title_fx(delta)
	if themes_grid.is_visible_in_tree():
		var frame := int(clock / 100.0) % 24
		if theme_frame != frame:
			theme_frame = frame
			for art in theme_art:
				art.queue_redraw()
	if lv_board and title_sel.visible:
		lv_board.queue_redraw()
	# 배경음악: 로고 화면엔 없음, 메뉴 화면은 메뉴 곡, 판 위에선 게임 곡
	sfx.music("" if (logo_layer != null and not logo_left) else ("menu" if title.visible else "game"))
	if map.is_empty():
		return
	var now := clock
	# 적을 0.35초 꾹 누르면 그 적의 쓰러지는 모양 표를 보여 줌
	if down != null and inspect_e == null and down.c != null and drag_dir == null and now - down.get("t", now) > 350:
		for e in map.enemies:
			if not e.get("dead", false) and e.x == down.c.x and e.y == down.c.y:
				inspect_e = e
				hover = null
				board.set_ghost(null, 0, null)
				buzz(15, 0.4)
	var at := 1e9
	var animating := false
	if anim != null:
		var dt := minf(50.0, now - anim.last)
		anim.last = now
		if paused:
			dt = 0.0
		# 안전장치: 히트스톱이 비정상으로 길면(0.5초 넘게 남음) 바로 풀어 줌 → 연출이 멈춰 버리지 않게
		if anim.stop - now > 500.0:
			anim.stop = 0.0
		# 연쇄가 이어질수록 빨라지고, 맞을 때 잠깐 멈추고(히트스톱), 마지막 처치 뒤엔 느려짐(슬로모션)
		if now >= anim.stop:
			var sp := 1.0 + 0.07 * minf(maxf(anim.at, 0.0), 10.0)
			if anim.last_kill != null and anim.at > anim.last_kill and anim.at < anim.last_kill + 1.2:
				sp = 0.28
			anim.at += dt / anim.step * sp
		at = anim.at
		animating = true
		while anim.ei < anim.ev.size() and anim.ev[anim.ei].t <= at:
			fire_event(anim.ev[anim.ei], now)
			anim.ei += 1
	# 흔들림: 도미노가 바닥에 닿을 때, 적이 맞을 때
	var sh := 0.0
	if animating:
		if now < anim.stop:
			sh = 4.0
		for d in map.doms:
			if d.get("fell", false):
				var L: float = d.fallT + 1
				if at >= L and at < L + 0.3:
					sh = maxf(sh, 1.5 * (1 - (at - L) / 0.3))
		for h in anim.hits:
			if at >= h.t and at < h.t + 0.4:
				var kl: bool = map.enemies[h.e].get("dead", false) and map.enemies[h.e].deadT == h.t
				sh = maxf(sh, (9.0 if kl else (5.0 if h.dmg else 2.0)) * (1 - (at - h.t) / 0.4))
	board.shake = sh
	update_layout(delta, at, animating)
	board.update_frame(at, animating, now / 1000.0)
	overlay.queue_redraw()
	pause_btn.visible = animating and not paused and not title.visible
	if anim != null and at > anim.end:
		anim = null
		set_paused(false)
		end_stage()

# 지금 연쇄가 일어나는 곳들의 가운데 (카메라가 따라갈 곳)
func chain_focus(at: float):
	var sum := Vector3.ZERO
	var n := 0
	for f in anim.falls:
		if at >= f.t - 0.3 and at < f.t + 1.2:
			var d: Dictionary = map.doms[f.d]
			var fv: Vector2i = Rules.D8[d.dir]
			var q := clampf(at - f.t, 0, 1)
			sum += Vector3(d.x + 0.5 + fv.x * q * 0.6, 0.3, d.y + 0.5 + fv.y * q * 0.6)
			n += 1
	for h in anim.hits:
		if at >= h.t - 0.3 and at < h.t + 0.6:
			var e: Dictionary = map.enemies[h.e]
			var p = board.enemy_pos(e, at, true)
			sum += Vector3(p.x + 0.5, 0.4, p.y + 0.5) * 1.5
			n += 1.5
	# 굴러가는 구슬도 따라감 (굴러가는 동안 + 멈춘 뒤 조금)
	for i in map.balls.size():
		var b: Dictionary = map.balls[i]
		if not b.has("path") or b.path.size() < 2 or i >= board.ball_nodes.size():
			continue
		if at >= b.path[0].t and at < b.path[-1].t + 0.4:
			var bp: Vector3 = board.ball_nodes[i].position
			sum += Vector3(bp.x, 0.3, bp.z) * 2
			n += 2
	if n == 0:
		return null
	return sum / n

func update_layout(delta: float, at: float, animating: bool) -> void:
	var vp := get_viewport().get_visible_rect().size
	var k := 1.0 - exp(-delta * 5.0)
	# 연출 중에는 도구 줄을 내려 숨기고 화면 전체로 보여줌
	dock_t = lerpf(dock_t, 0.0 if (animating or res_panel.visible) else 1.0, 1.0 - exp(-delta * 10.0))   # 결과 중에도 숨김
	side_t = lerpf(side_t, 1.0 if side_open and not animating else 0.0, 1.0 - exp(-delta * 12.0))
	# 아래 줄과 위 메뉴 버튼: 연출 중에는 화면 밖으로 밀려 숨고, 판이 화면 전체를 씀
	var dh := DOCK_H * dock_t
	dock.position = Vector2(0, vp.y - dh)
	dock.size = Vector2(vp.x, DOCK_H)
	hud_t = lerpf(hud_t, 0.0 if animating else 1.0, 1.0 - exp(-delta * 10.0))   # 메뉴 버튼은 결과 중에도 보임
	hud.position = Vector2(2, 2 - 24 * (1.0 - hud_t))
	hud.visible = not title.visible and hud_t > 0.01
	# 메뉴는 왼쪽에서 나와 덮음 (판은 그대로 보임)
	side.position = Vector2(-(SIDE_W + 4) * (1.0 - side_t), 0)
	side.size = Vector2(SIDE_W, vp.y)
	side.visible = side_t > 0.01
	dock.visible = not title.visible and dock_t > 0.01
	update_flash()
	if title.visible and screen == "menu" and view3d.visible:
		menu_camera(delta)
	# 안내 글: 화면 위 가운데에 한 줄로 잠깐 (2초) 떴다가 빠르게 사라짐
	var ma := 1.0 if (clock - msg_t < 2000.0 and not animating and not res_panel.visible) else 0.0
	msg.modulate.a = lerpf(msg.modulate.a, ma, k * (3 if ma > 0.5 else 8))
	msg.visible = msg.modulate.a > 0.02 and not title.visible
	msg.size = Vector2(msg.custom_minimum_size.x, MSG_H - 2)
	msg.position = Vector2((vp.x - msg.size.x) / 2.0, 3)
	# 결과 창: 오른쪽에 세로로 (아래 줄 위)
	push_btn.disabled = phase != "place"
	var pr := push_ready()
	push_btn.self_modulate = Color(0.55, 0.5, 0.45) if push_btn.disabled else Color(1, 1, 1) * (1.0 + (0.18 * (0.5 + 0.5 * sin(clock / 260.0)) if pr else 0.0))
	push_btn.self_modulate.a = 1.0
	push_shine.queue_redraw()
	var rv := res_panel.visible and not res_hidden
	res_k = lerpf(res_k, 1.0 if rv else 0.0, 1.0 - exp(-delta * 12.0))
	res_panel.size = Vector2(SIDE_W, vp.y)
	res_panel.position = Vector2(vp.x - SIDE_W * res_k + (0.0 if res_panel.visible else SIDE_W), 0)
	res_tab.visible = res_panel.visible and res_hidden and res_k < 0.1
	res_tab.size = Vector2.ZERO
	res_tab.position = Vector2(vp.x - res_tab.get_combined_minimum_size().x - 2, vp.y / 2.0 - 14)
	update_result()
	cam_btn.disabled = cam_man == null   # 카메라를 직접 움직였을 때만 밝아짐
	cam_box.visible = dock.visible and dock_t > 0.5 and not side_open and not res_panel.visible
	cam_box.size = Vector2.ZERO
	cam_box.position = vp - cam_box.get_combined_minimum_size() - Vector2(6, dh + 4)
	# 카메라 목표: 기본은 판 전체가 화면에 꽉 차게
	var area := Rect2(2, 4, vp.x - 4 - SIDE_W * res_k, vp.y - dh - 6)   # 결과 패널이 나오면 왼쪽 남은 자리에 판을 맞춤
	var pit := stage_pitch()
	var tgt = board.fit_params(area, vp, pit)
	var yaw := 0.0
	if animating and follow and cam_man == null:
		var fc = chain_focus(at)
		if fc != null:
			anim.focus = fc if anim.focus == null else anim.focus.lerp(fc, 1.0 - exp(-delta * 3.0))
		if anim.last_kill != null and at > anim.last_kill - 0.05:
			# 전멸: 마지막으로 쓰러뜨린 적을 화면 가운데로
			tgt = {size = CHAIN_SIZE * 1.15, focus = anim.last_kill_pos, off = Vector2.ZERO}
			pit = 42.0
		elif anim.last_kill == null and at > anim.maxT + 0.2:
			tgt = board.fit_params(Rect2(0, 10, vp.x, vp.y - 20), vp, 48.0)
			pit = 48.0
		elif anim.focus != null:
			var full = board.fit_params(Rect2(Vector2.ZERO, vp), vp, 42.0)
			tgt = {size = minf(CHAIN_SIZE, full.size), focus = anim.focus, off = Vector2.ZERO}
			pit = 42.0
	if cam_man != null:
		tgt = {size = cam_man.size, focus = cam_man.focus, off = Vector2.ZERO}
		pit = cam_man.pitch
		yaw = cam_man.yaw
	var kk := k if cam_man == null else 1.0 - exp(-delta * 18.0)
	board.size = lerpf(board.size, tgt.size, kk)
	board.focus = board.focus.lerp(tgt.focus, kk)
	board.off = board.off.lerp(tgt.off, kk)
	board.pitch = lerpf(board.pitch, pit, kk)
	board.yaw = lerp_angle(board.yaw, yaw, kk)
	board.apply_camera(vp)

func stage_pitch() -> float:
	if view != 1: return 89.9
	for boss in map.get("enemies",[]):
		if boss.type=="boss":
			for unit in map.enemies:
				if boss.x==unit.x and boss.y-unit.y in [1,2]: return 62.0
	return 52.0

func snap_camera() -> void:
	var vp := get_viewport().get_visible_rect().size
	var tgt = board.fit_params(Rect2(2, 4, vp.x - 4, vp.y - DOCK_H - 6), vp, stage_pitch())
	board.size = tgt.size
	board.focus = tgt.focus
	board.off = tgt.off
	board.pitch = stage_pitch()
	board.yaw = 0.0

# 카메라를 손으로 움직이기 시작: 지금 보이는 그대로에서 출발
func ensure_manual() -> void:
	if cam_man == null:
		cam_man = {focus = board.center_now, size = board.size, yaw = board.yaw, pitch = board.pitch}
		board.focus = board.center_now
		board.off = Vector2.ZERO

func cam_rotate(rel: Vector2) -> void:
	ensure_manual()
	cam_man.yaw -= rel.x * 0.012
	cam_man.pitch = clampf(cam_man.pitch + rel.y * 0.35, 18.0, 89.0)

func cam_pan(rel: Vector2) -> void:
	ensure_manual()
	var vp := get_viewport().get_visible_rect().size
	var u: float = cam_man.size / vp.y
	var bx := board.cam.basis.x
	var fwd := Vector3(-sin(cam_man.yaw), 0, -cos(cam_man.yaw))
	cam_man.focus += -bx * rel.x * u + fwd * rel.y * u / maxf(0.35, sin(deg_to_rad(cam_man.pitch)))

func cam_zoom(f: float) -> void:
	ensure_manual()
	cam_man.size = clampf(cam_man.size * f, 2.2, 22.0)

# =====================================================================
# 2D로 겹쳐 그리는 것 (화살표, 글씨, 체력, 효과)
# =====================================================================
func text_at(p: Vector2, t: String, col: Color, fsize := 16, outline := Color("#18101d")) -> void:
	var w := 400.0
	var pos := Vector2(round(p.x - w / 2), round(p.y))
	# 글씨는 모두 갈무리11 굵게(화면 글꼴과 같게). 점 크기는 1점(12px)·2점(24px) 두 가지만 (12-16 사용자: 점 크기 통일)
	var f := font
	var fs := 12
	if fsize > 16:
		f = font_bold
		fs = 24
	overlay.draw_string_outline(f, pos, t, HORIZONTAL_ALIGNMENT_CENTER, w, fs, 4, outline)
	overlay.draw_string(f, pos, t, HORIZONTAL_ALIGNMENT_CENTER, w, fs, col)

func arrow(a: Vector2, b: Vector2, col: Color, w := 1.0, dashed := false) -> void:
	a = a.round()
	b = b.round()
	if dashed:
		overlay.draw_dashed_line(a, b, col, w, 4.0)
	else:
		overlay.draw_line(a, b, col, w)
	var ang := (b - a).angle()
	var hs := 5.0 + w
	overlay.draw_colored_polygon(PackedVector2Array([b, b - Vector2(hs, 0).rotated(ang - 0.5), b - Vector2(hs, 0).rotated(ang + 0.5)]), col)

# 말 모양 표시: 작은 칸 그림. 가운데 아래 회색 = 말, 노란 칸 = 쓰러지며 칠 곳 (아래에서 위로 맞았을 때)
const GLYPH := {
	pawn = [Vector2i(0, -1)],
	bishop = [Vector2i(-1, -1), Vector2i(1, -1)],
	knight = [Vector2i(-1, -2), Vector2i(1, -2)],
	rook = [Vector2i(0, -1), Vector2i(0, -2)],
}
func piece_glyph(p: Vector2, pc: String, c := 3.0) -> void:
	var cells: Array = GLYPH.get(pc, GLYPH.pawn)
	var o := p.round() + Vector2(c + 1, 2 * (c + 1))   # 말 자리 (그림 아래 가운데)
	overlay.draw_rect(Rect2(p.round() - Vector2(1, 1), Vector2(3 * (c + 1) + 1, 3 * (c + 1) + 1)), Color(0.08, 0.09, 0.12, 0.85))
	overlay.draw_rect(Rect2(o, Vector2(c, c)), Color("#a3827c"))
	for q in cells:
		overlay.draw_rect(Rect2(o + Vector2(q) * (c + 1), Vector2(c, c)), Color("#facb42"))

func cpos(x: float, y: float, z := 0.0) -> Vector2:
	return board.to_screen(Vector3(x + 0.5, z, y + 0.5))

func targets_of(d: Dictionary) -> Array:
	var f: Vector2i = Rules.D8[d.dir]
	if d.p.k == "big":
		return [Vector2i(d.x, d.y) + f * 2]
	if d.p.k == "split":
		return [Vector2i(d.x, d.y) + Rules.D8[(d.dir + 1) % 8], Vector2i(d.x, d.y) + Rules.D8[(d.dir + 7) % 8]]
	return [Vector2i(d.x, d.y) + f]

func _draw_overlay() -> void:
	if map.is_empty() or title.visible:
		return
	var now := clock
	var animating := anim != null
	var at: float = anim.at if animating else 1e9
	var W: int = map.W
	# 밀기 칸 반짝임 (PUSH를 눌렀는데 밀 도미노가 없을 때 1.2초)
	var ph := (now - push_hint_t) / 1200.0
	if ph >= 0.0 and ph < 1.0:
		for k in map.cells.size():
			if map.cells[k].push:
				var c0 := cpos(k % W, k / W)
				var a := (1.0 - ph) * (0.5 + 0.5 * sin(ph * 30.0))
				overlay.draw_rect(Rect2(c0.round() - Vector2(12, 12), Vector2(24, 24)), Color(1, 0.85, 0.2, a), false, 2.0)
	# 힌트 칸: 금색 테두리가 천천히 숨쉬듯 (반투명 도미노만으론 잘 안 보여서)
	if phase == "place" and show_sol and not board.sol_only.is_empty():
		var ha := 0.55 + 0.35 * sin(now / 260.0)
		for hk in board.sol_only:
			var hs: Dictionary = map.sol[hk[0]][hk[1]]
			var hp_ := PackedVector2Array()
			for c in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector2(0, 0)]:
				hp_.append(board.to_screen(Vector3(hs.x + c.x, 0.02, hs.y + c.y)).round())
			overlay.draw_polyline(hp_, Color(1, 0.84, 0.25, ha), 2.0)
	# 못 놓는 칸: 빨간 테두리 + X 0.7초 (이유는 위 안내 글)
	var dnp := (now - deny_t) / 700.0
	if dnp >= 0.0 and dnp < 1.0 and deny_c.x >= 0:
		var a := 1.0 - dnp
		var pts := PackedVector2Array()
		for c in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector2(0, 0)]:
			pts.append(board.to_screen(Vector3(deny_c.x + c.x, 0.02, deny_c.y + c.y)).round())
		var red := Color(1, 0.25, 0.2, a)
		overlay.draw_polyline(pts, red, 2.0)
		overlay.draw_line(pts[0].lerp(pts[2], 0.25), pts[0].lerp(pts[2], 0.75), red, 2.0)
		overlay.draw_line(pts[1].lerp(pts[3], 0.25), pts[1].lerp(pts[3], 0.75), red, 2.0)
	if phase == "place":
		# (밀기 칸 글씨는 사용자 요청으로 뺌: 노란 줄무늬만으로 시작 칸 표시)
		# 누르고 있는 칸 테두리
		if hover != null:
			var pts := PackedVector2Array()
			for c in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector2(0, 0)]:
				pts.append(board.to_screen(Vector3(hover.x + c.x, 0.01, hover.y + c.y)).round())
			overlay.draw_polyline(pts, Color.WHITE, 1.0)
		var full_solution := show_sol and board.sol_only.is_empty()
		# 세운 도미노가 칠 곳 (흰 화살표)
		for d in map.doms:
			if full_solution or d.get("fell", false) or d.get("fixed", false):
				continue
			for t in targets_of(d):
				arrow(cpos(d.x, d.y), cpos(lerpf(d.x, t.x, 0.8), lerpf(d.y, t.y, 0.8)), Color(1, 1, 1, 0.45))
		# 끌고 있는 방향 미리보기
		if down != null and down.c != null and drag_dir != null:
			var g := {x = down.c.x, y = down.c.y, dir = drag_dir, p = sel_p() if sel_p() else {k = "n", el = ""}}
			var dd = dom_at(down.c.x, down.c.y)
			if dd:
				g.p = dd.p
			for t in targets_of(g):
				arrow(cpos(g.x, g.y), cpos(lerpf(g.x, t.x, 0.8), lerpf(g.y, t.y, 0.8)), Color(1, 1, 1, 0.9), 2.0)
		# 경로 미리보기 (점선) 와 예상 피해: 튜토리얼 판에서만 (사용자 결정 12-13). 개발자 모드에선 설정대로
		if not full_solution and preview_on():
			var sd := push_starts()
			if sd.size() > 0:
				var o := Rules.simulate(map, sd, false, relics)
				for l in o.lines:
					var col: Color = Color("#de442c") if (l.k == "rock" or l.k == "out") else (Rules.EL[l.el].c if l.el != "" else Color.WHITE)
					arrow(cpos(l.x1, l.y1), cpos(l.x2, l.y2), col, 1.0, true)
				# 옆면을 맞아 안 넘어지는 도미노: 빨간 X
				for w in o.wobbles:
					var wd: Dictionary = map.doms[w.d]
					var c0 := cpos(wd.x, wd.y, 0.7).round()
					overlay.draw_line(c0 + Vector2(-5, -5), c0 + Vector2(5, 5), Color("#de442c"), 2.0)
					overlay.draw_line(c0 + Vector2(-5, 5), c0 + Vector2(5, -5), Color("#de442c"), 2.0)
					text_at(c0 + Vector2(0, -8), "옆면", Color("#de442c"))
				for h in o.hits:
					var e: Dictionary = map.enemies[h.e]
					text_at(cpos(e.x, e.y, 1.15), "면역" if h.dmg == 0 else "-%d" % h.dmg, Color("#a49b98") if h.dmg == 0 else Color("#de442c"))
		if full_solution:   # 저장된 정답의 배치 방향. 유료 힌트에는 노출하지 않음
			for line in map.sol:
				for s in line:
					var f: Vector2i = Rules.D8[s.dir]
					var center := cpos(s.x, s.y)
					var step := (cpos(s.x + f.x, s.y + f.y) - center).normalized()
					arrow(center - step * 7, center + step * 9, Color("#211428"), 4.0)
					arrow(center - step * 6, center + step * 7, Color("#ffdc55"), 2.0)
	# 적 체력 칸
	for e in map.enemies:
		var dead: bool = e.get("dead", false)
		if dead and (not animating or at > e.deadT + 0.12):
			continue
		var hp_show: int = e.hp
		if animating and e.has("hits"):
			for h in e.hits:
				if h.t > at:
					hp_show += h.dmg
		var ep = board.enemy_pos(e, at, animating)
		var big: bool = e.type == "boss"
		var top = board.to_screen(Vector3(ep.x + 0.5, board.actor_height(e) + 0.08, ep.y + 0.55)).round()
		if big and not animating:
			for unit in map.enemies:
				if e.x==unit.x and e.y-unit.y in [1,2]:
					top.x-=19
		var n: int = e.max
		var pw := 6.0 if n <= 4 else 4.0
		for i in n:
			var r := Rect2(roundf(top.x - n * (pw + 2) / 2.0) + i * (pw + 2), top.y - 5, pw, 4)
			overlay.draw_rect(r.grow(1), Color("#18101d"))
			overlay.draw_rect(r, Color("#ff6b3d") if i < hp_show else Color("#3e3541"))
		# 쓰러지는 모양 표: 평소엔 숨기고, 이 적을 꾹 누르고 있을 때만 크게
		if not big and inspect_e == e:
			var pcn: String = Rules.FOES.get(e.type, {}).get("pc", "pawn")
			piece_glyph(Vector2(top.x - 12, top.y - 36), pcn, 5.0)
			text_at(Vector2(top.x, top.y - 52), PC_NAME[pcn], Color("#facb42"))
	if animating:
		# 물에 밀린 적: 지나간 자리에 물줄기와 물방울
		for e in map.enemies:
			if not e.has("path"):
				continue
			for i in range(1, e.path.size()):
				var a: Dictionary = e.path[i]
				var q: float = (at - a.t) / 0.5
				if q < 0 or q > 1.6:
					continue
				var p0: Dictionary = e.path[i - 1]
				var pc := board.enemy_pos(e, at, true)
				var s0 := cpos(p0.x, p0.y, 0.05)
				var s1 := cpos(pc.x, pc.y, 0.05) if q <= 1 else cpos(a.x, a.y, 0.05)
				var al := clampf(1.6 - q, 0, 1)
				overlay.draw_line(s0.round(), s1.round(), Color(0.23, 0.63, 1.0, 0.8 * al), 5.0)
				overlay.draw_line(s0.round(), s1.round(), Color(0.85, 0.95, 1.0, 0.9 * al), 1.0)
				for j in 4:
					var dp := s0.lerp(s1, j / 4.0) + Vector2(sin(j * 2.3 + at * 9) * 4, -absf(cos(j * 1.7 + at * 7)) * 6 * al)
					overlay.draw_rect(Rect2(dp.round(), Vector2(2, 2)), Color(0.85, 0.95, 1.0, al))
		# 효과 글씨 (첨벙!, 감전!, 쾅! ...)
		for f in anim.fx:
			if at < f.t or at > f.t + 1.6:
				continue
			var r: float = at - f.t
			var c := Color("#faf0ce")
			if f.txt == "철썩!" or f.txt == "첨벙!" or f.txt == "퐁당!":
				c = Color("#9fe0ff")
			elif f.txt == "감전!" or f.txt == "찌릿!":
				c = Color("#facb42")
			elif f.txt == "쾅!":
				c = Color("#ff6b3d")
			elif f.txt == "화르륵!" or f.txt == "지글!":
				c = Color("#ea8c2c")
			if f.txt == "쾅!":
				# 쾅: 크게 튀어나왔다가 줄어드는 글자 + 퍼지는 충격파 고리 + 흩어지는 별
				var cp := cpos(f.x, f.y, 0.5)
				# 크기는 2점 그대로, 처음엔 하얗게 번쩍 + 좌우로 떨림 (크기를 바꾸면 점 크기가 달라져서)
				var ca := Color.WHITE if r < 0.08 else c
				ca.a = clampf((1.6 - r) * 1.5, 0, 1)
				var jx := (2.0 if int(r * 40.0) % 2 == 0 else -2.0) if r < 0.2 else 0.0
				text_at(cp - Vector2(-jx, 22 + round(r * 10)), "쾅!", ca, 24)
				if r < 0.5:
					var rr := 6.0 + r * 90.0
					var wa := 1.0 - r / 0.5
					overlay.draw_arc(cp.round(), rr, 0, TAU, 24, Color(1, 0.95, 0.8, wa), 3.0)
					overlay.draw_arc(cp.round(), rr * 0.7, 0, TAU, 20, Color(1, 0.4, 0.3, wa * 0.8), 2.0)
					for j in 8:
						var an := j * TAU / 8 + 0.3
						var sp := cp + Vector2(cos(an), sin(an) * 0.7) * (rr * 1.1)
						overlay.draw_rect(Rect2(sp.round() - Vector2(2, 2), Vector2(4, 4)), Color(1, 0.9, 0.4, wa))
				continue
			text_at(cpos(f.x, f.y, 1.0) - Vector2(0, r * 14), f.txt, c)
		# 연쇄 숫자 (콤보): 4개부터 노랑, 8개부터 빨강
		for c in anim.combo:
			var r: float = at - c.t
			if r < 0 or r > 1.2:
				continue
			var sz := 24 if c.n >= 4 else 12
			var col := Color("#ff6b3d") if c.n >= 8 else (Color("#facb42") if c.n >= 4 else Color.WHITE)
			if r < 0.06:
				col = Color.WHITE   # 처음엔 하얗게 번쩍
			col.a = minf(1.0, (1.2 - r) * 2.5)
			text_at(cpos(c.x, c.y, 1.1) - Vector2(0, round(r * 12)), str(c.n), col, sz)
	var vp := get_viewport().get_visible_rect().size
	# 전멸: 하얀 번쩍임과 큰 글자
	if animating and anim.flash > 0:
		var q: float = (now - anim.flash) / 350.0
		if q < 1:
			overlay.draw_rect(Rect2(Vector2.ZERO, vp), Color(1, 1, 1, 0.6 * (1 - q)))
	if animating and anim.banner > 0:
		var q: float = (now - anim.banner) / 1000.0
		# 전멸!: 2점 크기 고정. 처음엔 하얗게 번쩍이며 위아래로 쿵쿵 (크기 대신)
		var bc := Color.WHITE if q < 0.1 else Color("#facb42")
		var by := (-4.0 if q < 0.06 else (2.0 if q < 0.12 else 0.0))
		text_at(Vector2(vp.x / 2, vp.y * 0.2 + by), "전멸!", bc, 24, Color("#422a13"))
	# 날아가는 코인
	var tg := coin_chip.get_global_rect().get_center()
	var keep := []
	for c in coins_fly:
		var q: float = (now - c.t0) / 900.0
		if q < 0:
			keep.append(c)
			continue
		if q >= 1:
			sfx.play("coin", -10.0, randf_range(0.95, 1.1))   # 코인 도착 '찰랑' 
			continue
		keep.append(c)
		var p: Vector2
		if q < 0.3:
			p = c.from.lerp(c.from + Vector2(c.jx, -50), q / 0.3)
		else:
			p = (c.from + Vector2(c.jx, -50)).lerp(tg, (q - 0.3) / 0.7)
		overlay.draw_circle(p.round(), 4, Color("#ba7124"))
		overlay.draw_circle(p.round(), 3, Color("#facb42"))
	coins_fly = keep

# =====================================================================
# 입력 (터치는 마우스처럼 들어와요)
# =====================================================================
func _unhandled_input(ev: InputEvent) -> void:
	if map.is_empty() or modal.visible or help.visible:
		return
	# --- 두 손가락: 옮기기(이동), 벌리기(확대), 비틀기(회전)
	if ev is InputEventScreenTouch:
		if touches.size() >= 2:
			gesture_lock = true
			down = null
			rdrag = null
			hover = null
			board.set_ghost(null, 0, null)
			gesture = gesture_state()
		else:
			gesture = null
		return
	if ev is InputEventScreenDrag:
		if touches.size() >= 2:
			var g := gesture_state()
			if gesture != null:
				cam_pan(g.c - gesture.c)
				if g.d > 1 and gesture.d > 1:
					cam_zoom(gesture.d / g.d)
				cam_man.yaw -= wrapf(g.a - gesture.a, -PI, PI)
			gesture = g
		return
	if ev is InputEventMouseButton:
		if ev.button_index == MOUSE_BUTTON_WHEEL_UP and ev.pressed:
			cam_zoom(0.9)
		elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN and ev.pressed:
			cam_zoom(1.1)
		elif ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				if touches.size() <= 1:
					gesture_lock = false
				if gesture_lock:
					return
				if phase == "place":
					down = {c = board.cell_at(ev.position), p = ev.position, t = clock}
					drag_dir = null
					hover = down.c
					update_ghost()
				else:
					# 연출 중·결과 화면: 한 손가락으로 끌면 카메라가 돌아감
					rdrag = {p = ev.position, moved = false, btn = 1}
			else:
				if rdrag != null and rdrag.btn == 1:
					rdrag = null
				elif down != null:
					var c = down.c
					var dir = drag_dir
					down = null
					drag_dir = null
					hover = null
					board.set_ghost(null, 0, null)
					var was_inspect = inspect_e != null
					inspect_e = null
					if c != null and not gesture_lock and not was_inspect:
						click_cell(c.x, c.y, dir)
		elif ev.button_index == MOUSE_BUTTON_RIGHT or ev.button_index == MOUSE_BUTTON_MIDDLE:
			if ev.pressed:
				rdrag = {p = ev.position, moved = false, btn = 2 if ev.button_index == MOUSE_BUTTON_RIGHT else 3}
			elif rdrag != null:
				# 오른쪽 버튼을 끌지 않고 떼면: 도미노 돌리기
				if rdrag.btn == 2 and not rdrag.moved:
					var c = board.cell_at(ev.position)
					if c != null:
						click_cell(c.x, c.y, "rot")
				rdrag = null
	elif ev is InputEventMouseMotion:
		if gesture_lock:
			return
		if rdrag != null:
			if (ev.position - rdrag.p).length() > 4:
				rdrag.moved = true
			if rdrag.moved:
				if rdrag.btn == 3 or (ev.shift_pressed and rdrag.btn == 2):
					cam_pan(ev.relative)
				else:
					cam_rotate(ev.relative)
		elif down != null:
			var dv: Vector2 = ev.position - down.p
			if dv.length() > 10 and down.c != null:
				drag_dir = screen_dir(down.c, dv)
			update_ghost()
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		var kc: int = ev.keycode
		match kc:
			KEY_RIGHT: set_dir(0)
			KEY_DOWN: set_dir(2)
			KEY_LEFT: set_dir(4)
			KEY_UP: set_dir(6)
			KEY_SPACE: try_push()
			KEY_V: toggle_view()
			KEY_P: toggle_prev()
			KEY_B: toggle_side()
			KEY_H: help.visible = true
			KEY_C: cam_man = null
			KEY_R: set_dir((last_dir + 1) % 8)
		if kc >= KEY_1 and kc <= KEY_9:
			var g := groups()
			var i := kc - KEY_1
			if i < g.size():
				sel_key = g[i].k
				ui()

# 손가락 기록은 버튼 위에서 뗀 경우까지 모두 보도록 _input에서 함
# (예전엔 버튼 위에서 손을 떼면 기록이 남아서, 두 손가락 조작 뒤 도미노가 안 놓였어요)
# 스크롤 칸 끌어서 내리기: 스크롤바 말고 칸 안 아무 데나 누른 채 위아래로 끌면 움직임.
# 6점 넘게 끌면 "끌기"로 보고, 눌렀던 버튼은 눌림을 취소해서 놓아도 안 눌리게 함.
var scrolls := []          # 화면에 있는 ScrollContainer 모음 (node_added 로 자동 등록)
var sdrag := {}            # 끌기 상태 {sc, y0, v0, on}

func scroll_at(pos: Vector2) -> ScrollContainer:
	var hit: ScrollContainer = null
	for sc in scrolls:
		if is_instance_valid(sc) and sc.is_visible_in_tree() and sc.get_global_rect().has_point(pos):
			var bar: VScrollBar = sc.get_v_scroll_bar()
			if bar.max_value - bar.page > 1.0:
				hit = sc   # 나중에 만든 칸(위에 떠 있는 창)이 우선
	return hit

func scroll_drag(ev: InputEvent) -> void:
	if (ev is InputEventMouseButton or ev is InputEventMouseMotion) and ev.position.x < -1000.0:
		return   # 아래에서 만든 "눌림 취소" 신호는 그냥 통과
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			var sc := scroll_at(ev.position)
			sdrag = {} if sc == null else {sc = sc, y0 = ev.position.y, v0 = sc.scroll_vertical, on = false}
			# 스크롤바 자체를 누른 건 원래대로
			if sc and sc.get_v_scroll_bar().get_global_rect().has_point(ev.position):
				sdrag = {}
		elif not sdrag.is_empty():
			if sdrag.on:
				get_viewport().set_input_as_handled()   # 끈 뒤 놓은 건 버튼 누름으로 치지 않음
			sdrag = {}
	elif ev is InputEventMouseMotion and not sdrag.is_empty() and is_instance_valid(sdrag.sc):
		var dy: float = ev.position.y - sdrag.y0
		if not sdrag.on and absf(dy) > 6.0:
			sdrag.on = true
			# 눌려 있던 버튼은 손가락이 화면 밖으로 나가서 놓은 걸로 처리 → 눌림 취소
			var out := InputEventMouseMotion.new()
			out.button_mask = MOUSE_BUTTON_MASK_LEFT
			out.position = Vector2(-9999, -9999)
			out.global_position = out.position
			get_viewport().push_input.call_deferred(out)
			var up := InputEventMouseButton.new()
			up.button_index = MOUSE_BUTTON_LEFT
			up.pressed = false
			up.position = Vector2(-9999, -9999)
			up.global_position = up.position
			get_viewport().push_input.call_deferred(up)
		if sdrag.on:
			sdrag.sc.scroll_vertical = int(sdrag.v0 - dy)
			get_viewport().set_input_as_handled()

func _input(ev: InputEvent) -> void:
	if boss_entry != null:
		get_viewport().set_input_as_handled()
		if (ev is InputEventScreenTouch and ev.pressed) or (ev is InputEventMouseButton and ev.pressed and ev.button_index==MOUSE_BUTTON_LEFT) or ev.is_action_pressed("ui_accept") or ev.is_action_pressed("ui_cancel"):
			boss_entry.finish()
		return
	scroll_drag(ev)
	if ev is InputEventScreenTouch:
		if ev.pressed:
			if ev.index == 0:
				touches.clear()   # 첫 손가락이 새로 닿음 = 다른 손가락은 모두 떨어진 상태
			touches[ev.index] = ev.position
		else:
			touches.erase(ev.index)
			if touches.is_empty():
				gesture = null
	elif ev is InputEventScreenDrag:
		touches[ev.index] = ev.position

func gesture_state() -> Dictionary:
	var ps := touches.values()
	var a: Vector2 = ps[0]
	var b: Vector2 = ps[1]
	return {c = (a + b) / 2, d = a.distance_to(b), a = (b - a).angle()}

# 화면에서 끈 방향 → 판의 방향 (카메라를 돌려도 맞게, 이웃 칸이 화면에서 어느 쪽인지 보고 고름)
func screen_dir(c: Vector2i, dv: Vector2) -> int:
	var o := cpos(c.x, c.y)
	var best := 0
	var bs := -2.0
	for i in 8:
		var v := cpos(c.x + Rules.D8[i].x, c.y + Rules.D8[i].y) - o
		var sc := v.normalized().dot(dv.normalized())
		if sc > bs:
			bs = sc
			best = i
	return best

# 끄는 동안 반투명 도미노로 미리 보여줌
func update_ghost() -> void:
	if down == null or down.c == null or phase != "place":
		board.set_ghost(null, 0, null)
		return
	var c: Vector2i = down.c
	if dom_at(c.x, c.y) != null:
		board.set_ghost(null, 0, null)
		return
	var cell: Dictionary = map.cells[c.y * map.W + c.x]
	if Rules.NOSTAND.has(cell.t):
		board.set_ghost(null, 0, null)
		return
	var ad = auto_dir(c.x, c.y)
	board.set_ghost(c, drag_dir if drag_dir != null else (ad if ad != null else last_dir), sel_p())

# =====================================================================
# 화면 버튼 만들기
# =====================================================================
func flat(bg: Color, border := Color(0, 0, 0, 0.55), bw := 1, pad := Vector2(6, 3)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.border_width_bottom = bw + 1
	s.content_margin_left = pad.x
	s.content_margin_right = pad.x
	s.content_margin_top = pad.y
	s.content_margin_bottom = pad.y
	s.anti_aliasing = false
	return s

# ===== 양피지·나무 느낌의 도트 테두리 =====
# 8x8 그림 하나로 테두리(모서리 1점 깎음, 어두운 외곽선, 위·왼쪽 밝은 줄, 아래·오른쪽 그림자)를 만들고 늘려 씀
const INK := Color("#e5cfa1")
const HEAD_GOLD := Color("#facb42")   # 제목 금색 (모든 제목·강조는 이 색 하나)       # 돌판 위 글씨 색 (양피지 색 글씨)
# UI 재질 통일: 예전 양피지 칸 → 나무 테두리 느낌의 어두운 돌판 (시작화면 그림 톤)
const PAPER := [Color("#2b252f"), Color("#170d0e"), Color("#3e3541"), Color("#201b23")]
const PAPER2 := [Color("#3e3541"), Color("#170d0e"), Color("#3e3541"), Color("#2b252f")]
const WSLAB := [Color("#2b252f"), Color("#170d0e"), Color("#6c473e"), Color("#422a13")]   # 나무 테두리 돌판
const WSLAB_H := [Color("#3e3541"), Color("#170d0e"), Color("#a2642f"), Color("#422a13")]
const WSLAB_D := [Color("#201b23"), Color("#170d0e"), Color("#422a13"), Color("#301a0b")]
const WOOD := [Color("#a2642f"), Color("#301a0b"), Color("#ea8c2c"), Color("#6c473e")]
const WOOD_H := [Color("#ba7124"), Color("#301a0b"), Color("#e2a940"), Color("#a2642f")]
const WOOD_P := [Color("#a2642f"), Color("#301a0b"), Color("#6c473e"), Color("#a2642f")]
const WOOD_D := [Color("#6c473e"), Color("#301a0b"), Color("#6c473e"), Color("#5d3723")]
const DARKWOOD := [Color("#5d3723"), Color("#170d0e"), Color("#6c473e"), Color("#422a13")]
const TRAY := [Color("#422a13"), Color("#170d0e"), Color("#301a0b"), Color("#422a13")]
const STONE := [Color("#5c5560"), Color("#18101d"), Color("#6d6271"), Color("#3e3541")]
const STONE_H := [Color("#5c5560"), Color("#18101d"), Color("#817783"), Color("#3e3541")]
const STONE_P := [Color("#3e3541"), Color("#18101d"), Color("#2b252f"), Color("#5c5560")]
const STONE_D := [Color("#2b252f"), Color("#18101d"), Color("#3e3541"), Color("#2b252f")]
const SLAB := [Color("#2b252f"), Color("#170d0e"), Color("#3e3541"), Color("#201b23")]
const GOLD := [Color("#f5c542"), Color("#5d3723"), Color("#fff0a0"), Color("#ea8c2c")]
const GOLD_H := [Color("#facb42"), Color("#5d3723"), Color("#faf0ce"), Color("#e2a940")]
const GOLD_P := [Color("#e2a940"), Color("#5d3723"), Color("#ba7124"), Color("#f5c542")]
# PUSH 전용 두꺼운 금판 버튼: 위 밝은 줄, 금색 면, 아래 어두운 옆면(두께), 네 모서리 징.
# lip = 옆면 두께 (평소 4, 누르면 1 → 면이 아래로 쑥 들어감)
func push_box(lip: int, hot := false, wood := false) -> StyleBoxTexture:
	var key := "pushbox%d%s%s" % [lip, hot, wood]
	var tex: ImageTexture = _tex.get(key)
	var n := 24
	if tex == null:
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		var O := Color("#301a0b")
		var top := 4 - lip   # 눌리면 면이 내려감
		var face_hi := Color("#faf0ce") if hot else Color("#fff0a0")
		var face := Color("#facb42") if hot else Color("#f5c542")
		var face_lo := Color("#e2a940") if hot else Color("#e2a940")
		var side_hi := Color("#ba7124")
		var side := Color("#6c473e")
		var rim_lo := Color("#ba7124")
		var rim_r := Color("#ea8c2c")
		var stud := Color("#a2642f")
		var stud_hi := Color("#faf0ce")
		if wood:   # 나무판: 금판과 같은 모양, 색만 나무
			face_hi = Color("#e2a940") if hot else Color("#e2a940")
			face = Color("#ba7124") if hot else Color("#ba7124")
			face_lo = Color("#a2642f") if hot else Color("#a2642f")
			side_hi = Color("#6c473e")
			side = Color("#422a13")
			rim_lo = Color("#6c473e")
			rim_r = Color("#a2642f")
			stud = Color("#301a0b")
			stud_hi = Color("#e5cfa1")
		for y in n:
			for x in n:
				var edge := x == 0 or x == n - 1 or y == top or y == n - 1
				var corner := (x == 0 or x == n - 1) and (y == top or y == n - 1)
				if y < top or corner:
					continue
				var c := face
				if edge:
					c = O
				elif y >= n - 1 - lip:   # 아래 옆면(두께)
					c = side_hi if y == n - 1 - lip else side
				elif y == n - 2 - lip:
					c = rim_lo   # 면 아래 테두리
				elif y == top + 1:
					c = face_hi
				elif x == 1 and y < n - 2 - lip:
					c = face_hi
				elif x == n - 2:
					c = rim_r
				elif y >= top + (n - top - lip) / 2 + 1:
					c = face_lo
				img.set_pixel(x, y, c)
		# 모서리 징 4개 (어두운 점 + 밝은 반짝)
		for pt in [Vector2i(3, top + 3), Vector2i(n - 4, top + 3), Vector2i(3, n - 4 - lip), Vector2i(n - 4, n - 4 - lip)]:
			img.set_pixel(pt.x, pt.y, stud)
			img.set_pixel(pt.x - 1, pt.y - 1, stud_hi)
		tex = ImageTexture.create_from_image(img)
		_tex[key] = tex
	var st := StyleBoxTexture.new()
	st.texture = tex
	st.texture_margin_left = 6
	st.texture_margin_right = 6
	st.texture_margin_top = 7
	st.texture_margin_bottom = 9
	st.content_margin_left = 6
	st.content_margin_right = 6
	st.content_margin_top = 4 - lip   # 글씨도 면과 같이 내려감
	st.content_margin_bottom = lip + 1
	return st

func pix_box(pal: Array, pad := Vector2(5, 2)) -> StyleBoxTexture:
	var key := "box%s%s%s%s" % [pal[0].to_html(), pal[1].to_html(), pal[2].to_html(), pal[3].to_html()]
	var tex: ImageTexture = _tex.get(key)
	if tex == null:
		var n := 8
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		for y in n:
			for x in n:
				if (x == 0 or x == n - 1) and (y == 0 or y == n - 1):
					continue
				var c: Color = pal[0]
				if x == 0 or y == 0 or x == n - 1 or y == n - 1:
					c = pal[1]
				elif y == n - 2 or x == n - 2:
					c = pal[3]
				elif y == 1 or x == 1:
					c = pal[2]
				img.set_pixel(x, y, c)
		tex = ImageTexture.create_from_image(img)
		_tex[key] = tex
	var st := StyleBoxTexture.new()
	st.texture = tex
	st.set_texture_margin_all(3)
	st.content_margin_left = pad.x
	st.content_margin_right = pad.x
	st.content_margin_top = pad.y
	st.content_margin_bottom = pad.y
	return st

# 작은 도트 아이콘 (글자 그림 → 그림). 글자마다 색이 정해져 있음
const ICON_PAL := {o = "#170d0e", r = "#e8323c", w = "#e5cfa1", y = "#f5c542", l = "#fff0a0", d = "#ea8c2c",
	b = "#ba7124", h = "#e2a940", g = "#e2a940", p = "#e5cfa1", k = "#301a0b", f = "#e8323c", s = "#a49b98",
	n = "#86aecd", m = "#6d6271", e = "#ea8c2c", q = "#a49b98", u = "#a2642f", v = "#3e3541",
	c = "#3aa0ff", a = "#9fe0ff", z = "#faf0ce"}
const ICONS := {
	play = ["kk.....", "kkkk...", "kkkkkk.", "kkkkkkk", "kkkkkk.", "kkkk...", "kk....."],
	book = ["ooooooooo", "okeeeeeeo", "okeyyyyeo", "okeeeeeeo", "okeyyyyeo", "okeeeeeeo", "okeeeeeeo", "ooooooooo", ".olllllll", ".oooooooo"],
	gear = ["...ll...", ".l.ll.l.", "..llll..", "llloolll", "llloolll", "..llll..", ".l.ll.l.", "...ll..."],
	# 부적 아이콘 (9x9)
	r_recycle = ["....o....", "...ono...", "..onnno..", "oooonoooo", "ommmnmmmo", "ommmmmmmo", "ommmmmmmo", "ooooooooo"],
	r_fire = ["....o....", "...oeo...", "...oeeo..", "..oeyeo..", ".oeyyyeo.", ".oeylyeo.", "oeyllyyeo", "oeyyyyyeo", ".ooooooo."],
	r_lucky = ["..ooooo..", ".oyyyyyo.", "oyyylyyyo", "oylllllyo", "oyylllyyo", "oyylylyyo", ".oyyyyyo.", "..ooooo.."],
	r_vital = ["...ooo...", "...owo...", "...oro...", "ooooroooo", "orrrrrrro", "ooooroooo", "...oro...", "...oro...", "...ooo..."],
	r_shock = ["....ooo..", "...oyyo..", "..oyyo...", ".oyyyoo..", "ooooyyo..", "...oyo...", "..oyo....", ".oyo.....", ".oo......"],
	r_coin = ["..o.o.o..", "...ooo...", "..obbbo..", ".obhhhbo.", "obhhyhhbo", "obhyyyhbo", "obhhyhhbo", ".obbbbbo.", "..ooooo.."],
	# 아래 줄용 금화: 앞면(밝은 테두리·가운데 홈) + 아래 두께(어두운 옆면) → 동전으로 보이게
	coin2 = ["...ooooooo...", "..ollllllyo..", ".ollyyyyyydo.", "olyyyydyyyydo", "olyyyydyyyydo", "olyyyydyyyydo", "olyyyydyyyddo", "oddyyyyyyddud", "ouddddddddduo", ".ouuuuuuuuuo.", "..ooooooooo.."],
	star = ["......o......", ".....oyo.....", ".....oyo.....", "....oyyyo....", "ooooylyyyoooo", "oyyyllyyyyyyo", ".oyylyyyyyyo.", "..oyyyyyydo..", "..oyyyyyydo..", ".oyyydodyyyo.", ".oyydo.odyyo.", "oydo.....odyo", "oo.........oo"],
	star_e = ["......o......", ".....ovo.....", ".....ovo.....", "....ovvvo....", "oooovvvvvoooo", "ovvvvvvvvvvvo", ".ovvvvvvvvvo.", "..ovvvvvvvo..", "..ovvvvvvvo..", ".ovvvvovvvvo.", ".ovvvo.ovvvo.", "ovvo.....ovvo", "oo.........oo"],
	heart = [".ooo.ooo.", "owwrorrro", "owrrrrrro", "orrrrrrro", ".orrrrro.", "..orrro..", "...oro...", "....o...."],
	coin = ["..ooooo..", ".oyyyyyo.", "oyllyyydo", "oylyyyydo", "oylyyyydo", "oyyyyyddo", "oydddddo.", ".ooooooo."],
	chest = [".ooooooooo.", "obhhhhhhhbo", "obbbbbbbbbo", "ooooooooooo", "obbbbybbbbo", "obbbbobbbbo", "obbbbbbbbbo", "ooooooooooo"],
	slime = ["...ooo...", "..oqqqo..", ".oqyqyqo.", ".oqqqqqo.", "..oqqqo..", "..ooooo..", "...oqo...", "..oqqqo..", ".oqqqqqo.", "ooooooooo"],   # 남은 적: 저주받은 폰
	token = ["...ooo...", "..olyyo..", "..oyyyo..", "...ooo...", "..oyyyo..", "...oyo...", "..oyyyo..", ".oyyyyyo.", "ooooooooo"],   # 내 말 (금색 폰)
	king = ["....o....", "...ooo...", "....o....", "..ooooo..", "..oqqqo..", "...oqo...", "..oqqqo..", ".oqqqqqo.", "ooooooooo"],
	rook = [".........", ".........", ".o.o.o.o.", ".ooooooo.", "..oqqqo..", "..oqqqo..", "..oqqqo..", ".oqqqqqo.", ".ooooooo."],   # 9x9 가운데 맞춤 (킹과 바닥 줄 같게)
	v_top = ["ooooooooooo", "osososososo", "ooooooooooo", "osososososo", "ooooooooooo", "osososososo", "ooooooooooo"],   # 위에서 보기
	v_tilt = ["...oooooooo", "..osososos.", ".oooooooo..", "osososos...", "oooooooo...", "...........", "..........."],   # 비스듬히 보기
	reset = ["..ooooo..", ".o.....o.", "o.......o", "o...o...o", "o.......o", "oo.....o.", "ooo.ooo..", "ooo......"],   # 시점 초기화 (돌아가는 화살표)
	drop = ["....o....", "...oco...", "..occco..", "..occco..", ".occccco.", "ocaccccco", "ocaacccco", "occccccco", ".occccco.", "..ooooo.."],   # 물방울 (연못 테마)
	lock = ["..ooooo..", ".oszzzso.", ".os...so.", ".os...so.", "ooooooooo", "oyyyyyyyo", "oyyyoyyyo", "oyyyoyyyo", "odddddddo", "ooooooooo"],   # 자물쇠 (잠긴 테마): 쇠 고리 + 금 몸통
	arrow_l = ["...o....", "..ozo...", ".ozzoooo", "ozzzzzzo", ".ozzoooo", "..ozo...", "...o...."],   # 뒤로 가기 (글꼴 ← 대신)
	stud = [".ooo.", "olyyo", "oyyyo", "oyydo", ".ooo."],   # 금 징 (칸 제목 앞)
	flag = ["oo.......", "osffffo..", "osfffffo.", "osffffo..", "osoooo...", "os.......", "os.......", "oo......."],
}
func icon_tex(name: String) -> ImageTexture:
	var key := "icon" + name
	if _tex.has(key):
		return _tex[key]
	var rows: Array = ICONS[name]
	var img := Image.create(rows[0].length(), rows.size(), false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in rows.size():
		for x in rows[y].length():
			var ch: String = rows[y][x]
			if ch != ".":
				img.set_pixel(x, y, Color(ICON_PAL[ch]))
	var t := ImageTexture.create_from_image(img)
	_tex[key] = t
	return t

# 아이콘 2배 크기 (버튼용)
# 시작 화면과 대화창에 쓰는 금판·나무판 버튼
func menu_btn(t: String, wood: bool, cb: Callable, parent: Node) -> Button:
	var b := mk_btn(t, cb, parent)
	b.custom_minimum_size = Vector2(0, 34)
	b.add_theme_stylebox_override("normal", push_box(4, false, wood))
	b.add_theme_stylebox_override("hover", push_box(4, true, wood))
	b.add_theme_stylebox_override("pressed", push_box(1, true, wood))
	var fc := Color("#faf0ce") if wood else Color("#301a0b")
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(k, fc)
	if wood:
		b.add_theme_color_override("font_shadow_color", Color("#301a0b"))
		b.add_theme_constant_override("shadow_offset_x", 1)
		b.add_theme_constant_override("shadow_offset_y", 1)
	return b

func icon_x(name: String, k: int) -> ImageTexture:
	var key := "iconx%d%s" % [k, name]
	if _tex.has(key):
		return _tex[key]
	var img := icon_tex(name).get_image()
	img.resize(img.get_width() * k, img.get_height() * k, Image.INTERPOLATE_NEAREST)
	var t := ImageTexture.create_from_image(img)
	_tex[key] = t
	return t

func icon_big(name: String) -> ImageTexture:
	var key := "icon2" + name
	if _tex.has(key):
		return _tex[key]
	var img := icon_tex(name).get_image()
	img.resize(img.get_width() * 2, img.get_height() * 2, Image.INTERPOLATE_NEAREST)
	var t := ImageTexture.create_from_image(img)
	_tex[key] = t
	return t

# 체력: 하트 옆에 최대 체력만큼 칸을 나눈 막대 (찬 칸 빨강, 빈 칸 어두운 갈색)
func hp_bar(big := false) -> Control:
	var c := Control.new()
	# big: 아래 줄용 (PUSH 높이에 맞춘 큰 칸). 칸 크기 cw x ch
	var cw := 12 if big else 9
	var ch := 18 if big else 10
	c.custom_minimum_size = Vector2(max_hp * cw + 1, ch)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		for i in max_hp:
			var r := Rect2(i * cw, 0, cw + 1, ch)
			c.draw_rect(r, Color("#301a0b"))
			var on := i < hp
			var iw := cw - 1
			c.draw_rect(Rect2(r.position + Vector2(1, 1), Vector2(iw, ch - 2)), Color("#e8323c") if on else Color("#6c473e"))
			c.draw_rect(Rect2(r.position + Vector2(1, 1), Vector2(iw, 2 if not big else 3)), Color("#ea8c2c") if on else Color("#6c473e"))
			c.draw_rect(Rect2(r.position + Vector2(1, ch - (3 if not big else 4)), Vector2(iw, 2 if not big else 3)), Color("#e8323c") if on else Color("#5d3723")))
	return c

func pixel_font(path: String) -> FontFile:
	var f: FontFile = load(path)
	f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	f.hinting = TextServer.HINTING_NONE
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	return f

func make_theme() -> Theme:
	# 글꼴: 갈무리(Galmuri, 한글 도트 글꼴, SIL OFL). 사용자 선택: 기본 글씨도 갈무리11 굵게(12px). 14는 15px 배수로만 씀
	font = pixel_font("res://fonts/Galmuri11-Bold.ttf")
	font_bold = pixel_font("res://fonts/Galmuri11-Bold.ttf")
	font_big = font_bold   # 큰 글씨도 굵게로 통일 (예전 갈무리14는 안 씀)
	var th := Theme.new()
	th.default_font = font
	th.default_font_size = 12
	th.set_stylebox("normal", "Button", pix_box(WOOD))
	th.set_stylebox("hover", "Button", pix_box(WOOD_H))
	th.set_stylebox("pressed", "Button", pix_box(WOOD_P))
	th.set_stylebox("disabled", "Button", pix_box(WOOD_D))
	th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	th.set_color("font_color", "Button", Color("#faf0ce"))
	th.set_color("font_hover_color", "Button", Color("#faf0ce"))
	th.set_color("font_pressed_color", "Button", Color("#fff0a0"))
	th.set_color("font_disabled_color", "Button", Color("#a3827c"))
	th.set_color("font_outline_color", "Button", Color("#301a0b"))
	th.set_constant("outline_size", "Button", 0)
	th.set_constant("h_separation", "Button", 4)
	th.set_stylebox("panel", "PanelContainer", pix_box(WSLAB, Vector2(4, 1)))
	th.set_color("font_color", "Label", Color("#faf0ce"))
	th.set_color("font_outline_color", "Label", Color("#18101d"))
	th.set_stylebox("normal", "RichTextLabel", StyleBoxEmpty.new())
	th.set_color("default_color", "RichTextLabel", Color("#faf0ce"))
	th.set_stylebox("normal", "OptionButton", pix_box(PAPER2))
	# 스크롤 막대: 기본 회색 대신 어두운 홈 + 나무 손잡이 (화면 통일 12-18)
	for sb in ["VScrollBar", "HScrollBar"]:
		var track := pix_box(WSLAB_D, Vector2(2, 2))
		th.set_stylebox("scroll", sb, track)
		th.set_stylebox("scroll_focus", sb, track)
		th.set_stylebox("grabber", sb, pix_box(WOOD, Vector2(2, 2)))
		th.set_stylebox("grabber_highlight", sb, pix_box(WOOD_H, Vector2(2, 2)))
		th.set_stylebox("grabber_pressed", sb, pix_box(GOLD, Vector2(2, 2)))
	return th

func build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	ui_root = Control.new()
	ui_root.theme = make_theme()
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(ui_root)
	overlay = Control.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.draw.connect(_draw_overlay)
	ui_root.add_child(overlay)
	msg = Label.new()
	msg.add_theme_stylebox_override("normal", pix_box(WSLAB, Vector2(8, 3)))
	msg.add_theme_color_override("font_color", Color("#faf0ce"))
	msg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(msg)
	# 위 왼쪽: 메뉴 버튼 하나만 (설명·전체 화면은 메뉴 안)
	hud = VBoxContainer.new()
	ui_root.add_child(hud)
	side_btn = mk_btn("☰ 메뉴", toggle_side, hud)
	side_btn.custom_minimum_size = Vector2(64, NAV_BTN.y)   # 16:9에서 첫 줄 왼쪽 폰을 가리지 않게
	side_btn.add_theme_color_override("font_color", Color("#facb42"))
	tool_btns.quick_sol = mk_btn("정답", toggle_dev_solution, hud)
	tool_btns.quick_sol.visible = false
	chip_top = VBoxContainer.new()   # (예전 판 이름 칩 자리: 이제 안 씀)
	chip_top.visible = false
	hud.add_child(chip_top)
	# 아래 얇은 줄: 왼쪽 손패 칸들 · 오른쪽 목표(도전 모드는 체력·코인) · PUSH
	dock = PanelContainer.new()
	dock.add_theme_stylebox_override("panel", pix_box(WSLAB, Vector2(2, 2)))
	ui_root.add_child(dock)
	var col := HBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	dock.add_child(col)
	# 블럭 칸: 6칸 고정. 종류가 더 많으면 양쪽 ◀ ▶ 로 한 칸씩 넘김
	var hrow := HBoxContainer.new()
	hrow.add_theme_constant_override("separation", 2)
	col.add_child(hrow)
	hand_prev = mk_btn("◀", func():
		hand_off -= 1
		ui(), hrow)
	hand_prev.custom_minimum_size = Vector2(14, 34)
	hand_box = GridContainer.new()
	hand_box.columns = HAND_SLOTS
	hand_box.add_theme_constant_override("h_separation", 2)
	hrow.add_child(hand_box)
	hand_next = mk_btn("▶", func():
		hand_off += 1
		ui(), hrow)
	hand_next.custom_minimum_size = Vector2(14, 34)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(gap)
	chip_grid = GridContainer.new()
	chip_grid.columns = 4
	chip_grid.add_theme_constant_override("h_separation", 2)
	chip_grid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chip_grid.add_theme_constant_override("h_separation", 4)
	chip_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(chip_grid)
	# (방향 화살표 버튼은 뺌: 방향은 칸을 누른 채 끌어서 정하거나, 이어 놓으면 자동)
	# 시점 버튼: 패널이 아니라 판 화면 오른쪽 아래 구석에 떠 있음 (판을 보는 방법이라 판 옆에)
	cam_box = VBoxContainer.new()
	cam_box.add_theme_constant_override("separation", 3)
	ui_root.add_child(cam_box)
	view_btn = mk_btn("", toggle_view, cam_box)
	view_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	view_btn.custom_minimum_size = Vector2(30, 26)
	cam_btn = mk_btn("", func(): cam_man = null, cam_box)
	cam_btn.icon = icon_big("reset")
	cam_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cam_btn.custom_minimum_size = Vector2(30, 26)
	cam_btn.tooltip_text = "시점 초기화"
	push_btn = mk_btn("PUSH", try_push, col)
	push_btn.custom_minimum_size = Vector2(90, 34)
	# PUSH 돋보이기: 밀 준비가 되면 숨 쉬듯 밝아지고, 빛줄기가 주기적으로 훑고 지나감
	push_btn.clip_contents = true
	push_shine = Control.new()
	push_shine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	push_shine.set_anchors_preset(Control.PRESET_FULL_RECT)
	push_shine.draw.connect(func():
		var q := fmod(clock / 1600.0, 1.0)
		if push_btn.disabled or not push_ready() or q > 0.45:
			return
		var x := lerpf(-30.0, push_btn.size.x + 10.0, q / 0.45)
		var hgt := push_btn.size.y
		push_shine.draw_colored_polygon(PackedVector2Array([Vector2(x + 8, 2), Vector2(x + 18, 2), Vector2(x + 11, hgt - 6), Vector2(x + 1, hgt - 6)]), Color(1, 1, 0.9, 0.55)))
	push_btn.add_child(push_shine)
	push_btn.add_theme_font_override("font", font_bold)
	push_btn.add_theme_font_size_override("font_size", 24)
	push_btn.add_theme_stylebox_override("normal", push_box(4))
	push_btn.add_theme_stylebox_override("hover", push_box(4, true))
	push_btn.add_theme_stylebox_override("pressed", push_box(1, true))
	push_btn.add_theme_stylebox_override("disabled", push_box(4))
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color"]:
		push_btn.add_theme_color_override(k, Color("#301a0b"))
	# 글씨는 금판에 새긴 느낌: 아래쪽에 밝은 1점 그림자
	push_btn.add_theme_color_override("font_shadow_color", Color("#fff0a0"))
	push_btn.add_theme_constant_override("shadow_offset_x", 0)
	push_btn.add_theme_constant_override("shadow_offset_y", 1)
	# 결과 줄
	res_panel = PanelContainer.new()
	res_panel.add_theme_stylebox_override("panel", pix_box(WSLAB, Vector2(10, 6)))
	res_panel.visible = false
	ui_root.add_child(res_panel)
	res_tab = mk_btn("◀ 결과", func(): res_hidden = false, ui_root)
	res_tab.custom_minimum_size = Vector2(0, 28)
	res_tab.visible = false
	build_side()   # 메뉴 패널 (왼쪽에서 나옴)
	# 가운데 창 (캡슐, 게임 오버)
	modal = dim_layer()
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", pix_box(WSLAB, Vector2(10, 8)))
	pc.custom_minimum_size = Vector2(420, 0)
	modal.get_child(1).add_child(pc)
	modal_panel = pc
	modal_box = VBoxContainer.new()
	modal_box.add_theme_constant_override("separation", 6)
	pc.add_child(modal_box)
	# 설명 창
	help = dim_layer()
	var hp_ := PanelContainer.new()
	hp_.add_theme_stylebox_override("panel", pix_box(WSLAB, Vector2(10, 8)))
	hp_.custom_minimum_size = Vector2(450, 250)
	help.get_child(1).add_child(hp_)
	var hv := VBoxContainer.new()
	hp_.add_child(hv)
	var hs := ScrollContainer.new()
	hs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hs.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	hv.add_child(hs)
	var rt := RichTextLabel.new()
	rt.bbcode_enabled = true
	rt.fit_content = true
	rt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rt.text = HELP
	hs.add_child(rt)
	mk_btn("닫기", func(): help.visible = false, hv)
	build_title()
	build_curtain()
	build_pause()
	ui_root.move_child(title, modal.get_index())   # 설명·개발자 창이 처음 화면 위에 뜨도록

# ----- 오른쪽 메뉴 -----
# 카드(묶음) 여러 개: 가방 / 부적 / 설정 / 이번 판 / 개발자
func card(parent: Node, title: String) -> VBoxContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", pix_box(PAPER, Vector2(6, 4)))
	parent.add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	pc.add_child(v)
	# 제목 줄: 노란 네모 + 제목 + 아래 얇은 줄
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	v.add_child(h)
	var dot := TextureRect.new()   # 제목 앞 금 징 (예전 빨간 막대 대신)
	dot.texture = icon_tex("stud")
	dot.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(dot)
	var l := Label.new()
	l.text = title
	l.add_theme_color_override("font_color", Color("#facb42"))
	l.add_theme_font_override("font", font_bold)
	h.add_child(l)
	var line := ColorRect.new()
	line.color = Color("#6c473e")
	line.custom_minimum_size = Vector2(0, 1)
	v.add_child(line)
	return v

func wide_btn(t: String, cb: Callable, parent: Node) -> Button:
	var b := mk_btn(t, cb, parent)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	return b

# 켜짐/꺼짐 줄: 이름 + 오른쪽 알약 버튼
func toggle_row(parent: Node, t: String, cb: Callable) -> Button:
	var r := HBoxContainer.new()
	parent.add_child(r)
	var l := Label.new()
	l.text = t
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_color_override("font_color", INK)
	r.add_child(l)
	var b := mk_btn("", cb, r)
	b.custom_minimum_size = Vector2(46, 0)
	return b

# 켜짐/꺼짐: 글씨 버튼 대신 도트로 그린 밀어 끼우는 스위치 (화면 통일 12-18)
#  켜짐 = 금 손잡이가 오른쪽, 홈 안이 금빛 / 꺼짐 = 돌 손잡이가 왼쪽, 홈 안이 어두움
func set_pill(b: Button, on: bool) -> void:
	b.text = ""
	b.icon = switch_tex(on)
	b.expand_icon = false
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.custom_minimum_size.x = 34
	b.tooltip_text = "켜짐" if on else "꺼짐"
	var st := StyleBoxEmpty.new()
	for k in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(k, st)

func switch_tex(on: bool) -> ImageTexture:
	var key := "switch%s" % on
	if _tex.has(key):
		return _tex[key]
	var w := 30
	var h := 14
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var O := Color("#170d0e")
	# 홈 (가운데 낮은 줄): 위 2줄·아래 2줄 비움
	for y in range(2, h - 2):
		for x in w:
			if (x == 0 or x == w - 1) and (y == 2 or y == h - 3):
				continue
			var c := O
			if x > 0 and x < w - 1 and y > 2 and y < h - 3:
				c = (Color("#6c473e") if y == 3 else Color("#ba7124")) if on else (Color("#170d0e") if y == 3 else Color("#2b252f"))
			img.set_pixel(x, y, c)
	# 손잡이 (두께 있는 작은 판): 켜짐은 금, 꺼짐은 돌
	var kx := w - 13 if on else 0
	var face: Color = Color("#f5c542") if on else Color("#817783")
	var hi: Color = Color("#fff0a0") if on else Color("#a49b98")
	var lo: Color = Color("#ea8c2c") if on else Color("#5c5560")
	var side: Color = Color("#6c473e") if on else Color("#2b252f")
	for y in h:
		for x in 13:
			if (x == 0 or x == 12) and (y == 0 or y == h - 1):
				continue
			var c := face
			if x == 0 or x == 12 or y == 0 or y == h - 1:
				c = O
			elif y >= h - 3:
				c = side
			elif y == 1 or x == 1:
				c = hi
			elif x == 11 or y == h - 4:
				c = lo
			img.set_pixel(kx + x, y, c)
	# 손잡이 가운데 홈 두 줄 (잡는 곳)
	for y in range(4, h - 5):
		img.set_pixel(kx + 5, y, lo)
		img.set_pixel(kx + 7, y, lo)
	var t := ImageTexture.create_from_image(img)
	_tex[key] = t
	return t

# 음량 막대: 기본 회색 막대·하얀 동그라미 대신 어두운 홈 + 금 채움 + 금 손잡이
func pix_slider(sl: HSlider) -> void:
	var groove := pix_box(WSLAB_D, Vector2(0, 0))
	groove.content_margin_top = 3
	groove.content_margin_bottom = 3
	var fill := pix_box(GOLD, Vector2(0, 0))
	fill.content_margin_top = 3
	fill.content_margin_bottom = 3
	sl.add_theme_stylebox_override("slider", groove)
	sl.add_theme_stylebox_override("grabber_area", fill)
	sl.add_theme_stylebox_override("grabber_area_highlight", fill)
	sl.add_theme_icon_override("grabber", grip_tex(false))
	sl.add_theme_icon_override("grabber_highlight", grip_tex(true))
	sl.add_theme_icon_override("grabber_disabled", grip_tex(false))

func grip_tex(hot: bool) -> ImageTexture:
	var key := "grip%s" % hot
	if _tex.has(key):
		return _tex[key]
	var w := 10
	var h := 14
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in h:
		for x in w:
			if (x == 0 or x == w - 1) and (y == 0 or y == h - 1):
				continue
			var c := Color("#facb42") if hot else Color("#f5c542")
			if x == 0 or x == w - 1 or y == 0 or y == h - 1:
				c = Color("#301a0b")
			elif y >= h - 3:
				c = Color("#6c473e")
			elif y == 1 or x == 1:
				c = Color("#faf0ce") if hot else Color("#fff0a0")
			elif x == w - 2:
				c = Color("#ea8c2c")
			img.set_pixel(x, y, c)
	for y in range(4, h - 4):
		img.set_pixel(4, y, Color("#ea8c2c"))
	var t := ImageTexture.create_from_image(img)
	_tex[key] = t
	return t

func build_side() -> void:
	side = PanelContainer.new()
	side.add_theme_stylebox_override("panel", pix_box(DARKWOOD, Vector2(6, 5)))
	ui_root.add_child(side)
	var outer := VBoxContainer.new()
	side.add_child(outer)
	var head := HBoxContainer.new()
	outer.add_child(head)
	var tl := Label.new()
	tl.text = "☰ 메뉴"
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tl.add_theme_color_override("font_color", Color("#fff0a0"))
	head.add_child(tl)
	mk_btn("?", func(): help.visible = true, head).custom_minimum_size = Vector2(24, 0)
	# 전체 화면 (웹·폰 브라우저에서 주소창을 숨김)
	icon_btn("full", func():
		var w := DisplayServer.window_get_mode()
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if w == DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN), head)
	icon_btn("close", toggle_side, head)
	var ss := ScrollContainer.new()
	ss.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ss.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(ss)
	var sv := VBoxContainer.new()
	sv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sv.add_theme_constant_override("separation", 5)
	ss.add_child(sv)
	# 캡슐 · 부적: 한 줄 아이콘 칸 (사용자 요청). 왼쪽 캡슐 뽑기 버튼, 오른쪽 부적 6칸
	var c1 := card(sv, "캡슐과 부적")
	bag_list = GridContainer.new()   # 예전 가방 목록 (메뉴에선 안 보임)
	bag_list.visible = false
	c1.add_child(bag_list)
	tool_btns.sel_name = small("")
	tool_btns.sel_name.visible = false
	c1.add_child(tool_btns.sel_name)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	c1.add_child(row)
	shop_btn = Button.new()
	shop_btn.focus_mode = Control.FOCUS_NONE
	shop_btn.custom_minimum_size = Vector2(34, 30)
	shop_btn.icon = capsule_tex(Color("#ff6b3d"), 16)
	shop_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shop_btn.tooltip_text = "캡슐 뽑기 (코인 %d)" % COST
	shop_btn.pressed.connect(func():
		if phase != "place":
			return
		if coins >= COST:
			gacha("shop")
		else:
			say("코인 부족 (필요 %d, 보유 %d)" % [COST, coins]))
	var cost := HBoxContainer.new()   # 오른쪽 아래 딱지: 동전 + 값
	cost.add_theme_constant_override("separation", 2)
	cost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ci := TextureRect.new()
	ci.texture = icon_tex("coin")
	ci.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	ci.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pl := Label.new()
	pl.text = "뽑기"
	pl.add_theme_color_override("font_color", INK)
	pl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cost.add_child(pl)
	cost.add_child(ci)
	var cl := Label.new()
	cl.text = str(COST)
	cl.add_theme_color_override("font_color", INK)
	cl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cost.add_child(cl)
	var ccol := VBoxContainer.new()
	ccol.add_theme_constant_override("separation", 0)
	ccol.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ccol.add_child(shop_btn)
	ccol.add_child(cost)
	cost.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(ccol)
	var bar := ColorRect.new()
	bar.color = Color("#a49b98")
	bar.custom_minimum_size = Vector2(1, 0)
	row.add_child(bar)
	relic_row = HBoxContainer.new()
	relic_row.add_theme_constant_override("separation", 2)
	var rcol := VBoxContainer.new()   # 부적 칸 + 바로 밑 설명
	rcol.add_theme_constant_override("separation", 2)
	rcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(rcol)
	rcol.add_child(relic_row)
	bag_sub = Label.new()
	bag_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bag_sub.custom_minimum_size = Vector2(120, 0)
	bag_sub.add_theme_color_override("font_color", Color("#a49b98"))
	rcol.add_child(bag_sub)
	tool_btns.shop_card = c1
	tool_btns.relic_card = c1
	relic_lbl = small("")
	relic_lbl.visible = false
	c1.add_child(relic_lbl)
	var c3 := card(sv, "설정")
	tool_btns.prev = toggle_row(c3, "경로 미리보기", toggle_prev)
	tool_btns.prev.get_parent().visible = dev_on   # 미리보기는 튜토리얼 전용, 설정 줄은 개발자만
	tool_btns.follow = toggle_row(c3, "연쇄 따라가기", func():
		follow = not follow
		ui())
	tool_btns.pixel = toggle_row(c3, "도트 느낌", func():
		set_pixel(not pixel)
		ui())
	var vr := HBoxContainer.new()
	c3.add_child(vr)
	var vl := Label.new()
	vl.text = "음량"
	vl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vl.add_theme_color_override("font_color", INK)
	vr.add_child(vl)
	var sl := HSlider.new()
	sl.min_value = 0
	sl.max_value = 10
	sl.step = 1
	sl.value = round(volume * 10)
	sl.custom_minimum_size = Vector2(80, 16)
	sl.focus_mode = Control.FOCUS_NONE
	pix_slider(sl)
	sl.value_changed.connect(func(v):
		volume = v / 10.0
		apply_volume()
		sfx.play("domino", -4.0, 1.2))
	sl.drag_ended.connect(func(_c): write_save())
	vr.add_child(sl)
	tool_btns.vol = sl
	tool_btns.music = toggle_row(c3, "배경음악", func():
		sfx.music_on = not sfx.music_on
		write_save()
		ui())
	tool_btns.mute = toggle_row(c3, "효과음", func():   # 처음 화면 설정 창과 같은 이름·순서
		sfx.mute = not sfx.mute
		write_save()
		ui())
	tool_btns.vib = toggle_row(c3, "진동", func():
		vib_on = not vib_on
		write_save()
		buzz(30, 0.6)
		ui())
	var c4 := card(sv, "이번 판")
	tool_btns.retry = wide_btn("다시 하기", func():
		if phase != "place":
			return
		if not map.doms.any(func(d): return not d.get("fixed", false)):
			say("되돌릴 것 없음")
			return
		if not can_retry():
			say("코인 부족 (필요 %d)" % RETRY_COST)
			return
		retry(), c4)
	tool_btns.hint = wide_btn("힌트 (코인 %d)" % HINT_COST, func():
		side_open = false   # 메뉴를 닫아야 판 위 힌트가 보임
		buy_hint(), c4)
	wide_btn("밀지 않고 끝내기", func():
		if phase == "place":
			end_stage(), c4)
	tool_btns.sol = wide_btn("", toggle_dev_solution, c4)
	wide_btn("처음 화면으로", func(): show_title(mode == "stage"), c4)
	var dev := VBoxContainer.new()
	dev.visible = false
	var dt := wide_btn("개발자 도구 ▼", func(): dev.visible = not dev.visible, sv)
	dev_side_btn = dt
	dt.visible = dev_taps >= 10
	dt.add_theme_color_override("font_color", Color("#a3827c"))
	sv.add_child(dev)
	var dv := HBoxContainer.new()
	dev.add_child(dv)
	var opt := OptionButton.new()
	for i in range(1, 46):
		opt.add_item(stage_name(i), i)
	opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dv.add_child(opt)
	mk_btn("이동", func():
		close_modal()
		anim = null
		mode = "challenge"
		stage = opt.get_selected_id()
		if hand.size() < 12:
			dev_fill()
		start_stage()
		say("개발자 모드: %s로 이동" % stage_name()), dv)
	wide_btn("도미노 +10, 코인 +20", func():
		dev_fill()
		coins += 20
		ui(), dev)

func dim_layer() -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.visible = false
	ui_root.add_child(c)
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.72)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.add_child(bg)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.add_child(cc)
	# 창이 뿅 나타나지 않게: 어둠막은 0.12초에 깔리고, 창은 아래에서 살짝 튀어 올라와 자리에 앉음
	# (크기 연출은 안 씀: 점 크기 통일 규칙. 위치는 정수 점으로만 움직임)
	c.visibility_changed.connect(func():
		if not c.visible:
			return
		var tw := c.create_tween().set_parallel()
		bg.color.a = 0.0
		tw.tween_property(bg, "color:a", 0.72, 0.12)
		tw.tween_method(func(v: float): cc.position.y = roundf(v), 18.0, 0.0, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))
	return c

func mk_btn(t: String, cb: Callable, parent: Node) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

# 글꼴에 없는 기호 대신 도트로 직접 그린 아이콘 버튼 (full = 전체 화면 네 모서리, close = X)
func icon_btn(kind: String, cb: Callable, parent: Node) -> Button:
	var b := mk_btn("", cb, parent)
	b.custom_minimum_size = Vector2(24, 20)
	var ic := Control.new()
	ic.set_anchors_preset(Control.PRESET_FULL_RECT)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.draw.connect(func():
		var c := (ic.size / 2).floor()
		var col := Color("#faf0ce")
		var sh := Color("#301a0b")
		var rects := []
		if kind == "full":
			var x0 := c.x - 6
			var y0 := c.y - 5
			var x1 := c.x + 6
			var y1 := c.y + 5
			for p in [[x0, y0, 0, 0], [x1 - 4, y0, 2, 0], [x0, y1 - 4, 0, 2], [x1 - 4, y1 - 4, 2, 2]]:
				rects.append(Rect2(p[0], p[1] + p[3], 4, 2))      # 가로 획
				rects.append(Rect2(p[0] + p[2], p[1], 2, 4))      # 세로 획
		elif kind == "gear":
			# 톱니바퀴: 가운데 구멍 난 둥근 몸통 + 톱니 8개 (2점 단위 도트)
			for y in range(-6, 7, 2):
				for x in range(-6, 7, 2):
					var d := Vector2(x + 1, y + 1).length()
					if d <= 5.5 and d > 2.5:
						rects.append(Rect2(c.x + x, c.y + y, 2, 2))
			for t in [Vector2(0, -8), Vector2(0, 6), Vector2(-8, 0), Vector2(6, 0), Vector2(-6, -6), Vector2(4, -6), Vector2(-6, 4), Vector2(4, 4)]:
				rects.append(Rect2(c.x + t.x, c.y + t.y, 2, 2))
		else:
			for i in 8:
				rects.append(Rect2(c.x - 4 + i, c.y - 4 + i, 2, 2))
				rects.append(Rect2(c.x + 2 - i, c.y - 4 + i, 2, 2))
		for r in rects:
			ic.draw_rect(Rect2(r.position + Vector2(1, 1), r.size), sh)
		for r in rects:
			ic.draw_rect(r, col))
	b.add_child(ic)
	return b

func yellow(t: String) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_color_override("font_color", Color("#facb42"))
	return l

func small(t: String) -> Label:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(SIDE_W - 30, 0)
	l.add_theme_color_override("font_color", Color("#a49b98"))
	return l

# 도미노 한 종류를 보여주는 네모 칸: 가운데 도미노 그림, 오른쪽 아래 개수 딱지 (아래 손패와 오른쪽 가방에서 같이 씀)
func piece_tile(p: Dictionary, n: int, on: bool) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(30, 34)
	b.tooltip_text = "%s ×%d" % [Rules.pname(p), n]
	var pal: Array = GOLD if on else PAPER2
	for s in ["normal", "pressed", "disabled"]:
		b.add_theme_stylebox_override(s, pix_box(pal, Vector2.ZERO))
	b.add_theme_stylebox_override("hover", pix_box(GOLD_H if on else PAPER, Vector2.ZERO))
	var ic := TextureRect.new()
	ic.texture = piece_tex(p)
	ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.set_anchors_preset(Control.PRESET_FULL_RECT)
	ic.offset_right = -4
	ic.offset_bottom = -2
	b.add_child(ic)
	var bl := Label.new()
	bl.text = str(n)
	bl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bs := flat(Color("#de442c") if on else Color("#422a13"), Color("#301a0b"), 1, Vector2(2, 0))
	bs.border_width_bottom = 1
	bs.content_margin_top = -1
	bs.content_margin_bottom = -1
	bl.add_theme_stylebox_override("normal", bs)
	bl.add_theme_color_override("font_color", Color("#faf0ce"))
	bl.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	bl.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	bl.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bl.offset_right = 1
	bl.offset_bottom = 1
	b.add_child(bl)
	return b

# 아래 줄용 큰 칩: PUSH 버튼과 같은 높이(32), 아이콘 2배, 글씨 24
func chip_big(icon: String, extra: Control = null, t := "") -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.custom_minimum_size = Vector2(0, 32)
	p.add_theme_stylebox_override("panel", pix_box(PAPER, Vector2(4, 0)))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 3)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(h)
	var ic := TextureRect.new()
	ic.texture = icon_big(icon)
	ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(ic)
	if extra != null:
		extra.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(extra)
	if t != "":
		# 숫자 칸 폭은 두 자리(99)에 맞춰 고정 → 코인이 10개를 넘어도 줄이 밀리지 않음 (100 이상은 99+)
		var l := Label.new()
		l.text = t if t.length() < 3 else "99+"
		l.custom_minimum_size = Vector2(32, 0)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", 24 if t.length() < 3 else 12)
		l.add_theme_color_override("font_color", INK)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(l)
	return p

func chip(t: String, icon := "", extra: Control = null) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", pix_box(PAPER, Vector2(4, 1)))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 3)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(h)
	if icon != "":
		var ic := TextureRect.new()
		ic.texture = icon_tex(icon)
		ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(ic)
	if extra != null:
		h.add_child(extra)
	if t != "":
		var l := Label.new()
		l.text = t
		l.add_theme_color_override("font_color", INK)
		h.add_child(l)
	return p

func clear_modal(title: String) -> void:
	modal_panel.custom_minimum_size = Vector2(420, 0)
	for c in modal_box.get_children():
		c.queue_free()
	var l := Label.new()
	l.text = title
	l.add_theme_color_override("font_color", Color("#facb42"))
	l.add_theme_font_override("font", font_bold)
	modal_box.add_child(l)

func add_text(t: String, dim := false) -> void:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(400, 0)
	if dim:
		l.add_theme_color_override("font_color", Color("#a3827c"))
	modal_box.add_child(l)

func show_modal(title: String, body: String, btns: Array) -> void:
	for c in modal_box.get_children():
		c.queue_free()
	var t := shadow_label(title, Color("#facb42"))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	modal_box.add_child(t)
	var l := Label.new()
	l.text = body
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(240, 0)
	l.add_theme_color_override("font_color", Color("#e5cfa1"))
	modal_box.add_child(l)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	modal_box.add_child(row)
	for i in btns.size():
		var b := menu_btn(btns[i][0], i > 0, btns[i][1], row)
		b.custom_minimum_size = Vector2(88, 30)
	modal_panel.custom_minimum_size = Vector2(280, 0)
	modal.visible = true

func close_modal() -> void:
	modal.visible = false

func res_label(t: String, col: Color, size := 12) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_color_override("font_color", col)
	if size != 12:
		l.add_theme_font_size_override("font_size", size)
	return l

# 결과 패널 만들기. d: title, sub, stars(얻은 별 비트), new_bits, conds [[글, 비트]], rows [[이름, 값]], coin(합계), note
# 별은 하나씩 크게 박히고, 줄은 하나씩 나타나고, 코인은 0부터 올라감. 버튼은 마지막에 나타남
func result_card(d: Dictionary, btns: Array) -> void:
	if str(d.get("title", "")).begins_with("적 "):   # 적이 남은 실패
		sfx.play("fail", -4.0)
	for c in res_panel.get_children():
		c.queue_free()
	res_timed = []
	res_coin = {}
	res_hidden = false
	res_t0 = clock
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	res_panel.add_child(v)
	var fail := str(d.title).begins_with("적 ")
	# 숨기기: 내가 어떻게 뒀는지 판을 다시 보기 (오른쪽 끝 탭으로 다시 펼침)
	var top := HBoxContainer.new()
	v.add_child(top)
	var sub_l := res_label(d.get("sub", ""), Color("#a3827c"))
	sub_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub_l.clip_text = true
	top.add_child(sub_l)
	var hb := mk_btn("숨기기 ▶", func(): res_hidden = true, top)
	hb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# 제목 판: 성공은 금빛 글씨, 실패는 붉은 글씨. 판 가운데 크게
	var tp := PanelContainer.new()
	tp.add_theme_stylebox_override("panel", pix_box(TRAY, Vector2(6, 1)))
	v.add_child(tp)
	var tl := res_label(d.title, Color("#ff6b3d") if fail else Color("#facb42"), 24)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tl.add_theme_color_override("font_shadow_color", Color("#170d0e"))
	tl.add_theme_constant_override("shadow_offset_x", 2)
	tl.add_theme_constant_override("shadow_offset_y", 2)
	tp.add_child(tl)
	# 도전 모드: 9칸 진행 막대 (지난 판 금색, 이번 판 밝게)
	if d.has("progress"):
		var pb := HBoxContainer.new()
		pb.alignment = BoxContainer.ALIGNMENT_CENTER
		pb.add_theme_constant_override("separation", 2)
		v.add_child(pb)
		for k in range(1, 10):
			var cell := ColorRect.new()
			cell.custom_minimum_size = Vector2(18 if k < 9 else 24, 6)
			var cur: int = d.progress
			cell.color = Color("#ea8c2c") if k < cur else (Color("#ff6b3d") if fail and k == cur else (Color("#facb42") if k == cur else Color("#3e3541")))
			pb.add_child(cell)
	var at := 350.0
	if d.has("stars"):
		var sp := PanelContainer.new()
		sp.add_theme_stylebox_override("panel", pix_box(PAPER2, Vector2(6, 5)))
		v.add_child(sp)
		var sv := VBoxContainer.new()
		sv.add_theme_constant_override("separation", 5)
		sp.add_child(sv)
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 30)
		sv.add_child(row)
		var star_at := {}
		for bit in [1, 4, 2]:   # 보이는 순서: 전멸 → 개수 → 처음 도전에 바로 (저장 비트는 그대로)
			var holder := Control.new()
			holder.custom_minimum_size = Vector2(26, 30)
			row.add_child(holder)
			var e := TextureRect.new()
			e.texture = icon_big("star_e")
			e.position = Vector2(0, 2)
			holder.add_child(e)
			if d.stars & bit:
				var st := TextureRect.new()
				st.texture = icon_big("star")
				st.position = Vector2(0, 2)
				st.pivot_offset = Vector2(13, 13)
				st.visible = false
				holder.add_child(st)
				res_timed.append([st, at, "pop", ""])
				star_at[bit] = at
				at += 380.0
		var line := ColorRect.new()
		line.color = Color("#6c473e")
		line.custom_minimum_size = Vector2(0, 1)
		sv.add_child(line)
		for c in d.conds:
			var r := HBoxContainer.new()
			sv.add_child(r)
			var on: bool = d.stars & c[1] != 0
			r.add_theme_constant_override("separation", 4)
			var si := TextureRect.new()   # 글꼴 별 대신 도트 별 (빈 별 → 얻으면 금 별)
			si.texture = icon_tex("star_e")
			si.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
			si.mouse_filter = Control.MOUSE_FILTER_IGNORE
			r.add_child(si)
			var l := res_label(c[0], Color("#a3827c"))
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			r.add_child(l)
			if on:
				res_timed.append([l, star_at[c[1]], "on", c[0]])
				res_timed.append([si, star_at[c[1]], "star", ""])
				if d.get("new_bits", 0) & c[1]:
					var nw := res_label("NEW!", Color("#ea8c2c"))
					nw.modulate.a = 0.0
					r.add_child(nw)
					res_timed.append([nw, star_at[c[1]] + 150.0, "show", ""])
	if d.has("rows"):
		var rp := PanelContainer.new()
		rp.add_theme_stylebox_override("panel", pix_box(PAPER2, Vector2(6, 4)))
		v.add_child(rp)
		var rv := VBoxContainer.new()
		rv.add_theme_constant_override("separation", 4)
		rp.add_child(rv)
		for rw in d.rows:
			var r := HBoxContainer.new()
			r.modulate.a = 0.0
			rv.add_child(r)
			var a := res_label(rw[0], Color("#e5cfa1"))
			a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			a.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			r.add_child(a)
			r.add_child(res_label(rw[1], rw[2] if rw.size() > 2 else Color("#f5c542")))
			res_timed.append([r, at, "show", ""])
			at += 250.0
	if d.has("coin"):
		var cp := PanelContainer.new()
		cp.add_theme_stylebox_override("panel", pix_box(TRAY, Vector2(6, 2)))
		v.add_child(cp)
		var cr := HBoxContainer.new()
		cr.alignment = BoxContainer.ALIGNMENT_CENTER
		cr.add_theme_constant_override("separation", 6)
		cp.add_child(cr)
		var ic := TextureRect.new()
		ic.texture = icon_tex("coin2")
		ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		cr.add_child(ic)
		var cl := res_label("0", Color("#fff0a0"))
		cr.add_child(cl)
		res_coin = {l = cl, total = int(d.coin), at = at, base = int(d.get("coin_from", 0))}
		cl.text = str(res_coin.base)
		at += 700.0
	if d.get("note", "") != "":
		var nl := res_label(d.note, Color("#a3827c"))
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(nl)
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(gap)
	# 버튼: 패널 폭에 꽉 차게. 첫 버튼은 크고 금색, 4개면 마지막 둘은 반반
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 4)
	bv.modulate.a = 0.0
	v.add_child(bv)
	res_timed.append([bv, at, "show", ""])
	var pair: HBoxContainer = null
	for i in btns.size():
		var parent: Node = bv
		if btns.size() >= 4 and i >= btns.size() - 2:
			if pair == null:
				pair = HBoxContainer.new()
				pair.add_theme_constant_override("separation", 4)
				bv.add_child(pair)
			parent = pair
		var b := menu_btn(btns[i][0], i > 0, func():
			res_panel.visible = false
			btns[i][1].call(), parent)
		b.custom_minimum_size = Vector2(0, 28)   # 글씨 크기·칸 크기 모든 버튼 같게 (사용자 요청), 첫 버튼만 금판
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	res_panel.visible = true

# 결과 패널 연출 (매 프레임)
func update_result() -> void:
	if not res_panel.visible:
		return
	var el := clock - res_t0
	for it in res_timed:
		var n: Control = it[0]
		if not is_instance_valid(n):
			continue
		match it[2]:
			"show":
				n.modulate.a = 1.0 if el >= it[1] else 0.0
			"pop":
				if el >= it[1] and not n.has_meta("snd"):
					n.set_meta("snd", true)
					var k := n.get_parent().get_index()   # 별 순서대로 한 음씩 높게
					sfx.play("ting", -4.0, 1.0 + k * 0.12)
				n.visible = el >= it[1]
				var q := clampf((el - it[1]) / 160.0, 0.0, 1.0)
				n.scale = Vector2.ONE * (2.0 if q < 0.4 else 1.0)   # 정수배로만 (2배 → 1배)
			"star":
				if el >= it[1] and n.texture != icon_tex("star"):
					n.texture = icon_tex("star")
			"on":
				if el >= it[1] and it[3] != "":
					n.text = it[3]
					n.add_theme_color_override("font_color", Color("#f5c542"))
					it[3] = ""
	if not res_coin.is_empty() and is_instance_valid(res_coin.l):
		var q2 := clampf((el - res_coin.at) / 600.0, 0.0, 1.0)
		var txt := str(res_coin.base + int(round((res_coin.total - res_coin.base) * q2)))
		if txt != res_coin.l.text:
			sfx.play("coin", -9.0, 1.0 + q2 * 0.3)   # 숫자 올라갈 때 찰랑찰랑 (점점 높게)
		res_coin.l.text = txt

func say(t: String) -> void:
	if t == "":   # 빈 글: 안내 띠를 바로 숨김
		msg_t = -1e9
		msg.modulate.a = 0.0
		return
	msg.text = t
	msg_t = clock
	var maxw := get_viewport().get_visible_rect().size.x - 2 * 72   # 위 왼쪽 메뉴 버튼과 겹치지 않게
	var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 20
	msg.autowrap_mode = TextServer.AUTOWRAP_OFF          # 절대 두 줄로 꺾지 않음
	msg.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	msg.clip_text = true
	msg.custom_minimum_size = Vector2(minf(w, maxw), 0)
	msg.size = Vector2.ZERO

func set_pixel(on: bool) -> void:
	pixel = on
	board.set_style(on, 1)
	if not map.is_empty():
		board.build_terrain(map)
		board.build_dynamic()
		board.show_solution(show_sol)

func toggle_view() -> void:
	view = 1 - view
	ui()

func toggle_prev() -> void:
	prev = not prev
	ui()

func toggle_side() -> void:
	side_open = not side_open
	relic_tip = ""
	ui()

# 정답 배치만 복사본에서 밀어 본다. 실제 배치·코인·클리어 기록은 그대로 둔다.
static func check_solution(source: Dictionary, buffs: Dictionary, bag: Array) -> Dictionary:
	var trial := source.duplicate(true)
	trial.doms = trial.doms.filter(func(d): return d.get("fixed", false))
	var stock := {}
	for d in source.doms:
		if not d.get("fixed", false):
			var key := pk(d.p)
			stock[key] = stock.get(key, 0) + 1
	for p in bag:
		var key := pk(p)
		stock[key] = stock.get(key, 0) + 1
	var missing := 0
	for line in trial.sol:
		for s in line:
			trial.doms.append({x = s.x, y = s.y, dir = s.dir, p = s.p})
			var key := pk(s.p)
			if stock.get(key, 0) > 0:
				stock[key] -= 1
			else:
				missing += 1
	var starts := find_push_starts(trial)
	Rules.simulate(trial, starts, true, buffs.duplicate(true))
	var alive: int = trial.enemies.filter(func(e): return not e.get("dead", false)).size()
	return {alive = alive, missing = missing}

func toggle_dev_solution() -> void:
	if not dev_on or phase != "place":
		return
	side_open = false
	var reveal := not show_sol or not board.sol_only.is_empty()
	board.sol_only = []
	show_sol = reveal
	board.show_solution(reveal)
	if reveal:
		var result := check_solution(map, relics, hand)
		var note := "정답 검증 성공" if result.alive == 0 else "정답 실패 · 적 %d 남음" % result.alive
		if result.missing:
			note += " · 가방에 %d개 부족" % result.missing
		say(note)
	else:
		if not hint_list.is_empty():
			show_hint()
		say("")
	ui()

func dev_fill() -> void:
	for p in [["n", ""], ["n", ""], ["n", ""], ["n", "fire"], ["n", "water"], ["n", "elec"], ["big", ""], ["big", "elec"], ["split", ""], ["split", "water"]]:
		add_piece(p[0], p[1])
	sort_hand()

# ----- 도미노 아이콘과 캡슐 그림 (작은 도트 그림을 코드로 만듦) -----
func piece_tex(p: Dictionary) -> ImageTexture:
	var k := "p" + pk(p)
	if _tex.has(k):
		return _tex[k]
	var img := Image.create(12, 22, false, Image.FORMAT_RGBA8)
	img.fill(Color("#070409aa"))
	img.fill_rect(Rect2i(1, 1, 10, 20), Rules.EL[p.el].c)
	img.fill_rect(Rect2i(1, 17, 10, 4), Rules.EL[p.el].c * 0.8)
	var dk := Color("#201b23")
	if p.k == "big":
		img.fill_rect(Rect2i(4, 4, 4, 4), dk)
		img.fill_rect(Rect2i(4, 11, 4, 4), dk)
	elif p.k == "split":
		img.fill_rect(Rect2i(2, 4, 2, 4), dk)
		img.fill_rect(Rect2i(8, 4, 2, 4), dk)
		img.fill_rect(Rect2i(4, 8, 4, 2), dk)
		img.fill_rect(Rect2i(5, 10, 2, 5), dk)
	else:
		img.fill_rect(Rect2i(4, 8, 4, 4), dk)
	var t := ImageTexture.create_from_image(img)
	_tex[k] = t
	return t

func piece_x(p: Dictionary, k: int) -> ImageTexture:
	var key := "px%d%s" % [k, pk(p)]
	if _tex.has(key):
		return _tex[key]
	var img := piece_tex(p).get_image()
	img.resize(img.get_width() * k, img.get_height() * k, Image.INTERPOLATE_NEAREST)
	var t := ImageTexture.create_from_image(img)
	_tex[key] = t
	return t

func capsule_tex(c: Color, n := 28) -> ImageTexture:
	# 뽑기 화면 캡슐과 같은 모양(위 유리 뚜껑 + 아래 쇠 그릇)을 작게
	var k := "c%s%d" % [c.to_html(), n]
	if _tex.has(k):
		return _tex[k]
	var img := Image.create(40, 48, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	img.blit_rect(cap_half(c, true).get_image(), Rect2i(0, 0, 40, 24), Vector2i(0, 0))
	img.blit_rect(cap_half(c, false).get_image(), Rect2i(0, 0, 40, 24), Vector2i(0, 24))
	img.resize(20, 24, Image.INTERPOLATE_NEAREST)
	if n < 24:
		img.resize(int(20.0 * n / 24.0), n, Image.INTERPOLATE_NEAREST)
	var t := ImageTexture.create_from_image(img)
	_tex[k] = t
	return t

# 밀기 칸에 도미노가 하나라도 서 있으면 밀 준비 완료 (PUSH 빛나기)
func push_ready() -> bool:
	if map.is_empty() or phase != "place":
		return false
	for d in map.doms:
		if not d.get("fell", false) and map.cells[d.y * map.W + d.x].push:
			return true
	return false

func groups() -> Array:
	var g := []
	for p in hand:
		var found = null
		for x in g:
			if x.k == pk(p):
				found = x
		if found == null:
			g.append({k = pk(p), p = p, n = 1})
		else:
			found.n += 1
	return g

# 화면 글자와 버튼을 지금 상태에 맞게 다시 씀
var ui_last_coins := -1
var ui_last_hp := -1
func flash_ctl(c: Control, col: Color) -> void:
	c.modulate = col
	c.create_tween().tween_property(c, "modulate", Color.WHITE, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func ui() -> void:
	for c in chip_top.get_children() + chip_grid.get_children():
		c.queue_free()
	# 아래 줄 정보는 꼭 필요한 것만: 스테이지 모드 = 목표 개수, 도전 모드 = 체력 · 코인
	var chips := []
	if mode == "stage":
		# 목표 = 별 하나 조건: 도미노를 이 개수 이하로 써서 전멸 → "★ 도미노 N개 이하"
		chips = [chip("도미노 %d개 이하" % par(), "star")]
		chips[0].custom_minimum_size = Vector2(0, 32)
		chips[0].tooltip_text = "별 1개 조건: 도미노 %d개 이하로 전멸" % par()
		coin_chip = side_btn
	else:
		chips = [chip_big("heart", hp_bar(true)), chip_big("coin2", null, str(coins))]
		chips[0].tooltip_text = "체력"
		chips[1].tooltip_text = "코인"
		coin_chip = chips[1]
		# 숫자가 바뀌면 그 칸이 한 번 번쩍 (코인 늘면 금빛, 체력 줄면 붉게)
		if ui_last_coins >= 0 and coins != ui_last_coins:
			flash_ctl(chips[1], Color(1.9, 1.6, 0.8) if coins > ui_last_coins else Color(1.4, 1.4, 1.4))
		if ui_last_hp >= 0 and hp != ui_last_hp:
			flash_ctl(chips[0], Color(2.0, 0.7, 0.7) if hp < ui_last_hp else Color(0.9, 1.9, 0.9))
		ui_last_coins = coins
		ui_last_hp = hp
	for c in chips:
		chip_grid.add_child(c)
	var g := groups()
	if not g.any(func(x): return x.k == sel_key):
		sel_key = g[0].k if g.size() > 0 else ""
	for c in hand_box.get_children():
		c.queue_free()
	# 6칸 고정: 넘치면 ◀ ▶ (고른 블럭이 칸 밖이면 그쪽으로 맞춤), 모자라면 빈 칸
	var slots := HAND_SLOTS if mode == "stage" else HAND_SLOTS - 1
	hand_box.columns = slots
	var many := g.size() > slots
	hand_off = clampi(hand_off, 0, maxi(0, g.size() - slots))
	hand_prev.visible = many
	hand_next.visible = many
	hand_prev.disabled = hand_off == 0
	hand_next.disabled = hand_off >= g.size() - slots
	for i in slots:
		var j := i + hand_off
		if j >= g.size():
			var e := Panel.new()
			e.custom_minimum_size = Vector2(30, 34)
			e.mouse_filter = Control.MOUSE_FILTER_IGNORE
			e.add_theme_stylebox_override("panel", pix_box(WSLAB_D, Vector2.ZERO))
			hand_box.add_child(e)
			continue
		var x = g[j]
		var b := piece_tile(x.p, x.n, x.k == sel_key)
		var key: String = x.k
		b.pressed.connect(func():
			sel_key = key
			ui())
		hand_box.add_child(b)
	view_btn.text = ""
	view_btn.icon = icon_big("v_top" if view == 1 else "v_tilt")
	view_btn.tooltip_text = "위에서 보기" if view == 1 else "비스듬히 보기"
	push_btn.disabled = phase != "place"
	side_btn.text = "☰ 메뉴"
	# 오른쪽 메뉴: 가방 목록
	for c in bag_list.get_children():
		c.queue_free()
	for x in g:
		var r := piece_tile(x.p, x.n, x.k == sel_key)
		var key2: String = x.k
		r.pressed.connect(func():
			sel_key = key2
			ui())
		bag_list.add_child(r)
	if g.is_empty():
		bag_list.add_child(small("가방 비어 있음"))
	var placed := 0
	if not map.is_empty():
		placed = map.doms.filter(func(d): return not d.get("fell", false) and not d.get("fixed", false)).size()
	if Rules.RELICS.has(relic_tip):
		bag_sub.text = RELIC_SHORT.get(relic_tip, Rules.RELICS[relic_tip].d)
	elif relic_tip == "-":
		bag_sub.text = "빈 부적 칸"
	else:
		bag_sub.text = "눌러서 효과 보기"
	var sp = sel_p()
	tool_btns.sel_name.text = ("고른 도미노: " + Rules.pname(sp)) if sp != null else "" 
	var rl := []
	for k in relics:
		rl.append("%s: %s" % [Rules.RELICS[k].n, Rules.RELICS[k].d])
	relic_lbl.text = "\n".join(rl) if rl.size() > 0 else "없음, 캡슐에서 획득"
	# 캡슐 버튼: 코인이 충분하면 금색, 모자라면 종이색
	var can := phase == "place" and coins >= COST
	for st in ["normal", "pressed", "disabled"]:
		shop_btn.add_theme_stylebox_override(st, pix_box(GOLD if can else PAPER2, Vector2.ZERO))
	shop_btn.add_theme_stylebox_override("hover", pix_box(GOLD_H if can else PAPER, Vector2.ZERO))
	shop_btn.modulate = Color(1, 1, 1) if can else Color(1, 1, 1, 0.75)
	# 부적 6칸: 가진 부적은 아이콘, 빈 칸은 어두운 네모. 누르면 설명이 위에 떠요
	for c in relic_row.get_children():
		c.queue_free()
	var owned := []
	for k in relics:
		owned.append(k)
	for i in Rules.RELICS.size():
		var rb := Button.new()
		rb.focus_mode = Control.FOCUS_NONE
		rb.custom_minimum_size = Vector2(20, 20)
		if i < owned.size():
			var rk: String = owned[i]
			rb.icon = icon_tex("r_" + rk)
			rb.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			rb.tooltip_text = "%s: %s" % [Rules.RELICS[rk].n, Rules.RELICS[rk].d]
			for st in ["normal", "pressed"]:   # 누른 부적은 금색으로 표시 (이름은 금색 칸 + 아래 효과)
				rb.add_theme_stylebox_override(st, pix_box(GOLD if rk == relic_tip else PAPER2, Vector2.ZERO))
			rb.add_theme_stylebox_override("hover", pix_box(GOLD_H, Vector2.ZERO))
			rb.pressed.connect(func():
				relic_tip = rk
				ui())
		else:
			rb.tooltip_text = "빈 부적 칸"
			for st in ["normal", "pressed", "hover"]:
				rb.add_theme_stylebox_override(st, pix_box(TRAY, Vector2.ZERO))
			rb.pressed.connect(func():
				relic_tip = "-"
				ui())
		relic_row.add_child(rb)
	set_pill(tool_btns.prev, prev)
	set_pill(tool_btns.follow, follow)
	set_pill(tool_btns.mute, not sfx.mute)
	set_pill(tool_btns.vib, vib_on)
	set_pill(tool_btns.music, sfx.music_on)
	tool_btns.vol.set_value_no_signal(round(volume * 10))
	set_pill(tool_btns.pixel, pixel)
	var full_solution := show_sol and board.sol_only.is_empty()
	tool_btns.quick_sol.visible = dev_on and phase == "place"
	tool_btns.quick_sol.text = "숨기기" if full_solution else "정답"
	tool_btns.sol.text = "정답 숨기기" if full_solution else "정답 보기 (테스트용)"
	# 시험용 항목은 개발자 모드(제목 10번 누르기)에서만 보임
	tool_btns.sol.visible = dev_on
	tool_btns.follow.get_parent().visible = dev_on
	tool_btns.pixel.get_parent().visible = dev_on
	tool_btns.prev.get_parent().visible = dev_on
	tool_btns.retry.text = "다시 하기" if mode == "stage" else "다시 하기 (코인 %d)" % RETRY_COST
	tool_btns.hint.visible = mode == "challenge"   # 힌트는 도전 모드만 (스테이지 모드는 퍼즐이라 없음)
	tool_btns.shop_card.get_parent().visible = mode == "challenge"
	tool_btns.relic_card.get_parent().visible = mode == "challenge"

const HELP_MODE := """[color=#f5c542]스테이지 모드[/color]
- 정해진 맵 퍼즐, 테마 5개 × 10판
- 튜토리얼 먼저, 테마 보스 깨면 다음 테마 열림
- 아래 줄 [b]목표 N개[/b] = 정답에 필요한 최소 도미노 수
- 별 3개: 전멸, 목표 개수 이하로 전멸, 처음 도전에 바로 전멸
- 다시 하기 무료, 가방엔 목표보다 2개 여유

[color=#ff8a4a]도전 모드[/color]
- 무작위 맵 8판 + 보스, 매번 다른 판
- 체력 5, 판이 끝날 때 남은 적 수만큼 체력 감소, 0이면 끝
- 적 처치 = 코인, 코인으로 캡슐 뽑기(도미노·부적)
- 판 끝나면 캡슐 하나 무료, 남은 도미노는 다음 판으로
- 다시 하기: 코인 3 (체력은 안 깎임)
"""

const HELP := """[color=#f5c542]조작[/color]
- 왼쪽 손패에서 도미노 고르기 → 빈 칸 누르기
- 칸을 누른 채 끌기: 끈 쪽을 보고 세우기
- 세운 도미노 누르기: 회수, 끌기: 방향 바꾸기
- 금 테두리 [b]밀기 칸[/b]에 세우고 [b]PUSH[/b]: 판마다 한 번
- 회색 도미노: 처음부터 깔린 줄, 빈틈을 내 도미노로 잇기
- 판 오른쪽 아래 버튼: 위에서 보기, 시점 초기화
- 두 손가락: 옮기기, 확대, 돌리기
- 컴퓨터: 오른쪽 끌기 돌리기, 휠 확대, C 초기화

[color=#f5c542]도미노[/color]
- [b]등을 맞아야 넘어짐[/b]: 방향 차이 45도 이하, 옆면은 흔들림만
- 1칸: 앞 1칸, 2칸: 구멍 넘어 2칸 앞, 갈래: 앞 대각선 두 칸
- 구슬: 굴러가 처음 닿은 것에서 멈춤

[color=#f5c542]속성[/color]
- 연쇄를 따라 이어짐, 무속성은 앞의 속성을 그대로 전달
- [color=#ff6b3d]불[/color] = 번짐, 장작을 타고 퍼짐, 용암칸 건너기
- [color=#3aa0ff]물[/color] = 밀기, 맞은 말 1칸 밀림, 지나간 칸 젖음
- [color=#ffd23f]전기[/color] = 한 번에, 이어진 전선·젖은 길 전체에 번개
- 불 + 물 = 증기: 속성 사라짐, 약점 피해 2, 면역 피해 0

[color=#f5c542]말[/color]
- 폰: 맞은 쪽 1칸, 비숍: 대각선 2칸
- 나이트: L자 2칸(벽·구멍 못 넘음), 룩: 미끄러져 첫 대상

[color=#f5c542]지형[/color]
- 버튼: 쓰러지며 닿기, 구슬·룩 지나가기 → 문 열림
- 버튼 위엔 못 세움
- 열린 문: 빈 바닥, 2칸·구슬·룩만 통과
- 반사벽: 구슬만 90도로 튕김, 도미노는 막힘
- 물칸·용암칸: 못 세움, 연잎 위는 가능"""
