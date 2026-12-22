extends Node3D

var player: PlayerController
var valley: Node3D
var statue: Node3D
var pickups: Array[Interactable] = []
var herd: Array[Dictionary] = []
var bark: Material = FieldModels.material(FieldModels.BARK,Color("d7b17c"))
var stem: Material = FieldModels.material(FieldModels.BARK,Color("839444"))
var stone: Material = FieldModels.material(FieldModels.ROCK,Color("b2b9b8"))


func _ready() -> void:
	for mat: StandardMaterial3D in [bark,stem,stone]:
		mat.emission_enabled = true
		mat.emission = mat.albedo_color
		mat.emission_energy_multiplier = .082
	for deer: Node3D in valley.deer_actors:
		var anim: AnimationPlayer = deer.find_children("*","AnimationPlayer",true,false)[0]
		for clip: String in ["Idle","Walk"]:
			anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
		herd.append({"node":deer,"anim":anim,"state":0,"timer":0.0,"sign":signf(deer.position.x)})
	for spot: Vector3 in [
		Vector3(.46,0,-6.7),Vector3(-.62,1,-9),Vector3(1.23,2,-11.5),Vector3(-1.26,3,-14),
		Vector3(.32,0,-17.3),Vector3(2.1,1,-20),Vector3(4.4,2,-21),Vector3(6.9,3,-23.4),
		Vector3(9,0,-24),Vector3(12,1,-23),Vector3(17,2,-24),Vector3(19,3,-25),
		Vector3(-3.8,1,-19),Vector3(-6.4,2,-18),Vector3(-8.5,0,-18.4),Vector3(-12,3,-19),
		Vector3(-16,1,-18.3),Vector3(2.4,3,-44.5),Vector3(-4.2,0,-43),Vector3(11,2,-47)]:
		_pickup(spot,["flint","dry_stick","wild_berries","vine"][int(spot.y)])
	_figure()


func _floor(x: float,z: float) -> Vector3:
	var a: float = floorf(x)
	var b: float = floorf(z)
	var u: float = x-a
	var v: float = z-b
	var h: float = valley.ground(a,b)*(1-maxf(u,v))+valley.ground(a+1,b+1)*minf(u,v)
	h += absf(u-v)*(valley.ground(a+1,b) if u>v else valley.ground(a,b+1))
	return Vector3(x,h,z)


func _area(root: Node3D, height: float, radius: float, text: String) -> Interactable:
	var target := Interactable.new()
	target.prompt_text = text
	var col := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = radius
	capsule.height = maxf(height,radius*2)
	col.shape = capsule
	target.position.y = height*.5
	target.add_child(col)
	root.add_child(target)
	return target


func _pickup(p: Vector3,id: String) -> void:
	var root := Node3D.new()
	root.name = id+str(pickups.size())
	root.position = _floor(p.x,p.z)
	add_child(root)
	var title: String = "Flint Stone" if id=="flint" else ItemDatabase.get_item(id).display_name
	var target: Interactable = _area(root,.62 if id=="wild_berries" else .28,.33,"E  ·  "+title)
	target.interacted.connect(func(_actor: Node3D) -> void: player.collect(id,target))
	pickups.append(target)
	if id=="flint":
		for i: int in 3:
			var mesh: Mesh = valley.stones[i]
			var part: MeshInstance3D = valley.item(root,mesh,Vector3.ZERO,stone)
			part.scale = Vector3(.28,.22,.24)*(1-.22*i)/mesh.get_aabb().size
			part.rotation = Vector3(.34,i*1.9,.63)
			part.position = Vector3(.147*i-.14,.09,.095*sin(i*4))-part.basis*mesh.get_aabb().get_center()
	elif id=="dry_stick":
		for i: int in 3:
			var start := Vector3(-.34,.094,i*.093-.11)
			var end := Vector3(.36,.08,.14-i*.12)
			FieldModels.beam(root,start,end,.032,bark,.014)
			FieldModels.beam(root,start.lerp(end,.64),end+Vector3(-.12,.09,.18),.015,bark,.007)
	elif id=="vine":
		for i: int in 26:
			var a: float = float(i)*.68
			var b: float = a+.68
			FieldModels.beam(root,Vector3(.23*cos(a),.07+.006*i,.17*sin(a)),Vector3(.23*cos(b),.076+.006*i,.17*sin(b)),.021,stem)
		_leaves(root,Vector3(.2,.13,.03),.21)
	else:
		var bush: Node3D = FieldModels.LEAF.instantiate()
		bush.scale = Vector3.ONE*.91
		root.add_child(bush)
		for j: int in 5:
			var tip := Vector3(.218*cos(j*1.8),.43+.11*sin(j*3.68),.21*sin(j*1.8))
			FieldModels.beam(root,Vector3.ZERO,tip,.012,stem)
			_leaves(root,tip-Vector3.UP*.087,.14)
			for i: int in 6:
				valley.form(root,tip+Vector3(.044*cos(i*2),i*.018,.048*sin(i*2)),Vector3.ONE*.037,Color("c83946") if i%2 else Color("852338"))


