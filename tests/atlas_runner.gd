extends Node

func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var game: Control = preload("res://scenes/world/MainGame.tscn").instantiate()
	get_tree().root.add_child(game)
	var world: OvergrowthWorld = game.get_node("SubViewport/OvergrowthWorld")
	var player: PlayerController = world.player
	var stream: TerrainStream = world.stream
	var path: String = ProjectSettings.globalize_path("res://tools/screenshots/science/")
	DirAccess.make_dir_recursive_absolute(path)
	WorldAtlas.overview().save_png(path + "atlas.png")
	var regions: Dictionary = {}
	for i: int in range(-23,24):
		for j: int in range(-23,24):
			regions[WorldAtlas.region(Vector2(i,j)*210)] = true
	assert(regions.size() == 5)
	for i: int in 97:
		var d: float = i * 210.0 / 96
		for p: Vector2 in [Vector2(-105+d,-200),Vector2(-105+d,10),Vector2(-105,-200+d),Vector2(105,-200+d)]:
			assert(absf(world._terrain_height(p.x,p.y) - WorldAtlas.sample(p)) < 0.001)
	print("ATLAS edges 388 matched, regions ", regions.size(), " precision at 4900m ", Vector3(4900.001,0,0).x-4900)
	await get_tree().create_timer(0.4).timeout
	var memory: int = OS.get_static_memory_usage()
	for target: Vector2 in [Vector2(3,-198),Vector2(3,-202),Vector2(3,-240),Vector2(2400,-900),Vector2(3,-240)]:
		var h: float = WorldAtlas.sample(target)
		player.global_position = Vector3(target.x,h+1.0,target.y)
		player.velocity = Vector3.ZERO
		stream.prepare(player.global_position)
		for frame: int in 150:
			await get_tree().process_frame
			if frame > 31 and stream.pending.is_empty() and stream.tiles.size() == stream.demand.size():
				break
		assert(stream.tiles.size() <= 25 and stream.pending.is_empty())
		assert(player.global_position.y > h - 3 and player.is_on_floor())
		print("TRAVERSE ", player.global_position, " resident ", stream.tiles.size(), " memory delta MiB ", (OS.get_static_memory_usage()-memory)/1048576.0)
		if target.x > 2000:
			assert(world.lab.queued_sites.is_empty())
			assert(world.lab.deposits.size()==21)
			assert(SaveSystem.save_game(get_tree(),"atlas_test"))
			player.global_position = Vector3.ZERO
			assert(SaveSystem.apply_loaded_state(get_tree(),SaveSystem.load_game_data("atlas_test")))
			assert(stream.tiles.has(WorldAtlas.cell(player.global_position)))
			SaveSystem.delete_save("atlas_test")
		player.global_position = Vector3(3,WorldAtlas.sample(Vector2(3,-196))+0.4,-196)
	player.rotation.y = 0
	stream.prepare(player.global_position)
	Input.action_press("move_forward")
	for tick: int in 150:
		await get_tree().physics_frame
	Input.action_release("move_forward")
	print("Walking end ", player.global_position)
	assert(player.global_position.z < -201 and player.is_on_floor())
	print("WALK crossed seam ",player.global_position)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path+"north.png")
	print("ATLAS PASS peak commit us ",stream.peak_commit_us," sites us ",world.lab.peak_spawn_us," FPS ",Engine.get_frames_per_second())
	game.queue_free()
	await get_tree().process_frame
	get_tree().quit()
