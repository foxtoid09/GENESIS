extends Node3D

const DURATION := 58.0
const BUS := "AwakeningNature"
@onready var body: CharacterBody3D = $Body
@onready var eyes: Camera3D = $Body/Eyes
@onready var valley: Node3D = $Valley
var shell := preload("res://awakening/Shell.gd").new()
var right := preload("res://awakening/Hands.gd").new()
var left := preload("res://awakening/Hands.gd").new()
var black := ColorRect.new()
var low := AudioEffectLowPassFilter.new()
var title := VBoxContainer.new()
var elapsed: float = 0
var world_time: float = 0
var playing: bool = true
var sounds: Array[AudioStreamPlayer] = []
var cues: Array[float] = [7.64,10.7,13.2,15.85,17.66,43.28]
var qa: bool = false
var captures: Array[float] = [4.,10.,13.,16.4,17.5,17.82,17.95,20.,26.,30.,37.,38.65,39.98,43.3,44.95,52.,58.4]


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	body.position.y = valley.ground(0,0)+.04
	var shape := CapsuleShape3D.new()
	shape.radius = .31
	shape.height = 1.82
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = .91
	body.add_child(col)
	body.floor_snap_length = .45
	var stream := TerrainStream.new()
	stream.player = body
	stream.terrain = valley.earth
	add_child(stream)
	var bounce := OmniLight3D.new()
	bounce.light_color = Color("ffe5bc")
	bounce.light_energy = .68
	bounce.omni_range = .85
	bounce.position = Vector3(-.06,.195,-.13)
	bounce.name = "Bounce"
	eyes.add_child(bounce)
	eyes.add_child(right)
	eyes.add_child(left)
	var layer := CanvasLayer.new()
	add_child(layer)
	eyes.add_child(shell)
	layer.add_child(black)
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	black.color = Color.BLACK
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(title)
	title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title.alignment = BoxContainer.ALIGNMENT_CENTER
	for text: String in ["G E N E S I S","What remains of humanity is in your hands."]:
		var label := Label.new()
		title.add_child(label)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.text = text
		label.add_theme_font_override("font",preload("res://assets/fonts/IBMPlexSans.ttf"))
		label.add_theme_font_size_override("font_size",105 if text.begins_with("G") else 31)
		label.add_theme_color_override("font_shadow_color",Color(0,0,0,.87))
		label.add_theme_constant_override("shadow_outline_size",8)
		label.add_theme_constant_override("outline_size",3)
		label.add_theme_color_override("font_outline_color",Color(0,0,0,.65))
	AudioServer.add_bus()
	var idx: int = AudioServer.bus_count-1
	AudioServer.set_bus_name(idx,BUS)
	AudioServer.add_bus_effect(idx,low)
	for clip: String in ["river","leaves","calls","snap","shatter","breath"]:
		var s := AudioStreamPlayer.new()
		s.stream = load("res://awakening/"+clip+".wav")
		add_child(s)
		sounds.append(s)
		s.volume_db = [-14,-17,-13,-7,-1,-5][sounds.size()-1]
		if sounds.size()<=3:
			s.bus = BUS
			s.finished.connect(s.play)
	qa = "--opening-qa" in OS.get_cmdline_user_args()
	replay()


func replay() -> void:
	body.position = Vector3(0,valley.ground(0,0)+.035,0)
	body.rotation = Vector3.ZERO
	body.velocity = Vector3.ZERO
	playing = true
	elapsed = 0
	world_time = 0
	for s: AudioStreamPlayer in sounds:
		s.stop()
	for i: int in 3:
		sounds[i].play()
	_pose(0)


func _exit_tree() -> void:
	var idx: int = AudioServer.get_bus_index(BUS)
	if idx>0:
		AudioServer.remove_bus(idx)


