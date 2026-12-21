class_name InventoryPanel
extends PanelContainer
## Industrial Inventory (with 3D Sculta item icons & stack splitting), Crafting, and Suit Progression panel ([Tab]).

signal closed
signal drop_requested(item_id: String, qty: int)

@onready var tab_container: TabContainer = $Margin/VBox/Tabs
@onready var credits_lbl: Label = $Margin/VBox/Header/CreditsLbl
@onready var item_list: ItemList = $Margin/VBox/Tabs/INVENTORY/Split/ItemList
@onready var preview_icon: TextureRect = $Margin/VBox/Tabs/INVENTORY/Split/DetailBox/PreviewRow/PreviewIcon
@onready var detail_title: Label = $Margin/VBox/Tabs/INVENTORY/Split/DetailBox/PreviewRow/MetaCol/DetailTitle
@onready var detail_stats: Label = $Margin/VBox/Tabs/INVENTORY/Split/DetailBox/PreviewRow/MetaCol/DetailStats
@onready var detail_desc: Label = $Margin/VBox/Tabs/INVENTORY/Split/DetailBox/DetailDesc
@onready var use_btn: Button = $Margin/VBox/Tabs/INVENTORY/Split/DetailBox/Actions/UseBtn
@onready var split_btn: Button = $Margin/VBox/Tabs/INVENTORY/Split/DetailBox/Actions/SplitBtn
@onready var drop_btn: Button = $Margin/VBox/Tabs/INVENTORY/Split/DetailBox/Actions/DropBtn
@onready var hb_buttons: HBoxContainer = $Margin/VBox/Tabs/INVENTORY/Split/DetailBox/HotbarAssign

@onready var xp_label: Label = $Margin/VBox/Tabs/PROGRESSION/XpLabel
@onready var branch_list: VBoxContainer = $Margin/VBox/Tabs/PROGRESSION/Branches
@onready var craft_box: VBoxContainer = $Margin/VBox/Tabs/CRAFTING

var _inventory: InventoryComponent = null
var _stats: PlayerStats = null
var _slot_indices: Array[int] = []
var _selected_slot: int = -1


func _ready() -> void:
	visible = false
	theme = GenesisTheme.get_theme()
	for h in range(4):
		var btn := hb_buttons.get_child(h) as Button
		if btn:
			var idx := h
			btn.pressed.connect(func() -> void:
				_assign_hotbar(idx)
			)


func bind(inv: InventoryComponent, stats: PlayerStats) -> void:
	_inventory = inv
	_stats = stats
	if _inventory:
		_inventory.inventory_changed.connect(refresh)
		_inventory.hotbar_changed.connect(refresh)
	if _stats:
		_stats.progression_changed.connect(refresh)
	if is_inside_tree():
		ItemIconGenerator.warm_all_async(get_tree(), Callable(self, "refresh"))
	refresh()


func open_panel(tab_idx: int = 0) -> void:
	GenesisTheme.play_ui_sfx(get_tree(), "select")
	visible = true
	if tab_container and tab_idx >= 0 and tab_idx < tab_container.get_tab_count():
		tab_container.current_tab = tab_idx
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	ItemIconGenerator.warm_all_async(get_tree(), Callable(self, "refresh"))
	refresh()


func close_panel() -> void:
	GenesisTheme.play_ui_sfx(get_tree(), "back")
	visible = false
	if not GameState.is_paused:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	closed.emit()


