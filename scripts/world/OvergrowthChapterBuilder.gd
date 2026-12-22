class_name OvergrowthChapterBuilder
extends RefCounted
## Builds Chapter 1 narrative encounters, pickups, Echo relay ruins, Haven settlement, and Halo Observation Station.


static func populate(world: OvergrowthWorld) -> void:
	_setup_containment_chapter(world)
	_setup_overgrowth_encounters(world)
	_setup_haven_settlement(world)
	_setup_halo_observation_station(world)


static func _setup_containment_chapter(world: OvergrowthWorld) -> void:
	var chamber := world.get_node("ContainmentChamber")

	# Sequence A: Update Terminal 04 text to exact GENESIS Awakening spec & MIRA first contact
	var term := chamber.get_node_or_null("DataTerminal") as DataTerminal
	if term:
		term.log_id = "vault04_boot"
		term.log_title = "GENESIS BIOLOGICAL RECONSTRUCTION FACILITY"
		term.log_body = "GENESIS BIOLOGICAL RECONSTRUCTION FACILITY\nSUBJECT: G-017\nSTATUS: CONSCIOUS\nMEMORY INTEGRITY: 4%\nRECONSTRUCTION: COMPLETE\nELAPSED TIME: 347 YEARS\n\n[MIRA]: Subject Seventeen. You are awake. That was not supposed to happen."
		if term.interactable:
			term.interactable.interacted.connect(func(_actor: Node3D) -> void:
				QuestManager.report_event("interact", "vault04_boot", 1)
				GameState.record_toast("MIRA: Subject Seventeen. You are awake. Find the alcove power fuse.")
			)

	# Sequence B: Additional empty pods + cracked G-016 duplicate capsule
	var pod_sc := load("res://assets/models/stasis_pod.glb") as PackedScene
	var hollow_sc := load("res://assets/models/enemy_hollow.glb") as PackedScene
	if pod_sc:
		var pod_empty := pod_sc.instantiate()
		pod_empty.position = Vector3(3.1, 0.0, 1.8)
		pod_empty.rotation_degrees.y = -32.0
		chamber.add_child(pod_empty)

		var pod_g16 := pod_sc.instantiate()
		pod_g16.position = Vector3(-3.2, 0.0, 2.1)
		pod_g16.rotation_degrees.y = 35.0
		chamber.add_child(pod_g16)

		if hollow_sc:
			var body_g16 := hollow_sc.instantiate()
			body_g16.position = Vector3(-3.0, 0.0, 2.2)
			body_g16.rotation_degrees = Vector3(68.0, 35.0, 14.0)
			body_g16.scale = Vector3.ONE * 0.92
			chamber.add_child(body_g16)

		var g16_int := Interactable.new()
		g16_int.prompt_text = "[E] Inspect Stasis Capsule G-016"
		g16_int.position = Vector3(-3.0, 1.1, 2.2)
		var gcol := CollisionShape3D.new()
		var gsh := SphereShape3D.new()
		gsh.radius = 0.85
		gcol.shape = gsh
		g16_int.add_child(gcol)
		g16_int.interacted.connect(func(_actor: Node3D) -> void:
			GameState.record_log("vault04_g016", "SUBJECT: G-016 // RECONSTRUCTION FAILURE", "Cellular structure matches Subject G-017 with 99.8% homology.\nTermination cause: Pre-awakening synaptic cascade.\n[MIRA]: Focus on escaping, Seventeen. Look in the dark alcove for the power fuse.")
		)
		chamber.add_child(g16_int)

	# Curated Vault 04 starting equipment & supplies
	_spawn_pickup(chamber, "pick_baton", "baton_shock", 1, Vector3(-5.6, 0.65, 1.2))
	_spawn_pickup(chamber, "pick_fuse", "vault_power_fuse", 1, Vector3(-6.2, 0.30, -2.0))
	_spawn_pickup(chamber, "pick_pistol", "pistol_service", 1, Vector3(3.3, 0.82, -1.2))
	_spawn_pickup(chamber, "pick_ammo_v1", "ammo_9mm", 12, Vector3(-3.4, 0.85, 3.2))
	_spawn_pickup(chamber, "pick_med_v1", "medkit_basic", 1, Vector3(3.2, 0.15, -1.4))
	_spawn_pickup(chamber, "pick_rat_v1", "ration_pack", 1, Vector3(1.1, 0.05, 3.4))
	_spawn_pickup(chamber, "pick_wat_v1", "water_purified", 1, Vector3(-1.1, 0.05, 3.4))

	# First Hostile Encounter: Dormant Hollow in dark observation alcove corner
	var hollow := EnemyHollow.new()
	hollow.enemy_id = "enemy_vault_hollow"
	hollow.position = Vector3(-6.0, 0.05, 1.85)
	chamber.add_child(hollow)


