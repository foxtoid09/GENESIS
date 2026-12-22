class_name DialogueUI
extends PanelContainer
## Restrained cinematic NPC dialogue & merchant trade strip leaving the world & NPC visible.

signal closed

@onready var speaker_label: Label = $Margin/VBox/Header/SpeakerLabel
@onready var faction_label: Label = $Margin/VBox/Header/FactionLabel
@onready var body_label: Label = $Margin/VBox/BodyLabel
@onready var choices_box: VBoxContainer = $Margin/VBox/ChoicesBox
@onready var trade_box: VBoxContainer = $Margin/VBox/TradeBox
@onready var credits_label: Label = $Margin/VBox/TradeBox/CreditsLabel
@onready var merchant_list: VBoxContainer = $Margin/VBox/TradeBox/Lists/MerchantCol/MerchantItems
@onready var player_list: VBoxContainer = $Margin/VBox/TradeBox/Lists/PlayerCol/PlayerItems

var _parchment: bool = false
var _npc: NpcController = null
var _tree: Dictionary = {}
var _inv: InventoryComponent = null
var _stats: PlayerStats = null


func _ready() -> void:
	visible = false
	theme = GenesisTheme.get_theme()
	SettingsManager.settings_changed.connect(_apply_subtitle_prefs)


func _apply_subtitle_prefs() -> void:
	var sizes := [16, 20, 25]
	if body_label:
		body_label.add_theme_font_size_override("font_size", sizes[clampi(SettingsManager.subtitle_size, 0, 2)])
	var sb := get_theme_stylebox("panel") as StyleBoxFlat
	if sb:
		var c := sb.duplicate() as StyleBoxFlat
		c.bg_color.a = clampf(maxf(0.45, SettingsManager.subtitle_bg_opacity), 0.45, 0.96)
		add_theme_stylebox_override("panel", c)


func open_dialogue(npc: NpcController, inv: InventoryComponent, stats: PlayerStats) -> void:
	GenesisTheme.play_ui_sfx(get_tree(), "select")
	_npc = npc
	if _npc:
		_npc.is_talking = true
	_inv = inv
	_stats = stats
	_tree = DialogueData.get_tree_for(npc.npc_id)
	visible = true
	trade_box.visible = false
	choices_box.visible = true
	offset_top = -370.0
	_apply_subtitle_prefs()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	speaker_label.text = "%s  //  %s" % [npc.display_name.to_upper(), npc.role_title]
	faction_label.text = "%s (Rep: %+d)" % [npc.faction_name, npc.relationship]
	QuestManager.report_event("talk", npc.npc_id, 1)
	_show_node(str(_tree.get("root", "start")))


func open_haven(id: String) -> void:
	_parchment = true
	_tree = DialogueData.haven_tree(id)
	trade_box.hide()
	choices_box.show()
	$Margin/VBox/Header/CloseBtn.hide()
	speaker_label.text = id.capitalize()
	faction_label.text = "Forager" if id == "mira" else "Carpenter"
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color("ebe0c3fa")
	paper.set_border_width_all(2)
	paper.border_color = Color("6e5a3e")
	paper.shadow_size = 18
	add_theme_stylebox_override("panel", paper)
	for line: Label in [speaker_label, faction_label, body_label]:
		line.add_theme_font_override("font", preload("res://assets/fonts/IBMPlexSans.ttf"))
		line.add_theme_color_override("font_color", Color("36291d"))
		line.add_theme_font_size_override("font_size", 27 if line == speaker_label else 23)
	offset_top = -316
	_show_node("start")
	preload("res://awakening/MenuMotion.gd").fade(self,true,.24)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _show_node(node_id: String) -> void:
	var nodes: Dictionary = _tree.get("nodes", {})
	if not nodes.has(node_id):
		close_dialogue()
		return
	var node: Dictionary = nodes[node_id]
	body_label.text = str(node.get("text", ""))
	for c in choices_box.get_children():
		choices_box.remove_child(c)
		c.queue_free()

	for ch: Dictionary in node.get("choices", []):
		var req_item := str(ch.get("req_item", ""))
		if req_item != "":
			if req_item == "bio_sample":
				if not _inv or not _inv.has_item("bio_sample", 2) or not QuestManager.active_quests.has("q_side_nara"):
					continue
			elif not _inv or not _inv.has_item(req_item, 1):
				continue

		if _parchment:
			var btn := Button.new()
			btn.text = ch.label
			btn.custom_minimum_size.y = 52
			btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			btn.add_theme_font_override("font", preload("res://assets/fonts/IBMPlexSans.ttf"))
			btn.add_theme_font_size_override("font_size", 22)
			for state: String in ["normal", "hover", "pressed", "focus"]:
				var style := StyleBoxFlat.new()
				style.bg_color = Color("deceaa") if state == "normal" else Color("c8b78c")
				style.content_margin_left = 18
				btn.add_theme_stylebox_override(state, style)
				btn.add_theme_color_override("font_color" if state == "normal" else "font_" + state + "_color", Color("382c1d"))
			preload("res://awakening/MenuMotion.gd").wire(btn)
			btn.pressed.connect(_on_choice_pressed.bind(ch))
			choices_box.add_child(btn)
			continue
		var item := NavMenuItem.new()
		item.text = str(ch.get("label", "..."))
		item.highlight_width = 1100.0
		item.custom_minimum_size = Vector2(1100.0, 42.0)
		item.font_size = 17
		item.text_inset_x = 20.0
		var choice := ch
		item.pressed.connect(func() -> void:
			_on_choice_pressed(choice)
		)
		choices_box.add_child(item)


