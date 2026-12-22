extends Node3D
## Valley-specific interactions and progression. The trail owns landmark lifetime.
const Survivor := preload("res://awakening/Survivor.gd")
const Rack := preload("res://awakening/TimberRack.gd")
const CROSSING := -10.6
var trail: Node
var player: Node
var actors: Dictionary = {}
var seen: Array[String] = []
var selected: String = ""
var inspecting: String = "mira"
var resin := Node3D.new()
var resin_target: Interactable
var harvested: bool = false
var chilled: bool = false
var dialogue: DialogueUI
var revival: float = -1.0
var haven_founded: bool = false
var camp := Vector3.ZERO
var path: Array[Vector3] = []
var gathering: float = 0.0
var racks: Array[Rack] = []
var title_time: float = 0
var audio := AudioStreamPlayer.new()
var wind := AudioStreamPlayer.new()
var start_fov: float = 65.0
var light := OmniLight3D.new()
var stream: CPUParticles3D
var talk: Interactable
var greeting: float = 0
var routine: float = 0
const Motion := preload("res://awakening/MenuMotion.gd")


func setup(owner_trail: Node) -> void:
	trail = owner_trail
	player = trail.player
	process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(audio)
	audio.bus = "SFX"
	add_child(wind)
	wind.bus = "SFX"
	wind.stream = preload("res://awakening/chill.wav")
	wind.volume_db = -13
	dialogue = preload("res://scenes/ui/DialogueUI.tscn").instantiate()
	player.hud.root.add_child(dialogue)
	dialogue.closed.connect(_found)
	talk = trail._area(self,1.75,.47,"E — Talk")
	talk.enabled = false
	talk.collision_layer = 0
	talk.interacted.connect(_check_in)
	_landmarks()
	for id: String in ["mira","kael"]:
		var actor := Survivor.new()
		actors[id] = actor
		add_child(actor)
		actor.setup(id, trail.statue if id == "mira" else $TrunkEnd, trail)
		actor.target.interacted.connect(func(_body: Node3D) -> void: interact(id))
	add_child(light)
	light.visible = false
	light.light_color = Color("ffd29b")
	light.omni_range = 3.6
	light.light_volumetric_fog_energy = 0
	stream = CPUParticles3D.new()
	add_child(stream)
	stream.emitting = false
	stream.amount = 90
	stream.lifetime = .42
	stream.gravity = Vector3.DOWN*5.0
	stream.spread = 4
	stream.direction = Vector3.DOWN
	stream.initial_velocity_min = .72
	stream.initial_velocity_max = .9
	var bead := SphereMesh.new()
	bead.radial_segments = 5
	bead.rings = 3
	bead.radius = .013
	bead.height = .044
	var honey := StandardMaterial3D.new()
	honey.albedo_color = Color("db913a")
	honey.roughness = .2
	bead.material = honey
	stream.mesh = bead
	stream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _landmarks() -> void:
	var base := Node3D.new()
	base.name = "TrunkEnd"
	add_child(base)
	base.position = trail._floor(CROSSING+1.65,-42.5)
	base.rotation.y = -.46
	var log_node: Node3D = preload("res://assets/models/fallen_log.glb").instantiate()
	add_child(log_node)
	log_node.position = Vector3(CROSSING,-.31,-30)
	log_node.scale = Vector3(5.2,2.1,2.4)
	log_node.rotation.y = PI/2
	# Level the long axis of the weathered trunk for a walkable crossing.
	log_node.get_child(0).rotation = Vector3(0,0,-PI/2)
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var deck := BoxShape3D.new()
	deck.size = Vector3(1.03,.88,23.6)
	col.shape = deck
	body.position = Vector3(CROSSING,.23,-30)
	body.add_child(col)
	add_child(body)
	var oak: Node3D = preload("res://assets/models/tree_oak_ancient.glb").instantiate()
	add_child(oak)
	oak.position = trail._floor(12,-52)
	oak.scale = Vector3.ONE*2.45
	var roots: Node3D = preload("res://assets/models/exposed_roots.glb").instantiate()
	add_child(roots)
	roots.position = oak.position
	roots.scale = Vector3(1.85,1.72,1.85)
	trail._solid(self,oak.position + Vector3.UP*1.7,.73,3.6)
	add_child(resin)
	resin.position = oak.position + Vector3(0,.55,.96)
	var amber := StandardMaterial3D.new()
	amber.albedo_color = Color("d27813")
	amber.roughness = .21
	amber.emission_enabled = true
	amber.emission = Color("ff8209")
	amber.emission_energy_multiplier = .42
	for i: int in 7:
		var mesh: Mesh = trail.valley.stones[i%3]
		var drop: MeshInstance3D = trail.valley.item(resin,mesh,Vector3.ZERO,amber,false)
		drop.scale = Vector3(.13,.19+.16*absf(cos(i)),.15)/mesh.get_aabb().size
		drop.position = Vector3(.13*sin(i*3.8),i*.085,.04*cos(i)) - drop.basis*mesh.get_aabb().get_center()
		drop.visibility_range_end = 22
	resin_target = trail._area(resin,.74,.44,"E  ·  Cut Ancient Resin")
	resin_target.interacted.connect(_harvest)
	# Additional bank forage stays at the end of the persistent pickup order.
	for x: float in [-10, -2, 6, 13]:
		trail._pickup(Vector3(x,2,-16.8),"wild_berries")


