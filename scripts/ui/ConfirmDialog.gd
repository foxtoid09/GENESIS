class_name ConfirmDialog
extends Control
## Industrial confirmation dialog preventing accidental progress loss (New Game / Main Menu / Quit / Overwrite).

signal confirmed
signal cancelled

@onready var title_lbl: Label = $Panel/Margin/VBox/TitleLbl
@onready var body_lbl: Label = $Panel/Margin/VBox/BodyLbl
@onready var confirm_btn: Button = $Panel/Margin/VBox/BtnRow/ConfirmBtn
@onready var cancel_btn: Button = $Panel/Margin/VBox/BtnRow/CancelBtn


func _ready() -> void:
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = GenesisTheme.get_theme()


func ask(title_text: String, body_text: String, confirm_label: String = "CONFIRM") -> void:
	title_lbl.text = title_text.to_upper()
	body_lbl.text = body_text
	confirm_btn.text = confirm_label.to_upper()
	visible = true
	cancel_btn.grab_focus()


func _on_confirm_pressed() -> void:
	GenesisTheme.play_ui_sfx(get_tree(), "select")
	visible = false
	confirmed.emit()


func _on_cancel_pressed() -> void:
	GenesisTheme.play_ui_sfx(get_tree(), "back")
	visible = false
	cancelled.emit()