func _on_choice_pressed(choice: Dictionary) -> void:
	if _npc and choice.has("rel"):
		_npc.relationship += int(choice["rel"])
		faction_label.text = "%s (Rep: %+d)" % [_npc.faction_name, _npc.relationship]

	var sq := str(choice.get("start_quest", ""))
	if sq != "":
		QuestManager.start_quest(sq)

	if str(choice.get("req_item", "")) == "bio_sample" and _inv and _inv.remove_item("bio_sample", 2):
		QuestManager.report_event("talk", "npc_nara", 1)
		QuestManager.report_event("collect", "bio_sample", 2)

	if bool(choice.get("open_trade", false)):
		_open_trade()
		return

	var next_id := str(choice.get("next", ""))
	if next_id == "":
		close_dialogue()
	else:
		_show_node(next_id)


func _open_trade() -> void:
	choices_box.visible = false
	trade_box.visible = true
	offset_top = -520.0
	body_label.text = "Trade equipment, medical supplies, and salvage with %s." % (_npc.display_name if _npc else "Merchant")
	_refresh_trade()


func _refresh_trade() -> void:
	if not _inv or not _npc:
		return
	credits_label.text = "AVAILABLE CREDITS: %d CR" % _inv.credits
	for ch in merchant_list.get_children():
		ch.queue_free()
	for ch in player_list.get_children():
		ch.queue_free()

	for entry: Dictionary in _npc.trade_stock:
		var iid := str(entry.get("item_id", ""))
		var qty := int(entry.get("qty", 1))
		var def := ItemDatabase.get_item(iid)
		if not def:
			continue
		var price := maxi(4, def.value) * qty
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.text = "BUY %s x%d  —  %d CR" % [def.display_name, qty, price] + ("  [INSUFFICIENT CREDITS]" if _inv.credits < price else "")
		btn.disabled = _inv.credits < price
		btn.pressed.connect(func() -> void:
			if _inv.credits >= price and _inv.add_item(iid, qty) < qty:
				GenesisTheme.play_ui_sfx(get_tree(), "select")
				_inv.credits -= price
				_refresh_trade()
		)
		merchant_list.add_child(btn)

	for s: Dictionary in _inv.slots:
		if s.is_empty():
			continue
		var iid := str(s.get("item_id", ""))
		var def := ItemDatabase.get_item(iid)
		if not def or def.value <= 0 or def.category == ItemDef.Category.KEY:
			continue
		var sell_val := maxi(2, int(round(def.value * 0.6)))
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.text = "SELL %s  (+%d CR)" % [def.display_name, sell_val]
		btn.pressed.connect(func() -> void:
			if _inv.remove_item(iid, 1):
				GenesisTheme.play_ui_sfx(get_tree(), "select")
				_inv.credits += sell_val
				_refresh_trade()
		)
		player_list.add_child(btn)


func _on_trade_back_pressed() -> void:
	GenesisTheme.play_ui_sfx(get_tree(), "back")
	trade_box.visible = false
	choices_box.visible = true
	offset_top = -370.0
	_show_node("start")


func close_dialogue() -> void:
	if _parchment:
		for choice: Button in choices_box.get_children():
			choice.disabled = true
		await preload("res://awakening/MenuMotion.gd").fade(self,false,.08).finished
		closed.emit()
		return
	if _npc:
		_npc.is_talking = false
		_npc = null
	GenesisTheme.play_ui_sfx(get_tree(), "back")
	visible = false
	if not GameState.is_paused:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	closed.emit()
