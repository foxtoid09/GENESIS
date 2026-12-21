class_name WeaponViewModel
extends Node3D
## First-person equipment viewmodel with rigged gloved arms, BoneAttachment3D weapon mount,
## skeletal animations, dedicated Layer-2 anti-clipping SubViewport overlay, hitscan/melee combat, and VFX.

signal weapon_state_changed(w_name: String, mag: int, mag_max: int, reserve: int, is_melee: bool)
signal recoil_applied(pitch_kick: float)

const MUZZLE_COLOR_KINETIC := Color(1.0, 0.78, 0.38)
const MUZZLE_COLOR_ELECTRIC := Color(0.26, 0.96, 1.0)
const VIEWMODEL_LAYER := 2

var _weapons: Dictionary = {}
var _mags: Dictionary = {"pistol_service": 12, "scattergun_ind": 6}
var _active_id: String = ""
var _inventory: InventoryComponent = null
var _stats: PlayerStats = null
var _camera: Camera3D = null

var _rig_anchor: Node3D
var _arm_node: Node3D
var _arm_skel: Skeleton3D
var _arm_anim: AnimationPlayer
var _weapon_socket: BoneAttachment3D
var _legacy_slot: Node3D
var _weapon_anim: AnimationPlayer
var _muzzle_light: OmniLight3D
var _sfx_player: AudioStreamPlayer

var _vm_layer: CanvasLayer
var _vm_container: SubViewportContainer
var _vm_vp: SubViewport
var _vm_cam: Camera3D

var _cooldown_timer: float = 0.0
var _reload_timer: float = 0.0
var _action_lock_timer: float = 0.0
var _is_reloading: bool = false
var _equip_dip: float = 0.0
var _recoil_offset: Vector3 = Vector3.ZERO
var _swing_rot: float = 0.0
var _sway_time: float = 0.0
var _flash_timer: float = 0.0
var _cur_arm_clip: String = ""

var _sfx_pistol: AudioStream = preload("res://assets/audio/pistol_fire.wav")
var _sfx_scatter: AudioStream = preload("res://assets/audio/scattergun_fire.wav")
var _sfx_baton_swing: AudioStream = preload("res://assets/audio/baton_swing.wav")
var _sfx_baton_hit: AudioStream = preload("res://assets/audio/baton_hit.wav")
var _sfx_reload: AudioStream = preload("res://assets/audio/reload_click.wav")
var _sfx_empty: AudioStream = preload("res://assets/audio/empty_click.wav")


func _ready() -> void:
	_init_weapon_defs()
	_rig_anchor = Node3D.new()
	add_child(_rig_anchor)

	_legacy_slot = Node3D.new()
	_rig_anchor.add_child(_legacy_slot)

	var arms_res := load("res://assets/models/fp_rig_arms.glb") as PackedScene
	if arms_res:
		_arm_node = arms_res.instantiate() as Node3D
		_rig_anchor.add_child(_arm_node)
		_set_layer_recursive(_arm_node, VIEWMODEL_LAYER)
		_arm_skel = _find_first_skeleton(_arm_node)
		_arm_anim = _find_anim_player(_arm_node)
		if _arm_anim:
			for c in _arm_anim.get_animation_list():
				if c in ["pistol_idle", "pistol_walk", "pistol_sprint"]:
					var clip := _arm_anim.get_animation(c)
					if clip:
						clip.loop_mode = Animation.LOOP_LINEAR
		if _arm_skel and _arm_skel.find_bone("WeaponSocket.R") >= 0:
			_weapon_socket = BoneAttachment3D.new()
			_weapon_socket.bone_name = "WeaponSocket.R"
			_arm_skel.add_child(_weapon_socket)

	_muzzle_light = OmniLight3D.new()
	_muzzle_light.position = Vector3(0.16, -0.06, -0.58)
	_muzzle_light.light_energy = 0.0
	_muzzle_light.omni_range = 4.8
	add_child(_muzzle_light)

	_sfx_player = AudioStreamPlayer.new()
	if AudioServer.get_bus_index("SFX") >= 0:
		_sfx_player.bus = "SFX"
	add_child(_sfx_player)
	visible = false


func _set_layer_recursive(node: Node, layer_bit: int) -> void:
	if node is VisualInstance3D:
		(node as VisualInstance3D).layers = layer_bit
	for ch in node.get_children():
		_set_layer_recursive(ch, layer_bit)


func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for ch in node.get_children():
		var f := _find_anim_player(ch)
		if f:
			return f
	return null


