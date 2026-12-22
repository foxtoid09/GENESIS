extends CanvasLayer

const THOUGHT_STATUE := "It isn't a carving... it's a person. Frozen in stone."
const THOUGHT_CAVE := "This water... it's been dripping on me for centuries. It's what dissolved the stone."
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
var craft_panel := Panel.new()
var chill := ColorRect.new()
var founded: Label
var memory: Label
var memory_time: float = 0.0
var thought: Label
var hint: Label
var receipt: Label
var craft_footer: Label
var gear: Label
var gear_time: float = 0
var portrait := ColorRect.new()
const INSTRUCTIONS := {
	"move": "WASD — Move  ·  Mouse — Look",
	"stride": "Shift — Sprint  ·  Space — Jump",
	"gather": "E or Left Click — Gather / Inspect",
	"berries": "B — Eat Wild Berries",
	"craft": "C — Open Crafting",
	"hatchet": "1 — Equip Hatchet  ·  Left Click — Chop Saplings",
	"place": "Left Click — Place  ·  E — Light / Rest",
	"rack": "Left Click — Place Timber Rack",
	"recall": "H — Current Thought",
}
var pending: Array[String] = []
var learned: Array[String] = []
var active_hint: String = ""
var hint_elapsed: Dictionary = {}
var hp_time: float = 0
var energy_time: float = 0
var hunger_time: float = 0
var thirst_time: float = 0
var notice_time: float = 0
var thought_time: float = 0

var _craft_supplies_lbl: Label
var _craft_rows: Array[Dictionary] = []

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

	chill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(chill)
	chill.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var edge := ShaderMaterial.new()
	edge.shader = preload("res://awakening/Chill.gdshader")
	chill.material = edge
	chill.hide()
	founded = label(root, "HAVEN — Founded", 39, Vector2(.5,.28), Vector2(-480,0), 960, true, PAPER, 67)
	founded.modulate.a = 0.0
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

	hint = label(root, "", 30, Vector2(.5, 1), Vector2(0, -142), 0, true, PAPER, 62)
	hint.autowrap_mode = TextServer.AUTOWRAP_OFF
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hint.add_theme_constant_override("outline_size",1)
	hint.add_theme_constant_override("shadow_outline_size",1)
	var wash := StyleBoxFlat.new()
	wash.bg_color = Color("101713bd")
	wash.set_corner_radius_all(8)
	wash.content_margin_left = 27
	wash.content_margin_right = 27
	hint.add_theme_stylebox_override("normal",wash)
	memory = label(root, "", 25, Vector2(.5, 1), Vector2(-610, -75), 1220, true, Color("e7dabe"))
	thought = label(root, THOUGHT_STATUE, 30, Vector2(.5, 1), Vector2(-600, -168), 1200, true, PAPER, 88.0)
	receipt = label(root, "", 28, Vector2(0, 1), Vector2(82, -236), 680, false)
	gear = label(root,"",23,Vector2(1,1),Vector2(-514,-102),444,false)
	gear.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	gear.modulate.a = 0
	_build_crafting_menu()
	root.add_child(portrait)
	portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vignette := ShaderMaterial.new()
	vignette.shader = preload("res://awakening/Portrait.gdshader")
	portrait.material = vignette
	portrait.hide()

	fade_overlay.color = Color(0, 0, 0, 0.0)
	fade_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fade_overlay)

	reset()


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

		label(card, str(idx + 1) + "    " + r.display_name, 27, Vector2.ZERO, Vector2(22, 13), 420, false, INK, 38.0)
		var ing_lbl := label(card, "", 19, Vector2.ZERO, Vector2(22, 55), 480, false, INK_MUTED, 34.0)

		var btn := Button.new()
		btn.text = "Place" if r.is_placeable else "Craft"
		btn.position = Vector2(526, 25)
		btn.size = Vector2(140, 52)
		btn.add_theme_font_override("font", preload("res://assets/fonts/IBMPlexSans.ttf"))
		btn.add_theme_font_size_override("font_size", 22)
		card.add_child(btn)
		preload("res://awakening/MenuMotion.gd").wire(btn)
		btn.pressed.connect(func() -> void: craft_requested.emit(r))

		_craft_rows.append({"recipe": r, "card": card, "ing_lbl": ing_lbl, "btn": btn})

	craft_footer = label(craft_panel, "C / Tab / Esc  ·  Close", 19, Vector2.ZERO, Vector2(46, panel_h - 52.0), 400, false, INK_MUTED)


func refresh_crafting(inv: InventoryComponent, lit_fire: bool = false, carpenter: bool = false) -> void:
	if not inv:
		return
	_craft_supplies_lbl.text = "Flint: %d   ·   Stick: %d   ·   Vine: %d   ·   Wood Log: %d" % [
		inv.get_count("flint"),
		inv.get_count("dry_stick"),
		inv.get_count("vine"),
		inv.get_count("wood_log"),
	]
	var panel_height: float = 210 + 120 * (_craft_rows.size() - (0 if carpenter else 1))
	craft_panel.size.y = panel_height
	craft_panel.position.y = (root.size.y - panel_height)*.5
	craft_footer.position.y = panel_height-52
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

		row.card.visible = carpenter or r.output_item_id != "timber_rack"
		if r.output_item_id == "revival_poultice" and not lit_fire:
			ing_lbl.text += "  ·  Needs lit fire"
		var ok: bool = CraftingDatabase.can_craft(r, inv, false, lit_fire, carpenter)
		btn.disabled = not ok
		var bstyle := StyleBoxFlat.new()
		bstyle.bg_color = Color("5b6e42") if ok else Color("c9bc9d")
		bstyle.border_color = Color("43532f") if ok else Color("8c7b5d")
		bstyle.set_border_width_all(1)
		bstyle.set_corner_radius_all(2)
		btn.add_theme_stylebox_override("normal", bstyle)
		var hover: StyleBoxFlat = bstyle.duplicate()
		hover.bg_color = Color("405734")
		btn.add_theme_stylebox_override("hover", hover)
		btn.add_theme_stylebox_override("pressed", hover)
		btn.add_theme_stylebox_override("disabled", bstyle)
		btn.add_theme_color_override("font_color", PAPER if ok else Color("75654f"))
		btn.add_theme_color_override("font_disabled_color", Color("75654f"))


