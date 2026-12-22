extends Control
const FACE := preload("res://assets/fonts/Cinzel.ttf")
var word := Label.new()
var subtitle := Label.new()
var ink := ShaderMaterial.new()
var time: float = 0
var dust: Array[Vector2] = []


static func typeset(label: Label, px: int, spacing: int) -> void:
	var face := FontVariation.new()
	face.base_font = FACE
	face.spacing_glyph = spacing
	face.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 550}
	label.text = "GENESIS"
	label.add_theme_font_override("font",face)
	label.add_theme_font_size_override("font_size",px)


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	for line: Label in [word,subtitle]:
		add_child(line)
		line.mouse_filter = MOUSE_FILTER_IGNORE
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		line.add_theme_color_override("font_color",Color("fff3d9"))
		line.add_theme_color_override("font_shadow_color",Color("101412b0"))
		line.add_theme_constant_override("shadow_outline_size",3)
	typeset(word,131,34)
	ink.shader = preload("res://awakening/Inscription.gdshader")
	ink.set_shader_parameter("mineral",preload("res://awakening/mineral.png"))
	word.material = ink
	typeset(subtitle,26,3)
	subtitle.text = "WHAT REMAINS OF HUMANITY IS IN YOUR HANDS."
	var rng := RandomNumberGenerator.new()
	rng.seed = 47
	for i: int in 174:
		dust.append(Vector2(rng.randf_range(-400,390),rng.randf_range(-104,-22)))
	pose(0)


func pose(t: float) -> void:
	time = t
	visible = t > 0 and t < 10
	if not visible:
		return
	word.size = Vector2(size.x,200)
	word.position.y = size.y*.5-151
	subtitle.size = Vector2(size.x,60)
	subtitle.position.y = size.y*.5+36
	ink.set_shader_parameter("span",824./size.x)
	ink.set_shader_parameter("reveal",smoothstep(.55,3.1,t))
	ink.set_shader_parameter("sweep",lerpf(-.3,1.34,smoothstep(1.58,4.68,t)))
	ink.set_shader_parameter("dissolve",smoothstep(7.64,9.83,t))
	subtitle.modulate.a = smoothstep(2.65,4.48,t)*(1-smoothstep(7.4,8.82,t))
	modulate.a = smoothstep(0,.44,t)*(1-smoothstep(9.2,10,t))
	queue_redraw()


func _draw() -> void:
	var mid: Vector2 = size*.5
	draw_set_transform(mid,0,Vector2(1,.42))
	for i: int in 48:
		draw_circle(Vector2.ZERO,780.-i*14.,Color(.01,.035,.03,.026*smoothstep(0,2,time)))
	draw_set_transform(mid)
	var length: float = 443*smoothstep(.05,1.78,time)*(1-smoothstep(8.2,9.62,time))
	draw_line(Vector2(-length,12),Vector2(length,12),Color("fbe8bcc0"),1.55,true)
	if SettingsManager.reduced_motion:
		return
	for i: int in dust.size():
		var p: Vector2 = dust[i]
		var age: float = time - (7.56 if i%2 else 1.45) - (p.x+400)*.0018 - fmod(i*.641,1.)
		if age > 0 and age < 1.55:
			p += Vector2(65+25*sin(i),-36+27*cos(i))*age
			draw_circle(p,.84+fmod(i*.74,1.6),Color(1,.85,.57,.76*sin(PI*age/1.55)))