func _harvest(_body: Node3D) -> void:
	if harvested or busy():
		return
	if not player.tool_rig.is_equipped():
		player.hud.remember("I'll need a stone hatchet to cut this resin.")
		return
	if player.inventory.exchange({}, {"ancient_resin":1}):
		player.tool_rig.try_swing()
		_set_harvested(true)
		sound(preload("res://awakening/chop.wav"))
		receipt("+ Ancient Resin")
		autosave()


func _set_harvested(taken: bool) -> void:
	harvested = taken
	resin.visible = not taken
	resin_target.enabled = not taken
	resin_target.collision_layer = 0 if taken else 2


func autosave() -> void:
	GenesisSave.save_game(player.get_parent(), "autosave")


func receipt(message: String) -> void:
	player.hud.receipt.text = message
	player.hud.notice_time = 3.0
	player.hud.receipt.modulate.a = 0


func sound(clip: AudioStream, volume: float = -8) -> void:
	audio.stream = clip
	audio.volume_db = volume
	audio.play()


func busy() -> bool:
	return revival >= 0 or (dialogue != null and dialogue.visible)


func near_fire() -> bool:
	for fire: Node3D in player.campfires:
		if fire.is_player_warm(player.position):
			return true
	return false


func cold_tick(dt: float) -> void:
	var exposed: bool = player.clock.night() and not player._is_resting and not near_fire()
	if exposed:
		for sh: Node3D in player.shelters:
			if player.position.distance_squared_to(sh.position) < 10.24:
				exposed = false
	if exposed and not chilled:
		wind.play()
	if not exposed and chilled:
		wind.stop()
	chilled = exposed
	player.stats.recovery_scale = .38 if chilled else 1.0
	player.hud.chill.visible = chilled
	player.hud.chill.modulate.a = minf(player.hud.chill.modulate.a+dt*.64,1.0) if chilled else 0.0
	if chilled and not player.narrator.is_speaking() and player.inspection < 0:
		player.narrator.play_line("cold", player.hud)


func stage() -> String:
	if selected != "":
		return ""
	if player.inventory.has_item("revival_poultice"):
		return "choice"
	if player.inventory.has_item("mineral_brine"):
		return "heat" if harvested else "resin"
	if player.cave_clue_inspected and player.first_tool_crafted and not player.inventory.has_item("wood_vessel"):
		return "brine"
	return ""


