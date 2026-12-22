extends Node
const Walker := preload("res://awakening/FirstSteps.gd")
var player: Walker
var game: Node3D


func _ready() -> void:
	call_deferred("_run")


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(id: String) -> void:
	if DisplayServer.get_name() == "headless":
		await get_tree().process_frame
		print("SHOT ",id," ",player.position)
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://steps_"+id+".png")
	print("SHOT ",id," ",player.position)


func _aim(at: Vector3, from: Vector3) -> void:
	player.position = player.trail._floor(from.x,from.z)+Vector3.UP*.065
	player.velocity = Vector3.ZERO
	var v: Vector3 = at-player.camera.global_position
	player.rotation.y = atan2(-v.x,-v.z)
	player._pitch = atan2(v.y,Vector2(v.x,v.z).length())
	player.head.rotation.x = player._pitch
	await _wait(.92)


func _press(code: Key) -> void:
	var key := InputEventKey.new()
	key.keycode = code
	key.physical_keycode = code
	key.pressed = true
	Input.parse_input_event(key)
	await get_tree().process_frame
	var release: InputEventKey = key.duplicate()
	release.pressed = false
	Input.parse_input_event(release)
	await get_tree().process_frame


func _run() -> void:
	GenesisSave.set_profile("qa_test")
	GenesisSave.clear_qa_saves()
	if "--no-focus" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	game = preload("res://awakening/Awakening.tscn").instantiate()
	get_tree().root.add_child(game)
	player = game.get_node("Body")
	await _wait(.35)
	assert(not player.active)
	await _press(KEY_SPACE)
	await _wait(.7)
	await _shot("start")
	assert(player.active and not player.explored and player.hud.stamina.modulate.a==0 and player.hud.health.modulate.a==0 and player.hud.dot.modulate.a==0)
	await _press(KEY_J)
	assert(not player.is_ui_open())
	# Even a direct look at a nearby pickup must leave the first walk clear.
	var first: Interactable = player.trail.pickups[0]
	var start_pose: Transform3D = player.transform
	var pitch: float = player._pitch
	await _aim(first.global_position, first.global_position + Vector3.BACK * 1.2)
	await _press(KEY_E)
	assert(first.enabled and player.hud.dot.modulate.a == 0 and player._current_target == null)
	player.transform = start_pose
	player._pitch = pitch
	player.head.rotation.x = pitch
	Input.action_press("move_forward")
	Input.action_press("sprint")
	await _press(KEY_SPACE)
	await _wait(1.38)
	assert(player.velocity.y<=.1 and player.stats.stamina==100 and absf(player.velocity.z)<2)
	Input.action_release("sprint")
	print("STONE ",player.surface)
	await _wait(7.1)
	Input.action_release("move_forward")
	await _wait(.42)
	await _shot("unlock")
	print("EXPLORED ",player.explored," ",player.surface)
	assert(player.explored)
	await _press(KEY_SPACE)
	await _wait(.24)
	assert(player.stats.stamina<85)
	await _shot("stamina")
	await _wait(.75)
	player.stats.stamina = 9
	Input.action_press("move_forward")
	Input.action_press("sprint")
	await _wait(.52)
	assert(player.exhausted)
	Input.action_release("move_forward")
	Input.action_release("sprint")
	await _press(KEY_SPACE)
	assert(player.velocity.y<=0)
	await _wait(3.2)
	assert(not player.exhausted and player.stats.stamina>=24)
	var herd: Dictionary = player.trail.herd[2]
	var origin: Vector3 = herd.node.position
	await _aim(origin+Vector3.UP,origin+Vector3(0,0,3.5))
	print("Alert ",herd.state," timer ",herd.timer)
	assert(herd.state==1)
	await _shot("alert")
	await _wait(1.42)
	assert(herd.state==2 and origin.distance_to(herd.node.position)>1)
	await _shot("retreat")
	await get_tree().physics_frame
	for frame: int in 30:
		var start: Vector3 = herd.node.position
		var heading: float = herd.node.rotation.y
		await get_tree().physics_frame
		var motion: Vector3 = herd.node.position - start
		var yaw: float = herd.node.rotation.y
		assert(absf(angle_difference(heading,yaw)) <= 2.66 / Engine.physics_ticks_per_second)
		assert(absf(motion.x*cos(yaw) - motion.z*sin(yaw)) < .001)
		assert(is_equal_approx(herd.anim.speed_scale, motion.length() * Engine.physics_ticks_per_second / 1.86))
	for i: int in 4:
		var area: Interactable = player.trail.pickups[i]
		var p: Vector3 = area.global_position
		await _aim(p,p+Vector3(0,0,1.35))
		await _shot("pickup"+str(i))
		assert(player._current_target==area and player.hud.dot.modulate.a>.9)
		await _press(KEY_E)
		await _wait(.6)
		assert(not area.enabled)
	assert(player.inventory.has_item("flint") and player.inventory.has_item("dry_stick") and player.inventory.has_item("wild_berries") and player.inventory.has_item("vine"))
	await _shot("collected")
	player.position.y += 6.0
	await _wait(1.75)
	assert(player.stats.health<100 and player.hud.health.modulate.a>0)
	await _shot("damage")
	await _press(KEY_B)
	assert(not player.inventory.has_item("wild_berries") and player.stats.health==100)
	await _wait(.45)
	await _shot("healed")
	player.position = Vector3(1,0,-31)
	Input.action_press("move_forward")
	await _wait(1.2)
	Input.action_release("move_forward")
	print("WATER ",player.surface)
	assert(player.surface=="water")
	var statue: Node3D = player.trail.statue
	var face: Vector3 = statue.global_position+Vector3.UP*1.14
	await _aim(face,statue.global_position+statue.basis.z*4.8)
	await _shot("bend")
	await _aim(face,statue.global_position+statue.basis.z*2.05)
	await _shot("inspect")
	assert(player._current_target!=null)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	Input.parse_input_event(click)
	await get_tree().process_frame
	var release: InputEventMouseButton = click.duplicate()
	release.pressed = false
	Input.parse_input_event(release)
	await _wait(2.35)
	await _shot("thought")
	assert(not player.statue_inspected)
	await _wait(4.62)
	await _shot("hint")
	assert(player.hud.health.modulate.a==0 and player.hud.stamina.modulate.a==0)
	assert(player.statue_inspected)
	await _press(KEY_H)
	await _wait(.4)
	assert(player.hud.memory.text.contains("cave") and not player.is_ui_open())
	await _shot("remember")
	print("FIRST STEPS PASS")
	get_tree().quit()
