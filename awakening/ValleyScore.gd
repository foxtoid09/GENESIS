extends Node
## Crossfade short, non-looping motifs. Long gaps are intentional.
var current: AudioStreamPlayer
var last: String = ""
var transition: Tween


func reset() -> void:
	if transition and transition.is_valid():
		transition.kill()
	for voice: Node in get_children():
		voice.queue_free()
	current = null
	last = ""


func cue(id: String) -> void:
	if transition and transition.is_valid():
		transition.kill()
	transition = create_tween().set_parallel()
	for old: AudioStreamPlayer in get_children():
		transition.tween_property(old, "volume_db", -55.0, .65)
		transition.tween_callback(old.queue_free).set_delay(.66)
	last = id
	current = AudioStreamPlayer.new()
	current.stream = load("res://awakening/score/" + id + ".ogg")
	current.bus = "Music"
	current.volume_db = -38
	add_child(current)
	current.play()
	transition.tween_property(current, "volume_db", -12.0, 1.35)