func _find_first_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for ch in node.get_children():
		var f := _find_first_skeleton(ch)
		if f:
			return f
	return null


func _setup_viewmodel_overlay() -> void:
	if not _camera or is_instance_valid(_vm_vp):
		return
	var host_vp := _camera.get_viewport()
	if not host_vp:
		return
	# Main world camera ignores viewmodel meshes so ViewmodelCamera renders them cleanly without wall clipping
	_camera.set_cull_mask_value(2, false)
	# Exclude VIEWMODEL_LAYER from Overgrowth world directional shadows so world trees don't black-out FP hands
	for lgt in get_tree().root.find_children("*", "Light3D", true, false):
		var ld := lgt as Light3D
		if ld and ld.get_parent() != _vm_cam:
			ld.light_cull_mask = ld.light_cull_mask & ~VIEWMODEL_LAYER

	_vm_layer = CanvasLayer.new()
	_vm_layer.layer = 1
	add_child(_vm_layer)

	_vm_container = SubViewportContainer.new()
	_vm_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vm_container.stretch = true
	_vm_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vm_layer.add_child(_vm_container)

	_vm_vp = SubViewport.new()
	_vm_vp.transparent_bg = true
	_vm_vp.world_3d = host_vp.world_3d
	_vm_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vm_vp.msaa_3d = host_vp.msaa_3d
	_vm_container.add_child(_vm_vp)

	_vm_cam = Camera3D.new()
	_vm_cam.fov = 56.0
	_vm_cam.near = 0.02
	_vm_cam.far = 8.0
	_vm_cam.cull_mask = VIEWMODEL_LAYER
	var vm_env := Environment.new()
	vm_env.background_mode = Environment.BG_COLOR
	vm_env.background_color = Color(0.0, 0.0, 0.0, 0.0)
	vm_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	vm_env.ambient_light_color = Color(0.54, 0.60, 0.57)
	vm_env.ambient_light_energy = 0.85
	vm_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_vm_cam.environment = vm_env

	var vm_key := DirectionalLight3D.new()
	vm_key.light_cull_mask = VIEWMODEL_LAYER
	vm_key.shadow_enabled = false
	vm_key.light_color = Color(1.0, 0.97, 0.92)
	vm_key.light_energy = 1.85
	vm_key.rotation_degrees = Vector3(-38.0, 44.0, 0.0) # Lights visible LEFT side & top bevel of slide!
	_vm_cam.add_child(vm_key)

	var vm_rim := DirectionalLight3D.new()
	vm_rim.light_cull_mask = VIEWMODEL_LAYER
	vm_rim.shadow_enabled = false
	vm_rim.light_color = Color(0.76, 0.92, 0.88)
	vm_rim.light_energy = 1.15
	vm_rim.rotation_degrees = Vector3(-52.0, 142.0, 0.0) # Upper-left rear highlight across serrations & leather!
	_vm_cam.add_child(vm_rim)

	var vm_bounce := OmniLight3D.new()
	vm_bounce.light_cull_mask = VIEWMODEL_LAYER
	vm_bounce.shadow_enabled = false
	vm_bounce.light_color = Color(0.86, 0.90, 0.88)
	vm_bounce.light_energy = 0.55
	vm_bounce.omni_range = 2.5
	vm_bounce.position = Vector3(-0.28, 0.25, -0.22)
	_vm_cam.add_child(vm_bounce)

	_vm_vp.add_child(_vm_cam)
	_vm_cam.global_transform = _camera.global_transform


func _init_weapon_defs() -> void:
	var baton := WeaponDef.new()
	baton.id = "baton_shock"
	baton.display_name = "Shock Baton"
	baton.is_melee = true
	baton.damage = 32.0
	baton.damage_type = "electrical"
	baton.range_m = 2.45
	baton.fire_cooldown = 0.44
	baton.stamina_cost = 12.0
	baton.noise_radius = 6.0
	baton.model_path = "res://assets/models/weapon_shock_baton.glb"
	_weapons[baton.id] = baton

	var pistol := WeaponDef.new()
	pistol.id = "pistol_service"
	pistol.display_name = "Service Pistol"
	pistol.damage = 28.0
	pistol.damage_type = "kinetic"
	pistol.pellets = 1
	pistol.spread_deg = 0.65
	pistol.range_m = 72.0
	pistol.fire_cooldown = 0.24
	pistol.reload_time = 1.15
	pistol.mag_size = 12
	pistol.ammo_item_id = "ammo_9mm"
	pistol.recoil_pitch = 0.024
	pistol.recoil_kick_z = 0.055
	pistol.noise_radius = 28.0
	pistol.model_path = "res://assets/models/weapon_service_pistol.glb"
	_weapons[pistol.id] = pistol

	var sg := WeaponDef.new()
	sg.id = "scattergun_ind"
	sg.display_name = "Scattergun"
	sg.damage = 14.0
	sg.damage_type = "kinetic"
	sg.pellets = 6
	sg.spread_deg = 5.2
	sg.range_m = 34.0
	sg.fire_cooldown = 0.78
	sg.reload_time = 1.65
	sg.mag_size = 6
	sg.ammo_item_id = "ammo_shells"
	sg.recoil_pitch = 0.055
	sg.recoil_kick_z = 0.14
	sg.noise_radius = 40.0
	sg.model_path = "res://assets/models/weapon_scattergun.glb"
	_weapons[sg.id] = sg