static func _setup_overgrowth_encounters(world: OvergrowthWorld) -> void:
	var ext := world.get_node("OvergrowthExterior")

	# Sequence C trigger on bunker deck
	var exit_trig := LocationTrigger.new()
	exit_trig.location_id = "loc_overgrowth_exit"
	exit_trig.location_title = "The Overgrowth"
	exit_trig.xp_reward = 25
	exit_trig.radius_m = 2.6
	exit_trig.position = Vector3(0.0, 0.0, -16.4)
	exit_trig.discovery_message = "MIRA: Study flint and reeds in [J] Science. Find the tower. Restore the network. Do not let it recognize you... [SIGNAL LOST]"
	exit_trig.entered_location.connect(func(_id: String) -> void:
		SaveSystem.save_autosave(world.get_tree())
	)
	ext.add_child(exit_trig)

	# Trail crates & stream/botanical supplies
	_spawn_crate(ext, "crate_bunker_01", "Overlook Supply Case", Vector3(2.2, world._terrain_height(2.2, -19.5), -19.5), 25.0, [
		{"item_id": "scrap_metal", "qty": 3},
		{"item_id": "water_purified", "qty": 1},
		{"item_id": "ammo_9mm", "qty": 8},
	])
	_spawn_pickup(ext, "pick_stream_wat1", "water_murky", 2, Vector3(3.8, world._terrain_height(3.8, -24.5) + 0.12, -24.5))
	_spawn_pickup(ext, "pick_spore_1", "bio_sample", 1, Vector3(5.6, world._terrain_height(5.6, -24.5) + 0.25, -24.5))
	_spawn_pickup(ext, "pick_spore_2", "bio_sample", 1, Vector3(-6.2, world._terrain_height(-6.2, -40.5) + 0.25, -40.5))

	_spawn_crate(ext, "crate_obs_pad", "Abandoned Camp Case", Vector3(11.1, world._terrain_height(11.1, -48.0) + 0.15, -48.0), -35.0, [
		{"item_id": "elec_parts", "qty": 2},
		{"item_id": "battery_cell", "qty": 1},
		{"item_id": "scrap_metal", "qty": 2},
	])

	# Sequence D: Monolith Relay Ruins + First Echo + Locked Relay Cache
	var ruins_y := world._terrain_height(0.0, -42.0)
	var ruins_trig := LocationTrigger.new()
	ruins_trig.location_id = "loc_monolith_ruins"
	ruins_trig.location_title = "Overgrowth Relay Ruins"
	ruins_trig.radius_m = 6.5
	ruins_trig.position = Vector3(0.0, ruins_y, -42.0)
	ext.add_child(ruins_trig)

	var echo := EchoNode.new()
	echo.echo_id = "echo_relay_01"
	echo.display_name = "Archivist Relay Echo"
	echo.unlock_flag = "echo_relay_01_solved"
	echo.transcript_title = "ECHO // RELAY NODE 04 [T-347 YEARS]"
	echo.transcript_body = "DR. VANCE: Subject G-017's biometric key is synced to the Overgrowth sub-network.\nARCHIVIST Kael: Lock the Relay Cipher inside Cache 04 under override code 04-17-9 before shutdown.\nDR. VANCE: Wait—the Halo isn't shutting down. Look at the sky...\n\nFIELD TRIAL 04 / WATER LEFT / ASH INSIDE\nA   Full   Yes     |     B   Full   No     |     C   Empty   No\nRestore the missing seal in [J] Science."
	echo.position = Vector3(1.6, world._terrain_height(1.6, -40.2), -40.2)
	ext.add_child(echo)

	_spawn_crate(
		ext, "cache_relay_01", "Archivist Relay Cache [04-17-9]",
		Vector3(-2.3, world._terrain_height(-2.3, -42.5), -42.5), 18.0,
		[
			{"item_id": "echo_cipher_core", "qty": 1},
			{"item_id": "genesis_fragment", "qty": 2},
			{"item_id": "battery_cell", "qty": 1},
			{"item_id": "ammo_shells", "qty": 4},
		],
		"", "echo_relay_01_solved", "Activate the nearby Echo Anomaly ([E]/[Q]) to recover code 04-17-9."
	)

	# Wildlife: Two Striders in western & northern Overgrowth clearings
	var strider1 := EnemyStrider.new()
	strider1.enemy_id = "enemy_strider_01"
	strider1.position = Vector3(-7.0, world._terrain_height(-7.0, -34.5) + 0.1, -34.5)
	ext.add_child(strider1)

	var strider2 := EnemyStrider.new()
	strider2.enemy_id = "enemy_strider_02"
	strider2.position = Vector3(6.8, world._terrain_height(6.8, -59.0) + 0.1, -59.0)
	ext.add_child(strider2)


