extends Node3D
## Seeded, purely visual detail. Keep placement independent of harvestable objects.
var valley: Node
var rng := RandomNumberGenerator.new()
var lights: Array[MultiMeshInstance3D] = []
var steps := Vector3.ZERO
var arch := Vector3.ZERO


func _batch(mesh: Mesh, poses: Array[Transform3D], material: Material, distance: float = 0) -> MultiMeshInstance3D:
	var data := MultiMesh.new()
	data.transform_format = MultiMesh.TRANSFORM_3D
	data.mesh = mesh
	data.instance_count = poses.size()
	for i: int in poses.size():
		data.set_instance_transform(i,poses[i])
	var batch := MultiMeshInstance3D.new()
	batch.multimesh = data
	batch.material_override = material
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	batch.visibility_range_end = distance
	add_child(batch)
	return batch


func _at(x: float,z: float) -> Vector3:
	return Vector3(x,valley.ground(x,z),z)


func build(world: Node) -> void:
	valley = world
	rng.seed = 901
	var flowers: Array[Transform3D] = []
	var wood: Array[Transform3D] = []
	var bugs: Array[Transform3D] = []
	var sky: Array[Transform3D] = []
	for i: int in 255:
		var x: float = rng.randf_range(-26,26)
		var side: float = -1 if i%3==0 else 1
		var z: float = -33-3*sin(x*.145)+side*(12.4-.66*sin(x*.65)+rng.randf_range(-1.4,1.4))
		var p: Vector3 = _at(x,z)
		if p.y < .1:
			continue
		var radius: float = rng.randf_range(.033,.132)
		valley.stone(p,Vector3(radius,.35*radius,.72*radius),i%6==0)
		if i%3==0:
			bugs.append(Transform3D(Basis.IDENTITY,p + Vector3.UP*rng.randf_range(.5,1.45)))
		if i%8==0:
			valley.stone(p+Vector3.LEFT*.35,Vector3(.43,.22,.35),true)
		if i%5==0:
			var edge: Vector3 = _at(x,z+side*1.73)
			flowers.append(Transform3D(Basis(Vector3.UP,x).scaled(Vector3.ONE*rng.randf_range(.72,1.3)),edge))
		if i%12==0:
			var foot: Vector3 = _at(x,z+side*2.8)
			valley.plant(preload("res://assets/models/mushroom_cluster.glb"),foot,1.08)
	for p: Vector2 in [Vector2(-6,-17),Vector2(14,-20),Vector2(9,-47),Vector2(-17,-43)]:
		var root: Vector3 = _at(p.x,p.y)
		var slope: float = (valley.ground(p.x+1.7,p.y)-valley.ground(p.x-1.7,p.y))/3.4
		wood.append(Transform3D(Basis(Vector3.BACK,atan(slope)),root+Vector3.UP*.29))
		valley.plant(preload("res://assets/models/mushroom_cluster.glb"),root+Vector3.BACK*.45,1.45)
		flowers.append(Transform3D(Basis.IDENTITY,_at(p.x-.73,p.y+.64)))
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.roughness = .94
	_batch(_flowers(),flowers,paint,24)
	var bark: StandardMaterial3D = paint.duplicate()
	bark.albedo_texture = FieldModels.BARK
	bark.uv1_triplanar = true
	bark.uv1_scale = Vector3(.54,1.4,1.4)
	_batch(_hollow(),wood,bark,46)
	for i: int in 65:
		var x: float = rng.randf_range(-15,15)
		var z: float = -21.8-3*sin(x*.145)+rng.randf_range(-1,3)
		bugs.append(Transform3D(Basis.IDENTITY,_at(x,z)+Vector3.UP*rng.randf_range(.5,1.82)))
	_ruins()
	for i: int in 3600:
		var dir := Vector3(rng.randfn(),absf(rng.randfn()),rng.randfn()).normalized()
		if dir.y > .1:
			sky.append(Transform3D(Basis.IDENTITY,dir*145))
	for stars: bool in [false,true]:
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://awakening/NightLights.gdshader")
		mat.set_shader_parameter("stars",stars)
		var batch := _batch(QuadMesh.new(),sky if stars else bugs,mat)
		batch.extra_cull_margin = 220 if stars else 2
		lights.append(batch)
	dusk(0)


