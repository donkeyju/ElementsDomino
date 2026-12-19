# INTRO_DIR=/tmp/reel godot --resolution 480x270 --fixed-fps 30 -- --reel
extends Node

var board: Board
var out := OS.get_environment("INTRO_DIR")
var fx := Control.new()
var frame := 0
var m: Dictionary

func block(x:int, y:int, dir:int, element:="", kind:="n") -> void:
	# 인트로는 장착 상태와 관계없이 기본 스킨만 보여 준다.
	m.doms.append({x=x,y=y,dir=dir,p={id=m.doms.size(),k=kind,el=element,skin=0}})

func piece(x:int, y:int, kind:String) -> void:
	var f: Dictionary = Rules.FOES[kind]
	m.enemies.append({x=x,y=y,type=kind,pc=f.get("pc","king"),hp=1,max=1,imm=f.imm,weak="elec" if kind=="boss" else f.weak})

func _ready() -> void:
	var game = get_parent()
	game.set_process(false)
	game.ui_root.hide()
	game.overlay.hide()
	game.view3d.show()
	board = game.board
	seed(142)
	var rows := []
	for i in 13:
		rows.append("......................")
	rows[6] = "...P.................."
	rows[3] = ".......^^^^^.........."
	rows[9] = ".......~~~~~.........."
	m = Rules.parse_level({th="normal",map=rows}, [])
	for x in range(3,6):
		block(x,6,0)
	block(6,6,0,"","split")
	for side in [-1,1]:
		var y:int = 6+side*2
		block(7,6+side,1 if side>0 else 7)
		block(8,y,0)
		block(9,y,0,"fire" if side<0 else "water")
		piece(10,y,"spark" if side<0 else "flame")
		block(11,y,0)
		block(12,y,7 if side>0 else 1)
		block(13,6+side,7 if side>0 else 1)
	block(14,6,0,"elec")
	piece(15,6,"boss")
	board.build_terrain(m)
	board.build_dynamic()
	# 누운 킹의 몸통과 왕관 자리에서 파편이 튀도록 축을 돌린다.
	var shards: Array = board.en_nodes.back().get_meta("bits")
	for j in shards.size():
		var bit: Dictionary = shards[j]
		bit.p = Vector3(0.9+bit.p.y,0.23-bit.p.x*0.4,bit.p.z)
		if j%3 != 0:
			bit.n.material_override.albedo_color = Color("#ffbc35" if j%2 else "#ffea86")
	Rules.simulate(m,[0],true,{})
	for d in m.doms:
		if not d.get("fell",false):
			push_error("Chain stopped at %s" % str(d))
			get_tree().quit(1)
			return
		# 촬영용으로 폰이 넘어지는 동작까지 한 박자를 배정
		d.fallT = float(d.x-3)
		d.lean = d.dir==0 and d.x!=6
	for e in m.enemies:
		if not e.get("dead",false):
			push_error("Missed %s" % e.type)
			get_tree().quit(1)
			return
		e.deadT = float(e.x-3)
		e.hits = []
		e.fdir = 0
		e.fmode = "tip"  # 근접 촬영에서는 폰도 충돌 방향으로 눕힌다.
		e.brk = e.deadT + (1.55 if e.type=="boss" else 1.15)
	print("All ",m.doms.size()," dominoes and ",m.enemies.size()," pieces fell")
	game.add_child(fx)
	fx.draw.connect(accents)
	shoot.call_deferred()

# 컷이 바뀌어도 도미노는 왼쪽에서 오른쪽으로 진행한다.
const FIRE_HIT := 67
const WATER_HIT := 86
const KING_HIT := 129
const SHATTER := 151

func shot(x:float, height:float, z:float, pitch:float, yaw:float, size:float) -> void:
	board.focus = Vector3(x,height,z)
	board.pitch = pitch
	board.yaw = yaw
	board.size = size

