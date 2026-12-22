extends CanvasLayer

const THOUGHT_STATUE := "It isn't a carving... it's a person. Frozen in stone."
const THOUGHT_CAVE := "This water... it's been dripping on me for centuries. It's what dissolved the stone."
const CLUE_STATUE := "How did I break free? Look closely at the cave where I woke up."
const PAPER := Color("f1e7cd")
const PARCHMENT_BG := Color("ebe0c3f5")
const PARCHMENT_BORDER := Color("6e5a3e")
const INK := Color("282018")
const INK_MUTED := Color("5c4b37")

signal craft_requested(recipe: RecipeDef)

var root := Control.new()
var underwater_overlay := ColorRect.new()
var fade_overlay := ColorRect.new()
var dot := Panel.new()
var stamina := Control.new()
var health := Control.new()
var hunger := Control.new()
var thirst := Control.new()
var book := Panel.new()
var craft_panel := Panel.new()
var thought: Label
var hint: Label
var receipt: Label
var action: Label
var place_hint: Label
var hp_time: float = 0
var energy_time: float = 0
var hunger_time: float = 0
var thirst_time: float = 0
var notice_time: float = 0
var thought_time: float = 0
var placement_label: String = "Campfire"

var _book_page_lbl: Label
var _book_title_lbl: Label
var _book_body_lbl: Label
var _book_note_lbl: Label
var _book_prev_btn: Button
var _book_next_btn: Button
var _unlocked_entries: Array[String] = []
var _page_idx: int = 0

var _craft_supplies_lbl: Label
var _craft_rows: Array[Dictionary] = []

const JOURNAL_DATA := {
	"statue": {
		"tag": "01    /    River bend",
		"title": "The figure under the roots",
		"body": "It isn't a carving... it's a person. Frozen in stone.",
		"note": "How did I break free?\nLook closely at the cave where I woke up.",
	},
	"cave": {
		"tag": "02    /    Starting cave  ·  Observation",
		"title": "Mineral reaction on petrified stone",
		"body": "The water seeping from the cave ceiling slowly reacts with the petrified mineral shell, dissolving the stone over centuries.",
		"note": "To test what this water really does—or survive out here in the valley—I will need basic tools and a fire first.",
	},
	"night": {
		"tag": "03    /    First Night  ·  Survival",
		"title": "Shelter and fire",
		"body": "With a timber lean-to shelter and a steady fire secured, the valley's chill is no longer fatal.",
		"note": "Now that basic survival is handled, I am ready to test the cave's mineral water on the petrified statue.",
	},
}


func place(parent: Control, node: Control, anchor: Vector2, offset: Vector2, extent: Vector2) -> void:
	parent.add_child(node)
	node.anchor_left = anchor.x
	node.anchor_right = anchor.x
	node.anchor_top = anchor.y
	node.anchor_bottom = anchor.y
	node.position = parent.size * anchor + offset
	node.size = extent
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE


func label(parent: Control, text: String, size_px: int, anchor: Vector2, offset: Vector2, width: float, centered: bool = true, color: Color = PAPER, height: float = 42.0) -> Label:
	var line := Label.new()
	line.text = text
	line.add_theme_font_override("font", preload("res://assets/fonts/IBMPlexSans.ttf"))
	line.add_theme_font_size_override("font_size", size_px)
	line.add_theme_color_override("font_color", color)
	if parent == root:
		line.add_theme_color_override("font_shadow_color", Color(0, 0, 0, .86))
		line.add_theme_constant_override("shadow_outline_size", 4)
		line.add_theme_constant_override("outline_size", 4)
		line.add_theme_color_override("font_outline_color", Color("12170fe6"))
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	place(parent, line, anchor, offset, Vector2(width, height))
	return line


func strip(node: Control, y: float, color: Color) -> void:
	place(root, node, Vector2(0, 1), Vector2(82, y), Vector2(246, 6))
	var base := ColorRect.new()
	base.color = Color("191d19b8")
	place(node, base, Vector2.ZERO, Vector2(-2, -2), Vector2(250, 10))
	var fill := ColorRect.new()
	fill.color = color
	place(node, fill, Vector2.ZERO, Vector2.ZERO, node.size)


