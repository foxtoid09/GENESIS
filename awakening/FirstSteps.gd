extends PlayerController

var hud := preload("res://awakening/FieldHud.gd").new()
var trail := preload("res://awakening/DiscoveryTrail.gd").new()
var active: bool = false
var explored: bool = false
var exhausted: bool = false
var journal_unlocked: bool = false
var elapsed_walk: float = 0
var move_hint: float = 0
var inspection: float = -1
var journal_hint: float = 0
var breath := AudioStreamPlayer.new()
var chord := AudioStreamPlayer.new()
var focus_delay: float = 0
var surface: String = ""
var tracks := {
	"stone":preload("res://awakening/step_stone.wav"),
	"grass":preload("res://awakening/step_grass.wav"),
	"water":preload("res://awakening/step_water.wav")
}


func _ready() -> void:
	add_to_group("player")
	add_child(hud)
	add_child(breath)
	add_child(chord)
	breath.stream = preload("res://awakening/breath.wav")
	breath.volume_db = -12
	chord.stream = preload("res://awakening/remembrance.wav")
	chord.volume_db = -10
	interaction_ray.add_exception(self)
	jump_cost = 19
	sprint_speed = 6.1
	stats.config.hunger_decay_per_sec = 0
	stats.config.hydration_decay_per_sec = 0
	stats.config.stamina_regen_delay = 1.1
	stats.config.stamina_regen_per_sec = 15
	stats.config.sprint_stamina_cost_per_sec = 18
	stats.damaged.connect(func(_amount: float,_source: String) -> void:
		hud.hp_time = 4
		if inventory.has_item("wild_berries"):
			hud.receipt.text = "B  ·  Eat wild berries"
			hud.notice_time = 3.4
		_damage_shake = .13
	)
	stats.died.connect(_respawn.call_deferred)
	get_parent().add_child.call_deferred(trail)
	trail.player = self
	trail.valley = get_node("../Valley")


func _respawn() -> void:
	stats.respawn()
	position = Vector3(0,trail.valley.ground(0,-2)+.1,-2)
	velocity = Vector3.ZERO
	_last_air_vy = 0


func suspend() -> void:
	active = false
	head.position = Vector3.ZERO
	head.rotation = Vector3.ZERO
	hud.hide()
	hud.reset()
	footstep_player.stop()
	chord.stop()
	breath.stop()
	trail.visible = false
	inspection = -1
	move_hint = 0
	journal_hint = 0
	_is_sprint_toggled = false
	_current_target = null
	_last_air_vy = 0


func begin_walk() -> void:
	_pitch = camera.rotation.x
	head.rotation.x = _pitch
	head.position.y = camera.position.y
	camera.rotation = Vector3.ZERO
	camera.position = Vector3.ZERO
	active = true
	trail.show()
	hud.show()
	_step_distance = 0
	interaction_ray.force_raycast_update()


func close_book() -> bool:
	if not hud.book.visible:
		return false
	hud.book.hide()
	return true


func _unhandled_input(event: InputEvent) -> void:
	if not active:
		return
	if event.is_action_pressed("journal") and journal_unlocked and (hud.book.visible or is_on_floor()):
		hud.book.visible = not hud.book.visible
		hud.hint.modulate.a = 0
		hud.action.modulate.a = 0
		hud.dot.modulate.a = 0
		hud.receipt.modulate.a = 0
		focus_delay = 0
		journal_hint = 0
		return
	if hud.book.visible or inspection>=0:
		return
	if event is InputEventMouseMotion or (explored and event.is_action_pressed("sprint")):
		super._unhandled_input(event)
	if not explored:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_B:
		if stats.health<stats.max_health and inventory.use_item_by_id("wild_berries",stats):
			hud.hp_time = 4
			hud.receipt.text = "Ate wild berries"
			hud.notice_time = 2
	if event.is_action_pressed("interact") or (event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT):
		interaction_ray.force_raycast_update()
		_update_interaction_ray()
		if _current_target:
			_current_target.trigger_interact(self)


