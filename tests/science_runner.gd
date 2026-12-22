extends Node
## Integration fixture. Move between sites and advance the production clock explicitly.
var world: OvergrowthWorld
var player: PlayerController
var lab: FieldLab
var hud: HudController
var built: Dictionary = {}


func _ready() -> void:
	call_deferred("_run")


func _photo(label: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://tools/screenshots/science/"+label+".png")


func _go(pos: Vector3, yaw: float = 0.0, pitch: float = -0.24) -> void:
	player.global_position = pos
	player.velocity = Vector3.ZERO
	player.rotation.y = yaw
	player._pitch = pitch
	player.head.rotation.x = pitch


func _near(kind: String) -> void:
	_go(lab.stations[built[kind]].node.global_position+Vector3(0,0.3,1.9))


func _place(kind: String) -> void:
	if kind=="kiln":
		_near("fire")
	var result: String = lab.attempt(kind)
	assert(lab.placement.preview!=null,result)
	for z: int in range(-44,-66,-2):
		for x: int in range(-10,11,2):
			_go(Vector3(x,world._terrain_height(x,z+3.25)+0.24,z+3.25))
			lab.placement.yaw = 0
			if lab.placement.validate()!="":
				continue
			if kind=="shelter":
				await get_tree().physics_frame
				await _photo("preview")
				var key := InputEventKey.new()
				key.physical_keycode = KEY_E
				key.keycode = KEY_E
				key.pressed = true
				Input.parse_input_event(key)
				await get_tree().process_frame
				var release: InputEventKey = key.duplicate()
				release.pressed = false
				Input.parse_input_event(release)
				await get_tree().process_frame
				assert(not lab.placement.preview,"E did not confirm placement")
			else:
				assert(lab.placement.confirm())
			built[kind] = lab.nearest(kind)
			await get_tree().physics_frame
			print("BUILT ",kind," ",lab.stations[built[kind]].node.global_position)
			return
	assert(false,"No valid site for "+kind)


func _save_cycle() -> void:
	assert(SaveSystem.save_game(get_tree(),"science_test"))
	var data: Dictionary = SaveSystem.load_game_data("science_test")
	lab.known.clear()
	assert(SaveSystem.apply_loaded_state(get_tree(),data))
	SaveSystem.delete_save("science_test")


func _run() -> void:
	var game: Control = preload("res://scenes/world/MainGame.tscn").instantiate()
	get_tree().root.add_child(game)
	world = game.get_node("SubViewport/OvergrowthWorld")
	player = world.player
	hud = game.get_node("GameplayHUD")
	lab = world.lab
	await get_tree().create_timer(0.5).timeout
	assert(SaveSystem.save_game(get_tree(),"legacy_test"))
	var old: Dictionary = SaveSystem.load_game_data("legacy_test")
	old.erase("science")
	old.version = 1
	var file := FileAccess.open(SaveSystem._slot_path("legacy_test"),FileAccess.WRITE)
	file.store_string(JSON.stringify(old))
	file.close()
	assert(SaveSystem.apply_loaded_state(get_tree(),SaveSystem.load_game_data("legacy_test")))
	assert(lab.known.is_empty() and lab.deposits.has("0,0/flint0"))
	SaveSystem.delete_save("legacy_test")
	world.get_node("ContainmentChamber/DataTerminal/Interactable").trigger_interact(player)
	hud.close_log()
	player.inventory.add_item("vault_power_fuse",1)
	world.airlock_switch.trigger_interact(player)
	hud.close_log()
	for item: String in ["flint","timber","reed","clay","water_murky","seed"]:
		var key: String = "0,0/"+item+"0"
		var site: Dictionary = lab.deposits[key]
		_go(site.node.global_position+Vector3(0,0.25,1.6),0,-0.77)
		if item=="flint":
			await get_tree().physics_frame
			await _photo("flint")
		if item=="seed":
			assert(not lab.gather(key))
			break
		site.target.trigger_interact(player)
		assert(lab.inv.has_item(item) and not lab.gather(key),item)
	hud.toggle_journal()
	var tabs: TabContainer = hud.journal_panel.get_node("Margin/VBox/Tabs")
	tabs.current_tab = 2
	var panel: SciencePanel = tabs.get_node("SCIENCE")
	panel._choose(0)
	assert(lab.trials.edge==1 and lab.inv.get_count("flint")==10)
	await _photo("journal")
	panel._choose(1)
	hud.toggle_journal()
	assert(lab.gather("0,0/seed0"))
	for id: String in ["twine","twine","hatchet","split","split","clay_test"]:
		print(lab.attempt(id,1 if id=="clay_test" else 0))
		assert(lab.known.has(id))
	lab.attempt("shelter")
	_go(Vector3.ZERO)
	assert(not lab.placement.confirm() and lab.inv.get_count("rail")==8)
	lab.placement.cancel()
	for id: String in ["shelter","fire","kiln","plot"]:
		await _place(id)
	_near("shelter")
	print(lab.attempt("form"),lab.attempt("weave"))
	_near("plot")
	print(lab.attempt("sow"))
	assert(not lab.use_station(built.plot) and not lab.dismantle(built.plot))
	_near("kiln")
	print(lab.attempt("ceramic"))
	assert(not lab.use_station(built.kiln))
	_save_cycle()
	assert(lab.trials.edge==1 and not lab.deposits["0,0/flint0"].target.enabled)
	assert(lab.stations.size()==4 and lab.stations[built.kiln].data.job=="ceramic")
	lab.clock += 46
	await get_tree().create_timer(0.6).timeout
	_go(lab.stations[built.plot].node.global_position+Vector3(0,0.14,2.2),0,-0.48)
	await get_tree().physics_frame
	await get_tree().physics_frame
	await _photo("harvest")
	_go(lab.stations[built.fire].node.global_position+Vector3(0,0.22,5))
	await _photo("camp")
	for kind: String in ["kiln","plot"]:
		_near(kind)
		assert(lab.use_station(built[kind]) and not lab.use_station(built[kind]))
	_near("fire")
	print(lab.attempt("treat"),lab.attempt("preserve"))
	var echo: EchoNode = get_tree().get_first_node_in_group("echo_nodes")
	_go(echo.global_position+Vector3(0,0,2))
	assert(echo.activate(player))
	hud.close_log()
	lab.attempt("echo",0)
	assert(not lab.known.has("echo"))
	print(lab.attempt("echo",1))
	_go(Vector3(18.8,0,-50.4),-0.61,-0.10)
	for frame: int in 8:
		await get_tree().physics_frame
	for npc: Node in get_tree().get_nodes_in_group("npcs"):
		if npc is NpcController and npc.npc_id=="npc_nara":
			npc.talk_requested.emit(npc)
			hud.dialogue_ui.close_dialogue()
	await _photo("before")
	print(lab.attempt("cistern"))
	print(lab.known)
	assert(lab.known.size()==17)
	await _photo("haven")
	var times: Array[float] = []
	var last: int = Time.get_ticks_usec()
	for frame: int in 120:
		await get_tree().process_frame
		var now: int = Time.get_ticks_usec()
		times.append((now-last)/1000.0)
		last = now
	times.sort()
	print("HAVEN 120 frames median ms ",times[60]," p95 ",times[113]," peak ",times.back())
	_go(FieldLab.HAVEN+Vector3(0,0.2,1.9))
	var well: String = lab.nearest("cistern")
	assert(lab.use_station(well))
	_save_cycle()
	assert(lab.known.size()==17 and lab.stations.size()==5 and not lab.use_station(well))
	_near("plot")
	assert(lab.dismantle(built.plot))
	print("SCIENCE PASS 17 records, deposit, jobs, cooldown, recovery. Peak us ",world.stream.peak_commit_us," sites us ",lab.peak_spawn_us," FPS ",Engine.get_frames_per_second())
	game.queue_free()
	await get_tree().process_frame
	get_tree().quit()