func _ready() -> void:
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE

	underwater_overlay.color = Color(0.06, 0.25, 0.27, 0.0)
	underwater_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	underwater_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(underwater_overlay)

	var style := StyleBoxFlat.new()
	style.bg_color = PAPER
	style.set_corner_radius_all(5)
	style.shadow_size = 3
	style.shadow_color = Color(0, 0, 0, .55)
	dot.add_theme_stylebox_override("panel", style)
	place(root, dot, Vector2(.5, .5), Vector2(-4, -4), Vector2(8, 8))

	strip(stamina, -75, Color("bec9a3"))
	strip(health, -96, Color("bc7965"))
	strip(hunger, -117, Color("c49a5c"))
	strip(thirst, -138, Color("6fa3ad"))

	hint = label(root, "", 32, Vector2(.5, 1), Vector2(-450, -136), 900)
	thought = label(root, THOUGHT_STATUE, 30, Vector2(.5, 1), Vector2(-600, -168), 1200, true, PAPER, 88.0)
	receipt = label(root, "", 28, Vector2(0, 1), Vector2(82, -236), 680, false)
	action = label(root, "", 26, Vector2(.5, .5), Vector2(-350, 31), 700)
	place_hint = label(root, "E / Left Click  ·  Place       |       Esc / Right Click  ·  Cancel", 26, Vector2(.5, 1), Vector2(-480, -136), 960)
	place_hint.hide()

	_build_journal()
	_build_crafting_menu()

	fade_overlay.color = Color(0, 0, 0, 0.0)
	fade_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fade_overlay)

	reset()


func _build_journal() -> void:
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color("1c231fee")
	panel.border_color = Color("b39f76")
	panel.border_width_top = 3
	panel.border_width_bottom = 1
	panel.shadow_size = 25
	panel.shadow_color = Color(0, 0, 0, .38)
	book.add_theme_stylebox_override("panel", panel)
	place(root, book, Vector2(.5, .5), Vector2(-427, -254), Vector2(854, 508))
	book.mouse_filter = Control.MOUSE_FILTER_STOP

	label(book, "F I E L D    J O U R N A L", 22, Vector2.ZERO, Vector2(58, 42), 505, false, Color("d4bb87"))
	_book_page_lbl = label(book, "01    /    River bend", 20, Vector2.ZERO, Vector2(460, 42), 338, false, PAPER)
	_book_page_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_book_title_lbl = label(book, "", 41, Vector2.ZERO, Vector2(58, 110), 740, false, PAPER, 56.0)
	_book_body_lbl = label(book, "", 25, Vector2.ZERO, Vector2(58, 186), 740, false, PAPER, 96.0)
	_book_note_lbl = label(book, "", 27, Vector2.ZERO, Vector2(58, 294), 740, false, Color("d5dcb5"), 108.0)

	label(book, "J  ·  Close", 21, Vector2.ZERO, Vector2(58, 434), 220, false)

	_book_prev_btn = _make_book_btn("<  Prev", Vector2(560, 428), Vector2(105, 36))
	_book_prev_btn.pressed.connect(func() -> void: turn_page(-1))
	_book_next_btn = _make_book_btn("Next  >", Vector2(685, 428), Vector2(105, 36))
	_book_next_btn.pressed.connect(func() -> void: turn_page(1))


func _make_book_btn(txt: String, pos: Vector2, ext: Vector2) -> Button:
	var btn := Button.new()
	btn.text = txt
	btn.position = pos
	btn.size = ext
	btn.add_theme_font_override("font", preload("res://assets/fonts/IBMPlexSans.ttf"))
	btn.add_theme_font_size_override("font_size", 18)
	btn.add_theme_color_override("font_color", Color("d4bb87"))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("2a332dd8")
	sb.border_color = Color("8c7b58")
	sb.set_border_width_all(1)
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", sb)
	btn.add_theme_stylebox_override("pressed", sb)
	book.add_child(btn)
	return btn


