# godot --script res://tests/theme_art.gd
# 게임의 블록과 기물을 작은 판 위에 렌더링한다. 런타임에는 이 한 장만 사용한다.
extends SceneTree

const SIZE := Vector2i(136,64)
var b: Board

func _initialize() -> void:
	render.call_deferred()

func render() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(136,96)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var sheet := Image.create(SIZE.x*24, SIZE.y*Rules.THEME_ORDER.size(),false,Image.FORMAT_RGBA8)
	for i in Rules.THEME_ORDER.size():
		b = Board.new()
		vp.add_child(b)
		b.outline_pp.hide()
		b.focus = Vector3(0,0.47,0)
		b.pitch = 22
		b.yaw = -0.36
		b.size = 4.23 if Rules.THEME_ORDER[i] in ["normal","mix","elec"] else 4.0
		b.terrain.scale.y = 0.93
		b.apply_camera(SIZE)
		build(Rules.THEME_ORDER[i])
		var th = Rules.THEME_ORDER[i]
		var crop := Rect2i(0,0,136,64)
		for tick in 24:
			animate(th, tick)
			for n in b.terrain.get_children():
				if n.has_meta("water"):
					n.material_override = b.liquid_mat(th=="lava",0,tick/2,n.get_meta("water"))
				if n.has_meta("fire"):
					var j = n.get_meta("fire")
					var t = fposmod(tick/24.0+j*0.37,1.0)
					n.position = Vector3(-1.6+j*0.17+sin(t*6+j)*0.1,0.49+t*1.02,0.19)
					n.scale = Vector3.ONE*(1.2-0.87*t)
			for j in (3 if tick==0 else 1):
				await RenderingServer.frame_post_draw
			var img = vp.get_texture().get_image()
			if tick==0:
				var used=img.get_used_rect()
				crop.position.y = used.position.y+(used.size.y-64)/2
				print(th," ",used," ",crop)
			sheet.blit_rect(img,crop,Vector2i(tick*136,i*64))
		b.free()
	vp.free()
	var err := sheet.save_png("res://art/title/themes.png")
	quit(err)

func box(pos:Vector3, extent:Vector3, color:String) -> void:
	var node := b.box(b.terrain,extent,pos,Color(color))
	node.material_override = b.block_mat(Color(color))

func piece(kind:String, element:String, pos:Vector3) -> void:
	var obj := Pieces.build(kind,element)
	b.terrain.add_child(obj)
	obj.position = pos
	obj.rotation.y = b.yaw

func tile(x:float, z:float, element:String, lean:=0.0) -> void:
	var node := b.make_domino(b.terrain,{k="n",el=element,skin=0},false)
	b.place_domino(node,x-0.5,z-0.5,0,lean)
	node.rotation.y = 0.35
	node.set_meta("lean", lean)