func _pose(t: float) -> void:
	shell.show_time(t)
	black.color.a = 1-smoothstep(8,8.32,t)
	low.cutoff_hz = 460+19540*pow(smoothstep(8,19,t),3)
	var flash: float = 1-smoothstep(18.05,22.6,t)
	valley.env.tonemap_exposure = 1+flash*(1.24*smoothstep(8,14,t)+4.76*smoothstep(17.62,17.94,t))
	valley.env.glow_intensity = .34+flash*1.23
	var sway: float = smoothstep(19,24,t)*(1-smoothstep(30,34,t))
	var shake: float = .006*exp(-absf(t-15.91)*8)+.016*exp(-absf(t-17.84)*5)+.002*smoothstep(8,14,t)*(1-smoothstep(17,18,t))
	if SettingsManager.reduced_motion:
		shake = 0
		sway = 0
	var first: float = smoothstep(20.4,22.55,t)
	var second: float = smoothstep(23.1,25.52,t)
	var steps: float = first+second
	var motion: float = 0 if SettingsManager.reduced_motion else 1
	var advance: float = -steps*.72*motion
	var weight: float = sin(first*PI)-sin(second*PI)
	var drift: float = motion*(weight*.087+.024*sin(t*1.34)*sway)
	body.position = Vector3(drift,valley.ground(drift,advance)+.035,advance)
	var lift: float = smoothstep(18.12,26.9,t)
	var settle: float = smoothstep(28.4,35.5,t)
	var pitch: float = -.209+.321*lift-.207*settle
	eyes.fov = 61+9*lift-5*settle
	eyes.rotation = Vector3(pitch+.032*sway*cos(t*.49)-.116*smoothstep(33,37,t)*(1-smoothstep(45,48,t))+shake*sin(t*76),sway*.103*sin(t*.38)+shake*cos(86*t),shake*sin(49*t)+motion*weight*.014)
	eyes.position.y = 1.65+.03*smoothstep(43,44.5,t)*(1-smoothstep(44.7,47,t))+.057*absf(weight)*motion
	eyes.get_node("Bounce").visible = t>33 and t<48
	right.pose(t,1)
	left.pose(t,-1)
	title.modulate.a = smoothstep(48,50.7,t)*(1-smoothstep(55,57.97,t))


func finish() -> void:
	playing = false
	elapsed = DURATION
	for i: int in range(3,6):
		sounds[i].stop()
	_pose(DURATION)


func _process(dt: float) -> void:
	if qa and OS.has_feature("editor") and "--sample" in OS.get_cmdline_user_args() and not captures.is_empty():
		dt = captures.front()-world_time
	world_time += dt
	valley.animate(world_time)
	if playing:
		var previous: float = elapsed
		elapsed += dt
		for i: int in cues.size():
			if previous<cues[i] and elapsed>=cues[i]:
				sounds[3+maxi(i-3,0)].play()
		_pose(elapsed)
		if elapsed>=DURATION:
			finish()
	if qa and not captures.is_empty() and world_time>=captures.front():
		var stamp: float = captures.pop_front()
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("user://qa%d.png"%roundi(stamp*10))
		print("Captured ",stamp)
		if captures.is_empty():
			assert(not playing and not shell.visible and title.modulate.a==0)
			var start: Vector3 = body.position
			Input.action_press("move_forward")
			await get_tree().create_timer(.65).timeout
			Input.action_release("move_forward")
			if body.position.z>=start.z-1:
				push_error("Movement failed")
			print("Walked ",start.z-body.position.z)
			replay()
			assert(playing and shell.visible)
			finish()
			assert(not playing and not right.visible)
			if absf(body.position.z-(-1.44 if not SettingsManager.reduced_motion else 0.)) > .02 or playing or right.visible:
				push_error("Replay reset failed")
			print("AWAKENING PASS")
			if "--sample" in OS.get_cmdline_user_args():
				get_tree().quit()
				return
			GameState.return_to_main_menu()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_F6:
			replay()
		elif playing and event.keycode in [KEY_SPACE,KEY_ESCAPE]:
			finish()
		elif event.keycode==KEY_ESCAPE:
			GameState.return_to_main_menu()
	if event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if not playing and event is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		body.rotate_y(-event.relative.x*.002)
		eyes.rotation.x = clampf(eyes.rotation.x-event.relative.y*.002,-1.5,1.5)


func _physics_process(dt: float) -> void:
	if playing:
		return
	var input: Vector2 = Input.get_vector("move_left","move_right","move_forward","move_back")
	var v: Vector3 = body.basis*Vector3(input.x,0,input.y)*(6.2 if Input.is_action_pressed("sprint") else 3.6)
	body.velocity.x = v.x
	body.velocity.z = v.z
	body.velocity.y -= 14*dt
	if body.is_on_floor() and Input.is_action_just_pressed("jump"):
		body.velocity.y = 5.3
	body.move_and_slide()
	if body.position.y < -80:
		body.position = Vector3(0,valley.ground(0,0)+.15,0)
		body.velocity = Vector3.ZERO