func _build_crafting_menu() -> void:
	var recipes: Array[RecipeDef] = CraftingDatabase.get_primitive_recipes()
	var panel_h: float = 210.0 + float(recipes.size()) * 120.0
	var panel := StyleBoxFlat.new()
	panel.bg_color = PARCHMENT_BG
	panel.border_color = PARCHMENT_BORDER
	panel.set_border_width_all(2)
	panel.set_corner_radius_all(3)
	panel.shadow_size = 24
	panel.shadow_color = Color(0, 0, 0, .42)
	craft_panel.add_theme_stylebox_override("panel", panel)
	place(root, craft_panel, Vector2(.5, .5), Vector2(-390, -panel_h * 0.5), Vector2(780, panel_h))
	craft_panel.mouse_filter = Control.MOUSE_FILTER_STOP

	label(craft_panel, "P R I M I T I V E   C R A F T I N G", 22, Vector2.ZERO, Vector2(46, 32), 688, false, INK_MUTED)
	var rule := ColorRect.new()
	rule.color = Color("6e5a3e66")
	place(craft_panel, rule, Vector2.ZERO, Vector2(46, 70), Vector2(688, 2))

	_craft_supplies_lbl = label(craft_panel, "", 20, Vector2.ZERO, Vector2(46, 86), 688, false, INK_MUTED, 36.0)

	for idx: int in recipes.size():
		var r: RecipeDef = recipes[idx]
		var y_off: float = 138.0 + float(idx) * 120.0
		var card := Panel.new()
		var cstyle := StyleBoxFlat.new()
		cstyle.bg_color = Color("e2d4b0cc")
		cstyle.border_color = Color("967f5c")
		cstyle.set_border_width_all(1)
		cstyle.set_corner_radius_all(2)
		card.add_theme_stylebox_override("panel", cstyle)
		place(craft_panel, card, Vector2.ZERO, Vector2(46, y_off), Vector2(688, 104))

		label(card, r.display_name, 27, Vector2.ZERO, Vector2(22, 13), 420, false, INK, 38.0)
		var ing_lbl := label(card, "", 19, Vector2.ZERO, Vector2(22, 55), 480, false, INK_MUTED, 34.0)

		var btn := Button.new()
		btn.text = "Place" if r.is_placeable else "Craft"
		btn.position = Vector2(526, 25)
		btn.size = Vector2(140, 52)
		btn.add_theme_font_override("font", preload("res://assets/fonts/IBMPlexSans.ttf"))
		btn.add_theme_font_size_override("font_size", 22)
		card.add_child(btn)
		btn.pressed.connect(func() -> void: craft_requested.emit(r))

		_craft_rows.append({"recipe": r, "ing_lbl": ing_lbl, "btn": btn})

	label(craft_panel, "C / Tab / Esc  ·  Close", 19, Vector2.ZERO, Vector2(46, panel_h - 52.0), 400, false, INK_MUTED)


func refresh_crafting(inv: InventoryComponent) -> void:
	if not inv:
		return
	_craft_supplies_lbl.text = "Flint: %d   ·   Stick: %d   ·   Vine: %d   ·   Wood Log: %d" % [
		inv.get_count("flint"),
		inv.get_count("dry_stick"),
		inv.get_count("vine"),
		inv.get_count("wood_log"),
	]
	for row: Dictionary in _craft_rows:
		var r: RecipeDef = row["recipe"]
		var ing_lbl: Label = row["ing_lbl"]
		var btn: Button = row["btn"]
		var parts: Array[String] = []
		for iid: String in r.ingredients.keys():
			var need: int = int(r.ingredients[iid])
			var have: int = inv.get_count(iid)
			var title: String = "Flint Stone" if iid == "flint" else ItemDatabase.get_item(iid).display_name
			parts.append("%d/%d %s" % [have, need, title])
		ing_lbl.text = "   +   ".join(parts)

		var ok: bool = CraftingDatabase.can_craft(r, inv, false)
		btn.disabled = not ok
		var bstyle := StyleBoxFlat.new()
		bstyle.bg_color = Color("5b6e42") if ok else Color("c9bc9d")
		bstyle.border_color = Color("43532f") if ok else Color("8c7b5d")
		bstyle.set_border_width_all(1)
		bstyle.set_corner_radius_all(2)
		btn.add_theme_stylebox_override("normal", bstyle)
		btn.add_theme_stylebox_override("hover", bstyle)
		btn.add_theme_stylebox_override("disabled", bstyle)
		btn.add_theme_color_override("font_color", PAPER if ok else Color("75654f"))
		btn.add_theme_color_override("font_disabled_color", Color("75654f"))


