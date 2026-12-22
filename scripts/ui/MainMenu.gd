extends Control
const Motion := preload("res://awakening/MenuMotion.gd")
const FONT := preload("res://assets/fonts/IBMPlexSans.ttf")
var valley := preload("res://awakening/Valley.gd").new()
var eye := Camera3D.new()
var slots := preload("res://awakening/AwakeningPauseMenu.gd").new()
var buttons: Dictionary = {}
var elapsed: float = 0.0
var leaving: bool = false
var loops: Array[AudioStreamPlayer] = []


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if "--no-focus" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	add_child(valley)
	add_child(eye)
	eye.current = true
	eye.fov = 58
	_process(0)
	valley.update_lod(eye.position)
	valley.update_atmosphere(0,.32)
	var shade := ShaderMaterial.new()
	shade.shader = preload("res://awakening/TitleShade.gdshader")
	$Shade.material = shade
	$Foreground/TitleLogo.add_theme_font_override("font",FONT)
	$Foreground/TitleLogo.add_theme_font_size_override("font_size",98)
	$Foreground/TitleLogo.add_theme_color_override("font_shadow_color",Color("0c1411af"))
	$Foreground/TitleLogo.add_theme_constant_override("shadow_outline_size",4)
	$Foreground/TitleLogo.add_theme_color_override("font_color",Color("fff5d9"))
	$Foreground.draw.connect(_ornament)
	var latest: String = GenesisSave.get_latest_slot()
	if not latest.is_empty():
		_button("Continue",_start.bind(latest))
	_button("New Awakening",_start.bind(""))
	_button("Load Game",_load)
	_button("Settings",_settings)
	_button("Quit",_quit)
	$Foreground/NavStack.get_child(0).grab_focus()
	add_child(slots)
	slots.title_mode = true
	slots.resumed.connect(_return)
	slots.load_slot_selected.connect(_start)
	$SettingsMenu.closed.connect(_return)
	for id: String in ["river","leaves","calls"]:
		var p := AudioStreamPlayer.new()
		p.bus = "Ambient"
		p.stream = load("res://awakening/" + id + ".wav")
		p.volume_db = -21 if id != "calls" else -17
		p.finished.connect(p.play)
		add_child(p)
		loops.append(p)
		p.play()
	Motion.fade($FadeCurtain,false,.75)
	if "--opening-qa" in OS.get_cmdline_user_args():
		await get_tree().create_timer(1.6).timeout
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("user://opening_menu.png")
		if get_tree().has_meta("opening_started"):
			print("MENU RETURN PASS")
			get_tree().quit()
		else:
			get_tree().set_meta("opening_started",true)
			buttons["New Awakening"].pressed.emit()


func _ornament() -> void:
	var ink := Color("d2b882")
	var paper: Control = $Foreground
	paper.draw_line(Vector2(4,181),Vector2(495,181),Color("d2b88285"),1.5,true)
	for x: float in [4.,20.,36.]:
		paper.draw_colored_polygon(PackedVector2Array([Vector2(x,181),Vector2(x+5,175),Vector2(x+10,181),Vector2(x+5,187)]),ink)


func _button(caption: String, action: Callable) -> void:
	var b := Button.new()
	b.text = caption
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size.y = 64
	b.add_theme_font_override("font",FONT)
	b.add_theme_font_size_override("font_size",33)
	for state: String in ["normal","hover","pressed","focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color.TRANSPARENT if state == "normal" else Color("f2dfaf12")
		box.content_margin_left = 28
		box.border_width_left = 3
		box.border_color = Color("dfc78a") if state != "normal" else Color("ffffff18")
		b.add_theme_stylebox_override(state,box)
		b.add_theme_color_override("font_color" if state == "normal" else "font_"+state+"_color",Color("ebe7d7") if state == "normal" else Color("ffe4a9"))
	$Foreground/NavStack.add_child(b)
	Motion.wire(b)
	b.pressed.connect(action)
	buttons[caption] = b


func _process(dt: float) -> void:
	elapsed += dt
	var phase: float = 0.0 if SettingsManager.reduced_motion else elapsed * .085
	eye.position = Vector3(-.35 + .68*sin(phase),9.0+.12*sin(phase*1.4),-3.7+.34*cos(phase))
	eye.rotation = Vector3(.04+.012*sin(phase),.17+.024*cos(phase),0)
	valley.animate(24.0+elapsed,eye.position)


func _settings() -> void:
	Motion.fade($Foreground,false)
	$SettingsMenu.open()


func _load() -> void:
	Motion.fade($Foreground,false)
	slots.open_menu()
	slots._open_slots("load")


func _return() -> void:
	if slots.visible:
		slots.close_menu()
	Motion.fade($Foreground,true)
	$Foreground/NavStack.get_child(0).grab_focus()


func _input(event: InputEvent) -> void:
	if not leaving and $SettingsMenu.visible and event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		$SettingsMenu.close()


func _quit() -> void:
	if leaving:
		return
	await _depart()
	get_tree().quit()


func _depart() -> void:
	leaving = true
	if slots.visible:
		slots.close_menu()
	$FadeCurtain.modulate.a = 0
	for p: AudioStreamPlayer in loops:
		create_tween().tween_property(p,"volume_db",-65,.6)
	await Motion.fade($FadeCurtain,true,.62).finished


func _start(slot: String) -> void:
	if leaving:
		return
	await _depart()
	GameState.start_new_game(slot)