static func _setup_haven_settlement(world: OvergrowthWorld) -> void:
	var ext := world.get_node("OvergrowthExterior")
	var haven := Node3D.new()
	haven.name = "HavenSettlement"
	ext.add_child(haven)

	var center := Vector3(18.5, world._terrain_height(18.5, -51.0), -51.0)
	var hull_mat := world._make_psx_mat(world._tex_rusted, Vector2(2.0, 1.0), world._tex_rusted_n, 0.78, 0.4)
	var conc_mat := world._make_psx_mat(world._tex_concrete_dmg, Vector2(2.0, 1.0), world._tex_concrete_dmg_n, 0.9, 0.05)

	# Lantern guideposts from Observation Pad toward Haven Gate
	for lp in [Vector3(11.6, 0.0, -49.0), Vector3(13.6, 0.0, -50.2)]:
		var py := world._terrain_height(lp.x, lp.z)
		world._add_box_solid(haven, Vector3(lp.x, py + 1.0, lp.z), Vector3(0.18, 2.0, 0.18), hull_mat)
		var lgt := OmniLight3D.new()
		lgt.position = Vector3(lp.x, py + 2.1, lp.z)
		lgt.light_color = Color(1.0, 0.68, 0.30)
		lgt.light_energy = 1.35
		lgt.omni_range = 7.5
		haven.add_child(lgt)

	# Palisade walls & entrance gate pillars
	world._add_box_solid(haven, center + Vector3(-4.8, 1.3, -2.5), Vector3(0.45, 2.6, 3.6), hull_mat)
	world._add_box_solid(haven, center + Vector3(-4.8, 1.3, 2.5), Vector3(0.45, 2.6, 3.6), hull_mat)
	world._add_box_solid(haven, center + Vector3(-4.8, 2.75, 0.0), Vector3(0.55, 0.5, 4.2), conc_mat)
	world._add_box_solid(haven, center + Vector3(0.0, 1.1, -6.0), Vector3(10.5, 2.2, 0.45), hull_mat)
	world._add_box_solid(haven, center + Vector3(0.0, 1.1, 6.0), Vector3(10.5, 2.2, 0.45), hull_mat)
	world._add_box_solid(haven, center + Vector3(5.4, 1.2, 0.0), Vector3(0.45, 2.4, 12.0), hull_mat)

	# Shelter canopy / workshop roof + Silas workbench + Nara medical bay
	world._add_box_solid(haven, center + Vector3(2.4, 2.95, 2.4), Vector3(4.2, 0.2, 3.4), conc_mat)
	world._add_box_solid(haven, center + Vector3(2.5, 0.45, 2.6), Vector3(1.8, 0.9, 0.8), hull_mat)
	world._add_box_solid(haven, center + Vector3(-1.2, 2.95, 4.0), Vector3(3.8, 0.2, 3.0), conc_mat)
	world._add_box_solid(haven, center + Vector3(-1.2, 0.45, 4.2), Vector3(1.6, 0.9, 0.75), conc_mat)

	var gen_sc := load("res://assets/models/research_generator.glb") as PackedScene
	if gen_sc:
		var g := gen_sc.instantiate()
		g.position = center + Vector3(4.0, 0.0, 2.4)
		haven.add_child(g)

	# Workbench proximity trigger so munitions recipes unlock cleanly in Silas's workshop
	var wb_area := Area3D.new()
	wb_area.position = center + Vector3(2.5, 0.8, 2.2)
	wb_area.collision_layer = 0
	wb_area.collision_mask = 1
	var wcol := CollisionShape3D.new()
	var wsph := SphereShape3D.new()
	wsph.radius = 4.2
	wcol.shape = wsph
	wb_area.add_child(wcol)
	wb_area.body_entered.connect(func(b: Node3D) -> void:
		if b.is_in_group("player"):
			GameState.near_workbench = true
			GameState.record_toast("Silas's Workbench linked — Munitions crafting available in [Tab].")
	)
	wb_area.body_exited.connect(func(b: Node3D) -> void:
		if b.is_in_group("player"):
			GameState.near_workbench = false
	)
	haven.add_child(wb_area)

	# Central Hearth Campfire
	var fire := CampfireNode.new()
	fire.position = center + Vector3(-0.6, 0.0, -0.4)
	haven.add_child(fire)

	# Haven Discovery Trigger
	var h_trig := LocationTrigger.new()
	h_trig.location_id = "loc_haven"
	h_trig.location_title = "Haven Settlement"
	h_trig.radius_m = 6.2
	h_trig.position = center
	h_trig.entered_location.connect(func(_id: String) -> void:
		SaveSystem.save_autosave(world.get_tree())
	)
	haven.add_child(h_trig)

	# Settler Supply Gift Crate
	_spawn_crate(haven, "crate_haven_gift", "Settler Supply Footlocker", center + Vector3(-2.6, 0.0, -3.5), 40.0, [
		{"item_id": "ration_pack", "qty": 2},
		{"item_id": "water_purified", "qty": 2},
		{"item_id": "scrap_metal", "qty": 2},
	])

	# Four Haven NPCs: Elias, Lyra, Silas, Nara
	_spawn_npc(haven, "npc_elias", "Elias", "Haven Leader", Color(0.32, 0.38, 0.28), center + Vector3(-2.2, 0.05, 0.5), [Vector3(0, 0, 0), Vector3(1.4, 0, -1.6)], [], "res://assets/models/npc_elias.glb", 0.0)
	var lyra := _spawn_npc(haven, "npc_lyra", "Lyra", "Archivist Explorer", Color(0.24, 0.44, 0.48), center + Vector3(0.4, 0.05, -4.0), [Vector3(0, 0, 0), Vector3(-1.5, 0, 0.4)], [], "res://assets/models/npc_lyra.glb", 0.0)
	lyra.name = "NpcLyra"
	_spawn_npc(haven, "npc_silas", "Silas", "Mechanic & Trader", Color(0.48, 0.34, 0.22), center + Vector3(2.2, 0.05, 1.4), [], [
		{"item_id": "ammo_9mm", "qty": 8},
		{"item_id": "ammo_shells", "qty": 4},
		{"item_id": "battery_cell", "qty": 1},
		{"item_id": "repair_kit", "qty": 1},
		{"item_id": "scattergun_ind", "qty": 1},
	], "res://assets/models/npc_silas.glb", 0.0)
	_spawn_npc(haven, "npc_nara", "Nara", "Healer & Biologist", Color(0.22, 0.46, 0.36), center + Vector3(-1.4, 0.05, 3.2), [], [
		{"item_id": "medkit_basic", "qty": 1},
		{"item_id": "water_purified", "qty": 2},
		{"item_id": "ration_pack", "qty": 2},
	], "res://assets/models/npc_nara.glb", 0.0)