func unlock_journal_entry(entry_id: String) -> void:
	if not JOURNAL_DATA.has(entry_id):
		return
	if not _unlocked_entries.has(entry_id):
		_unlocked_entries.append(entry_id)
	_page_idx = _unlocked_entries.find(entry_id)
	_refresh_journal_page()


func get_unlocked_entries() -> Array[String]:
	return _unlocked_entries.duplicate()


func turn_page(delta: int) -> void:
	if _unlocked_entries.size() <= 1:
		return
	_page_idx = posmod(_page_idx + delta, _unlocked_entries.size())
	_refresh_journal_page()


func _refresh_journal_page() -> void:
	if _unlocked_entries.is_empty():
		return
	_page_idx = clampi(_page_idx, 0, _unlocked_entries.size() - 1)
	var key: String = _unlocked_entries[_page_idx]
	var data: Dictionary = JOURNAL_DATA[key]
	_book_page_lbl.text = data["tag"]
	_book_title_lbl.text = data["title"]
	_book_body_lbl.text = data["body"]
	_book_note_lbl.text = data["note"]
	var multi: bool = _unlocked_entries.size() > 1
	_book_prev_btn.visible = multi
	_book_next_btn.visible = multi


func show_thought(text: String, duration: float = 5.2) -> void:
	thought.text = text
	thought_time = duration


func set_place_hint_name(item_title: String) -> void:
	placement_label = item_title
	place_hint.text = "E / Left Click  ·  Place %s       |       Esc / Right Click  ·  Cancel" % item_title


func reset() -> void:
	book.hide()
	craft_panel.hide()
	place_hint.hide()
	underwater_overlay.color.a = 0.0
	fade_overlay.color.a = 0.0
	_unlocked_entries.clear()
	_page_idx = 0
	for elem: Control in [health, stamina, hunger, thirst, thought, hint, dot, receipt, action]:
		elem.modulate.a = 0
	notice_time = 0
	thought_time = 0
	hp_time = 0
	energy_time = 0
	hunger_time = 0
	thirst_time = 0


func fade(node: Control, show_now: bool, dt: float, speed: float = 2.4) -> void:
	node.modulate.a = move_toward(node.modulate.a, 1.0 if show_now else 0.0, dt * speed)


func tick(stats: PlayerStats, dt: float, underwater: bool = false) -> void:
	hp_time -= dt
	energy_time -= dt
	hunger_time -= dt
	thirst_time -= dt
	notice_time -= dt
	thought_time -= dt
	if stats.health < stats.max_health:
		hp_time = 4
	if stats.stamina < stats.max_stamina:
		energy_time = 3

	var h_pct: float = stats.hunger / maxf(1.0, stats.config.max_hunger)
	var t_pct: float = stats.hydration / maxf(1.0, stats.config.max_hydration)
	stamina.get_child(1).size.x = stamina.size.x * clampf(stats.stamina / stats.max_stamina, 0.0, 1.0)
	health.get_child(1).size.x = health.size.x * clampf(stats.health / stats.max_health, 0.0, 1.0)
	hunger.get_child(1).size.x = hunger.size.x * clampf(h_pct, 0.0, 1.0)
	thirst.get_child(1).size.x = thirst.size.x * clampf(t_pct, 0.0, 1.0)

	fade(stamina, energy_time > 0, dt, 1.75)
	fade(health, hp_time > 0, dt, 1.75)
	fade(hunger, stats.hunger < 70.0 or hunger_time > 0.0, dt, 1.4)
	fade(thirst, stats.hydration < 70.0 or thirst_time > 0.0, dt, 1.4)
	fade(receipt, notice_time > 0, dt)
	underwater_overlay.color.a = move_toward(underwater_overlay.color.a, 0.40 if underwater else 0.0, dt * 6.0)