func bind(inv: InventoryComponent, stats: PlayerStats, cam: Camera3D) -> void:
	_inventory = inv
	_stats = stats
	_camera = cam
	call_deferred("_setup_viewmodel_overlay")
	if _inventory:
		_inventory.weapon_equipped.connect(_on_weapon_equipped)
		_inventory.inventory_changed.connect(_emit_status)
		_on_weapon_equipped(_inventory.equipped_weapon_id)


func _play_arm_clip(clip_name: String, blend: float = 0.12, force_restart: bool = false) -> void:
	if not _arm_anim or not _arm_anim.has_animation(clip_name):
		return
	if not force_restart and _cur_arm_clip == clip_name and _arm_anim.is_playing():
		return
	_cur_arm_clip = clip_name
	_arm_anim.play(clip_name, blend)


func _on_weapon_equipped(weapon_id: String) -> void:
	_is_reloading = false
	_reload_timer = 0.0
	_action_lock_timer = 0.0
	_active_id = weapon_id
	_weapon_anim = null
	for child in _legacy_slot.get_children():
		child.queue_free()
	if _weapon_socket:
		for child in _weapon_socket.get_children():
			child.queue_free()

	var def := _weapons.get(weapon_id, null) as WeaponDef
	if not def:
		visible = false
		if _vm_container:
			_vm_container.visible = false
		_emit_status()
		return

	visible = true
	if _vm_container:
		_vm_container.visible = true
	_equip_dip = -0.14

	var sc := load(def.model_path) as PackedScene
	if sc:
		var inst := sc.instantiate() as Node3D
		_set_layer_recursive(inst, VIEWMODEL_LAYER)
		if weapon_id == "pistol_service" and _weapon_socket:
			_arm_node.visible = true
			_arm_node.position = Vector3.ZERO
			_arm_node.rotation_degrees = Vector3.ZERO
			_weapon_socket.add_child(inst)
			_weapon_anim = _find_anim_player(inst)
			_play_arm_clip("pistol_equip", 0.04, true)
			_action_lock_timer = 0.42
			if _weapon_anim and _weapon_anim.has_animation("idle"):
				_weapon_anim.play("idle")
		else:
			# Legacy placeholder offset for Shock Baton & Scattergun until Batch D
			_arm_node.visible = true
			_arm_node.position = Vector3(0.08, -0.06, -0.04)
			_arm_node.rotation_degrees = Vector3(4.0, 0.0, 0.0)
			if weapon_id == "baton_shock":
				inst.position = Vector3(0.24, -0.22, -0.44)
				inst.rotation_degrees = Vector3(24.0, 172.0, 10.0)
			else:
				inst.position = Vector3(0.22, -0.19, -0.46)
				inst.rotation_degrees = Vector3(0.0, 180.0, 0.0)
			_legacy_slot.add_child(inst)
	_emit_status()


func inspect_weapon() -> void:
	if not visible or _active_id != "pistol_service" or _is_reloading or _action_lock_timer > 0.0:
		return
	_play_arm_clip("pistol_inspect", 0.14, true)
	_action_lock_timer = 1.75


func _unhandled_input(event: InputEvent) -> void:
	if GameState.is_paused or not visible:
		return
	if event is InputEventKey:
		var ek := event as InputEventKey
		if ek.pressed and not ek.echo and ek.keycode == KEY_V:
			inspect_weapon()