static func _setup_halo_observation_station(world: OvergrowthWorld) -> void:
	var ext := world.get_node("OvergrowthExterior")
	var st_root := Node3D.new()
	st_root.name = "HaloObservationStation"
	ext.add_child(st_root)

	var st_pos := Vector3(-10.5, world._terrain_height(-10.5, -72.0), -72.0)
	var conc_mat := world._make_psx_mat(world._tex_concrete_dmg, Vector2(2.0, 1.5), world._tex_concrete_dmg_n, 0.9, 0.05)
	var hull_mat := world._make_psx_mat(world._tex_rusted, Vector2(2.0, 1.0), world._tex_rusted_n, 0.72, 0.45)

	# Concrete terrace deck, ruined windbreak wall, and Operator Console
	world._add_box_solid(st_root, st_pos + Vector3(0.0, -0.35, 0.0), Vector3(7.6, 0.8, 6.4), conc_mat)
	world._add_box_solid(st_root, st_pos + Vector3(-3.2, 1.35, -1.2), Vector3(0.4, 2.7, 3.2), conc_mat)
	world._add_box_solid(st_root, st_pos + Vector3(3.2, 1.35, -1.2), Vector3(0.4, 2.7, 3.2), hull_mat)

	var term_sc := load("res://assets/models/terminal_console.glb") as PackedScene
	if term_sc:
		var t_inst := term_sc.instantiate()
		t_inst.position = st_pos + Vector3(0.0, 0.05, -2.2)
		st_root.add_child(t_inst)

	var op_lgt := OmniLight3D.new()
	op_lgt.position = st_pos + Vector3(0.0, 1.8, -2.0)
	op_lgt.light_color = Color(0.24, 0.94, 0.86)
	op_lgt.light_energy = 1.9
	op_lgt.omni_range = 8.5
	st_root.add_child(op_lgt)

	var op_int := Interactable.new()
	op_int.prompt_text = "[E] Access Genesis Operator Terminal"
	op_int.position = st_pos + Vector3(0.0, 1.0, -2.2)
	var ocol := CollisionShape3D.new()
	var osh := SphereShape3D.new()
	osh.radius = 1.2
	ocol.shape = osh
	op_int.add_child(ocol)
	op_int.interacted.connect(func(_actor: Node3D) -> void:
		GameState.record_log(
			"halo_operator_term",
			"HALO OBSERVATION STATION // TERMINAL 01",
			"AUTHORIZED GENESIS OPERATOR DETECTED\nIDENTITY: G-017\nWELCOME BACK.\n\n[SECTOR DIRECTIVE UPDATED: INVESTIGATE THE HALO MEGASTRUCTURE]"
		)
		QuestManager.report_event("interact", "halo_operator_term", 1)
		SaveSystem.save_autosave(world.get_tree())
	)
	st_root.add_child(op_int)

	var obs_trig := LocationTrigger.new()
	obs_trig.location_id = "loc_halo_station"
	obs_trig.location_title = "Halo Observation Station"
	obs_trig.radius_m = 6.0
	obs_trig.position = st_pos
	st_root.add_child(obs_trig)

	# Optional hidden Scattergun & ammo stash beside western station ruins
	_spawn_pickup(st_root, "pick_scattergun_obs", "scattergun_ind", 1, st_pos + Vector3(-2.6, 0.15, -1.6))
	_spawn_pickup(st_root, "pick_shells_obs", "ammo_shells", 6, st_pos + Vector3(-2.6, 0.15, -0.8))
	_spawn_crate(st_root, "crate_halo_station", "Operator Reserve Locker", st_pos + Vector3(2.4, 0.05, -0.4), -25.0, [
		{"item_id": "medkit_basic", "qty": 1},
		{"item_id": "battery_cell", "qty": 1},
		{"item_id": "genesis_fragment", "qty": 1},
	])

	# Security Defenders: 2 Sentinel Drones + 1 Hollow
	var sent1 := EnemySentinel.new()
	sent1.enemy_id = "enemy_sentinel_01"
	sent1.position = Vector3(-6.2, world._terrain_height(-6.2, -65.0) + 0.1, -65.0)
	ext.add_child(sent1)

	var sent2 := EnemySentinel.new()
	sent2.enemy_id = "enemy_sentinel_02"
	sent2.position = st_pos + Vector3(-1.5, 0.1, 1.5)
	ext.add_child(sent2)

	var st_hollow := EnemyHollow.new()
	st_hollow.enemy_id = "enemy_station_hollow"
	st_hollow.position = st_pos + Vector3(2.5, 0.1, 2.4)
	ext.add_child(st_hollow)


