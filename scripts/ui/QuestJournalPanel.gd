class_name QuestJournalPanel
extends PanelContainer
## Player Quest Journal, Recovered Logs, and Discovered Landmarks viewer ([J]).

signal closed

@onready var quests_text: RichTextLabel = $Margin/VBox/Tabs/QUESTS/QuestsText
@onready var logs_text: RichTextLabel = $Margin/VBox/Tabs/LOGS/LogsText


func _ready() -> void:
	visible = false


func open_journal() -> void:
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	refresh()


func close_journal() -> void:
	visible = false
	if not GameState.is_paused:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	closed.emit()


func refresh() -> void:
	if not is_inside_tree():
		return
	var q_bb := "[b][color=#3ee8cc]ACTIVE OBJECTIVES[/color][/b]\n"
	if QuestManager.active_quests.is_empty():
		q_bb += "None.\n"
	for qid in QuestManager.active_quests.keys():
		var d := QuestManager.get_def(str(qid))
		if not d:
			continue
		var opt_tag := " [OPTIONAL]" if d.is_optional else ""
		q_bb += "\n[b]%s%s[/b]\n%s\n" % [d.title, opt_tag, d.description]
		for o: Dictionary in QuestManager.active_quests[qid]["objectives"]:
			var done := int(o["current"]) >= int(o["required"])
			var mark := "[x]" if done else "[ ]"
			q_bb += "  %s %s (%d/%d)\n" % [mark, str(o["desc"]), int(o["current"]), int(o["required"])]

	q_bb += "\n[b][color=#a0b8b2]COMPLETED[/color][/b]\n"
	for qid in QuestManager.completed_quests:
		var d := QuestManager.get_def(str(qid))
		if d:
			q_bb += "  [✓] %s\n" % d.title
	quests_text.text = q_bb

	var l_bb := "[b][color=#3ee8cc]DISCOVERED LOCATIONS[/color][/b]\n"
	if GameState.discovered_locations.is_empty():
		l_bb += "None yet.\n"
	else:
		for loc in GameState.discovered_locations:
			l_bb += "  • %s\n" % loc
	l_bb += "\n[b][color=#3ee8cc]RECOVERED LOGS[/color][/b]\n"
	for lid in GameState.discovered_logs:
		l_bb += "  • %s\n" % lid
	logs_text.text = l_bb