func thought() -> String:
	if chilled:
		return "I need to get close to fire or shelter."
	if haven_founded:
		return "Mira is gathering food near camp." if selected == "mira" else "Kael can help me build a timber rack."
	if stage() == "choice":
		for id: String in actors:
			if actors[id].position.distance_to(player.position) < 4.0:
				return "One dose. Wake the forager?" if id == "mira" else "One dose. Wake the carpenter?"
		return "One dose. The forager by the roots, or the carpenter across the fallen oak?"
	if stage() == "heat":
		return "Heat the brine and resin beside a lit campfire."
	if stage() == "resin":
		return "Take a hatchet to the golden roots across the river, right of the falls."
	if player.inventory.has_item("wood_vessel"):
		return "Catch the cave drip in my vessel."
	if stage() == "brine" and (player.statue_inspected or harvested):
		return "Carve a vessel from one log with a flint."
	if player.statue_inspected and not player.cave_clue_inspected:
		return ("A forager's pouch." if inspecting == "mira" else "A carpenter's tool.") + " I should check the cave where I woke up."
	return ""


func refresh_targets() -> void:
	var dose: bool = player.inventory.has_item("revival_poultice") and selected == ""
	for id: String in actors:
		var actor: Survivor = actors[id]
		actor.target.prompt_text = "E — Apply Revival Poultice" if dose else "E  ·  Inspect"
	trail.cave_clue_target.prompt_text = "E  ·  Collect Mineral Brine" if player.inventory.has_item("wood_vessel") else "E  ·  Inspect Mineral Drip"


func interact(id: String) -> void:
	if busy() or player.inspection >= 0:
		return
	if selected == "" and player.inventory.remove_item("revival_poultice",1):
		selected = id
		player.score.cue("return")
		revival = 0.0
		start_fov = player.camera.fov
		player.velocity = Vector3.ZERO
		player.sprinting = false
		player.tool_rig.hide()
		player.hud.reset()
		player.narrator.silence()
		actors[id].target.enabled = false
		light.show()
		sound(preload("res://awakening/pour.wav"))
	else:
		player.inspect(id)


func inspect_alternate(target: Interactable) -> void:
	for id: String in actors:
		if actors[id].target == target:
			player.inspect(id)
	for rack: Rack in racks:
		if rack.target == target:
			rack.transfer(true)


func tick(dt: float) -> void:
	if revival >= 0:
		_revive(dt)
		return
	cold_tick(dt)
	refresh_targets()
	title_time -= dt
	player.hud.fade(player.hud.founded,title_time > 0,dt,1.2)
	if not haven_founded:
		return
	if not path.is_empty():
		_travel(dt)
	else:
		var actor: Survivor = actors[selected]
		_camp_life(actor,dt)
	if path.is_empty() and selected == "mira":
		gathering += dt
		if gathering >= 75.0 and player.position.distance_squared_to(camp) <= 100 and player.inventory.exchange({},{"wild_berries":2}):
			gathering = 0
			receipt("Mira gathered berries   +2")


func _check_in(_who: Node3D) -> void:
	if not talk.enabled or greeting > 0:
		return
	greeting = 4.0
	player.hud.remember("Mira   ·   I saved you some berries. Come sit with me." if selected == "mira" else "Kael   ·   Glad you're back. It's good to hear footsteps again.")


func _camp_life(actor: Survivor, dt: float) -> void:
	if not talk.enabled:
		talk.position = camp + Vector3.UP * .875
		talk.enabled = true
		talk.collision_layer = 2
	routine += dt
	greeting = maxf(0,greeting-dt)
	var hearth: Node3D = null
	if player.dusk_progress > .36:
		for fire: Node3D in player.campfires:
			if fire.is_lit and fire.position.distance_squared_to(camp) < 12:
				hearth = fire
				break
	var facing := Vector3(sin(routine*.21)*.44,0, -1 if camp.z > -33 else 1)
	if hearth:
		facing = hearth.position - camp
	var nearby: Vector3 = player.position - camp
	var attentive: bool = nearby.length_squared() < 10 or greeting > 0
	var yaw: float = atan2(nearby.x,nearby.z) if attentive else atan2(facing.x,facing.z)
	actor.rotation.y = lerp_angle(actor.rotation.y,yaw,1-exp(-dt*(2.5 if attentive else .85)))
	actor.camp_pose(dt,routine,hearth != null,attentive,player.camera.global_position,greeting > 1)


