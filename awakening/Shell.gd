extends Node3D
var chunks: Array[MeshInstance3D] = []
var rest: Array[Vector3] = []
var chips: Array[MeshInstance3D] = []
var light := OmniLight3D.new()
var sun := StandardMaterial3D.new()
var basalt := StandardMaterial3D.new()
var rays := ShaderMaterial.new()
var blaze := MeshInstance3D.new()


static func grit(parent: Node3D,count: int) -> Array[MeshInstance3D]:
	var pack: Node3D = preload("res://awakening/Schist.glb").instantiate()
	var source: Mesh = pack.find_children("*","MeshInstance3D",true,false)[0].mesh
	pack.free()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("b3a48b")
	mat.albedo_texture = preload("res://awakening/rock_face_diff_1k.jpg")
	mat.emission_enabled = true
	mat.emission = Color("897963")
	mat.roughness = 1
	var bits: Array[MeshInstance3D] = []
	for i: int in count:
		var obj := MeshInstance3D.new()
		obj.mesh = source if i%4==0 else preload("res://awakening/basalt_chip.tres")
		obj.material_override = mat
		obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		obj.scale = Vector3.ONE*(.0075 if i%4==0 else .00088)/obj.mesh.get_aabb().size.length()
		parent.add_child(obj)
		bits.append(obj)
	return bits


func _ready() -> void:
	var mask: Node3D = preload("res://awakening/Carapace.glb").instantiate()
	add_child(mask)
	basalt.albedo_texture = preload("res://awakening/rock_face_diff_1k.jpg")
	basalt.normal_enabled = true
	basalt.normal_texture = preload("res://awakening/rock_face_nor_gl_1k.jpg")
	basalt.roughness = 1
	basalt.cull_mode = BaseMaterial3D.CULL_DISABLED
	for obj: MeshInstance3D in mask.find_children("*","MeshInstance3D",true,false):
		chunks.append(obj)
		rest.append(obj.position)
		obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		obj.material_override = basalt
	var plane := QuadMesh.new()
	plane.size = Vector2(1.7,.8)
	blaze.mesh = plane
	blaze.position.z = -.24
	blaze.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sun.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sun.emission_enabled = true
	sun.emission = Color("ffebbc")
	blaze.material_override = sun
	add_child(blaze)
	light.position = Vector3(-.033,.052,-.048)
	light.light_color = Color("ffe1b2")
	light.omni_range = .22
	add_child(light)
	chips = grit(self,144)
	var field := MeshInstance3D.new()
	var plane_mesh := QuadMesh.new()
	plane_mesh.size = Vector2(.44,.24)
	field.mesh = plane_mesh
	field.position.z = -.039
	field.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rays.shader = Shader.new()
	rays.shader.code = """shader_type spatial;
	render_mode unshaded, blend_add, depth_draw_never, fog_disabled;
	uniform sampler2D scene: hint_screen_texture, filter_linear_mipmap;
	uniform float power;
	void fragment(){
		vec2 ray = (vec2(.16,-.46)-SCREEN_UV)*.006;
		vec3 shafts=vec3(0.);
		for(int i=1;i<=30;i++){
			float step_index=float(i);
			vec2 q=SCREEN_UV+ray*step_index;
			vec3 lit=textureLod(scene,q,1.+step_index*.062).rgb;
			shafts+=max(lit-.2,vec3(0.))*(1.-step_index/31.);
		}
		ALBEDO=vec3(shafts.r)*vec3(.65,.39,.125)*power;
		ALPHA=1.;
	}"""
	field.material_override = rays
	add_child(field)


func show_time(t: float) -> void:
	visible = t<19.22
	if not visible:
		return
	var open: float = smoothstep(8,17.85,t)
	rays.set_shader_parameter("power",.061*open*(1-smoothstep(17.69,17.88,t)))
	var split: float = smoothstep(17.68,18.04,t)
	sun.emission_energy_multiplier = 4+open*17
	sun.albedo_color = Color(1,.56,.19)*smoothstep(8,8.55,t)
	blaze.visible = t>=8 and t<17.78
	light.light_energy = (.013+.116*open)*smoothstep(8,11,t)*(1-split)
	basalt.albedo_color = Color("c4b7a8")*smoothstep(8,14,t)
	for i: int in chunks.size():
		var h: float = maxf(0,t-17.67-.011*(i%7))
		var part: MeshInstance3D = chunks[i]
		var dir := Vector3(rest[i].x,rest[i].y,0).normalized()
		var gap: float = .00049*smoothstep(8+i*.47,10+i*.56,t)+open*open*.0057
		part.position = rest[i]+dir*(gap+.69*h)+Vector3(0,-4.9*h*h,.014*sin(i)*h)
		part.rotation = Vector3(cos(i)*h*6,sin(i)*h*7,h*(i%5-2))
	for i: int in chips.size():
		var age: float = t-(11+fmod(i*1.341,6.75) if i<67 else 17.69+fmod(i*.213,.38))
		chips[i].visible = age>0 and age<.59
		if chips[i].visible:
			chips[i].position = Vector3(.102*sin(i*13.)+.09*age*cos(i),.052*cos(i*3.)-(4.9 if i%4==0 else .94)*age*age,-.081+.023*sin(i*4.))
			chips[i].rotation = Vector3(i,age*9,i+13*age)
