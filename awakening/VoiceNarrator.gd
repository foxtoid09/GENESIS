extends Node
## Spoken first-person narration player with subtle ambient ducking, anti-overlap, and subtitles.

const LINES := {
	"mira": {"stream": preload("res://awakening/voice/voice_mira.wav"), "text": "How long have I been asleep?"},
	"kael": {"stream": preload("res://awakening/voice/voice_kael.wav"), "text": "How long have I been asleep?"},
	"horizon": {"stream": preload("res://awakening/voice/voice_horizon.wav"), "text": "Everything is gone... I need to see what's out here."},
	"trapped": {"stream": preload("res://awakening/voice/voice_trapped.wav"), "text": "They're still trapped in stone... somehow I broke free."},
	"dissolved": {"stream": preload("res://awakening/voice/voice_dissolved.wav"), "text": "This water dissolved the stone. If I can carry it... maybe it works again."},
	"exposed": {"stream": preload("res://awakening/voice/voice_exposed.wav"), "text": "It's getting cold. I won't last the night out in the open."},
}

const NATURE_BUS := "AwakeningNature"

var cooldown: float = 20.0
var load_wait: float = -1.0
var pending: String = ""
var fresh: bool = true
var played_voices: Array[String] = []
var _player := AudioStreamPlayer.new()
var _ducking: float = 0.0
var _hud_ref: Node = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_player.volume_db = -2.0
	if AudioServer.get_bus_index("Dialogue") >= 0:
		_player.bus = "Dialogue"
	add_child(_player)


func reset() -> void:
	cooldown = 20.0
	load_wait = -1
	fresh = true
	pending = ""
	played_voices.clear()
	_player.stop()
	_ducking = 0.0
	_apply_duck(0.0)


func observe(id: String) -> void:
	if not played_voices.has(id):
		pending = id
		fresh = false


func tick(dt: float, hud: Node, mood: String, outside: bool, exposed: bool) -> void:
	cooldown = maxf(0, cooldown - dt)
	if load_wait >= 0:
		fresh = false
		load_wait -= dt
		if load_wait < 0 and hud.memory_time <= 0:
			hud.show_thought(mood, 4.0)
		return
	if pending == "exposed" and not exposed:
		pending = ""
	if exposed and pending.is_empty():
		observe("exposed")
	if cooldown > 0 or is_speaking() or hud.memory_time > 0 or hud.thought_time > 0:
		return
	if fresh and outside:
		observe("horizon")
	if not pending.is_empty():
		play_line(pending, hud)
		pending = ""
		cooldown = 32.0


func silence() -> void:
	_player.stop()


func is_speaking() -> bool:
	return _player.playing


func play_line(line_id: String, hud: Node, force: bool = false, subtitle_override: String = "") -> bool:
	if not LINES.has(line_id):
		return false
	if not force and played_voices.has(line_id):
		return false
	if not played_voices.has(line_id):
		played_voices.append(line_id)

	var spec: Dictionary = LINES[line_id]
	var clip: AudioStream = spec["stream"]
	var text: String = subtitle_override if subtitle_override != "" else str(spec["text"])

	_player.stop()
	_player.volume_db = -4.0 if force else -7.0
	_player.stream = clip
	_player.play()
	_hud_ref = hud
	if _hud_ref and _hud_ref.has_method("show_thought"):
		var dur: float = maxf(3.8, clip.get_length() + 0.5) if clip else 4.8
		_hud_ref.show_thought(text, dur)
	return true


func _process(dt: float) -> void:
	var target: float = 1.0 if _player.playing else 0.0
	if not is_equal_approx(_ducking, target):
		_ducking = move_toward(_ducking, target, dt * 3.5)
		_apply_duck(_ducking)


func _apply_duck(amount: float) -> void:
	var idx: int = AudioServer.get_bus_index(NATURE_BUS)
	if idx >= 0:
		AudioServer.set_bus_volume_db(idx, lerpf(0.0, -6.0, amount))
