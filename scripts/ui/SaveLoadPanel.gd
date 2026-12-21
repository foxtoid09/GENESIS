class_name SaveLoadPanel
extends Control
## Unified Save & Load Data Slot manager sharing the GENESIS obsidian/teal design system.

signal closed
signal slot_loaded(slot_name: String)

enum Mode { LOAD_ONLY, SAVE_AND_LOAD }

@onready var title_lbl: Label = $Panel/Margin/VBox/Header/TitleLbl
@onready var slots_box: VBoxContainer = $Panel/Margin/VBox/SlotsBox
@onready var confirm_dialog: ConfirmDialog = $ConfirmDialog

var mode: Mode = Mode.LOAD_ONLY
var _pending_action: Callable = Callable()


func _ready() -> void:
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = GenesisTheme.get_theme()
	if confirm_dialog:
		confirm_dialog.confirmed.connect(func() -> void:
			if _pending_action.is_valid():
				_pending_action.call()
		)


func open_panel(panel_mode: Mode = Mode.LOAD_ONLY) -> void:
	mode = panel_mode
	visible = true
	title_lbl.text = "SAVE / LOAD ARCHIVE" if mode == Mode.SAVE_AND_LOAD else "LOAD ARCHIVE"
	refresh()


func close_panel() -> void:
	GenesisTheme.play_ui_sfx(get_tree(), "back")
	visible = false
	closed.emit()


func refresh() -> void:
	if not slots_box:
		return
	for ch in slots_box.get_children():
		ch.queue_free()

	for slot_id in SaveSystem.SLOT_IDS:
		if mode == Mode.SAVE_AND_LOAD and slot_id == "autosave":
			# Autosave is load/delete only
			pass
		var meta := SaveSystem.get_slot_metadata(slot_id)
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", GenesisTheme.make_flat_box(Color(0.08, 0.11, 0.095, 0.92), GenesisTheme.COL_BORDER, 1, 18, 12))
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 16)
		row.add_child(hbox)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var name_lbl := Label.new()
		name_lbl.add_theme_font_size_override("font_size", 20)
		name_lbl.add_theme_color_override("font_color", GenesisTheme.COL_TEAL if not meta.is_empty() else GenesisTheme.COL_MUTED)
		var display_slot := "AUTOSAVE CHECKPOINT" if slot_id == "autosave" else "ARCHIVE %s" % slot_id.to_upper().replace("SLOT_", "SLOT 0")
		name_lbl.text = display_slot
		info.add_child(name_lbl)

		var sub_lbl := Label.new()
		sub_lbl.add_theme_font_size_override("font_size", 15)
		var mono := GenesisTheme.get_font_mono()
		if mono:
			sub_lbl.add_theme_font_override("font", mono)
		if meta.is_empty():
			sub_lbl.text = "NO DATA RECORDED"
			sub_lbl.add_theme_color_override("font_color", GenesisTheme.COL_MUTED)
		else:
			var pt := int(meta.get("playtime_sec", 0.0))
			var dt := Time.get_datetime_string_from_unix_time(int(meta.get("timestamp", 0)), true)
			sub_lbl.text = "%s  |  %s  |  %02dm %02ds  |  %s" % [
				str(meta["region"]), str(meta["quest"]), pt / 60, pt % 60, dt
			]
			sub_lbl.add_theme_color_override("font_color", GenesisTheme.COL_BONE)
		info.add_child(sub_lbl)
		hbox.add_child(info)

		var sid := slot_id
		if mode == Mode.SAVE_AND_LOAD and sid != "autosave":
			var save_btn := Button.new()
			save_btn.custom_minimum_size = Vector2(115, 40)
			save_btn.text = "SAVE"
			save_btn.pressed.connect(func() -> void:
				if not meta.is_empty():
					_pending_action = func() -> void:
						if SaveSystem.save_game(get_tree(), sid):
							GameState.record_toast("Saved to " + display_slot)
							refresh()
					confirm_dialog.ask("OVERWRITE SAVE", "Overwrite existing archive in %s?" % display_slot, "OVERWRITE")
				else:
					if SaveSystem.save_game(get_tree(), sid):
						GameState.record_toast("Saved to " + display_slot)
						refresh()
			)
			hbox.add_child(save_btn)

		var load_btn := Button.new()
		load_btn.custom_minimum_size = Vector2(115, 40)
		load_btn.text = "LOAD"
		load_btn.disabled = meta.is_empty()
		load_btn.pressed.connect(func() -> void:
			GenesisTheme.play_ui_sfx(get_tree(), "select")
			visible = false
			slot_loaded.emit(sid)
		)
		hbox.add_child(load_btn)

		var del_btn := Button.new()
		del_btn.custom_minimum_size = Vector2(105, 40)
		del_btn.text = "DELETE"
		del_btn.disabled = meta.is_empty()
		del_btn.pressed.connect(func() -> void:
			_pending_action = func() -> void:
				SaveSystem.delete_save(sid)
				refresh()
			confirm_dialog.ask("DELETE ARCHIVE", "Permanently erase %s?" % display_slot, "DELETE")
		)
		hbox.add_child(del_btn)
		slots_box.add_child(row)