func _revive(dt: float) -> void:
	var actor: Survivor = actors[selected]
	var prev: float = revival
	revival += dt
	var t: float = revival
	var offset: Vector3 = player.position - actor.position
	var yaw: float = atan2(offset.x,offset.z)
	actor.pose(t,yaw)
	var eye: Vector3 = player.camera.global_position
	var height: float = 1.13 if actor.mira else 1.44
	height = lerpf(height,1.03,smoothstep(7.2,8.4,t))
	height = lerpf(height,1.31,smoothstep(12,15,t))
	var aim: Vector3 = actor.position + Vector3.UP*height - eye
	var blend: float = 1-exp(-dt*4)
	player.rotation.y = lerp_angle(player.rotation.y,atan2(-aim.x,-aim.z),blend)
	player._pitch = lerpf(player._pitch,atan2(aim.y,Vector2(aim.x,aim.z).length()),blend)
	player.head.rotation.x = player._pitch
	var zoom: float = smoothstep(0,2.2,t)
	var portrait: float = smoothstep(14.3,18.2,t)
	if portrait > 0:
		player.hud.portrait.show()
		player.hud.portrait.modulate.a = portrait
	# Ease away from a close inspection so the standing face stays in frame.
	player.camera.position.z = maxf(0.0,1.52 - Vector2(offset.x,offset.z).length()) * zoom
	player.camera.fov = lerpf(start_fov, lerpf(50,38,portrait) if not SettingsManager.reduced_motion else 62.0,zoom)
	light.position = actor.position + Vector3.UP*2.04 + offset.normalized()*1.45
	light.light_energy = .19 + sin(smoothstep(0,9,t)*PI)*.27
	stream.position = actor.position + Vector3.UP*(height+.38) + offset.normalized()*.15
	stream.emitting = t < 2.55
	if prev < 2.6 and t >= 2.6:
		sound(preload("res://awakening/fracture.wav"))
	if prev < 6 and t >= 6:
		sound(preload("res://awakening/scree.wav"),-13)
	if prev < 9 and t >= 9:
		sound(preload("res://awakening/gasp.wav"),-5)
	if prev < 15 and t >= 15:
		player.narrator.play_line(selected,player.hud,true)
	player.hud.tick(player.stats,dt)
	player.hud.fade(player.hud.thought,player.hud.thought_time > 0,dt,2.5)
	if t >= 18.5:
		revival = -1
		player.hud.thought.modulate.a = 0
		player.hud.thought_time = 0
		actor.awaken("talk_gesture")
		dialogue.open_haven(selected)


func _found() -> void:
	if selected.is_empty() or haven_founded:
		return
	player.sync_cursor()
	player.tool_rig.visible = player.tool_rig.is_equipped()
	light.hide()
	haven_founded = true
	title_time = 5
	player.score.cue("home")
	Motion.fade(player.hud.portrait,false,.65)
	var release: Tween = player.create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	release.tween_property(player.camera,"fov",SettingsManager.fov,.75)
	release.tween_property(player.camera,"position:z",0.0,.55)
	var point: Vector3 = trail._floor(-3,-18)
	for shelter: Node3D in player.shelters:
		point = shelter.position
		break
	for fire: Node3D in player.campfires:
		if fire.is_lit:
			point = fire.position
			break
	camp = trail._floor(point.x + 1.65,point.z+.25)
	var actor: Survivor = actors[selected]
	var start: Vector3 = actor.position
	if (start.z < -33) != (camp.z < -33):
		var from_south: bool = start.z > -33
		var south: Vector3 = trail._floor(CROSSING,-18.6)
		var north: Vector3 = trail._floor(CROSSING,-42)
		if from_south:
			path.append(trail._floor(start.x,-18.6))
		path.append(south if from_south else north)
		path.append(north if from_south else south)
	path.append(camp)
	# The player is normally standing directly between the statue and the fire.
	var player_at: Vector3 = player.position
	var first: Vector3 = path.front()
	var heading := Vector2(first.x - start.x, first.z - start.z).normalized()
	var distance := Vector2(player_at.x - start.x, player_at.z - start.z)
	if distance.dot(heading) > 0.0 and absf(distance.cross(heading)) < .96:
		var side := Vector2(-heading.y,heading.x)
		if side.dot(distance) > 0:
			side = -side
		path.push_front(trail._floor(player_at.x + side.x * 1.35, player_at.z + side.y * 1.35))
	actor.anim.play("walk",.32)
	autosave()