func refresh() -> void:
	if not is_inside_tree() or not _inventory or not visible:
		return
	credits_lbl.text = "CREDITS: %d CR" % _inventory.credits
	item_list.clear()
	_slot_indices.clear()
	for i in range(InventoryComponent.MAX_SLOTS):
		var s := _inventory.slots[i]
		if s.is_empty():
			continue
		var iid := str(s.get("item_id", ""))
		var qty := int(s.get("qty", 0))
		var def := ItemDatabase.get_item(iid)
		if not def:
			continue
		var tag := "  [EQUIPPED]" if (def.weapon_id != "" and def.weapon_id == _inventory.equipped_weapon_id) else ""
		var label := " %s  x%d%s" % [def.display_name, qty, tag]
		var tex := ItemIconGenerator.get_icon(get_tree(), iid)
		item_list.add_item(label, tex)
		item_list.set_item_custom_fg_color(item_list.item_count - 1, GenesisTheme.COL_TEAL if tag != "" else GenesisTheme.COL_BONE)
		_slot_indices.append(i)

	if _selected_slot >= _slot_indices.size():
		_selected_slot = _slot_indices.size() - 1
	elif _selected_slot < 0 and not _slot_indices.is_empty():
		_selected_slot = 0
	_update_detail()
	_refresh_progression()
	_refresh_crafting()


func _on_item_selected(list_idx: int) -> void:
	GenesisTheme.play_ui_sfx(get_tree(), "hover")
	_selected_slot = list_idx
	_update_detail()


func _update_detail() -> void:
	if _selected_slot < 0 or _selected_slot >= _slot_indices.size() or not _inventory:
		detail_title.text = "SELECT AN ITEM"
		detail_stats.text = "NO ITEM SELECTED"
		detail_desc.text = "Inspect recovered supplies, consumables, weapons, and Genesis components."
		preview_icon.texture = null
		use_btn.disabled = true
		split_btn.disabled = true
		drop_btn.disabled = true
		return
	var real_idx := _slot_indices[_selected_slot]
	var s := _inventory.slots[real_idx]
	var iid := str(s.get("item_id", ""))
	var qty := int(s.get("qty", 1))
	var def := ItemDatabase.get_item(iid)
	if not def:
		return
	preview_icon.texture = ItemIconGenerator.get_icon(get_tree(), iid)
	detail_title.text = "%s (x%d)" % [def.display_name, qty]
	detail_stats.text = "%s  //  %s  //  VALUE: %d CR  //  STACK: %d/%d" % [
		ItemDef.Category.keys()[def.category], ItemDef.Rarity.keys()[def.rarity], def.value, qty, def.max_stack
	]
	detail_desc.text = def.description
	use_btn.text = "EQUIP" if def.category == ItemDef.Category.WEAPON else "USE"
	use_btn.disabled = (not def.usable) and (def.category != ItemDef.Category.WEAPON)
	split_btn.disabled = qty < 2
	drop_btn.disabled = def.category == ItemDef.Category.KEY


func _on_use_pressed() -> void:
	if _selected_slot < 0 or _selected_slot >= _slot_indices.size() or not _inventory:
		return
	GenesisTheme.play_ui_sfx(get_tree(), "select")
	_inventory.use_slot(_slot_indices[_selected_slot], _stats)
	refresh()


func _on_split_pressed() -> void:
	if _selected_slot < 0 or _selected_slot >= _slot_indices.size() or not _inventory:
		return
	var real_idx := _slot_indices[_selected_slot]
	var s := _inventory.slots[real_idx]
	var cur := int(s.get("qty", 0))
	if cur < 2:
		return
	var half := cur / 2
	for i in range(InventoryComponent.MAX_SLOTS):
		if _inventory.slots[i].is_empty():
			GenesisTheme.play_ui_sfx(get_tree(), "select")
			_inventory.slots[real_idx]["qty"] = cur - half
			_inventory.slots[i] = {"item_id": str(s["item_id"]), "qty": half}
			_inventory.inventory_changed.emit()
			return


func _on_drop_pressed() -> void:
	if _selected_slot < 0 or _selected_slot >= _slot_indices.size() or not _inventory:
		return
	var real_idx := _slot_indices[_selected_slot]
	var s := _inventory.slots[real_idx]
	var iid := str(s.get("item_id", ""))
	if iid == "":
		return
	GenesisTheme.play_ui_sfx(get_tree(), "back")
	var dropped := _inventory.drop_slot(real_idx, 1)
	if dropped != "":
		drop_requested.emit(dropped, 1)
	refresh()


