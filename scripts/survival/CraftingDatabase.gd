class_name CraftingDatabase
extends RefCounted
## Curated, low-tedium survival and munitions crafting recipes.

static var _recipes: Array[RecipeDef] = []
static var _primitive_recipes: Array[RecipeDef] = []


static func _ensure_init() -> void:
	if not _recipes.is_empty():
		return
	_add("craft_medkit", "Field Medkit", "medkit_basic", 1, {"bio_sample": 1, "elec_parts": 1}, false)
	_add("craft_ration", "Emergency Ration", "ration_pack", 1, {"bio_sample": 1}, false)
	_add("craft_water", "Purify Stream Water", "water_purified", 1, {"water_murky": 1}, false)
	_add("craft_battery", "Suit Battery Cell", "battery_cell", 1, {"elec_parts": 1, "scrap_metal": 1}, false)
	_add("craft_repair", "Suit Repair Patch", "repair_kit", 1, {"scrap_metal": 2, "bio_sample": 1}, false)
	_add("craft_9mm", "9mm Security Cartridges (x8)", "ammo_9mm", 8, {"scrap_metal": 2, "elec_parts": 1}, true)
	_add("craft_shells", "12G Industrial Shells (x4)", "ammo_shells", 4, {"scrap_metal": 3, "elec_parts": 1}, true)

	_add_primitive("craft_stone_hatchet", "Stone Hatchet", "stone_hatchet", 1, {"flint": 1, "dry_stick": 1, "vine": 1}, false)
	_add_primitive("craft_campfire", "Campfire", "campfire", 1, {"dry_stick": 4, "flint": 1}, true)
	_add_primitive("craft_lean_to", "Lean-To Shelter", "lean_to_shelter", 1, {"wood_log": 4, "vine": 2, "dry_stick": 2}, true)
	_add_primitive("carve_vessel", "Wood Vessel", "wood_vessel", 1, {"wood_log": 1, "flint": 1}, false)
	_add_primitive("heat_resin", "Revival Poultice", "revival_poultice", 1, {"mineral_brine": 1, "ancient_resin": 1}, false)
	_add_primitive("build_rack", "Timber Rack", "timber_rack", 1, {"wood_log": 2, "vine": 1}, true)


static func _add(id: String, name: String, out_id: String, qty: int, ing: Dictionary, workbench: bool) -> void:
	var r := RecipeDef.new()
	r.id = id
	r.display_name = name
	r.output_item_id = out_id
	r.output_qty = qty
	r.ingredients = ing
	r.requires_workbench = workbench
	_recipes.append(r)


static func _add_primitive(id: String, name: String, out_id: String, qty: int, ing: Dictionary, placeable: bool) -> void:
	var r := RecipeDef.new()
	r.id = id
	r.display_name = name
	r.output_item_id = out_id
	r.output_qty = qty
	r.ingredients = ing
	r.is_primitive = true
	r.is_placeable = placeable
	_primitive_recipes.append(r)


static func get_all() -> Array[RecipeDef]:
	_ensure_init()
	return _recipes


static func get_primitive_recipes() -> Array[RecipeDef]:
	_ensure_init()
	return _primitive_recipes


static func match_experiment(stacks: Dictionary, carpenter: bool) -> RecipeDef:
	for recipe: RecipeDef in get_primitive_recipes():
		if recipe.id == "build_rack" and not carpenter:
			continue
		if recipe.ingredients == stacks:
			return recipe
	return null


static func experiment_feedback(stacks: Dictionary, lit: bool) -> String:
	if stacks.has_all(["mineral_brine","ancient_resin"]) and stacks.size() == 2 and not lit:
		return "The resin is too solid to dissolve in cold brine. It needs heat."
	if stacks.has_all(["flint","dry_stick"]) and stacks.size() == 2:
		if stacks.dry_stick > 1:
			return "The sparks catch, but there's too little fuel." if stacks.dry_stick < 4 else "The bundle is too dense for a spark to catch."
		return "The sharp stone won't hold to the shaft. It needs something to bind it."
	if stacks.has_all(["wood_log","dry_stick"]) and stacks.size() == 2:
		return "The timber won't stay together without something to lash it."
	if stacks.has("wood_log") and stacks.size() == 1:
		return "I can't hollow this out with my bare hands. I need a sharp edge."
	if stacks.has_all(["wood_log","dry_stick","vine"]):
		if stacks.wood_log < 4:
			return "There isn't enough timber to support the weight."
		if stacks.dry_stick < 2:
			return "The frame needs another crosspiece."
		if stacks.vine < 2:
			return "The last joint still hangs loose."
		return "There's too much weight on the frame."
	return "These don't seem to work together."


static func can_craft(r: RecipeDef, inv: InventoryComponent, near_workbench: bool, lit_fire: bool = false, carpenter: bool = false) -> bool:
	if not r or not inv:
		return false
	if r.output_item_id == "revival_poultice" and not lit_fire:
		return false
	if r.output_item_id == "timber_rack" and not carpenter:
		return false
	if r.requires_workbench and not near_workbench:
		return false
	for iid in r.ingredients.keys():
		if not inv.has_item(str(iid), int(r.ingredients[iid])):
			return false
	return true


static func craft(r: RecipeDef, inv: InventoryComponent, stats: PlayerStats, near_workbench: bool, lit_fire: bool = false, carpenter: bool = false) -> bool:
	if not can_craft(r, inv, near_workbench, lit_fire, carpenter):
		return false
	if r.is_primitive and r.output_item_id != "stone_hatchet":
		return inv.exchange(r.ingredients, {r.output_item_id: r.output_qty})
	for iid in r.ingredients.keys():
		if not inv.remove_item(str(iid), int(r.ingredients[iid])):
			return false
	var rem := inv.add_item(r.output_item_id, r.output_qty)
	if rem > 0:
		# Refund cleanly if full
		for iid in r.ingredients.keys():
			inv.add_item(str(iid), int(r.ingredients[iid]))
		return false
	if stats:
		stats.grant_xp(10)
	return true