func _process(delta: float) -> void:
	if _camera and is_instance_valid(_vm_cam):
		_vm_cam.global_transform = _camera.global_transform
	if _vm_container:
		_vm_container.visible = visible

	if _cooldown_timer > 0.0:
		_cooldown_timer = maxf(0.0, _cooldown_timer - delta)
	if _action_lock_timer > 0.0:
		_action_lock_timer = maxf(0.0, _action_lock_timer - delta)
	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
		if _flash_timer <= 0.0:
			_muzzle_light.light_energy = 0.0

	if _is_reloading:
		_reload_timer -= delta
		if _reload_timer <= 0.0:
			_finish_reload()

	if not visible:
		return

	_sway_time += delta
	_equip_dip = lerpf(_equip_dip, 0.0, clampf(delta * 10.0, 0.0, 1.0))
	_recoil_offset = _recoil_offset.lerp(Vector3.ZERO, clampf(delta * 14.0, 0.0, 1.0))
	_swing_rot = lerpf(_swing_rot, 0.0, clampf(delta * 12.0, 0.0, 1.0))

	if _active_id == "pistol_service" and _weapon_socket:
		var idle_x := cos(_sway_time * 1.4) * 0.002
		var idle_y := sin(_sway_time * 2.2) * 0.0025
		_rig_anchor.position = Vector3(idle_x, idle_y, 0.0) + _recoil_offset * 0.35
		_rig_anchor.rotation = Vector3.ZERO
	else:
		var reload_dip := -0.16 * sin(clampf(_reload_timer, 0.0, 1.5) * PI) if _is_reloading else 0.0
		var idle_x := cos(_sway_time * 1.4) * 0.005
		var idle_y := sin(_sway_time * 2.2) * 0.006
		_rig_anchor.position = Vector3(idle_x, idle_y + _equip_dip + reload_dip, 0.0) + _recoil_offset
		_rig_anchor.rotation = Vector3(_swing_rot, 0.0, _swing_rot * 0.35)


func update_movement_sway(horiz_speed: float, is_sprinting: bool) -> void:
	if not visible:
		return
	if _active_id == "pistol_service" and _weapon_socket:
		if not _is_reloading and _action_lock_timer <= 0.0:
			if is_sprinting and horiz_speed > 2.0:
				_play_arm_clip("pistol_sprint", 0.16)
			elif horiz_speed > 0.8:
				_play_arm_clip("pistol_walk", 0.16)
			else:
				_play_arm_clip("pistol_idle", 0.22)
		return
	var sprint_roll := -0.18 if is_sprinting else 0.0
	var bob := sin(_sway_time * 8.5) * clampf(horiz_speed / 8.0, 0.0, 1.0) * 0.012
	_legacy_slot.position.y = lerpf(_legacy_slot.position.y, bob - (0.04 if is_sprinting else 0.0), 0.2)
	_legacy_slot.rotation.z = lerpf(_legacy_slot.rotation.z, sprint_roll, 0.16)


func try_attack() -> bool:
	var def := _weapons.get(_active_id, null) as WeaponDef
	if not def or _is_reloading or _cooldown_timer > 0.0:
		return false

	if def.is_melee:
		if _stats and not _stats.consume_stamina(def.stamina_cost):
			return false
		_cooldown_timer = def.fire_cooldown
		_swing_rot = -0.82
		_recoil_offset = Vector3(-0.04, 0.03, -0.10)
		_sfx_player.stream = _sfx_baton_swing
		_sfx_player.pitch_scale = randf_range(0.94, 1.08)
		_sfx_player.play()
		_perform_ray_shot(def, true)
		return true

	var cur_mag := int(_mags.get(def.id, 0))
	if cur_mag <= 0:
		_sfx_player.stream = _sfx_empty
		_sfx_player.play()
		try_reload()
		return false

	_mags[def.id] = cur_mag - 1
	_cooldown_timer = def.fire_cooldown
	_recoil_offset = Vector3(0.0, 0.018, def.recoil_kick_z)
	recoil_applied.emit(def.recoil_pitch)
	_muzzle_light.light_color = MUZZLE_COLOR_KINETIC
	_muzzle_light.light_energy = 2.6
	_flash_timer = 0.055

	if def.id == "pistol_service" and _weapon_socket:
		_play_arm_clip("pistol_fire", 0.02, true)
		_action_lock_timer = 0.28
		if _weapon_anim and _weapon_anim.has_animation("fire"):
			_weapon_anim.stop()
			_weapon_anim.play("fire")

	_sfx_player.stream = _sfx_scatter if def.id == "scattergun_ind" else _sfx_pistol
	_sfx_player.pitch_scale = randf_range(0.96, 1.05)
	_sfx_player.play()
	get_tree().call_group("noise_listeners", "on_world_noise", global_position, def.noise_radius, self)

	_perform_ray_shot(def, false)
	_emit_status()
	return true


