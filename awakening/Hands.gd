extends Node3D
var skin := StandardMaterial3D.new()
var nail := StandardMaterial3D.new()
var joints: Array[Node3D] = []
var tips: Array[Node3D] = []
var dust: Array[MeshInstance3D] = []


func shape(parent: Node3D, rings: Array, material: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j: int in rings.size():
		var r: Array = rings[j]
		for i: int in 20:
			var a: float = TAU*i/20
			st.add_vertex(Vector3(sin(a)*r[1],r[0],cos(a)*r[2]))
			if j>0:
				var k: int = j*20+i
				var b: int = j*20+(i+1)%20
				for idx: int in [k-20,k,b,b,b-20,k-20]:
					st.add_index(idx)
	st.generate_normals()
	var node := MeshInstance3D.new()
	node.mesh = st.commit()
	node.material_override = material
	parent.add_child(node)


func _ready() -> void:
	skin.albedo_color = Color("c0896b")
	skin.roughness = .78
	skin.cull_mode = BaseMaterial3D.CULL_DISABLED
	nail.albedo_color = Color("e7b49c")
	nail.cull_mode = BaseMaterial3D.CULL_DISABLED
	shape(self,[[-.34,.051,.044],[-.15,.041,.035],[-.045,.031,.023],[0,.029,.019],[.03,.041,.022],[.071,.044,.016],[.087,.039,.013],[.094,.031,.001]],skin)
	for i: int in 5:
		var pivot := Node3D.new()
		add_child(pivot)
		pivot.position = Vector3((i-1.5)*.021,.077-(.009 if i==3 else 0),0) if i<4 else Vector3(-.024,.023,.009)
		pivot.rotation.z = (.13-i*.096) if i<4 else .89
		var length: float = [.088,.098,.092,.079,.068][i]
		var r: float = [.0108,.011,.0102,.0093,.013][i]
		for j: int in 3:
			var joint := Node3D.new()
			pivot.add_child(joint)
			joints.append(joint)
			var l: float = length*[.45,.30,.25][j]
			shape(joint,[[-r*.7,.0002,.0002],[-r*.46,r*.84,r*.84],[0,r,r],[l*.62,r*.88,r*.91],[l*.88,r*.92,r*.89],[l,r*.68,r*.66],[l+.003,.0002,.0002]],skin)
			if j==2:
				tips.append(joint)
				var bed := Node3D.new()
				joint.add_child(bed)
				bed.position = Vector3(0,l*.64,-r*.87)
				shape(bed,[[-.006,.001,.0003],[-.004,r*.64,.0008],[.004,r*.6,.0007],[.006,.002,.0003]],nail)
			pivot = Node3D.new()
			joint.add_child(pivot)
			pivot.position.y = l
			r *= .9
	for i: int in 35:
		var chip := MeshInstance3D.new()
		var mesh := PrismMesh.new()
		mesh.size = Vector3(.005,.009,.004)*(1+i%4*.26)
		chip.mesh = mesh
		chip.material_override = FieldModels.material(FieldModels.ROCK,Color("948977"))
		add_child(chip)
		dust.append(chip)


func pose(t: float,side: int) -> void:
	var right: bool = side==1
	var rise: float = smoothstep(34 if right else 40,37.6 if right else 43.4,t)*(1-smoothstep(46,48,t))
	visible = rise>.001
	if not visible:
		return
	var touch: float = smoothstep(43.3,44.8,t)*(1-smoothstep(45.3,46.7,t)) if not right else 0
	position = Vector3(side*(.089+.039*touch),lerpf(-.44,-.114,rise)+.005*sin(t*2),-.32+touch*.255)
	var turn: float = smoothstep(37.4,39.62,t)*(1-smoothstep(41,43,t)) if right else 0
	rotation = Vector3(-.19+.10*sin(t),side*(-.46+turn*3.13-touch*.83),side*(.25+.09*sin(t)))
	scale.x = side
	var bend: float = .09+.41*(1-rise)+.84*smoothstep(38.8,40.1,t)*(1-smoothstep(40.25,41.62,t))
	for j: int in joints.size():
		joints[j].rotation.x = bend*(.84+.12*(j%3)) if j<12 else .19+bend*.32
	for i: int in dust.size():
		var age: float = t-(35.7 if right else 41.7)-fmod(i*.763,2.57)
		var chip: MeshInstance3D = dust[i]
		chip.visible = age<.44
		if chip.visible:
			var a: float = maxf(0,age)
			chip.position = to_local(tips[i%5].global_position)+Vector3(.009*cos(i)+a*.19*sin(i),.009-4.8*a*a,.009*sin(i)+a*.12)
			chip.rotation = Vector3(i,9*a,i+12*a)