func _travel(dt: float) -> void:
	var actor: Survivor = actors[selected]
	var dest: Vector3 = path.front()
	var delta: Vector3 = dest - actor.position
	delta.y = 0
	var angle: float = atan2(delta.x,delta.z)
	actor.rotation.y = lerp_angle(actor.rotation.y,angle,1-exp(-6*dt))
	var speed: float = 1.45*clampf(cos(angle_difference(actor.rotation.y,angle)),.14,1)
	var next: Vector3 = actor.position + delta.limit_length(speed*dt)
	actor.position = trail._floor(next.x,next.z)
	if absf(next.x-CROSSING)<.55 and absf(next.z+30)<11.8:
		actor.position.y = maxf(actor.position.y,.67)
	actor.anim.speed_scale = speed/1.45
	if delta.length() < .055:
		path.pop_front()
		if path.is_empty():
			actor.position = camp
			actor.anim.speed_scale = 1
			actor.anim.play("idle_look",.45)
			autosave()


func add_rack(pos: Vector3, yaw: float, stored: int = 0) -> void:
	var rack := Rack.new()
	add_child(rack)
	rack.position = pos
	rack.rotation.y = yaw
	rack.build(trail,stored)
	racks.append(rack)


func _vector(p: Vector3) -> Array:
	return [p.x,p.y,p.z]


func _point(values: Array) -> Vector3:
	return Vector3(values[0],values[1],values[2])


func snapshot() -> Dictionary:
	var data: Dictionary = {"harvested":harvested,"seen":seen,"last":inspecting,"revived":selected,
		"camp":_vector(camp),"gathering":gathering,"racks":[],"route":[]}
	if haven_founded:
		data["at"] = _vector(actors[selected].position)
		data["yaw"] = actors[selected].rotation.y
		for step: Vector3 in path:
			data.route.append(_vector(step))
	for rack: Rack in racks:
		data.racks.append({"at":_vector(rack.position),"yaw":rack.rotation.y,"logs":rack.count})
	return data


func restore(data: Dictionary, founded: bool) -> void:
	if actors.is_empty():
		return
	for rack: Rack in racks:
		rack.hide()
		rack.queue_free()
	racks.clear()
	talk.enabled = false
	talk.collision_layer = 0
	greeting = 0
	routine = 0
	seen.clear()
	path.clear()
	revival = -1
	title_time = 0
	chilled = false
	wind.stop()
	audio.stop()
	player.stats.recovery_scale = 1
	light.hide()
	stream.emitting = false
	dialogue.hide()
	for actor: Survivor in actors.values():
		actor.reset()
	for id: String in data.get("seen",[]):
		seen.append(id)
	inspecting = data.get("last","mira")
	selected = data.get("revived","")
	haven_founded = founded and actors.has(selected)
	_set_harvested(data.get("harvested",false) or haven_founded)
	gathering = data.get("gathering",0.0)
	camp = _point(data.get("camp",[0,0,0]))
	if haven_founded:
		var actor: Survivor = actors[selected]
		for point: Array in data.route:
			path.append(_point(point))
		actor.position = _point(data.at)
		actor.rotation.y = data.yaw
		actor.awaken("idle_look" if path.is_empty() else "walk")
		actor.anim.speed_scale = 1
		for row: Dictionary in data.racks:
			add_rack(_point(row.at),row.yaw,row.logs)
	refresh_targets()
