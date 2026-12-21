class_name DialogueUI
extends PanelContainer
## Branching NPC dialogue & integrated merchant trading panel.

signal closed

@onready var speaker_label: Label = $Margin/VBox/Header/SpeakerLabel
@onready var faction_label: Label = $Margin/VBox/Header/FactionLabel
@onready var body_label: Label = $Margin/VBox/BodyLabel
@onready var choices_box: VBoxContainer = $Margin/VBox/ChoicesBox
@onready var trade_box: VBoxContainer = $Margin/VBox/TradeBox
@onready var credits_label: Label = $Margin/VBox/TradeBox/CreditsLabel
@onready var merchant_list: VBoxContainer = $Margin/VBox/TradeBox/Lists/MerchantCol/MerchantItems
@onready var player_list: VBoxContainer = $Margin/VBox/TradeBox/Lists/PlayerCol/PlayerItems

var _npc: NpcController = null
var _tree: Dictionary = {}
var _inv: InventoryComponent = null
var _stats: PlayerStats = null


func _ready() -> void:
	visible = false


func open_dialogue(npc: NpcController, inv: InventoryComponent, stats: PlayerStats) -> void:
	_npc = npc
	_inv = inv
	_stats = stats
	_tree = DialogueData.get_tree_for(npc.npc_id)
	visible = true
	trade_box.visible = false
	choices_box.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	speaker_label.text = "%s — %s" % [npc.display_name.to_upper(), npc.role_title]
	faction_label.text = "%s (Rep: %+d)" % [npc.faction_name, npc.relationship]
	QuestManager.report_event("talk", npc.npc_id, 1)
	_show_node(str(_tree.get("root", "start")))


func _show_node(node_id: String) -> void:
	var nodes: Dictionary = _tree.get("nodes", {})
	if not nodes.has(node_id):
		close_dialogue()
		return
	var node: Dictionary = nodes[node_id]
	body_label.text = str(node.get("text", ""))
	for c in choices_box.get_children():
		c.queue_free()

	for ch: Dictionary in node.get("choices", []):
		var req_item := str(ch.get("req_item", ""))
		if req_item != "":
			if req_item == "bio_sample":
				if not _inv or not _inv.has_item("bio_sample", 2) or not QuestManager.active_quests.has("q_side_nara"):
					continue
			elif not _inv or not _inv.has_item(req_item, 1):
				continue

		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.text = "> " + str(ch.get("label", "..."))
		var choice := ch
		btn.pressed.connect(func() -> void:
			_on_choice_pressed(choice)
		)
		choices_box.add_child(btn)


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
	body_label.text = "Select equipment to purchase or salvage to trade for credits."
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
		btn.text = "BUY %s x%d (%d CR)" % [def.display_name, qty, price]
		btn.disabled = _inv.credits < price
		btn.pressed.connect(func() -> void:
			if _inv.credits >= price and _inv.add_item(iid, qty) < qty:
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
		btn.text = "SELL %s (+%d CR)" % [def.display_name, sell_val]
		btn.pressed.connect(func() -> void:
			if _inv.remove_item(iid, 1):
				_inv.credits += sell_val
				_refresh_trade()
		)
		player_list.add_child(btn)


func _on_trade_back_pressed() -> void:
	trade_box.visible = false
	choices_box.visible = true
	_show_node("start")


func close_dialogue() -> void:
	visible = false
	if not GameState.is_paused:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	closed.emit()