func dusk(t: float) -> void:
	for i: int in lights.size():
		var strength: float = smoothstep(.65,.8,t) if i==1 else smoothstep(.34,.72,t)
		lights[i].visible = strength > .01
		(lights[i].material_override as ShaderMaterial).set_shader_parameter("strength",strength)


func _ruins() -> void:
	# Two fragments of the same footpath. Broken stairs and a lintel on the far bank.
	var blocks: Array[Transform3D] = []
	steps = _at(-10.7,-15.8)
	for i: int in 6:
		var p: Vector3 = _at(-10.7+.08*sin(i),-15.8+i*.57)
		blocks.append(Transform3D(Basis(Vector3.UP,.045*sin(i)).scaled(Vector3(2.3-.11*i,.32,.66)),p-Vector3.UP*.06))
		valley.stone(p+Vector3(-.85,.04,0),Vector3(.4,.12,.24),true)
		if i%2:
			valley.plant(preload("res://assets/models/fern_clump.glb"),p+Vector3.RIGHT*.85,1.24)
	var stone: StandardMaterial3D = valley.rock.duplicate()
	stone.albedo_color = Color("928976")
	stone.uv1_scale = Vector3.ONE*.62
	_batch(BoxMesh.new(),blocks,stone,48)
	arch = _at(14,-48)
	var ruin: Node3D = preload("res://assets/models/ruined_arch.glb").instantiate()
	add_child(ruin)
	ruin.position = arch-Vector3.UP*.48
	ruin.rotation = Vector3(-.1,.28,.065)
	for part: MeshInstance3D in ruin.find_children("*","MeshInstance3D",true,false):
		part.material_override = stone
		part.visibility_range_end = 66
		part.create_trimesh_collision()
	for i: int in 10:
		var side: float = -1.0 if i%2 else 1.0
		var x: float = side*rng.randf_range(1.85,2.48)
		var y: float = rng.randf_range(1.9,3.36)
		var top: Vector3 = ruin.transform * Vector3(x,y,.43)
		valley.stone(top,Vector3(.35,.46,.21),true)
		valley.plant(preload("res://assets/models/fern_clump.glb"),top,.78)
		valley.plant(preload("res://assets/models/fern_clump.glb"),_at(14+x,-47.32),1.5)


func _face(st: SurfaceTool, a: Vector3,b: Vector3,c: Vector3,color: Color) -> void:
	st.set_color(color)
	for p: Vector3 in [a,b,c]:
		st.add_vertex(p)


func _flowers() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in 7:
		var base := Vector3(.31*sin(i*3.5),-.13,.28*cos(i*2.3))
		var bud := base+Vector3(.053,.38+.16*sin(i*1.41),0)
		_face(st,base,base+Vector3.RIGHT*.022,bud,Color("608242"))
		var leaf := base.lerp(bud,.57)
		_face(st,leaf,leaf+Vector3(.105,.044,.02),leaf+Vector3(.035,.048,.022),Color("36672c"))
		var color := Color("ce9035") if i%3 else Color("9278bd")
		for j: int in 5:
			var axis := Vector3(cos(j*TAU/5),0,sin(j*TAU/5))
			var tip := bud+axis*.055+Vector3.UP*(.012+.015*sin(i+j))
			_face(st,bud,tip+axis.cross(Vector3.UP)*.014,tip-axis.cross(Vector3.UP)*.014,color)
	st.generate_normals()
	return st.commit()


func _hollow() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in 13:
		var a := Vector3(0,cos(i*TAU/13),sin(i*TAU/13))
		var b := Vector3(0,cos((i+1)*TAU/13),sin((i+1)*TAU/13))
		var ends: Array[Vector3] = []
		for axis: Vector3 in [a,b]:
			for sign_x: int in [-1,1]:
				var end := Vector3.RIGHT*sign_x*(1.67+.12*sin(axis.y*17))
				ends.append(end+axis*.36)
				ends.append(end+axis*.244)
		for k: int in 4:
			var j: int = [2,3,0,2][k]
			var start: int = [0,1,1,3][k]
			var color: Color = [Color("43562a") if a.y>.4 else Color("604531"),Color("251c14"),Color("966942"),Color("966942")][k]
			_face(st,ends[start],ends[j],ends[j+4],color)
			_face(st,ends[start],ends[j+4],ends[start+4],color)
	st.generate_normals()
	return st.commit()
