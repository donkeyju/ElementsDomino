extends SceneTree
func _initialize():
	run.call_deferred()
func run():
	var atlas=Image.create(256,256,false,Image.FORMAT_RGBA8)
	var j=0
	for el in ["","water","elec","fire"]:
		var i=0
		for kind in ["mid","boss"]:
			for state in ["locked","open"]:
				var tex=await render_icon(kind,state,el)
				var im=tex.get_image()
				atlas.blit_rect(im,Rect2i(Vector2i.ZERO,im.get_size()),Vector2i(i*64+32-im.get_width()/2,j*64+52-im.get_height()))
				i+=1
		j+=1
	quit(atlas.save_png("res://art/title/boss_map.png"))
func render_icon(kind,state,el):
	var vp=SubViewport.new()
	vp.size=Vector2i(64,64)
	vp.transparent_bg=true
	vp.own_world_3d=true
	vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var board=Board.new()
	vp.add_child(board)
	board.outline_pp.hide()
	var king=kind=="boss"
	board.pitch=19
	board.yaw=-.23
	board.size=2.57 if king else 2.58
	board.focus=Vector3(0,.92 if king else .78,0)
	board.apply_camera(Vector2(64,64))
	var obj=Pieces.build("boss",el) if king else Pieces.queen(el)
	board.terrain.add_child(obj)
	if king:
		for i in [obj.get_child_count()-4,obj.get_child_count()-3]:
			obj.get_child(i).material_override=board.block_mat(Color("#ffcb52"))
	for i in 4: await RenderingServer.frame_post_draw
	var src=vp.get_texture().get_image()
	var r=src.get_used_rect().grow(1)
	var dst=Image.create(r.size.x,r.size.y,false,Image.FORMAT_RGBA8)
	for x in r.size.x:
		for y in r.size.y:
			var p=r.position+Vector2i(x,y)
			var c=src.get_pixelv(p)
			if c.a>.3:
				if state=="open" and c.b>c.r: c=c.lerp(Color("#9eeeff"),.21)
				if state=="locked":
					var v=c.get_luminance()
					c=Color("#39334b").lerp(Color("#d3cfba"),minf(v*1.4,1))
				dst.set_pixel(x,y,c)
			else:
				for d in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
					if src.get_pixelv(p+d).a>.3:
						dst.set_pixel(x,y,Color("#170f24"))
	vp.free()
	return ImageTexture.create_from_image(dst)
