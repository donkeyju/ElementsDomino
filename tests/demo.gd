# 시험용 자동 플레이: 정답 배치를 놓고 밀어서 연출을 확인해요.
# 실행 예: godot --write-movie out.avi --fixed-fps 30 -- --demo --stage=5
extends Node

var t := 0
var main

func _ready() -> void:
	main = get_parent()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--eq="):   # 끼운 꾸밈 단계 시험 (모든 속성)
			for k in main.skin_eq:
				main.skin_eq[k] = int(a.split("=")[1])
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--stage="):
			main.stage = int(a.split("=")[1])
			main.dev_fill()
			main.start_stage()
		if a.begins_with("--skin="):   # 시안: 가방 도미노 모두 꾸밈 단계 N
			for p in main.hand:
				p.skin = int(a.split("=")[1])
			for tl in main.map.get("sol", []):
				for x in tl:
					x.p.skin = int(a.split("=")[1])
		if a.begins_with("--level="):
			main.start_level(int(a.split("=")[1]) - 1)
		if a == "--retrytest":   # 다시 하기 검사: 코인 10개로 캡슐 1개 뽑고 도미노 1개 놓은 뒤 다시 하기
			main.coins = 10
			var h0: int = main.hand.size()
			main.gacha("shop")
			var b: Button = null
			for c in main.modal_box.get_children():
				if c is HBoxContainer and c.get_child_count() > 0:
					b = c.get_child(0)
			b.pressed.emit()
			var h1: int = main.hand.size()
			var s0 = main.map.sol[0][0]
			main.map.doms.append({x = s0.x, y = s0.y, dir = s0.dir, p = main.hand[0]})
			main.hand.remove_at(0)
			print("뽑기 전 코인 10 가방 %d → 뽑은 뒤 코인 %d 가방 %d" % [h0, main.coins, h1])
			main.retry()
			print("다시 하기 뒤 코인 %d 가방 %d 판 위 내 도미노 %d" % [main.coins, main.hand.size(), main.map.doms.filter(func(d): return not d.get("fixed", false)).size()])
			main.get_tree().quit()
		if a.begins_with("--coins="):   # 코인 칸 폭 확인용
			main.coins = int(a.split("=")[1])
			main.ui()
		if a.begins_with("--showcase="):   # 디자인 시안: 구조물 모아 보기 / 도미노 꾸밈 모아 보기
			if "--v2" in OS.get_cmdline_user_args():
				main.board.deco_v2 = true
			var L := {th = "lava", map = [
				"#.s...,,",
				"##.#D#.,",
				"........",
				"==.^^^.%",
				".=.^^.o.",
				"P......."]}
			if a.ends_with("skin"):
				L = {th = "normal", map = [".......", ".......", ".......", "......."]}
			main.map = Rules.parse_level(L, [])
			main.map.sol = []
			if a.ends_with("skin"):
				# 한 줄 = 한 단계(--skintier=), 칸마다 무속성·불·물·전기
				var tier := 0
				for a2 in OS.get_cmdline_user_args():
					if a2.begins_with("--skintier="):
						tier = int(a2.split("=")[1])
				var els := ["", "fire", "water", "elec"]
				for j in 4:
					main.map.doms.append({x = j * 2, y = 2, dir = 2, p = {k = "n", el = els[j], id = 900 + j, skin = tier}})
			main.title.visible = false
			main.begin_map("")
		if a == "--title":
			main.show_title(true)

