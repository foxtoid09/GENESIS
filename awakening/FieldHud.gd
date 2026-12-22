extends CanvasLayer

const THOUGHT := "It isn't a carving... it's a person. Frozen in stone."
const CLUE := "How did I break free? Look closely at the cave where I woke up."
const PAPER := Color("f1e7cd")
var root := Control.new()
var dot := Panel.new()
var stamina := Control.new()
var health := Control.new()
var book := Panel.new()
var thought: Label
var hint: Label
var receipt: Label
var action: Label
var hp_time: float = 0
var energy_time: float = 0
var notice_time: float = 0


func place(parent: Control, node: Control, anchor: Vector2, offset: Vector2, extent: Vector2) -> void:
	parent.add_child(node)
	node.anchor_left = anchor.x
	node.anchor_right = anchor.x
	node.anchor_top = anchor.y
	node.anchor_bottom = anchor.y
	node.position = parent.size*anchor + offset
	node.size = extent
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE


func label(parent: Control, text: String, size_px: int, anchor: Vector2, offset: Vector2, width: float, centered: bool = true) -> Label:
	var line := Label.new()
	line.text = text
	line.add_theme_font_override("font",preload("res://assets/fonts/IBMPlexSans.ttf"))
	line.add_theme_font_size_override("font_size",size_px)
	line.add_theme_color_override("font_color",PAPER)
	line.add_theme_color_override("font_shadow_color",Color(0,0,0,.86))
	line.add_theme_constant_override("shadow_outline_size",4)
	if parent==root:
		line.add_theme_constant_override("outline_size",4)
		line.add_theme_color_override("font_outline_color",Color("12170fe6"))
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT
	place(parent,line,anchor,offset,Vector2(width,42))
	return line


func strip(node: Control, y: float, color: Color) -> void:
	place(root,node,Vector2(0,1),Vector2(82,y),Vector2(246,6))
	var base := ColorRect.new()
	base.color = Color("191d19b8")
	place(node,base,Vector2.ZERO,Vector2(-2,-2),Vector2(250,10))
	var fill := ColorRect.new()
	fill.color = color
	place(node,fill,Vector2.ZERO,Vector2.ZERO,node.size)


func _ready() -> void:
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = PAPER
	style.set_corner_radius_all(5)
	style.shadow_size = 3
	style.shadow_color = Color(0,0,0,.55)
	dot.add_theme_stylebox_override("panel",style)
	place(root,dot,Vector2(.5,.5),Vector2(-4,-4),Vector2(8,8))
	strip(stamina,-75,Color("bec9a3"))
	strip(health,-96,Color("bc7965"))
	hint = label(root,"",32,Vector2(.5,1),Vector2(-450,-136),900)
	thought = label(root,THOUGHT,33,Vector2(.5,1),Vector2(-620,-150),1240)
	receipt = label(root,"",29,Vector2(0,1),Vector2(82,-171),600,false)
	action = label(root,"",26,Vector2(.5,.5),Vector2(-350,31),700)
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color("1c231fee")
	panel.border_color = Color("b39f76")
	panel.border_width_top = 3
	panel.border_width_bottom = 1
	panel.shadow_size = 25
	panel.shadow_color = Color(0,0,0,.38)
	book.add_theme_stylebox_override("panel",panel)
	place(root,book,Vector2(.5,.5),Vector2(-427,-254),Vector2(854,508))
	label(book,"F I E L D    J O U R N A L",22,Vector2.ZERO,Vector2(58,42),505,false).modulate = Color("d4bb87")
	label(book,"01    /    River bend",21,Vector2.ZERO,Vector2(576,42),224)
	label(book,"The figure under the roots",43,Vector2.ZERO,Vector2(58,117),754,false)
	label(book,THOUGHT,26,Vector2.ZERO,Vector2(58,198),754,false)
	label(book,CLUE.replace("? ","?\n"),29,Vector2.ZERO,Vector2(58,294),754,false).modulate = Color("d5dcb5")
	label(book,"J    Close",22,Vector2.ZERO,Vector2(58,422),250,false)
	reset()


func reset() -> void:
	book.hide()
	for elem: Control in [health,stamina,thought,hint,dot,receipt,action]:
		elem.modulate.a = 0
	notice_time = 0
	hp_time = 0
	energy_time = 0


func fade(node: Control, show_now: bool, dt: float, speed: float = 2.4) -> void:
	node.modulate.a = move_toward(node.modulate.a,1.0 if show_now else 0.0,dt*speed)


func tick(stats: PlayerStats, dt: float) -> void:
	hp_time -= dt
	energy_time -= dt
	notice_time -= dt
	if stats.health<stats.max_health:
		hp_time = 4
	if stats.stamina<stats.max_stamina:
		energy_time = 3
	stamina.get_child(1).size.x = stamina.size.x*stats.stamina/stats.max_stamina
	health.get_child(1).size.x = health.size.x*stats.health/stats.max_health
	fade(stamina,energy_time>0,dt,1.75)
	fade(health,hp_time>0,dt,1.75)
	fade(receipt,notice_time>0,dt)
