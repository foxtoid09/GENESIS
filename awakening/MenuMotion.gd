extends RefCounted

static func fade(control: Control, shown: bool, duration: float = .16) -> Tween:
	var old: Tween = control.get_meta("panel_fade") if control.has_meta("panel_fade") else null
	if old and old.is_valid():
		old.kill()
	if shown and not control.visible:
		control.modulate.a = 0
		control.show()
	var tween: Tween = control.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	control.set_meta("panel_fade", tween)
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(control, "modulate:a", 1.0 if shown else 0.0, duration)
	if not shown:
		tween.tween_callback(control.hide)
	return tween


static func play(owner: Node, cue: String) -> void:
	if not owner.is_inside_tree():
		return
	var p := AudioStreamPlayer.new()
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	p.stream = load("res://awakening/score/" + cue + ".ogg")
	p.bus = "UI" if cue not in ["grip","made"] else "SFX"
	p.volume_db = -28 if cue == "hover" else (-19 if p.bus == "UI" else -14)
	p.pitch_scale = randf_range(.96,1.04)
	owner.get_tree().root.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


static func wire(button: BaseButton) -> void:
	button.mouse_entered.connect(func() -> void:
		if not button.disabled:
			play(button, "hover"))
	button.pressed.connect(play.bind(button,"press"))
