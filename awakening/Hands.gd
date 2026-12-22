extends Node3D
var rig: Skeleton3D
var debris: Array[MeshInstance3D] = []
var digits: Array[int] = []
var origins: Array[Vector3] = []


func _ready() -> void:
	var arm: Node3D = preload("res://awakening/Forearm.glb").instantiate()
	add_child(arm)
	arm.rotation.x = PI*.5
	rig = arm.find_children("*","Skeleton3D",true,false)[0]
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = preload("res://assets/textures/forest_soil.png")
	mat.albedo_color = Color("f5eae2")
	mat.uv1_scale = Vector3(2.4,2.4,1)
	mat.roughness = .88
	mat.rim_enabled = true
	mat.rim = .23
	mat.rim_tint = .67
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for obj: MeshInstance3D in arm.find_children("*","MeshInstance3D",true,false):
		obj.material_override = mat
	for finger: String in ["Index","Middle","Ring","Little","Thumb"]:
		digits.append(rig.find_bone(finger+"_Distal_R"))
	debris = preload("res://awakening/Shell.gd").grit(self,80)
	origins.resize(debris.size())
	for i: int in debris.size():
		if i%4==0:
			debris[i].scale *= Vector3(3.1,4.1,1.2)


func pose(t: float,side: int) -> void:
	var right: bool = side==1
	var rise: float = smoothstep(34 if right else 40,37.6 if right else 43.4,t)*(1-smoothstep(46,48,t))
	visible = rise>.001
	if not visible:
		return
	var touch: float = smoothstep(43.3,44.8,t)*(1-smoothstep(45.3,46.7,t)) if not right else 0
	var turn: float = smoothstep(37.4,39.62,t)*(1-smoothstep(41,43,t)) if right else 0
	position = Vector3(side*(.111+.039*touch+.006*sin(t*2)),lerpf(-.51,-.136,rise)+.007*sin(t*2)+.004*sin(7*t),-.39+touch*.29)
	rotation = Vector3(-.12+.12*sin(t),side*(1.23-turn*2.57-touch*.72),side*(.25+.09*sin(t)))
	scale.x = side
	for i: int in digits.size():
		var f: float = t-.084*(4-i)
		var bend: float = .11+i*.047+.32*(1-rise)+.83*smoothstep(38.5,39.8,f)*(1-smoothstep(40.18,41.62,f))+.043*sin(f*4)
		var bone: int = digits[i]
		for k: int in (2 if i==4 else 3):
			rig.set_bone_pose_rotation(bone,rig.get_bone_rest(bone).basis.get_rotation_quaternion()*Quaternion(Vector3.RIGHT,bend*(.4 if i==4 else .77+.19*k)))
			bone = rig.get_bone_parent(bone)
	for i: int in debris.size():
		var age: float = t-(36.6 if right else 42.13)-fmod(i*.763,3.56 if right else 1.66)
		var obj: MeshInstance3D = debris[i]
		obj.visible = age<.52 and (age>=0 or i%4==0)
		if age<=0 or origins[i]==Vector3.ZERO:
			origins[i] = rig.to_global(rig.get_bone_global_pose(digits[i%5])*Vector3(.009*cos(i),.009+.011*sin(i),.009*sin(i*3)))
		if obj.visible:
			var a: float = maxf(0,age)
			obj.global_position = origins[i]+Vector3(.14*a*sin(i),-(4.9 if i%4==0 else 1.55)*a*a,.11*a*cos(i))
			obj.rotation = Vector3(i,10*a,i+17*a)
