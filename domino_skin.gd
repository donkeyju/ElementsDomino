# 1칸 도미노. 속성별 3단계 각인을 양면에 붙이고 재질은 공유한다.
extends RefCounted

const ELEMENTS := ["","fire","water","elec"]
static var faces := {}
const GLYPHS=[
["...........","...........","...........","...........","...........","...........","...........","...........","...........","...........","..........."],
["...##......","...###.....","...#oo#..#.",".#.#oo####.",".###ooo#o#.","#ooooooooo#","#oooo*oooo#","#ooo**oooo#",".#o****oo#.",".##****o##.","...#####..."],
[".....#.....","....###....","....#o#....","...##o##...","..##ooo##..","..#o**oo#..",".#o**oooo#.",".#o*ooooo#.",".##ooooo##.","..##ooo##..","....###...."],
[".....#####.","....#***#..","...#***#...","..#***#....",".#****####.","#********#.","#####***#..","...#***#...","..#***#....",".#**##.....",".###......."]]
const INK=Color("#251832")
const LIGHT=Color("#fff8da")
const GOLD=Color("#ffbd3c")
const EDGE=[Color("#855137"),Color("#821c26"),Color("#142e75"),Color("#76421c")]
const GLOW=[LIGHT,Color("#ffed60"),Color("#66efff"),LIGHT]
static func rect(im,x,y,w,h,c):
	im.fill_rect(Rect2i(x,y,w,h),c)
static func face_material(e,t):
	var key := Vector2i(e,t)
	if faces.has(key): return faces[key]
	var im=Image.create(32,50,false,Image.FORMAT_RGBA8)
	var bright=GOLD if t==1 else GLOW[e]
	var base=EDGE[e]
	rect(im,5,17,22,2,INK)
	rect(im,12,6,8,8,INK)
	if t:
		for x in [3,22]:
			for y in [3,45]:
				rect(im,x,y,7,3,base)
				rect(im,x,y,7,2,bright)
		for x in [2,28]:
			for y in [4,41]:
				rect(im,x,y,2,5,bright)
		rect(im,7,17,18,1,bright)
		rect(im,13,7,3,1,LIGHT)
	if t==2:
		for x in [1,29]:
			rect(im,x,6,2,38,base)
			for y in [7,14,23,35,40]:
				rect(im,x,y,2,4,bright)
		for y in [2,47]:
			rect(im,4,y,24,2,base)
			rect(im,7,y,18,1,bright)
		for x in [5,23]:
			rect(im,x,17,4,4,INK)
			rect(im,x+1,18,2,2,bright)
		rect(im,12,1,8,3,GOLD)
		rect(im,15,1,2,3,LIGHT)
	if e==0 and t>0:
		if t==1:
			for d in 7: rect(im,15-d,27+d,2+d*2,2,GOLD)
			for d in 7: rect(im,15-d,39-d,2+d*2,2,GOLD)
			rect(im,14,32,4,4,base)
		else:
			rect(im,7,30,18,8,base)
			for x in [7,14,21]:rect(im,x,25 if x==14 else 27,4,9,GOLD)
			rect(im,7,33,18,4,GOLD)
			rect(im,8,39,16,2,base)
			rect(im,14,33,4,3,Color("#cf3041"))
	for y in 11:
		for x in 11:
			var k=GLYPHS[e][y][x]
			if k!=".":
				var color=INK if k=="#" else (LIGHT if k=="*" else GLOW[e])
				if e==1 and k=="o": color=Color("#ff8526")
				if e==1 and k=="*": color=Color("#fff77a")
				rect(im,5+x*2,21+y*2,2,2,color)
	var m=StandardMaterial3D.new()
	m.albedo_texture=ImageTexture.create_from_image(im)
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	faces[key]=m
	return m

static func box(r,c,x,y,z,w,h,d):
	Pieces._box(r,Vector3(w,h,d),c,Vector3(x,y,z))

static func build(tilt: Node3D, element: String, t: int, color: Color, thickness: float, width: float) -> void:
	var r := Node3D.new()
	r.rotation.y = PI / 2
	r.position.x = -thickness / 2
	tilt.add_child(r)
	var e := ELEMENTS.find(element)
	r.scale = Vector3(width / 0.9, 1.0, thickness / 0.32)
	var hull=[[-.37,0],[.37,0],[.45,.08],[.45,1.32],[.37,1.4],[-.37,1.4],[-.45,1.32],[-.45,.08]]
	Pieces._part(r,Pieces.extrude(hull,.16),color,Vector3.ZERO,Vector3.ZERO)
	var m=face_material(e,t)
	for side in [-1,1]:
		var q=MeshInstance3D.new()
		q.mesh=QuadMesh.new()
		q.mesh.size=Vector2(.9,1.4)
		q.position=Vector3(0,.7,.166*side)
		q.rotation.y=PI if side<0 else 0
		q.material_override=m
		q.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		r.add_child(q)
		if t:
			box(r,GOLD,.30*side,1.397,0,.116,.023,.33)
			box(r,GOLD,.446*side,.88,0,.027,.09,.324)
		if t==2:
			box(r,EDGE[e],.447*side,.7,0,.023,1.05,.16)
			box(r,GLOW[e],.45*side,.7,0,.025,.84,.054)
	if t==2:
		box(r,EDGE[e],0,1.4,0,.364,.033,.274)
		box(r,GLOW[e],0,1.418,0,.243,.014,.128)
