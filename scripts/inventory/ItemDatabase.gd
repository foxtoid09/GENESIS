class_name ItemDatabase
extends RefCounted
## Central registry of GENESIS item definitions (data-driven resources constructed once and cached).

static var _items: Dictionary = {}
static var _initialized: bool = false


static func _ensure_init() -> void:
	if _initialized:
		return
	_initialized = true
	for spec: Array in [
		["flint","River flint","Hard stone with a brittle fracture.","Rocky trail shoulders","boulder_moss_a",10,0],
		["timber","Fallen wood","Straight grain suitable for rails.","Windfall along forest margins","fallen_log",5,180],
		["reed","Reed fibre","Long flexible fibres.","Green clumps beside the stream","fern_clump",8,95],
		["clay","Bank clay","Fine sediment that holds a wet imprint.","Ochre deposits beside the creek","boulder_cluster_crag",9,0],
		["seed","Wild seed","Viable seed from mature plants.","Shrubs beyond the stream","shrub_bush",3,160],
		["rail","Timber rail","Split construction timber."],["kindling","Kindling","Dry offcuts from splitting."],
		["cord","Cord","Twisted plant fibre."],["greenware","Unfired vessel","Dried clay awaiting firing."],
		["jar","Fired jar","Durable storage vessel."],["lid","Woven lid","Fitted fibre cover."],
		["grain","Grain","Harvest from a field bed."],
	]:
		var id: String = spec[0]
		_reg(id,spec[1],spec[2],ItemDef.Category.RESOURCE,ItemDef.Rarity.COMMON,48,2,Color("bb965f"))
		if spec.size() > 3:
			var resource: ItemDef = _items[id]
			resource.source = spec[3]
			resource.scene_path = "res://assets/models/" + str(spec[4]) + ".glb"
			resource.yield_count = spec[5]
			resource.regeneration = spec[6]
			resource.collect_tool = "edge" if id == "seed" else ""
	_reg("dry_stick","Dry Stick","A sun-dried branch.",ItemDef.Category.RESOURCE,ItemDef.Rarity.COMMON,32,1,Color("947a55"))
	_reg("vine","Vine","A pliable climbing stem.",ItemDef.Category.RESOURCE,ItemDef.Rarity.COMMON,32,1,Color("758252"))
	_reg("wood_vessel","Wood Vessel","Hollowed timber for collecting the mineral drip.",ItemDef.Category.RESOURCE,ItemDef.Rarity.COMMON,8,1,Color("bf9356"))
	_reg("mineral_brine","Mineral Brine","Cave water in a carved vessel. Heat with resin beside a fire.",ItemDef.Category.RESOURCE,ItemDef.Rarity.COMMON,8,1,Color("bf9356"))
	_reg("ancient_resin","Ancient Resin","Amber sap cut from a single old oak across the river.",ItemDef.Category.RESOURCE,ItemDef.Rarity.RARE,1,1,Color("bf9356"))
	_reg("revival_poultice","Revival Poultice","A warm mineral and resin paste. Enough for one person.",ItemDef.Category.RESOURCE,ItemDef.Rarity.RARE,1,1,Color("bf9356"))
	_reg("timber_rack","Timber Rack","A lashed frame with room for six logs.",ItemDef.Category.RESOURCE,ItemDef.Rarity.COMMON,8,1,Color("bf9356"))
	_reg("wood_log","Wood Log","Freshly felled sapling timber.",ItemDef.Category.RESOURCE,ItemDef.Rarity.COMMON,32,2,Color("8c6642"))
	_reg("campfire","Campfire","Stone-ringed hearth of dry kindling and flint.",ItemDef.Category.RESOURCE,ItemDef.Rarity.COMMON,4,2,Color("d67b3c"))
	_reg("lean_to_shelter","Lean-To Shelter","Timber frame thatched with pine boughs for resting through the night.",ItemDef.Category.RESOURCE,ItemDef.Rarity.COMMON,2,4,Color("7a8e58"))
	_reg("stone_hatchet","Stone Hatchet","Knapped flint blade lashed to a branch with vine. Chops saplings.",ItemDef.Category.WEAPON,ItemDef.Rarity.COMMON,1,12,Color("b29f7a"),true,0,0,0,0,0,"stone_hatchet")
	_reg("wild_berries","Wild Berries","A handful of ripe fruit. Restores health and hunger.",ItemDef.Category.CONSUMABLE,ItemDef.Rarity.COMMON,16,1,Color("a65350"),true,18.0,18.0)
	_reg("medkit_basic", "Field Medkit", "Compact bio-sealant injector. Restores 45 Health.", ItemDef.Category.CONSUMABLE, ItemDef.Rarity.UNCOMMON, 6, 35, Color(0.92, 0.34, 0.32), true, 45.0, 0.0, 0.0, 0.0)
	_reg("ration_pack", "Emergency Ration", "Vacuum-sealed Vault 04 calorie block. Restores 38 Hunger and 8 Health.", ItemDef.Category.CONSUMABLE, ItemDef.Rarity.COMMON, 10, 14, Color(0.86, 0.64, 0.28), true, 8.0, 38.0, 0.0, 0.0)
	_reg("water_purified", "Purified Water", "Filtered flask. Restores 45 Hydration and 15 Stamina.", ItemDef.Category.CONSUMABLE, ItemDef.Rarity.COMMON, 8, 16, Color(0.30, 0.76, 0.96), true, 0.0, 0.0, 45.0, 0.0, 15.0)
	_reg("water_murky", "Stream Water", "Untreated creek water. Restores 22 Hydration; slight toxin penalty (-6 HP).", ItemDef.Category.CONSUMABLE, ItemDef.Rarity.COMMON, 8, 6, Color(0.45, 0.56, 0.42), true, -6.0, 0.0, 22.0, 0.0)
	var stream: ItemDef = _items["water_murky"]
	stream.source = "Stream edge near the crossing"
	stream.yield_count = 4
	stream.regeneration = 5
	_reg("battery_cell", "Suit Battery Cell", "High-density capacitor cell. Restores 55 Suit Energy.", ItemDef.Category.CONSUMABLE, ItemDef.Rarity.UNCOMMON, 8, 28, Color(0.24, 0.94, 0.80), true, 0.0, 0.0, 0.0, 55.0)

	_reg("scrap_metal", "Scrap Alloy", "Salvaged structural steel plates used for fabrication and repairs.", ItemDef.Category.RESOURCE, ItemDef.Rarity.COMMON, 40, 8, Color(0.62, 0.66, 0.70))
	_reg("elec_parts", "Electronic Components", "Micro-relays, copper coils, and sensor chips.", ItemDef.Category.RESOURCE, ItemDef.Rarity.UNCOMMON, 30, 18, Color(0.38, 0.82, 0.56))
	_reg("bio_sample", "Bio-Synthetic Sample", "Mutated Overgrowth flora tissue requested by researchers.", ItemDef.Category.RESOURCE, ItemDef.Rarity.UNCOMMON, 20, 24, Color(0.48, 0.92, 0.36))
	_reg("repair_kit", "Suit Repair Patch", "Reinforced polymer weave. Restores 25 Health & 25 Suit Energy.", ItemDef.Category.CONSUMABLE, ItemDef.Rarity.UNCOMMON, 6, 30, Color(0.80, 0.74, 0.40), true, 25.0, 0.0, 0.0, 25.0)

	_reg("ammo_9mm", "9mm Security Cartridges", "Standard ammunition for the Genesis Service Pistol.", ItemDef.Category.AMMO, ItemDef.Rarity.COMMON, 90, 4, Color(0.92, 0.78, 0.34))
	_reg("ammo_shells", "12G Industrial Shells", "Heavy buckshot cartridges for the Industrial Scattergun.", ItemDef.Category.AMMO, ItemDef.Rarity.UNCOMMON, 48, 9, Color(0.88, 0.38, 0.24))

	_reg("genesis_fragment", "Ancient Genesis Fragment", "Resonant crystalline shard from pre-collapse Halo circuitry.", ItemDef.Category.ARTIFACT, ItemDef.Rarity.RELIC, 12, 85, Color(0.26, 0.96, 0.88))
	_reg("vault_power_fuse", "Auxiliary Power Fuse", "Heavy-duty containment bus fuse needed to restore Vault 04 airlock power.", ItemDef.Category.KEY, ItemDef.Rarity.RARE, 1, 0, Color(1.0, 0.62, 0.18))
	_reg("echo_cipher_core", "Echo Cipher Core", "Decrypted telemetry module recovered from the Overgrowth relay Echo.", ItemDef.Category.ARTIFACT, ItemDef.Rarity.RELIC, 1, 120, Color(0.32, 0.98, 0.92))

	_reg("baton_shock", "Salvaged Shock Baton", "Repurposed maintenance prod. Stamina-powered melee; disrupts machines.", ItemDef.Category.WEAPON, ItemDef.Rarity.COMMON, 1, 45, Color(0.32, 0.86, 0.95), false, 0, 0, 0, 0, 0, "baton_shock")
	_reg("pistol_service", "Genesis Service Pistol", "Compact Vault 04 security handgun. Accurate and reliable.", ItemDef.Category.WEAPON, ItemDef.Rarity.UNCOMMON, 1, 95, Color(0.76, 0.84, 0.86), false, 0, 0, 0, 0, 0, "pistol_service")
	_reg("scattergun_ind", "Industrial Scattergun", "Heavy breach shotgun built for dangerous Overgrowth threats.", ItemDef.Category.WEAPON, ItemDef.Rarity.RARE, 1, 175, Color(0.92, 0.56, 0.28), false, 0, 0, 0, 0, 0, "scattergun_ind")


