class_name QuestJournalPanel
extends PanelContainer
## Field-Research Quest Journal, Discovered Landmarks, and Historical Archive viewer ([J]).

signal closed

@onready var quests_text: RichTextLabel = $Margin/VBox/Tabs/OBJECTIVES/QuestsText
@onready var logs_text: RichTextLabel = $Margin/VBox/Tabs/"INTEL & LOCATIONS"/LogsText


func _ready() -> void:
	visible = false
	theme = GenesisTheme.get_theme()


func open_journal() -> void:
	GenesisTheme.play_ui_sfx(get_tree(), "select")
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	refresh()


func close_journal() -> void:
	GenesisTheme.play_ui_sfx(get_tree(), "back")
	visible = false
	if not GameState.is_paused:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	closed.emit()


func bind_science(lab: FieldLab) -> void:
	var field := SciencePanel.new()
	field.name = "SCIENCE"
	$Margin/VBox/Tabs.add_child(field)
	field.setup(lab)
	lab.preview_started.connect(close_journal)
	visibility_changed.connect(func() -> void:
		if visible:
			field.feedback.text = ""
			field.refresh()
	)


func refresh() -> void:
	if not is_inside_tree():
		return
	var q_bb := "[b][color=#79C9B5]ACTIVE DIRECTIVES[/color][/b]\n"
	if QuestManager.active_quests.is_empty():
		q_bb += "[color=#8B9B92]No active directives.[/color]\n"
	for qid in QuestManager.active_quests.keys():
		var d := QuestManager.get_def(str(qid))
		if not d:
			continue
		var opt_tag := "  [OPTIONAL]" if d.is_optional else ""
		q_bb += "\n[b]%s%s[/b]\n[color=#B8C4BC]%s[/color]\n" % [d.title, opt_tag, d.description]
		for o: Dictionary in QuestManager.active_quests[qid]["objectives"]:
			var done := int(o["current"]) >= int(o["required"])
			var mark := "[DONE]" if done else "[OPEN]"
			var col := "#79C9B5" if done else "#D6DED5"
			q_bb += "  [color=%s]%s %s (%d/%d)[/color]\n" % [col, mark, str(o["desc"]), int(o["current"]), int(o["required"])]

	q_bb += "\n[b][color=#79C9B5]COMPLETED DIRECTIVES[/color][/b]\n"
	if QuestManager.completed_quests.is_empty():
		q_bb += "[color=#8B9B92]None completed yet.[/color]\n"
	for qid in QuestManager.completed_quests:
		var d := QuestManager.get_def(str(qid))
		if d:
			q_bb += "  [color=#8B9B92]- %s[/color]\n" % d.title
	quests_text.text = q_bb

	var l_bb := "[b][color=#79C9B5]DISCOVERED LANDMARKS[/color][/b]\n"
	if GameState.discovered_locations.is_empty():
		l_bb += "[color=#8B9B92]Explore Sector 04 & The Overgrowth to log coordinates.[/color]\n"
	else:
		for loc in GameState.discovered_locations:
			l_bb += "  - %s\n" % loc
	l_bb += "\n[b][color=#79C9B5]ARCHIVED TELEMETRY & ECHO RECORDS[/color][/b]\n"
	if GameState.discovered_logs.is_empty():
		l_bb += "[color=#8B9B92]No records recovered.[/color]\n"
	else:
		for lid in GameState.discovered_logs:
			l_bb += "  - %s\n" % lid
	logs_text.text = l_bb