func build(th:String) -> void:
	var palette := {
		"tutorial":["#a6c096","#6c9874"], "normal":["#a39285","#796961"],
		"pond":["#4eb4e3","#3684bc"], "elec":["#697289","#40455c"],
		"lava":["#a44d39","#793735"], "mix":["#9e5d77","#653e64"]
	}
	box(Vector3(0,-0.32,0),Vector3(3.91,0.25,1.91),"#302235")
	for x in 4:
		for z in 2:
			var pos := Vector3(x-1.5,0,z-0.5)
			box(pos-Vector3.UP*0.13,Vector3(0.99,0.26,0.99),palette[th][(x+z)%2])
			if th in ["pond","lava"]:
				b.floor_plane(b.terrain,Vector2.ONE,pos+Vector3.UP*0.01,b.liquid_mat(th=="lava",0,1,x+z)).set_meta("water",x+z)
	match th:
		"tutorial":
			tile(-1.57,0.12,"",0.44)
			tile(-0.63,0.12,"",0.18)
			tile(0.18,0.12,"")
			piece("slime","",Vector3(1.28,0,0.08))
		"normal":
			b.make_switch(Vector3(-1.15,0,0.4))
			b.make_door(Vector3(0.68,0,-0.19),0,0)
			for x in [0.02,1.34]:
				for j in 4:
					box(Vector3(x,0.17+j*0.34,-0.19),Vector3(0.42,0.33,0.69),"#a49b98" if j%2 else "#756c79")
			box(Vector3(0.68,1.44,-0.19),Vector3(1.95,0.2,0.79),"#d7c5a6")
			box(Vector3(0.68,1.41,0.23),Vector3(0.24,0.27,0.09),"#ffc43d")
			b.make_rock(Vector3(-1.41,0,-0.51),0,0)
		"pond":
			for x in [-1.38,-0.29,1.01]:
				b.overlay(Vector3(x,0.03,0.38 if x<0 else -0.28),b.lily_tex(0),true)
			piece("drop","water",Vector3(1.01,0.04,-0.28))
			for x in [-1.56,-1.32,-1.12]:
				box(Vector3(x,0.34,-0.58),Vector3(0.09,0.68,0.09),"#82cc79")
				box(Vector3(x,0.75,-0.58),Vector3(0.14,0.29,0.14),"#ffb446")
		"elec":
			b.m = Rules.parse_level({th="elec",map=["====","===="]},[])
			for x in 4:
				b.make_wire(Vector3(x-1.5,0,0.5),x,1)
			for x in [-1.4,1.4]:
				box(Vector3(x,0.62,-0.42),Vector3(0.48,1.24,0.48),"#716483")
				for y in [0.18,0.85,1.2]:
					box(Vector3(x,y,-0.42),Vector3(0.56,0.12,0.56),"#ffc539")
				b.glow_box(b.terrain,Vector3(0.3,0.2,0.3),Vector3(x,1.34,-0.42),Color("#adfcff"))
			tile(0,0,"elec")
			for j in 3:
				var spark := b.glow_box(b.terrain,Vector3(.24,.08,.105),Vector3(0,.115,.5),Color("#ffea78" if j else "#efffff"))
				spark.set_meta("spark",j)
		"lava":
			b.make_woodpile(b.terrain,Vector3(-1.17,0.03,0.18),Vector2i.ZERO)
			piece("iron","fire",Vector3(0.87,0.04,-0.1))
			for j in 7:
				b.glow_box(b.terrain,Vector3(0.11,0.14,0.1),Vector3(-1.6+j*0.17,0.62+(j*5%7)*0.11,0.19),Color("#ffdb54" if j%2 else "#ff6722")).set_meta("fire",j)
		"mix":
			box(Vector3(0,0.06,0),Vector3(1.95,0.12,1.88),"#e8ab3b")
			box(Vector3(0,0.15,0),Vector3(1.79,0.08,1.85),"#942c45")
			piece("boss","",Vector3(0,0.19,0.12))
			for x in [-1.48,1.48]:
				piece("ice","",Vector3(x,0,-0.34))

# 한 주기 안에 순서대로 움직인다. 게임판의 스위치와 기물에는 영향을 주지 않는다.
func animate(th: String, tick: int) -> void:
	match th:
		"tutorial":
			var delay := 0
			for node in b.terrain.get_children():
				if node.has_meta("lean"):
					var wave := sin(PI * clampf((tick - delay) / 6.0, 0, 1))
					node.get_node("tilt").rotation.z = -float(node.get_meta("lean")) - .16 * wave
					delay += 2
		"normal":
			var press := smoothstep(5, 8, tick) - smoothstep(10, 14, tick)
			b.sw_nodes[0][0].position.y = .075 - .065 * press
			b.door_nodes[0].position.y = -.45 * press
		"elec":
			for node in b.terrain.get_children():
				if node.has_meta("spark"):
					var step := float(tick - 11) - .52 * float(node.get_meta("spark"))
					node.visible = step >= 0 and step <= 7
					node.position.x = (step / 7.0 - .5) * 3.5
		"mix":
			var flash := sin(PI * clampf((tick - 17) / 6.0, 0, 1))
			for n in b.terrain.get_children():
				if n.has_meta("glint"):
					n.free()
			if flash > .01:
				for size in [Vector3(.39,.06,.06), Vector3(.06,.39,.06)]:
					var glint := b.glow_box(b.terrain,size * flash,Vector3(.21,1.94,.26),Color("#fffad4"))
					glint.set_meta("glint",true)
