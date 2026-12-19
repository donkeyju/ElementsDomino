extends SceneTree

# 사진 속 오른쪽 경로. (9,3) ↙ → (8,4) 폰 → (7,5) 회색 → (6,6) ←
static func layout(axis: int, fixed := true) -> Dictionary:
	var m := Rules.parse_level({th="lava", map=[".....o..pPo", ".......#.z.", "......o....", "...#.......", "...z....p..", "...#.....%%", ".......^..%", "i...P.^^^^."]}, [])
	m.doms = [
		{x=9,y=0,dir=2,p={k="n",el=""}},
		{x=9,y=2,dir=2,p={k="n",el=""}},
		{x=9,y=3,dir=3,p={k="n",el=""}},
		{x=7,y=5,dir=axis,p={k="n",el=""},fixed=fixed},
		{x=6,y=6,dir=4,p={k="n",el=""}}]
	return m

func _init() -> void:
	var failures := 0
	for axis in [3,7,1]:
		for fixed in [true,false]:
			var m := layout(axis, fixed)
			var preview := Rules.simulate(m, [0], false, {})
			if m.doms[3].dir != axis or m.doms[3].has("fell"):
				failures += 1
			var result := Rules.simulate(m, [0], true, {})
			var expected: bool = axis == 3 or (axis == 7 and fixed)
			var dest: Dictionary = m.doms[3]
			print("axis=",axis," fixed=",fixed," falls=",result.falls.size()," wobble=",result.wobbles)
			if preview.falls != result.falls or dest.get("fell",false) != expected or m.doms[4].get("fell",false) != expected:
				failures += 1
			if expected and (dest.dir != 3 or not is_equal_approx(dest.fallT,3.8)):
				failures += 1
	print("failures=",failures)
	quit(failures)