func camera(i:int) -> void:
	var roll := 0.0
	if i < 19: # 왕관을 먼저 보여 주고 시작
		var q := smoothstep(0,19,i)
		shot(15.5,1.16+0.13*q,6.5,14,0.43-0.38*q,1.93-0.44*q)
	elif i < 37: # 첫 세 패를 지면 가까이서 추적
		var q := (i-19)/18.0
		shot(4.05+2.19*q,0.68,6.5,18+12*q,-0.66+0.41*q,2.45+0.52*q)
	elif i < 55: # 갈래
		var q := (i-37)/18.0
		shot(6.88+1.95*q,0.47,6.5,43+19*q,-0.23+0.26*q,4.1+3.04*q)
	elif i < 93: # 동시에 일어난 충돌을 불, 물 순으로 교차 편집
		var fire := i < 74
		var q := (i-(55 if fire else 74))/19.0
		var sign_y := -1 if fire else 1
		shot(9.65+1.02*q,0.68-0.24*q*q,6.5+2*sign_y,38-5*q if fire else 29+10*q,sign_y*(0.57-0.31*q),2.42-0.33*q)
		roll = sign_y*0.08*(1.0-q)
	elif i < 112: # 양쪽 줄이 합쳐짐
		var q := (i-93)/19.0
		shot(11.7+2.48*q,0.52,6.5,68-24*q,0.16-0.31*q,7.2-2.75*q*q)
	elif i < 133: # 번개와 킹
		var q := smoothstep(112,130,i)
		shot(14.84+0.33*q,0.85,6.5,21-6*q,-0.46+0.28*q,2.92-0.63*q)
	else: # 쓰러지는 방향으로 카메라를 돌리며 파편이 튀면 빠진다
		var q := smoothstep(133,151,i)
		var pull := smoothstep(151,168,i)
		shot(15.99+0.41*q,0.73-0.44*q,6.5,22+16*q+11*pull,0.59-0.45*q-0.23*pull,2.67+0.26*q+1.74*pull)
	board.shake = 0
	for hit in [FIRE_HIT, WATER_HIT, KING_HIT, SHATTER]:
		var age:int = i-hit
		if age>=0 and age<5:
			board.shake = (4 if hit==KING_HIT else 2.5)*(1.0-age/5.0)
	board.apply_camera(Vector2(480,270))
	board.cam.rotate_object_local(Vector3.BACK,roll)

# 금색 충격파와 속성 파편을 충돌 위치에 투영
func burst(center:Vector2, age:int, tint:Color, radius:float) -> void:
	if age<0 or age>=15: return
	var q := age/15.0
	var size := radius*sqrt(q)
	for j in 24:
		var axis := Vector2.RIGHT.rotated(j*TAU/24.0+sin(j*31.0)*0.08)
		var tip := center+axis*size*(0.65+0.35*sin(j*37.0))
		var c := Color(tint if j%3 else Color("#fffbd8"),1-q*q)
		fx.draw_line(tip.round(),(tip-axis*(1-q)*radius*0.18).round(),c,2 if j%3 else 4)
	if age<8:
		fx.draw_arc(center,size*0.46,0,TAU,32,Color(tint,0.8-q),3.0-age*0.25)

func accents() -> void:
	if frame < 19:
		var jewel := board.to_screen(Vector3(15.5,1.21,6.88)).round()
		var radius := 14.0*maxf(0,1-absf(frame-14)/4.0)
		if radius > 0:
			for axis in [Vector2.RIGHT,Vector2.UP]:
				fx.draw_line(jewel-axis*radius,jewel+axis*radius,Color("#fff4ad"),2)
		return
	if frame>=55 and frame<93:
		var fire := frame<74
		var p := board.to_screen(Vector3(10.25,0.81,4.5 if fire else 8.5))
		burst(p,frame-(FIRE_HIT if fire else WATER_HIT),Color("#ff8028" if fire else "#47dcff"),190)
	var king := board.to_screen(Vector3(15.5,0.85,6.5))
	if frame>=KING_HIT-3 and frame<=KING_HIT+5:
		for j in 7:
			var v := Vector2.RIGHT.rotated(j*TAU/7+0.3)
			var pt := king+v*26
			for k in 6:
				var next := pt+v*24+v.orthogonal()*sin(frame*0.5+j*11+k*13.3)*24
				fx.draw_line(pt.round(),next.round(),Color("#ffc228"),4)
				fx.draw_line(pt.round(),next.round(),Color("#fffdd9"),2)
				pt=next
	burst(king,frame-KING_HIT,Color("#ffd145"),210)
	burst(board.to_screen(Vector3(16.4,0.26,6.5)),frame-SHATTER,Color("#ffbb32"),250)

func shoot() -> void:
	if out.is_empty(): out = OS.get_user_data_dir().path_join("reel")
	DirAccess.make_dir_recursive_absolute(out)
	var draft := "--draft" in OS.get_cmdline_user_args()
	var beats := Curve.new()
	beats.min_value = -2
	beats.max_value = 16
	# 두 번째 근접 컷에서 같은 박자를 반대편 폰 시점으로 되짚는다.
	for key in [[0,-1],[18,0],[37,3],[55,5.7],[FIRE_HIT,7],[73,7.7],
			[74,5.7],[WATER_HIT,7],[93,8],[112,11],[KING_HIT,12],[133,12.04],
			[SHATTER,13.55],[167,15.2]]:
		beats.add_point(Vector2(key[0]/167.0,key[1]),0,0,Curve.TANGENT_LINEAR,Curve.TANGENT_LINEAR)
	for i in 168:
		if draft and i not in [0,14,19,33,37,50,55,62,69,74,80,88,92,93,105,112,127,131,133,141,155]: continue
		frame=i
		camera(i)
		board.update_frame(beats.sample(i/167.0),true,i/30.0)
		fx.queue_redraw()
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out.path_join("%03d.png"%i))
	get_tree().quit()
