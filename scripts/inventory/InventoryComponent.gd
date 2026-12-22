class_name InventoryComponent
extends Node
## Modular, atomic inventory & 4-slot quick hotbar manager (prevents duplication or accidental loss).

signal inventory_changed
signal hotbar_changed
signal weapon_equipped(weapon_id: String)
signal item_used(item_id: String)
signal item_dropped(item_id: String, qty: int)

const MAX_SLOTS := 20
const HOTBAR_SIZE := 4

# Each entry is either {} or {"item_id": String, "qty": int}
var slots: Array[Dictionary] = []
var hotbar: Array[String] = ["", "", "", ""]
var equipped_weapon_id: String = ""
var credits: int = 40


func _ready() -> void:
	_init_empty()


func _init_empty() -> void:
	if slots.size() != MAX_SLOTS:
		slots.clear()
		for _i in range(MAX_SLOTS):
			slots.append({})


func clear_all() -> void:
	_init_empty()
	for i in range(MAX_SLOTS):
		slots[i] = {}
	hotbar = ["", "", "", ""]
	equipped_weapon_id = ""
	credits = 40
	inventory_changed.emit()
	hotbar_changed.emit()
	weapon_equipped.emit("")


func add_item(item_id: String, amount: int = 1) -> int:
	## Adds up to `amount` of `item_id`. Returns leftover quantity that could not fit.
	_init_empty()
	if amount <= 0:
		return 0
	var def := ItemDatabase.get_item(item_id)
	if not def:
		return amount

	var remaining := amount
	# 1. Fill existing partial stacks
	if def.max_stack > 1:
		for i in range(MAX_SLOTS):
			if remaining <= 0:
				break
			var s := slots[i]
			if s.get("item_id", "") == item_id:
				var cur := int(s.get("qty", 0))
				var space := def.max_stack - cur
				if space > 0:
					var take := mini(space, remaining)
					slots[i]["qty"] = cur + take
					remaining -= take

	# 2. Place in empty slots
	for i in range(MAX_SLOTS):
		if remaining <= 0:
			break
		if slots[i].is_empty():
			var take := mini(def.max_stack, remaining)
			slots[i] = {"item_id": item_id, "qty": take}
			remaining -= take

	if remaining < amount:
		_auto_assign_hotbar(item_id, def)
		if def.category == ItemDef.Category.WEAPON and equipped_weapon_id == "":
			equip_weapon(def.weapon_id)
		inventory_changed.emit()
	return remaining


func exchange(cost: Dictionary, output: Dictionary) -> bool:
	# Simulate first so a full pack cannot lose inputs or grant partial output.
	var trial := InventoryComponent.new()
	trial.slots = slots.duplicate(true)
	trial.hotbar = hotbar.duplicate()
	for key: String in cost:
		if not trial.remove_item(key,int(cost[key])):
			trial.free()
			return false
	for key: String in output:
		if trial.add_item(key,int(output[key])) != 0:
			trial.free()
			return false
	slots = trial.slots
	hotbar = trial.hotbar
	trial.free()
	inventory_changed.emit()
	hotbar_changed.emit()
	return true


func _auto_assign_hotbar(item_id: String, def: ItemDef) -> void:
	if def.category != ItemDef.Category.WEAPON and not def.usable:
		return
	if hotbar.has(item_id):
		return
	for i in range(HOTBAR_SIZE):
		if hotbar[i] == "":
			hotbar[i] = item_id
			hotbar_changed.emit()
			return


func remove_item(item_id: String, amount: int = 1) -> bool:
	## Atomically removes `amount` if sufficient quantity exists. Never removes partial amount on failure.
	_init_empty()
	if amount <= 0:
		return true
	if get_count(item_id) < amount:
		return false

	var remaining := amount
	for i in range(MAX_SLOTS - 1, -1, -1):
		if remaining <= 0:
			break
		var s := slots[i]
		if s.get("item_id", "") == item_id:
			var cur := int(s.get("qty", 0))
			if cur <= remaining:
				remaining -= cur
				slots[i] = {}
			else:
				slots[i]["qty"] = cur - remaining
				remaining = 0

	if get_count(item_id) == 0:
		for h in range(HOTBAR_SIZE):
			if hotbar[h] == item_id:
				hotbar[h] = ""
				hotbar_changed.emit()
		var def := ItemDatabase.get_item(item_id)
		if def and def.category == ItemDef.Category.WEAPON and def.weapon_id == equipped_weapon_id:
			equipped_weapon_id = ""
			weapon_equipped.emit("")

	inventory_changed.emit()
	return true