func equipment(item: String, held: bool = false) -> void:
	gear.text = ("In hand   ·   " if held else "In pack   ·   ") + item
	gear_time = 3.2


func remember(text: String) -> void:
	memory.text = text
	memory_time = 4.0


func show_thought(text: String, duration: float = 5.2) -> void:
	thought.text = text
	thought_time = duration


func suggest(id: String) -> void:
	if not learned.has(id) and not pending.has(id):
		pending.append(id)


func complete(id: String) -> void:
	pending.erase(id)
	if not learned.has(id):
		learned.append(id)


func hint_state() -> Dictionary:
	return {"done":learned.duplicate(), "pending":pending.duplicate(), "timers":hint_elapsed.duplicate()}


func restore_hints(flags: Dictionary) -> void:
	clear_hints()
	var data: Dictionary = flags.get("controls", {})
	if not data.is_empty():
		learned.assign(data.get("done", []))
		pending.assign(data.get("pending", []))
		hint_elapsed = data.get("timers", {}).duplicate()
		return
	# Avoid replaying basic controls for established saves.
	if flags.get("explored", false):
		complete("move")
		complete("stride")
	if flags.get("crafting_unlocked", false):
		complete("gather")
		suggest("craft")
	if flags.get("first_tool_crafted", false):
		complete("craft")
	if flags.get("statue_inspected", false):
		complete("recall")


func clear_hints() -> void:
	learned.clear()
	pending.clear()
	hint_elapsed.clear()
	active_hint = ""
	hint.modulate.a = 0


func _next_hint(context: String, placement: String) -> String:
	if context == "E — Talk" and placement.is_empty():
		return "context"
	if placement != "":
		return "rack" if placement == "timber_rack" else "place"
	# A temporary lesson can interrupt an unfinished one without discarding it.
	for id: String in ["recall", "hatchet", "craft", "berries"]:
		if not pending.has(id):
			continue
		if context.is_empty() or id in ["recall", "berries"] or float(hint_elapsed.get(id, 0)) < 3.0:
			return id
	if context != "":
		if pending.has("gather"):
			return "gather"
		if context == "Left Click — Chop Sapling" and pending.has("hatchet"):
			return "hatchet"
		return "context"
	return pending.back() if not pending.is_empty() else ""


func present_hint(dt: float, context: String, placement: String, blocked: bool) -> void:
	if not blocked and pending.has("berries") and hint_elapsed.has("berries"):
		hint_elapsed.berries += dt
		if hint_elapsed.berries >= 6.0:
			complete("berries")
	var next: String = "" if blocked else _next_hint(context, placement)
	var message: String = context if next == "context" else str(INSTRUCTIONS.get(next, ""))
	if active_hint != next or hint.text != message:
		fade(hint, false, dt, 7.5)
		if hint.modulate.a > 0.0:
			return
		active_hint = next
		hint.text = message
		hint.size = Vector2(0,62)
		hint.position.x = (root.size.x - hint.size.x) * .5
	if next.is_empty():
		return
	fade(hint, true, dt, 4.8)
	if next == "berries" and not hint_elapsed.has(next):
		hint_elapsed[next] = 0.0
	if next in ["recall", "hatchet", "craft"]:
		hint_elapsed[next] = float(hint_elapsed.get(next,0.0)) + dt
		if next == "recall" and hint_elapsed[next] >= 4.0:
			complete(next)


func reset() -> void:
	gear_time = 0
	gear.modulate.a = 0
	portrait.hide()
	chill.hide()
	founded.modulate.a = 0.0
	craft_panel.hide()
	active_hint = ""
	underwater_overlay.color.a = 0.0
	fade_overlay.color.a = 0.0
	for elem: Control in [health, stamina, hunger, thirst, thought, hint, dot, receipt]:
		elem.modulate.a = 0
	notice_time = 0
	memory_time = 0.0
	memory.modulate.a = 0.0
	thought_time = 0
	hp_time = 0
	energy_time = 0
	hunger_time = 0
	thirst_time = 0


func fade(node: Control, show_now: bool, dt: float, speed: float = 2.4) -> void:
	node.modulate.a = move_toward(node.modulate.a, 1.0 if show_now else 0.0, dt * speed)


func tick(stats: PlayerStats, dt: float, underwater: bool = false) -> void:
	gear_time -= dt
	fade(gear,gear_time > 0,dt,3.0)
	hp_time -= dt
	energy_time -= dt
	hunger_time -= dt
	thirst_time -= dt
	notice_time -= dt
	memory_time -= dt
	fade(memory, memory_time > 0.0, dt, 3.2)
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
