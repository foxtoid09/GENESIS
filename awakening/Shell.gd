extends Control
var t: float
var cracks: Array[PackedVector2Array] = []
var fragments: Array[PackedVector2Array] = []
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	rng.seed = 341
	var origin := Vector2(.46,.47)
	for i: int in 11:
		var path := PackedVector2Array([origin])
		var dir := Vector2.RIGHT.rotated(TAU*i/11+rng.randf_range(-.19,.19))
		for j: int in 34:
			path.append(path[-1]+dir.rotated(rng.randf_range(-.62,.62))*rng.randf_range(.012,.044))
		cracks.append(path)
	for i: int in 32:
		var path := PackedVector2Array([cracks[i%11][rng.randi_range(2,15)]])
		var dir := Vector2.RIGHT.rotated(rng.randf_range(0,TAU))
		for j: int in 9:
			path.append(path[-1]+dir.rotated(rng.randf_range(-.7,.7))*.016)
		cracks.append(path)
	var points := PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN])
	for i: int in 83:
		points.append(Vector2(rng.randf(),rng.randf()))
	var tris: PackedInt32Array = Geometry2D.triangulate_delaunay(points)
	for i: int in range(0,tris.size(),3):
		fragments.append(PackedVector2Array([points[tris[i]],points[tris[i+1]],points[tris[i+2]]]))


func show_time(seconds: float) -> void:
	t = seconds
	visible = t<19.2
	if visible:
		queue_redraw()


func _draw() -> void:
	if t<17.68:
		draw_rect(Rect2(Vector2.ZERO,size),Color.BLACK)
		if t<8:
			return
		for i: int in cracks.size():
			var line := PackedVector2Array()
			var f: float = smoothstep(8+sqrt(i)*1.28,10.9+sqrt(i)*1.14,t)
			for j: int in ceili(f*cracks[i].size()):
				line.append(cracks[i][j]*size)
			if line.size()>1:
				var w: float = (.8+smoothstep(10,17.68,t)*4)/(1+sqrt(i)*.54)
				for scale_factor: float in [11.,4.,1.]:
					draw_polyline(line,Color(1,.84,.55,.059 if scale_factor>1 else .98),w*scale_factor,true)
		for i: int in 67:
			var a: float = t-11.6-fmod(1.38*i,6)
			if a>0 and a<.7:
				var p: Vector2 = cracks[i%11][i%16]*size
				draw_circle(p,2+i%5,Color("fff3cc"))
				draw_circle(p+Vector2(61*sin(i)*a,1810*a*a),2+i%6,Color("544439"))
	else:
		for i: int in fragments.size():
			var tri: PackedVector2Array = fragments[i]
			var center: Vector2 = (tri[0]+tri[1]+tri[2])/3
			var age: float = maxf(0,t-17.68-center.distance_to(Vector2(.46,.47))*.29)
			var poly := PackedVector2Array()
			for p: Vector2 in tri:
				var offset: Vector2 = (p-center).rotated(sin(i)*age*6)
				poly.append((center+offset+(center-Vector2(.46,.47))*age*2.35+Vector2(0,age*age*2.3))*size)
			draw_colored_polygon(poly,Color("42372a")*(.09+minf(1,age*6)*(.72+.29*sin(i))))
