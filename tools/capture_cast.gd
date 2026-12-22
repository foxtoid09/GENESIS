extends Node

const OUT := "res://tools/screenshots/cast/"


func _snap(viewport: Viewport, label: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image: Image = viewport.get_texture().get_image()
	if label != "lineup" and not label.ends_with("haven"):
		image = image.get_region(Rect2i((image.get_width() - image.get_height()) / 2, 0, image.get_height(), image.get_height()))
	var result: Error = image.save_png(OUT + label + ".png")
	assert(result == OK)
	print("Captured ", label)


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var tree: SceneTree = get_tree()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var studio: AssetInspector = preload("res://tools/AssetInspector.tscn").instantiate()
	tree.root.add_child(studio)
	await tree.process_frame
	studio.scale_ref.visible = false
	var cast: Array[int] = [8, 0, 7, 6, 5, 4]
	for idx: int in cast:
		studio.load_asset_index(idx)
		var label: String = studio.INSPECT_ASSETS[idx].name.to_lower()
		var ap: AnimationPlayer = studio._anim_player
		assert(ap and studio._find_first_skeleton(studio._current_inst).get_bone_count() >= 18)
		for clip: String in ["idle_breathing", "idle_look", "talk_gesture", "walk"]:
			assert(ap.has_animation(clip))
		studio._play_anim("idle_breathing")
		ap.advance(0)
		ap.pause()
		studio.set_camera_view(0, -3, 2.83, 0.89)
		await _snap(studio.sub_vp, label + "_front")
		studio.set_camera_view(38, -6, 2.83, 0.89)
		await _snap(studio.sub_vp, label + "_3q")
		studio.set_camera_view(12, -2, 0.74, 1.565)
		await _snap(studio.sub_vp, label + "_face")
		for clip: String in ["walk", "talk_gesture"]:
			studio._play_anim(clip)
			ap.seek(0.04 if clip == "walk" else 1.2, true)
			ap.pause()
			studio.set_camera_view(-48, -3, 2.85, 0.88)
			await _snap(studio.sub_vp, label + "_" + clip)
	# Keep each actor at its authored scale in the comparison view.
	studio._current_inst.visible = false
	for slot: int in cast.size():
		var scene: PackedScene = load(studio.INSPECT_ASSETS[cast[slot]].path)
		var actor: Node3D = scene.instantiate()
		studio.model_pivot.add_child(actor)
		actor.position.x = (slot - 2.5) * 0.79
		actor.rotation_degrees.y = (2.5 - slot) * 5.0
		var player_anim: AnimationPlayer = studio._find_anim_player(actor)
		player_anim.play("idle_breathing")
		player_anim.advance(slot * 0.6)
		player_anim.pause()
	studio.cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	studio.cam.size = 2.79
	var floor_mesh: MeshInstance3D = studio.model_pivot.get_node("../Floor")
	floor_mesh.scale *= 3.0
	studio.set_camera_view(0, -5, 4.2, 0.88)
	await _snap(studio.sub_vp, "lineup")
	studio.queue_free()
	await tree.process_frame
	var game: Control = preload("res://scenes/world/MainGame.tscn").instantiate()
	tree.root.add_child(game)
	for i: int in range(10):
		await tree.process_frame
	var world: OvergrowthWorld = game.get_node("SubViewport/OvergrowthWorld")
	var player: CharacterBody3D = world.player
	GameState.set_paused(false)
	world.airlock_door.set_open(true)
	world.player.weapon_vm.visible = false
	for actor: Node in tree.get_nodes_in_group("npcs"):
		var npc: NpcController = actor as NpcController
		if not npc:
			continue
		var offset := Vector3(0.42, 0, 1.85)
		if npc.npc_id in ["npc_silas", "npc_nara"]:
			offset = Vector3(-1.65, 0, -0.62)
		player.global_position = npc.global_position + offset
		player.rotation.y = atan2(offset.x, offset.z)
		world.player.head.rotation.x = deg_to_rad(-13.0)
		await tree.create_timer(1.05).timeout
		await _snap(tree.root, npc.npc_id.trim_prefix("npc_") + "_haven")
	game.queue_free()
	await tree.process_frame
	tree.quit()
