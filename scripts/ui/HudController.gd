class_name HudController
extends CanvasLayer
## Minimal atmospheric HUD with vitals, quick hotbar, weapon readout, contextual hints, inventory & death overlay.

signal respawn_clicked

@onready var crosshair: ColorRect = $Root/Crosshair
@onready var prompt_label: Label = $Root/PromptPanel/PromptLabel
@onready var prompt_panel: PanelContainer = $Root/PromptPanel
@onready var zone_label: Label = $Root/ZoneLabel
@onready var objective_label: Label = $Root/ObjectiveLabel
@onready var hint_panel: PanelContainer = $Root/ContextHintPanel
@onready var hint_label: Label = $Root/ContextHintPanel/HintLabel
@onready var log_panel: PanelContainer = $Root/LogPanel
@onready var log_title_label: Label = $Root/LogPanel/Margin/VBox/LogTitle
@onready var log_body_label: Label = $Root/LogPanel/Margin/VBox/LogBody
@onready var hp_bar: ProgressBar = $Root/VitalsPanel/VBox/HpRow/HpBar
@onready var stm_bar: ProgressBar = $Root/VitalsPanel/VBox/StmRow/StmBar
@onready var eng_bar: ProgressBar = $Root/VitalsPanel/VBox/EngRow/EngBar
@onready var survival_label: Label = $Root/VitalsPanel/VBox/SurvivalLabel
@onready var hotbar_panel: HBoxContainer = $Root/HotbarPanel
@onready var weapon_panel: PanelContainer = $Root/WeaponPanel
@onready var weapon_label: Label = $Root/WeaponPanel/WeaponLabel
@onready var inventory_panel: InventoryPanel = $Root/InventoryPanel
@onready var dialogue_ui: DialogueUI = $Root/DialogueUI
@onready var journal_panel: QuestJournalPanel = $Root/QuestJournalPanel
@onready var death_panel: PanelContainer = $Root/DeathPanel

var _hint_timer: float = 8.0
var _zone_tween: Tween = null
var _player_stats: PlayerStats = null
var _player_inv: InventoryComponent = null


func _ready() -> void:
	prompt_panel.visible = false
	log_panel.visible = false
	death_panel.visible = false
	set_zone_label(true)
	GameState.log_discovered.connect(_on_log_discovered)
	GameState.toast_posted.connect(func(msg: String) -> void:
		show_context_hint(msg, 4.0)
	)
	QuestManager.quest_updated.connect(func(_qid: String) -> void:
		set_objective(QuestManager.get_active_objective_text())
	)
	set_objective(QuestManager.get_active_objective_text())


func bind_player(stats: PlayerStats, inv: InventoryComponent) -> void:
	_player_stats = stats
	_player_inv = inv
	if _player_stats:
		_player_stats.stats_changed.connect(_refresh_vitals)
		_player_stats.died.connect(_on_player_died)
		_player_stats.respawned.connect(func() -> void:
			death_panel.visible = false
			if not GameState.is_paused:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		)
		_refresh_vitals()
	if _player_inv:
		_player_inv.hotbar_changed.connect(_refresh_hotbar)
		_player_inv.inventory_changed.connect(_refresh_hotbar)
		_player_inv.weapon_equipped.connect(func(_wid: String) -> void:
			_refresh_hotbar()
		)
		_refresh_hotbar()
	if inventory_panel:
		inventory_panel.bind(inv, stats)


func _process(delta: float) -> void:
	if _hint_timer > 0.0 and hint_panel.visible:
		_hint_timer -= delta
		if _hint_timer <= 1.2:
			hint_panel.modulate.a = maxf(0.0, _hint_timer / 1.2)
		if _hint_timer <= 0.0:
			hint_panel.visible = false


func show_context_hint(text: String, duration: float = 5.5) -> void:
	hint_label.text = text
	hint_panel.modulate.a = 1.0
	hint_panel.visible = true
	_hint_timer = duration


func show_prompt(text: String) -> void:
	prompt_label.text = text
	prompt_panel.visible = true
	crosshair.color = Color(0.24, 0.94, 0.80, 1.0)
	crosshair.size = Vector2(6.0, 6.0)
	crosshair.offset_left = -3.0
	crosshair.offset_top = -3.0
	crosshair.offset_right = 3.0
	crosshair.offset_bottom = 3.0


func hide_prompt() -> void:
	prompt_panel.visible = false
	crosshair.color = Color(0.86, 0.94, 0.91, 0.75)
	crosshair.offset_left = -2.0
	crosshair.offset_top = -2.0
	crosshair.offset_right = 2.0
	crosshair.offset_bottom = 2.0


func set_zone_label(is_interior: bool) -> void:
	zone_label.text = "SECTOR 04 // CONTAINMENT CHAMBER" if is_interior else "THE OVERGROWTH"
	if _zone_tween and _zone_tween.is_valid():
		_zone_tween.kill()
	zone_label.modulate.a = 1.0
	_zone_tween = create_tween()
	_zone_tween.tween_interval(3.0)
	_zone_tween.tween_property(zone_label, "modulate:a", 0.55, 1.4)