func try_reload() -> void:
	var def := _weapons.get(_active_id, null) as WeaponDef
	if not def or def.is_melee or _is_reloading or not _inventory:
		return
	var cur_mag := int(_mags.get(def.id, 0))
	if cur_mag >= def.mag_size or not _inventory.has_item(def.ammo_item_id, 1):
		return
	_is_reloading = true
	_reload_timer = def.reload_time
	if def.id == "pistol_service" and _weapon_socket:
		_play_arm_clip("pistol_reload", 0.10, true)
		_action_lock_timer = def.reload_time
		if _weapon_anim and _weapon_anim.has_animation("reload"):
			_weapon_anim.stop()
			_weapon_anim.play("reload")
	_sfx_player.stream = _sfx_reload
	_sfx_player.play()


func _finish_reload() -> void:
	_is_reloading = false
	var def := _weapons.get(_active_id, null) as WeaponDef
	if not def or not _inventory:
		return
	var cur_mag := int(_mags.get(def.id, 0))
	var needed := def.mag_size - cur_mag
	if needed <= 0:
		return
	var avail := _inventory.get_count(def.ammo_item_id)
	var take := mini(needed, avail)
	if take > 0 and _inventory.remove_item(def.ammo_item_id, take):
		_mags[def.id] = cur_mag + take
	_emit_status()


func _perform_ray_shot(def: WeaponDef, is_melee_hit: bool) -> void:
	if not _camera:
		return
	var space := _camera.get_world_3d().direct_space_state
	var origin := _camera.global_position
	var fwd := -_camera.global_transform.basis.z
	var right := _camera.global_transform.basis.x
	var up := _camera.global_transform.basis.y
	var dmg_mult := _stats.get_damage_multiplier() if _stats else 1.0
	var melee_spark_played := false

	for _p in range(def.pellets):
		var spread_rad := deg_to_rad(def.spread_deg)
		var dir := (fwd + right * randf_range(-spread_rad, spread_rad) + up * randf_range(-spread_rad, spread_rad)).normalized()
		var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * def.range_m)
		q.collision_mask = 5
		var res := space.intersect_ray(q)
		if res.is_empty():
			continue

		var col_obj: Object = res.get("collider", null)
		var hit_pos: Vector3 = res.get("position", origin)
		var hit_norm: Vector3 = res.get("normal", Vector3.UP)
		var hit_enemy := false
		if col_obj and col_obj.has_method("take_damage"):
			col_obj.call("take_damage", def.damage * dmg_mult, def.damage_type, hit_pos, hit_norm)
			hit_enemy = true
		if is_melee_hit and not melee_spark_played:
			melee_spark_played = true
			_sfx_player.stream = _sfx_baton_hit
			_sfx_player.play()
			_muzzle_light.light_color = MUZZLE_COLOR_ELECTRIC
			_muzzle_light.light_energy = 2.4
			_flash_timer = 0.08
		_spawn_impact_burst(hit_pos, hit_norm, MUZZLE_COLOR_ELECTRIC if (def.damage_type == "electrical") else (Color(0.95, 0.28, 0.24) if hit_enemy else Color(0.95, 0.80, 0.45)))


func _spawn_impact_burst(pos: Vector3, norm: Vector3, col: Color) -> void:
	var parent := get_tree().current_scene
	if not parent:
		return
	var spark := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.08, 0.08, 0.08)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col
	bm.material = mat
	spark.mesh = bm
	parent.add_child(spark)
	spark.global_position = pos + norm * 0.03
	var tw := spark.create_tween()
	tw.tween_property(spark, "scale", Vector3(2.2, 2.2, 2.2), 0.14)
	tw.parallel().tween_property(mat, "albedo_color:a", 0.0, 0.14)
	tw.finished.connect(spark.queue_free)


func _emit_status() -> void:
	var def := _weapons.get(_active_id, null) as WeaponDef
	if not def:
		weapon_state_changed.emit("", 0, 0, 0, false)
		return
	var cur_mag := int(_mags.get(def.id, 0))
	var res_cnt := _inventory.get_count(def.ammo_item_id) if (_inventory and def.ammo_item_id != "") else 0
	weapon_state_changed.emit(def.display_name, cur_mag, def.mag_size, res_cnt, def.is_melee)


func serialize() -> Dictionary:
	return {"mags": _mags.duplicate()}


func deserialize(data: Dictionary) -> void:
	var saved: Dictionary = data.get("mags", {})
	for k in _mags.keys():
		if saved.has(k):
			_mags[k] = int(saved[k])
	_emit_status()