func _leaves(parent: Node3D, p: Vector3, size: float) -> void:
	for i: int in 3:
		var leaf := QuadMesh.new()
		leaf.size = Vector2.ONE*size
		var sprig: MeshInstance3D = valley.item(parent,leaf,p,valley.wind)
		sprig.rotation = Vector3(-.66,i*1.86,.82*i)


func _figure() -> void:
	statue = Node3D.new()
	statue.position = _floor(15.1,-25.4)
	statue.rotation.y = -1.09
	add_child(statue)
	var figure: Node3D = preload("res://assets/models/npc_nara.glb").instantiate()
	statue.add_child(figure)
	var rig: Skeleton3D = figure.find_children("*","Skeleton3D",true,false)[0]
	var pose: Dictionary = {"upperarm_r":Vector3(-86,-22,-17),"lowerarm_r":Vector3(-39,-17,-8),"hand_r":Vector3(-12,0,29),"head":Vector3(-9,-17,7),"upperarm_l":Vector3(-21,0,23),"lowerarm_l":Vector3(-20,0,0)}
	for bone: String in pose:
		var index: int = rig.find_bone(bone)
		if index>=0:
			rig.set_bone_pose_rotation(index,Quaternion.from_euler(pose[bone]*(PI/180)))
	var mineral := ShaderMaterial.new()
	mineral.shader = preload("res://awakening/Petrified.gdshader")
	mineral.set_shader_parameter("rock",preload("res://awakening/rock_face_diff_1k.jpg"))
	mineral.set_shader_parameter("moss",preload("res://assets/textures/moss_ground.png"))
	mineral.set_shader_parameter("cracks",preload("res://awakening/mineral.png"))
	for obj: MeshInstance3D in figure.find_children("*","MeshInstance3D",true,false):
		obj.material_override = mineral
	for j: int in 2:
		var last := Vector3(.18,.08,.06)
		for i: int in 22:
			var p := Vector3(.165*cos(i*.48+j),.06+i*.045,.16*sin(i*.48+j))
			FieldModels.beam(statue,last,p,.013,stem)
			if i%4==1:
				_leaves(statue,p,.19)
			last = p
	var tree: Node3D = preload("res://assets/models/tree_oak_ancient.glb").instantiate()
	tree.position = _floor(16.8,-26.1)-Vector3.UP*.24
	tree.scale = Vector3.ONE*2.1
	add_child(tree)
	for k: int in 7:
		var fern: Node3D = FieldModels.LEAF.instantiate()
		fern.scale = Vector3.ONE*(.72+k*.1)
		fern.position = Vector3(.95*cos(k*2),-.05,.46*sin(k*2)-.23)
		statue.add_child(fern)
	var roots: Node3D = preload("res://assets/models/exposed_roots.glb").instantiate()
	roots.position = Vector3(0,-.1,-.86)
	statue.add_child(roots)
	var reflected := OmniLight3D.new()
	reflected.position = Vector3(-1.16,2.48,1.54)
	reflected.light_color = Color("ffe8c5")
	reflected.omni_range = 4.1
	reflected.light_energy = 2.84
	reflected.light_volumetric_fog_energy = 0
	statue.add_child(reflected)
	var target: Interactable = _area(statue,1.83,.45,"E  ·  Inspect")
	target.interacted.connect(func(_actor: Node3D) -> void: player.inspect())
	_solid(statue,Vector3(0,.85,0),.31,1.74)
	_solid(tree,Vector3(0,1,0),.39,3.8)


func _solid(parent: Node3D, pos: Vector3, radius: float, height: float) -> void:
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = height
	col.shape = cyl
	body.position = pos
	parent.add_child(body)
	body.add_child(col)


func react(dt: float) -> void:
	for animal: Dictionary in herd:
		var deer: Node3D = animal.node
		var anim: AnimationPlayer = animal.anim
		var delta: Vector3 = player.position-deer.position
		var distance: float = delta.length()
		if animal.state==0 and distance<8:
			animal.state = 1
			animal.timer = 1.32
			anim.play("Idle",.28)
			anim.speed_scale = 1.1
		if animal.state==1:
			deer.rotation.y = lerp_angle(deer.rotation.y,atan2(delta.x,delta.z),dt*3)
			animal.timer -= dt
			if animal.timer<=0 and distance<5.7:
				animal.state = 2
				animal.timer = 4.3
				animal.sign = -signf(delta.x) if absf(delta.x)>.7 else signf(deer.position.x)
				if absf(deer.position.x)>29:
					animal.sign = -signf(deer.position.x)
				anim.play("Walk",.22)
				anim.speed_scale = 1.93
			elif distance>10:
				animal.state = 0
				anim.play("Eating",.45)
		elif animal.state==2:
			animal.timer -= dt
			var x: float = deer.position.x+animal.sign*dt*3.6
			var bank: float = -20.6-3*sin(x*.145)
			if x>10 and x<20:
				bank = maxf(bank,-21.7)
			var z: float = lerpf(deer.position.z,bank,dt*1.7)
			var dest: Vector3 = _floor(x,z)
			deer.rotation.y = lerp_angle(deer.rotation.y,atan2(dest.x-deer.position.x,dest.z-deer.position.z),dt*6)
			deer.position = dest
			if animal.timer<=0:
				animal.state = 0
				anim.play("Idle",.3)
				anim.speed_scale = .82
