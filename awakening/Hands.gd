extends Node3D
var material := ShaderMaterial.new()
var arm: Node3D = null
var rig: Skeleton3D = null
var debris: Array[MeshInstance3D] = []
var digits: Array[int] = []
var origins: Array[Vector3] = []
var _built: bool = false


func _ready() -> void:
	_ensure_built()


func _ensure_built() -> void:
	if _built:
		return
	_built = true
	arm = preload("res://awakening/Forearm.glb").instantiate()
	add_child(arm)
	arm.rotation.x = PI*.5
	rig = arm.find_children("*","Skeleton3D",true,false)[0]
	material.shader = preload("res://awakening/Crust.gdshader")
	material.set_shader_parameter("skin_tex",preload("res://assets/textures/forest_soil.png"))
	material.set_shader_parameter("stone_tex",preload("res://awakening/rock_face_diff_1k.jpg"))
	material.set_shader_parameter("stone_n",preload("res://awakening/rock_face_nor_gl_1k.jpg"))
	material.set_shader_parameter("flake",preload("res://awakening/mineral.png"))
	for obj: MeshInstance3D in arm.find_children("*","MeshInstance3D",true,false):
		obj.material_override = material
		obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	digits.clear()
	for finger: String in ["Index","Middle","Ring","Little","Thumb"]:
		digits.append(rig.find_bone(finger+"_Proximal_R"))
	debris = preload("res://awakening/Shell.gd").grit(self,80)
	origins.resize(debris.size())
	for i: int in debris.size():
		if i%4==0:
			debris[i].scale *= Vector3.ONE*.57


func release_resources() -> void:
	visible = false
	if not _built:
		return
	_built = false
	if is_instance_valid(arm):
		arm.queue_free()
	arm = null
	rig = null
	for obj: MeshInstance3D in debris:
		if is_instance_valid(obj):
			obj.queue_free()
	debris.clear()
	digits.clear()
	origins.clear()


func pose(t: float,side: int) -> void:
	var right: bool = side==1
	var rise: float = smoothstep(34 if right else 40,37.6 if right else 43.4,t)*(1-smoothstep(46,48,t))
	visible = rise>.001
	if not visible:
		return
	_ensure_built()
	var touch: float = smoothstep(43.3,44.8,t)*(1-smoothstep(45.3,46.7,t)) if not right else 0
	var turn: float = smoothstep(37.4,39.62,t)*(1-smoothstep(41,43,t)) if right else 0
	position = Vector3(side*(.111+.039*touch+.006*sin(t*2)),lerpf(-.51,-.136,rise)+.007*sin(t*2)+.004*sin(7*t),-.39+touch*.29)
	rotation = Vector3(-.12+.12*sin(t),side*(1.23-turn*2.57-touch*.72),side*(.25+.09*sin(t)))
	scale.x = side
	for i: int in digits.size():
		var f: float = t-.084*(4-i)
		var bend: float = .11+i*.047+.32*(1-rise)+.83*smoothstep(38.5,39.8,f)*(1-smoothstep(40.18,41.62,f))+.043*sin(f*4)
		var bone: int = rig.get_bone_children(rig.get_bone_children(digits[i])[0])[0] if i<4 else rig.get_bone_children(digits[i])[0]
		for k: int in (2 if i==4 else 3):
			rig.set_bone_pose_rotation(bone,rig.get_bone_rest(bone).basis.get_rotation_quaternion()*Quaternion(Vector3.RIGHT,bend*(.4 if i==4 else .77+.19*k)))
			bone = rig.get_bone_parent(bone)
	var phase: float = (t-37.0)/4.54 if right else (t-42.58)/2.38
	material.set_shader_parameter("shed",smoothstep(0,1,phase))
	for i: int in debris.size():
		var age: float = (phase-.08-.79*fmod(i*.618,1.))*(4.54 if right else 2.38)
		var obj: MeshInstance3D = debris[i]
		obj.visible = age>=0 and age<.47
		if age<0:
			origins[i] = Vector3.ZERO
		if not obj.visible:
			continue
		if origins[i]==Vector3.ZERO:
			var local: Vector3 = Vector3(.008*cos(i),.022*sin(i),.011*cos(5*i))
			if i%3==0:
				local.y -= .041
			origins[i] = rig.to_global(rig.get_bone_global_pose(digits[i%5])*local)
		obj.global_position = origins[i]+Vector3(.092*age*sin(i),-(4.9 if i%4==0 else 1.65)*age*age,.085*age*cos(i))
		obj.rotation = Vector3(i,10*age,i+17*age)