static func _reg(
	id: String,
	display_name: String,
	desc: String,
	cat: ItemDef.Category,
	rarity: ItemDef.Rarity,
	max_stack: int,
	val: int,
	col: Color,
	usable: bool = false,
	heal: float = 0.0,
	hunger: float = 0.0,
	thirst: float = 0.0,
	energy: float = 0.0,
	stamina: float = 0.0,
	weapon_id: String = ""
) -> void:
	var d := ItemDef.new()
	d.id = id
	d.display_name = display_name
	d.description = desc
	d.category = cat
	d.rarity = rarity
	d.max_stack = max_stack
	d.value = val
	d.badge_color = col
	d.usable = usable
	d.heal_amount = heal
	d.hunger_restore = hunger
	d.thirst_restore = thirst
	d.energy_restore = energy
	d.stamina_restore = stamina
	d.weapon_id = weapon_id
	_items[id] = d


static func get_item(item_id: String) -> ItemDef:
	_ensure_init()
	return _items.get(item_id, null) as ItemDef


static func has_item_def(item_id: String) -> bool:
	_ensure_init()
	return _items.has(item_id)


static func get_all_ids() -> Array[String]:
	_ensure_init()
	var keys: Array[String] = []
	for k in _items.keys():
		keys.append(str(k))
	return keys