func _process(_d: float) -> void:
	t += 1
	if "--savetest" in OS.get_cmdline_user_args():   # 힌트·못 놓는 칸·중간 저장/이어하기 검사
		if t == 8:
			main.coins = 10
			main.buy_hint()
			main.buy_hint()
			print("힌트 2번 뒤 코인 %d 힌트 %s" % [main.coins, str(main.hint_list)])
			for k in main.map.cells.size():
				if main.map.cells[k].t == "rock":
					main.click_cell(k % main.map.W, k / main.map.W, null)
					break
		if t == 14:
			main.get_viewport().get_texture().get_image().save_png("/tmp/dm/hint.png")
			print("저장 파일 있음: ", main.has_run_save())
			var st: int = main.stage
			main.stage = 99
			main.coins = 0
			main.resume_run()
			print("이어하기(판 시작): STAGE %d (원래 %d) 코인 %d 힌트 %d개" % [main.stage, st, main.coins, main.hint_list.size()])
			main.save_run("pushed")
			main.resume_run()
			print("이어하기(민 뒤): 코인 %d" % main.coins)
		if t == 30:
			main.get_viewport().get_texture().get_image().save_png("/tmp/dm/resume.png")
			if not "--keep" in OS.get_cmdline_user_args():
				main.clear_run_save()
			main.get_tree().quit()
		return
	if t == 8 and "--gacha" in OS.get_cmdline_user_args():   # 캡슐 뽑기 화면 확인용 (--relic: 부적만)
		if "--relic" in OS.get_cmdline_user_args():
			main.gacha_force = "relic"
		main.gacha("free")
		return
	if "--gacha" in OS.get_cmdline_user_args():
		if t == 75 and "--pick" in OS.get_cmdline_user_args():   # 두 번째 카드 고르기
			var row = main.modal_box.get_child(2)
			row.get_child(1).pressed.emit()
		return
	if t == 5 and "--side" in OS.get_cmdline_user_args():
		main.toggle_side()
	if "--themes" in OS.get_cmdline_user_args():
		# 테마 고르기·스테이지 고르기 화면 찍기 (노말 앞 6판은 깬 것처럼)
		if t == 5:
			for i in 6:
				main.stars[i] = [7, 3, 7, 1, 5, 1][i]
			main.show_screen("themes")
		if t == 20:
			main.get_viewport().get_texture().get_image().save_png("/tmp/shot_themes.png")
			main.cur_theme = "normal"
			main.show_screen("levels")
		if t == 35:
			main.get_viewport().get_texture().get_image().save_png("/tmp/shot_levels.png")
			get_tree().quit()
		return
	if "--title" in OS.get_cmdline_user_args():
		var shots := {10: ["/tmp/shot_title_sel.png", "menu"], 60: ["/tmp/shot_menu.png", "intro"], 90: ["/tmp/shot_intro.png", ""], 200: ["/tmp/shot_modes.png", ""]}
		if shots.has(t):
			main.get_viewport().get_texture().get_image().save_png(shots[t][0])
			if shots[t][1] != "":
				main.show_screen(shots[t][1])
		if t == 200:
			get_tree().quit()
		return
	if "--skins" in OS.get_cmdline_user_args():
		# 도미노 꾸미기 화면 찍기: 불 탭, 처치 12/30·강화 장착 상태처럼 꾸밈
		if t == 5:
			main.skin_kills = {none = 31, fire = 12, water = 30, elec = 3}
			main.skin_eq = {none = 1, fire = 0, water = 1, elec = 0}
			main.best.stage = 20
			for a in OS.get_cmdline_user_args():
				if a.begins_with("--skintab="):
					main.skins_tab = a.split("=")[1]
			main.open_skins()
		if t == 40:
			main.get_viewport().get_texture().get_image().save_png("/tmp/shot_skins.png")
			get_tree().quit()
		return
	if "--over" in OS.get_cmdline_user_args():
		# 도전 모드 최종 결과 화면 찍기 (끝없는 도전: --stage=N 에서 끝난 것처럼)
		if t == 5:
			main.run = {kills = 41, coins = 37, chain = 12, retries = 2, bosses = (main.stage - 1) / 9}
			main.run_over(false)
		if t == 150:
			main.get_viewport().get_texture().get_image().save_png("/tmp/shot_over.png")
			get_tree().quit()
		return
	if "--settle" in OS.get_cmdline_user_args():
		# 판을 깬 것처럼 적을 모두 쓰러뜨리고 결과 받기 → 보스 처치 창(보스판) / 캡슐 창
		if t == 10:
			for e in main.map.enemies:
				e.dead = true
			main.settle(0, 3)
		if t == 40:
			main.get_viewport().get_texture().get_image().save_png("/tmp/shot_settle.png")
		if t == 41 and main.modal_box.get_child_count() > 0:
			var bs: Array = main.modal_box.find_children("*", "Button", true, false)
			if bs.size() > 0:
				bs[0].pressed.emit()   # "캡슐 받고 계속"
		if t == 70:
			main.get_viewport().get_texture().get_image().save_png("/tmp/shot_settle2.png")
		if t == 71:
			var bs: Array = main.modal_box.find_children("*", "Button", true, false)
			if bs.size() > 0:
				bs[0].pressed.emit()   # 캡슐 하나 고르기 → 다음 판
		if t == 160:
			main.get_viewport().get_texture().get_image().save_png("/tmp/shot_settle3.png")
			print("다음 판: ", main.stage, " 바퀴 ", main.lap(), " 체력 ", main.hp)
			get_tree().quit()
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cam=") and t == 3:   # 시안 찍기: 가까이 보기 (크기,x,z,내려다보는 각도)
			var c: PackedStringArray = a.split("=")[1].split(",")
			main.cam_man = {size = float(c[0]), focus = Vector3(float(c[1]), 0.55, float(c[2])), pitch = float(c[3]), yaw = 0.0}
		if a.begins_with("--showcase=") and "--frames" in OS.get_cmdline_user_args():
			if t >= 20 and t < 80 and t % 2 == 0:
				main.get_viewport().get_texture().get_image().save_png("/tmp/sc_%03d.png" % t)
			if t == 80:
				get_tree().quit()
			return
		if a.begins_with("--showcase=") and t == 20:
			main.get_viewport().get_texture().get_image().save_png("/tmp/shot_showcase.png")
			get_tree().quit()
			return
	if t == 20:
		main.get_viewport().get_texture().get_image().save_png("/tmp/shot_empty.png")
	if t == 21:
		# 터치 시험: 밀기 칸을 누르고 오른쪽으로 끌었다 떼기 → 오른쪽을 보는 도미노가 서야 함
		var W: int = main.map.W
		for k in main.map.cells.size():
			if main.map.cells[k].push:
				var sp: Vector2 = main.cpos(k % W, k / W)
				_mouse(sp, true)
				_move(sp + Vector2(30, 0))
				_mouse(sp + Vector2(30, 0), false)
				var d = main.dom_at(k % W, k / W)
				print("터치 시험: ", "성공 (방향 %d)" % d.dir if d else "실패")
				if d:
					main.take_back(d)
				break
	if t == 25:
		# 정답 배치를 손패에서 꺼내 놓기
		var fail := "--fail" in OS.get_cmdline_user_args()   # 결과 창(실패) 확인용: 정답 중 하나만 놓음
		for turn in main.map.sol:
			for s in turn:
				var p = null
				for h in main.hand:
					if h.id == s.p.id:
						p = h
				if p == null:
					continue
				main.hand.erase(p)
				main.map.doms.append({x = s.x, y = s.y, dir = s.dir, p = p})
		if fail:   # 밀기 칸이 아닌 도미노 하나를 빼서 적이 남게
			var W: int = main.map.W
			for d in main.map.doms:
				if not d.get("fixed", false) and not main.map.cells[d.y * W + d.x].push:
					main.map.doms.erase(d)
					main.hand.append(d.p)
					break
		main.board.build_dynamic()
		main.ui()
	if t == 45:
		main.get_viewport().get_texture().get_image().save_png("/tmp/shot_place.png")
	if t == 50:
		main.try_push()
	# 카메라 직접 조작 시험: 연출 중 끌어서 돌리기·두 손가락 확대
	if "--cam" in OS.get_cmdline_user_args() and t > 60 and t < 100:
		main.cam_rotate(Vector2(4, -1))
		if t == 70:
			main.cam_zoom(0.7)
	if t == 100 and "--cam" in OS.get_cmdline_user_args():
		main.get_viewport().get_texture().get_image().save_png("/tmp/shot_cam.png")
	if t > 50 and main.phase == "result" and not has_meta("r"):
		set_meta("r", t)
	var rs := 40
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--rshot="):   # 결과가 뜬 뒤 몇 프레임 뒤에 찍을지
			rs = int(a.split("=")[1])
	if has_meta("r") and t == get_meta("r") + 60 and "--rhide" in OS.get_cmdline_user_args():
		main.res_hidden = true   # 결과 패널 숨기기 시험
	if has_meta("r") and t == get_meta("r") + rs:
		main.get_viewport().get_texture().get_image().save_png("/tmp/shot_result.png")
		get_tree().quit()
	if t > 2000:
		get_tree().quit()

func _mouse(p: Vector2, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.position = p
	main._unhandled_input(e)

func _move(p: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = p
	main._unhandled_input(e)