func _assign_hotbar(hb_idx: int) -> void:
	if _selected_slot < 0 or _selected_slot >= _slot_indices.size() or not _inventory:
		return
	var real_idx := _slot_indices[_selected_slot]
	var iid := str(_inventory.slots[real_idx].get("item_id", ""))
	if iid != "":
		GenesisTheme.play_ui_sfx(get_tree(), "select")
		_inventory.set_hotbar_slot(hb_idx, iid)


func _refresh_crafting() -> void:
	if not craft_box or not _inventory:
		return
	for ch in craft_box.get_children():
		if ch.name != "CraftInfo":
			ch.queue_free()
	var info := craft_box.get_node_or_null("CraftInfo") as Label
	if info:
		info.text = "WORKBENCH LINKED — ALL FIELD & MUNITIONS RECIPES READY" if GameState.near_workbench else "FIELD FABRICATION ACTIVE (VISIT SILAS'S WORKBENCH AT HAVEN FOR MUNITIONS)"

	for r: RecipeDef in CraftingDatabase.get_all():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		var ico := TextureRect.new()
		ico.custom_minimum_size = Vector2(36, 36)
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico.texture = ItemIconGenerator.get_icon(get_tree(), r.output_item_id)
		row.add_child(ico)

		var ing_parts: PackedStringArray = []
		var missing := false
		for iid in r.ingredients.keys():
			var d := ItemDatabase.get_item(str(iid))
			var have := _inventory.get_count(str(iid))
			var need := int(r.ingredients[iid])
			if have < need:
				missing = true
			ing_parts.append("%s %d/%d" % [d.display_name if d else iid, have, need])

		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_size_override("font_size", 16)
		var reason := "READY"
		if r.requires_workbench and not GameState.near_workbench:
			reason = "REQUIRES WORKBENCH"
		elif missing:
			reason = "INSUFFICIENT MATERIALS"
		lbl.text = "%s — %s  [%s]" % [r.display_name, ", ".join(ing_parts), reason]
		lbl.add_theme_color_override("font_color", GenesisTheme.COL_BONE if reason == "READY" else GenesisTheme.COL_MUTED)
		row.add_child(lbl)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(120, 36)
		btn.text = "CRAFT"
		btn.disabled = not CraftingDatabase.can_craft(r, _inventory, GameState.near_workbench)
		var rec := r
		btn.pressed.connect(func() -> void:
			if CraftingDatabase.craft(rec, _inventory, _stats, GameState.near_workbench):
				GenesisTheme.play_ui_sfx(get_tree(), "select")
				GameState.record_toast("Crafted: " + rec.display_name)
				refresh()
		)
		row.add_child(btn)
		craft_box.add_child(row)


func _refresh_progression() -> void:
	if not _stats:
		return
	xp_label.text = "XP: %d / 100   |   SKILL POINTS AVAILABLE: %d" % [_stats.xp, _stats.skill_points]
	for child in branch_list.get_children():
		child.queue_free()

	var defs := [
		["combat", "COMBAT", "+20% Weapon & Melee Damage per Rank"],
		["survival", "SURVIVAL", "+20 Max Health & -15% Hunger/Thirst Decay per Rank"],
		["engineering", "ENGINEERING", "+25 Max Suit Energy & -12% Lamp Drain per Rank"],
		["exploration", "EXPLORATION", "+8% Movement Speed & +12 Max Stamina per Rank"],
	]
	for entry in defs:
		var bid: String = entry[0]
		var rank := int(_stats.levels.get(bid, 0))
		var row := HBoxContainer.new()
		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.text = "%s  [Rank %d / 3]  —  %s" % [entry[1], rank, entry[2]]
		lbl.add_theme_font_size_override("font_size", 17)
		row.add_child(lbl)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(140, 38)
		btn.text = "MAXED" if rank >= 3 else "UPGRADE"
		btn.disabled = (rank >= 3 or _stats.skill_points <= 0)
		btn.pressed.connect(func() -> void:
			GenesisTheme.play_ui_sfx(get_tree(), "select")
			_stats.upgrade_branch(bid)
		)
		row.add_child(btn)
		branch_list.add_child(row)


func _on_close_pressed() -> void:
	close_panel()