static func _spawn_pickup(parent: Node3D, id: String, item_id: String, qty: int, pos: Vector3) -> ItemPickup:
	var p := ItemPickup.new()
	p.pickup_id = id
	p.item_id = item_id
	p.quantity = qty
	p.position = pos
	parent.add_child(p)
	return p


static func _spawn_crate(
	parent: Node3D,
	cid: String,
	title: String,
	pos: Vector3,
	rot_deg: float,
	items: Array[Dictionary],
	req_key: String = "",
	req_flag: String = "",
	lock_hint: String = ""
) -> LootContainer:
	var c := LootContainer.new()
	c.container_id = cid
	c.display_name = title
	c.position = pos
	c.rotation_degrees.y = rot_deg
	c.contents = items
	c.required_key_id = req_key
	c.required_flag = req_flag
	if lock_hint != "":
		c.locked_hint = lock_hint
	parent.add_child(c)
	return c


static func _spawn_npc(
	parent: Node3D,
	nid: String,
	npc_name: String,
	role: String,
	coat_col: Color,
	pos: Vector3,
	patrol: Array[Vector3],
	stock: Array[Dictionary],
	m_path: String,
	yaw_off_deg: float
) -> NpcController:
	var npc := NpcController.new()
	npc.npc_id = nid
	npc.display_name = npc_name
	npc.role_title = role
	npc.coat_tint = coat_col
	npc.model_path = m_path
	npc.model_yaw_offset_deg = yaw_off_deg
	npc.position = pos
	npc.patrol_offsets = patrol
	npc.trade_stock = stock
	parent.add_child(npc)
	return npc