func set_zone_custom(title: String) -> void:
	zone_label.text = title
	zone_label.modulate.a = 1.0


func set_objective(text: String) -> void:
	if objective_label:
		objective_label.text = ("OBJECTIVE: " + text) if text != "" else ""


func set_weapon_status(w_name: String, mag: int, mag_max: int, reserve: int, is_melee: bool) -> void:
	if w_name == "":
		weapon_panel.visible = false
		return
	weapon_panel.visible = true
	if is_melee:
		weapon_label.text = "%s\nSTAMINA MELEE" % w_name
	else:
		weapon_label.text = "%s\nAMMO: %d / %d  (%d)" % [w_name, mag, mag_max, reserve]


func _refresh_vitals() -> void:
	if not _player_stats:
		return
	hp_bar.max_value = _player_stats.max_health
	hp_bar.value = _player_stats.health
	stm_bar.max_value = _player_stats.max_stamina
	stm_bar.value = _player_stats.stamina
	eng_bar.max_value = _player_stats.max_suit_energy
	eng_bar.value = _player_stats.suit_energy
	survival_label.text = "RATION %d%%  |  WATER %d%%" % [int(round(_player_stats.hunger)), int(round(_player_stats.hydration))]


func _refresh_hotbar() -> void:
	if not hotbar_panel or not _player_inv:
		return
	for ch in hotbar_panel.get_children():
		ch.queue_free()
	for i in range(InventoryComponent.HOTBAR_SIZE):
		var iid := _player_inv.hotbar[i]
		var box := PanelContainer.new()
		box.custom_minimum_size = Vector2(118, 32)
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0.04, 0.06, 0.075, 0.82)
		st.border_width_left = 1
		st.border_width_top = 1
		st.border_width_right = 1
		st.border_width_bottom = 1
		var def := ItemDatabase.get_item(iid) if iid != "" else null
		var is_eq := (def != null and def.weapon_id != "" and def.weapon_id == _player_inv.equipped_weapon_id)
		st.border_color = Color(0.24, 0.94, 0.80, 0.95) if is_eq else Color(0.55, 0.70, 0.68, 0.35)
		box.add_theme_stylebox_override("panel", st)

		var lbl := Label.new()
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 11)
		if def and _player_inv.has_item(iid, 1):
			var cnt := _player_inv.get_count(iid)
			lbl.text = "[%d] %s" % [i + 1, def.display_name.left(13)] + (" x%d" % cnt if cnt > 1 else "")
		else:
			lbl.text = "[%d] ---" % (i + 1)
			lbl.modulate.a = 0.45
		box.add_child(lbl)
		hotbar_panel.add_child(box)


func is_any_modal_open() -> bool:
	return (
		log_panel.visible
		or (inventory_panel and inventory_panel.visible)
		or (dialogue_ui and dialogue_ui.visible)
		or (journal_panel and journal_panel.visible)
		or death_panel.visible
	)


func toggle_inventory() -> void:
	if not inventory_panel or death_panel.visible:
		return
	if dialogue_ui and dialogue_ui.visible:
		dialogue_ui.close_dialogue()
	if journal_panel and journal_panel.visible:
		journal_panel.close_journal()
	if inventory_panel.visible:
		inventory_panel.close_panel()
	else:
		inventory_panel.open_panel(0)


func toggle_journal() -> void:
	if not journal_panel or death_panel.visible:
		return
	if dialogue_ui and dialogue_ui.visible:
		dialogue_ui.close_dialogue()
	if inventory_panel and inventory_panel.visible:
		inventory_panel.close_panel()
	if journal_panel.visible:
		journal_panel.close_journal()
	else:
		journal_panel.open_journal()


func open_dialogue(npc: NpcController) -> void:
	if not dialogue_ui or death_panel.visible:
		return
	if inventory_panel and inventory_panel.visible:
		inventory_panel.visible = false
	if journal_panel and journal_panel.visible:
		journal_panel.visible = false
	dialogue_ui.open_dialogue(npc, _player_inv, _player_stats)


func close_top_modal() -> bool:
	if log_panel.visible:
		close_log()
		return true
	if dialogue_ui and dialogue_ui.visible:
		dialogue_ui.close_dialogue()
		return true
	if inventory_panel and inventory_panel.visible:
		inventory_panel.close_panel()
		return true
	if journal_panel and journal_panel.visible:
		journal_panel.close_journal()
		return true
	return false


func _on_player_died() -> void:
	if inventory_panel and inventory_panel.visible:
		inventory_panel.visible = false
	death_panel.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _on_respawn_pressed() -> void:
	respawn_clicked.emit()


func is_log_open() -> bool:
	return log_panel.visible


func close_log() -> void:
	log_panel.visible = false
	if not GameState.is_paused:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_log_discovered(title: String, body: String) -> void:
	log_title_label.text = title
	log_body_label.text = body
	log_panel.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _on_close_log_pressed() -> void:
	close_log()
