extends SceneTree
## Headless validation of imported clips, including the planted half of each step.


func _initialize() -> void:
	call_deferred("_check_cast")


func _check_cast() -> void:
	for label: String in ["elias", "lyra", "silas", "nara", "scavenger", "archivist"]:
		var scene: PackedScene = load("res://assets/models/npc_%s.glb" % label)
		var actor: Node3D = scene.instantiate()
		root.add_child(actor)
		var rig: Skeleton3D = actor.find_children("*", "Skeleton3D", true, false)[0]
		var ap: AnimationPlayer = actor.find_children("*", "AnimationPlayer", true, false)[0]
		assert(rig.get_bone_count() == 53)
		for clip: String in ["idle_breathing", "idle_look", "talk_gesture", "walk"]:
			assert(ap.has_animation(clip))
			ap.play(clip)
			ap.advance(0.0)
			var poses: Array[Transform3D] = []
			for i: int in rig.get_bone_count():
				poses.append(rig.get_bone_global_pose(i))
			ap.seek(ap.current_animation_length, true)
			for i: int in rig.get_bone_count():
				var end: Transform3D = rig.get_bone_global_pose(i)
				assert(end.origin.distance_to(poses[i].origin) < 0.001)
				assert(end.basis.x.distance_to(poses[i].basis.x) < 0.002)
				assert(end.basis.y.distance_to(poses[i].basis.y) < 0.002)
		var drift: float = 0.0
		for side: String in ["L", "R"]:
			var foot: int = rig.find_bone("foot_" + side.to_lower())
			var start: Vector3
			for frame: int in range(49):
				var t: float = frame / 120.0 + (0.4 if side == "R" else 0.0)
				ap.seek(t, true)
				var ankle: Vector3 = rig.get_bone_global_pose(foot).origin
				ankle.z += 1.45 * t
				if frame == 0:
					start = ankle
				drift = maxf(drift, ankle.distance_to(start))
				drift = maxf(drift, absf(ankle.y - rig.get_bone_global_rest(foot).origin.y))
		print(label, " maximum planted ankle error (mm) ", drift * 1000.0)
		if drift > 0.003:
			quit(1)
			return
		actor.free()
	quit(0)
