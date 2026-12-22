extends Panel
## Stacks are a proposal. Only FirstSteps commits a craft or placement.
signal craft_requested(recipe: RecipeDef)

const Motion := preload("res://awakening/MenuMotion.gd")
const MATERIALS := ["flint","dry_stick","vine","wood_log","wild_berries","wood_vessel","mineral_brine","ancient_resin"]
const INK := Color("30271e")
var discovered_recipes: Array[String] = []
var stacks: Dictionary = {}
var items: Dictionary = {}
var slots: Array[Button] = []
var designs: Dictionary = {}
var combine := Button.new()
var feedback := Label.new()
var remaining: float = 0.0
var inventory: InventoryComponent
var hot: bool
var builder: bool
var empty: Label


func _style(tint: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = tint
	box.set_corner_radius_all(6)
	box.set_border_width_all(1)
	box.border_color = Color("846f4c80")
	return box


func _type(control: Control, rect: Rect2, px: int) -> void:
	add_child(control)
	control.position = rect.position
	control.size = rect.size
	control.add_theme_font_override("font", preload("res://assets/fonts/IBMPlexSans.ttf"))
	control.add_theme_font_size_override("font_size", px)
	control.add_theme_color_override("font_color", INK)


func _heading(text: String, x: int, y: int, px: int = 24) -> Label:
	var label := Label.new()
	label.text = text
	_type(label,Rect2(x,y,0,36),px)
	return label


func _button(btn: Button, rect: Rect2, action: Callable, primary: bool = false) -> void:
	_type(btn,rect,23)
	btn.focus_mode = Control.FOCUS_NONE
	for state: String in ["normal","hover","pressed","disabled"]:
		var tint := Color("dac9a7") if state == "normal" else Color("f6eacb")
		if primary:
			tint = Color("35493a") if state == "normal" else Color("50674f")
		if state == "disabled":
			tint = Color("ddcfb480")
		btn.add_theme_stylebox_override(state,_style(tint))
		var key: String = "font_color" if state == "normal" else "font_"+state+"_color"
		btn.add_theme_color_override(key,Color("796c55") if state == "disabled" else Color("fff6db") if primary else INK)
	btn.pressed.connect(action)
	Motion.wire(btn)


func _ready() -> void:
	var paper := _style(Color("ebe0c3fc"))
	paper.shadow_size = 22
	paper.shadow_color = Color("100e0b66")
	add_theme_stylebox_override("panel",paper)
	var title: Label = _heading("Experiment",403,30,46)
	title.add_theme_font_override("font",preload("res://assets/fonts/Cinzel.ttf"))
	_heading("I N V E N T O R Y",48,48)
	_heading("Click to add one   ·   Click a slot to remove one",405,102,22)
	_heading("K N O W N   D E S I G N S",405,450)
	empty = _heading("No designs discovered yet.",405,510,22)
	_heading("C  /  Esc    Close",48,642,21)
	for id: String in MATERIALS:
		var btn := Button.new()
		items[id] = btn
		_button(btn,Rect2(48,0,282,55),_add.bind(id))
	for i: int in 3:
		var slot := Button.new()
		slots.append(slot)
		_button(slot,Rect2(405+i*251,160,232,108),_remove.bind(i))
	combine.text = "Combine"
	_button(combine,Rect2(405,288,734,62),_attempt,true)
	_type(feedback,Rect2(405,363,735,78),24)
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for recipe: RecipeDef in CraftingDatabase.get_primitive_recipes():
		var btn := Button.new()
		designs[recipe.id] = btn
		_button(btn,Rect2(0,0,232,68),_repeat.bind(recipe))


func _draw() -> void:
	draw_line(Vector2(366,50),Vector2(366,654),Color("73593766"),2)
	if hot:
		draw_set_transform(Vector2(1108,80))
		draw_colored_polygon(PackedVector2Array([Vector2(-18,0),Vector2(-13,-22),Vector2(-8,-10),Vector2(3,-39),Vector2(18,-5),Vector2(14,8),Vector2(0,15),Vector2(-12,11)]),Color("a74e26"))
		draw_circle(Vector2(0,4),9,Color("ffcb70"))


func available_materials(inv: InventoryComponent) -> Array:
	return MATERIALS.filter(func(id: String) -> bool: return inv.has_item(id))


func refresh(inv: InventoryComponent, lit: bool, carpenter: bool) -> void:
	inventory = inv
	hot = lit
	builder = carpenter
	stacks.clear()
	_update_slots()
	queue_redraw()
	var index: int = 0
	for recipe: RecipeDef in CraftingDatabase.get_primitive_recipes():
		var btn: Button = designs[recipe.id]
		btn.visible = discovered_recipes.has(recipe.id)
		if not btn.visible:
			btn.text = ""
			continue
		btn.position = Vector2(405+251*(index%3),506+79*floori(index/3.0))
		btn.text = recipe.display_name
		index += 1
	empty.visible = index == 0


func _update_slots() -> void:
	remaining = 0
	feedback.text = ""
	combine.disabled = stacks.is_empty()
	var y: int = 105
	for id: String in items:
		var btn: Button = items[id]
		var count: int = inventory.get_count(id)
		btn.visible = count > 0
		if count == 0:
			continue
		var available: int = maxi(0,count - int(stacks.get(id,0)))
		btn.text = "%s   × %d" % [ItemDatabase.get_item(id).display_name,available]
		btn.position.y = y
		btn.disabled = available == 0 or (stacks.size() == 3 and not stacks.has(id))
		y += 65
	for i: int in slots.size():
		slots[i].disabled = i >= stacks.size()
		slots[i].text = "·"
		if not slots[i].disabled:
			var id: String = stacks.keys()[i]
			slots[i].text = "%s\n× %d" % [ItemDatabase.get_item(id).display_name,stacks[id]]


func _add(id: String) -> void:
	if items[id].disabled or not items[id].visible:
		return
	stacks[id] = int(stacks.get(id,0)) + 1
	_update_slots()


func _remove(i: int) -> void:
	if i < stacks.size():
		var id: String = stacks.keys()[i]
		stacks[id] -= 1
		if stacks[id] == 0:
			stacks.erase(id)
		_update_slots()


func _repeat(recipe: RecipeDef) -> void:
	if discovered_recipes.has(recipe.id):
		stacks = recipe.ingredients.duplicate()
		_update_slots()
		_attempt()


func _attempt() -> void:
	var recipe: RecipeDef = CraftingDatabase.match_experiment(stacks,builder)
	if recipe and CraftingDatabase.can_craft(recipe,inventory,false,hot,builder):
		craft_requested.emit(recipe)
		return
	feedback.text = CraftingDatabase.experiment_feedback(stacks,hot).replace(". It needs", ".\nIt needs")
	if recipe and (hot or recipe.id != "heat_resin"):
		feedback.text = "I don't have enough of everything."
	feedback.modulate.a = 1
	remaining = 6


func _process(dt: float) -> void:
	if remaining > 0:
		remaining = maxf(0,remaining-dt)
		feedback.modulate.a = smoothstep(0,.55,remaining)