func collect(id: String, target: Interactable) -> void:
	if not inventory.exchange({},{id:1}):
		return
	target.enabled = false
	target.collision_layer = 0
	target.get_parent().hide()
	hud.receipt.text = "+ "+("Flint Stone" if id=="flint" else ItemDatabase.get_item(id).display_name)
	if id=="wild_berries":
		hud.receipt.text += "     ·     B  Eat when hurt"
	hud.notice_time = 3.8
	hud.receipt.modulate.a = 0


func inspect() -> void:
	if not active or inspection>=0:
		return
	if journal_unlocked:
		hud.book.show()
		return
	inspection = 0
	sprinting = false
	_is_sprint_toggled = false
	move_hint = 0
	hud.notice_time = 0
	chord.play()


func _study(dt: float) -> void:
	inspection += dt
	var aim: Vector3 = trail.statue.global_position+Vector3.UP*1.32-camera.global_position
	var weight: float = 1-exp(-dt*3.1)
	rotation.y = lerp_angle(rotation.y,atan2(-aim.x,-aim.z),weight)
	_pitch = lerpf(_pitch,atan2(aim.y,Vector2(aim.x,aim.z).length()),weight)
	head.rotation.x = _pitch
	var focus: float = smoothstep(0,1.7,inspection)*(1-smoothstep(4.6,6,inspection))
	camera.fov = 65-focus*(4 if SettingsManager.reduced_motion else 12)
	velocity.x = move_toward(velocity.x,0,dt*23)
	velocity.z = move_toward(velocity.z,0,dt*23)
	velocity.y -= gravity*dt
	move_and_slide()
	if inspection>=6:
		inspection = -1
		journal_unlocked = true
		journal_hint = 5.5


func _play_footstep() -> void:
	var stream: bool = absf(position.x)<63 and absf(position.z+33)<13 and position.y<.04
	surface = "water" if stream else ("stone" if position.z> -5.6 and absf(position.x)<6 else "grass")
	footstep_player.stream = tracks[surface]
	footstep_player.pitch_scale = randf_range(.87,1.09)
	footstep_player.volume_db = -10 if sprinting else -14
	footstep_player.play()


func _physics_process(dt: float) -> void:
	if not active:
		return
	trail.react(dt)
	if hud.book.visible:
		return
	if position.y< -80:
		_respawn()
	if inspection>=0:
		_study(dt)
	else:
		var before: Vector3 = position
		mobility_enabled = explored and not exhausted
		walk_speed = 3.15 if explored else 1.84
		_handle_movement(dt)
		if position.distance_to(before)>.005 and is_on_floor():
			elapsed_walk += dt
		if not explored and position.z< -7 and (position.z<= -16 or elapsed_walk>=16):
			explored = true
			move_hint = 5
		if sprinting or (not is_on_floor() and velocity.y>0):
			move_hint = minf(move_hint,.95)
		var old: Interactable = _current_target
		if explored:
			interaction_ray.force_raycast_update()
			_update_interaction_ray()
		focus_delay = focus_delay+dt if _current_target and _current_target==old else 0
	stats.tick(dt,sprinting and inspection<0,false)
	if stats.stamina<=4 and not exhausted:
		stats.consume_stamina(stats.stamina)
		exhausted = true
		_is_sprint_toggled = false
		breath.play()
	elif stats.stamina>=24:
		exhausted = false
	move_hint -= dt
	journal_hint -= dt
	hud.tick(stats,dt)
	var focus: bool = _current_target!=null and inspection<0 and journal_hint<=0
	hud.fade(hud.dot,focus,dt,7)
	if focus:
		hud.action.text = _current_target.prompt_text
	hud.fade(hud.action,focus and focus_delay>.56 and move_hint<=0 and hud.notice_time<=0,dt,4)
	hud.fade(hud.thought,inspection>.86 and inspection<5.24,dt,1.55)
	hud.hint.text = "J  —  Field Journal" if journal_hint>0 else "Shift to sprint  ·  Space to jump"
	hud.fade(hud.hint,(move_hint>0 and hud.notice_time<=0) or journal_hint>0,dt,1.8)
