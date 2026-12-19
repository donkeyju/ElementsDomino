# 월드맵과 실제 보드 사이에서만 살아 있는 입장 연출.
extends CanvasLayer

var game
var index: int
var scene := Control.new()
var viewport_3d := SubViewport.new()
var model := Board.new()
var data := {}
var switched := false
var sounded := false
var elapsed_time := 0.0
var origin: Control
var actor: Dictionary

func begin(owner_game, i: int, icon: Control) -> void:
	game = owner_game
	index = i
	origin = icon
	layer = 100
	add_child(scene)
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scene.mouse_filter = Control.MOUSE_FILTER_STOP
	var level: Dictionary = Rules.LEVELS[i]
	var king: bool = level.kind == "boss"
	var element: String = level.get("bweak", "")
	viewport_3d.size = Vector2i(216,216)
	viewport_3d.transparent_bg = true
	viewport_3d.own_world_3d = true
	add_child(viewport_3d)
	viewport_3d.add_child(model)
	model.outline_pp.hide()
	model.size = 2.30 if king else 2.19
	model.focus = Vector3(0,.92 if king else .78,0)
	var obj := Pieces.build("boss",element) if king else Pieces.queen(element)
	model.terrain.add_child(obj)
	if king:
		for j in [obj.get_child_count()-4,obj.get_child_count()-3]:
			obj.get_child(j).material_override = model.block_mat(Color("#ffcb52"))
	var point := icon.get_global_rect().get_center() if icon else scene.size * .5
	if icon: icon.hide()
	data = {king=king,point=point,tex=viewport_3d.get_texture(),font=game.font_bold,name=level.n,d=1.50 if king else 1.23}
	scene.draw.connect(draw_scene.bind(scene,data))
	_process(0)

func load_board() -> void:
	if switched: return
	switched = true
	if is_instance_valid(origin): origin.show()
	game.start_level(index)
	game.say("")
	for enemy in game.map.enemies:
		if enemy.type == "boss":
			actor = enemy
			break

func finish() -> void:
	if is_queued_for_deletion(): return
	load_board()
	game.boss_entry = null
	hide()
	set_process(false)
	queue_free()

func _process(delta: float) -> void:
	if data.is_empty(): return
	elapsed_time += delta
	var t := elapsed_time
	var k: bool = data.king
	if t >= data.d:
		game.sfx.play("knock",-4.0)
		finish()
		return
	if not sounded and t >= (.46 if k else .23):
		sounded = true
		game.sfx.play("box_thud" if k else "ting", -2.0)
	if t >= .56: load_board()
	if not actor.is_empty():
		var base := Vector3(actor.x+.5,0,actor.y+.55)
		var foot: Vector2 = game.board.to_screen(base)
		var top: Vector2 = game.board.to_screen(base + Vector3.UP * game.board.actor_height(actor))
		data.target = (foot+top)*.5
		data.end_size = maxf(32,foot.distance_to(top)*(1.25 if k else 1.4))
	data.t = t
	data.a = smoothstep(0,.33 if k else .24,t)
	data.b = smoothstep(data.d-.34,data.d,t)
	model.yaw = lerpf(-.23,(-.68 if k else .86),data.a)+(.61 if k else -1.07)*smoothstep(.18,data.d,t)
	model.pitch = lerpf(19,6,data.a)+data.b*44
	model.apply_camera(viewport_3d.size)
	scene.queue_redraw()

func draw_scene(c,v):
	var t=v.t
	if t<0 or t>=v.d: return
	var k=v.king
	var a=v.a
	var b=v.b
	var alpha=smoothstep(0,.22,t)*(1-smoothstep(v.d-.33,v.d-.03,t))
	var accent=Color("#ffd266" if k else "#b1e6ff")
	var dark=Color("#25132b" if k else "#0c1831",alpha)
	c.draw_rect(Rect2(Vector2.ZERO,c.size),dark)
	var offset = (c.size-Vector2(480,270))*.5
	c.draw_set_transform(offset)
	var hit=.46 if k else .23
	var elapsed=t-hit
	var shake=sin(68*elapsed)*maxf(0,1-elapsed/.17)*4 if k and elapsed>0 else 0.
	var rise=sin(PI*a)*35+(26*(1-smoothstep(.31,.46,t))*a if k else 0.)
	var pos=(v.point-offset).lerp(Vector2(130,132),a).lerp(v.get("target",Vector2.ZERO)-offset,b)
	pos.y+=shake-rise
	var size=lerpf(54,216,a)*(1-b)+b*v.get("end_size",55)
	if alpha>0:
		for x in range(-80,480,40):
			for y in range(0,270,40):
				if (x+y)%80==0: c.draw_rect(Rect2(x+floor(t*22),y,40,40),Color(accent,alpha*.038))
		for n in range(6):
			c.draw_circle(Vector2(130,136),105-n*13,Color(accent,.025*alpha))
		for y in [26,242]:
			c.draw_rect(Rect2(0,y,480,2),Color(accent,.48*alpha))
		for n in 18:
			var f=fposmod(t*.55+n*.618,1)
			var x=32+(n*73)%420
			var y=230-192*f
			c.draw_rect(Rect2(x,y,2,3),Color(accent,.62*sin(f*PI)*alpha))
		if k and elapsed>=0 and elapsed<.35:
			for n in 32:
				var ang=TAU*n/32
				c.draw_rect(Rect2(Vector2(130,216)+Vector2(cos(ang),sin(ang)*.18)*(18+elapsed*318),Vector2(6,2)),Color(accent,(1-elapsed/.35)*alpha))
		if not k:
			for n in 3:
				var x=(t-.1)*1210-120-46*n
				c.draw_line(Vector2(x,245),Vector2(x+162,26),Color(accent,.64*alpha*(1-smoothstep(.3,.5,t))),3)
		var reveal=smoothstep(hit-.09,hit+.08,t)*alpha
		var center=330+round((1-reveal)*22)
		for y in [104,164]:
			c.draw_rect(Rect2(center-94,y,188,1),Color(accent,reveal*.65))
			c.draw_rect(Rect2(center-2,y-1,4,3),Color(accent,reveal))
		c.draw_string(v.font,Vector2(center-110,93+shake),"최종보스" if k else "중간보스",HORIZONTAL_ALIGNMENT_CENTER,220,14,Color(accent,reveal))
		c.draw_string(v.font,Vector2(center-115,145+shake),v.name,HORIZONTAL_ALIGNMENT_CENTER,230,26 if v.name.length()>7 else 32,Color("#fff1d4",reveal))
		c.draw_string(v.font,Vector2(center-110,189),"킹" if k else "퀸",HORIZONTAL_ALIGNMENT_CENTER,220,16,Color(accent,reveal))
	c.draw_texture_rect(v.tex,Rect2((pos-Vector2.ONE*size*.5).round(),Vector2.ONE*size),false,Color(1,1,1,1-smoothstep(.76,1,b)))