func has_item(item_id: String, amount: int = 1) -> bool:
	return get_count(item_id) >= amount


func get_count(item_id: String) -> int:
	_init_empty()
	var total := 0
	for s in slots:
		if s.get("item_id", "") == item_id:
			total += int(s.get("qty", 0))
	return total


func set_hotbar_slot(hotbar_idx: int, item_id: String) -> void:
	if hotbar_idx < 0 or hotbar_idx >= HOTBAR_SIZE:
		return
	hotbar[hotbar_idx] = item_id
	hotbar_changed.emit()


func activate_hotbar(hotbar_idx: int, stats: PlayerStats) -> bool:
	if hotbar_idx < 0 or hotbar_idx >= HOTBAR_SIZE:
		return false
	var id := hotbar[hotbar_idx]
	if id == "" or not has_item(id, 1):
		return false
	return use_item_by_id(id, stats)


func use_slot(slot_idx: int, stats: PlayerStats) -> bool:
	_init_empty()
	if slot_idx < 0 or slot_idx >= MAX_SLOTS:
		return false
	var s := slots[slot_idx]
	if s.is_empty():
		return false
	return use_item_by_id(str(s.get("item_id", "")), stats)


func use_item_by_id(item_id: String, stats: PlayerStats) -> bool:
	var def := ItemDatabase.get_item(item_id)
	if not def or not has_item(item_id, 1):
		return false
	if def.category == ItemDef.Category.WEAPON:
		equip_weapon(def.weapon_id)
		return true
	if not def.usable:
		return false
	if stats:
		stats.apply_consumable(def)
	if remove_item(item_id, 1):
		item_used.emit(item_id)
		return true
	return false


func equip_weapon(weapon_id: String) -> void:
	if weapon_id != "" and not has_item(weapon_id, 1):
		return
	equipped_weapon_id = weapon_id
	weapon_equipped.emit(equipped_weapon_id)


func drop_slot(slot_idx: int, qty: int = 1) -> String:
	_init_empty()
	if slot_idx < 0 or slot_idx >= MAX_SLOTS:
		return ""
	var s := slots[slot_idx]
	if s.is_empty():
		return ""
	var item_id := str(s.get("item_id", ""))
	var cur := int(s.get("qty", 0))
	var actual := mini(cur, maxi(1, qty))
	if remove_item(item_id, actual):
		item_dropped.emit(item_id, actual)
		return item_id
	return ""


func serialize() -> Dictionary:
	_init_empty()
	return {
		"slots": slots.duplicate(true),
		"hotbar": hotbar.duplicate(),
		"equipped_weapon_id": equipped_weapon_id,
		"credits": credits,
	}


func deserialize(data: Dictionary) -> void:
	_init_empty()
	credits = int(data.get("credits", 40))
	var saved_slots: Array = data.get("slots", [])
	for i in range(MAX_SLOTS):
		if i < saved_slots.size() and saved_slots[i] is Dictionary:
			var d: Dictionary = saved_slots[i]
			var iid := str(d.get("item_id", ""))
			var q := int(d.get("qty", 0))
			if iid != "" and q > 0 and ItemDatabase.has_item_def(iid):
				slots[i] = {"item_id": iid, "qty": q}
			else:
				slots[i] = {}
		else:
			slots[i] = {}

	var saved_hb: Array = data.get("hotbar", [])
	for h in range(HOTBAR_SIZE):
		hotbar[h] = str(saved_hb[h]) if h < saved_hb.size() else ""

	var eq := str(data.get("equipped_weapon_id", ""))
	equipped_weapon_id = eq if (eq != "" and has_item(eq, 1)) else ""
	inventory_changed.emit()
	hotbar_changed.emit()
	weapon_equipped.emit(equipped_weapon_id)
