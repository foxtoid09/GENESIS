extends Node
## Spoken first-person narration player with subtle ambient ducking, anti-overlap, and subtitles.

const LINES := {
	"cold": {"stream": preload("res://awakening/voice/voice_cold.wav"), "text": "The temperature is dropping fast... I need fire or shelter."},
	"botany": {"stream": preload("res://awakening/voice/voice_botany.wav"), "text": "A woven pouch full of leaves. She was collecting plants when it happened."},
	"timber": {"stream": preload("res://awakening/voice/voice_timber.wav"), "text": "A carpenter's tool, worn smooth at the grip. He knew how to build."},
	"brine": {"stream": preload("res://awakening/voice/voice_brine.wav"), "text": "I could catch that drip in a hollowed log."},
	"resin": {"stream": preload("res://awakening/voice/voice_resin.wav"), "text": "Across the river, I saw gold on the roots of an old tree. Resin might bind this."},
	"heat": {"stream": preload("res://awakening/voice/voice_heat.wav"), "text": "A little heat from the fire might bring the resin and brine together."},
	"choice": {"stream": preload("res://awakening/voice/voice_choice.wav"), "text": "Just enough for one person. I need to choose carefully."},
	"mira": {"stream": preload("res://awakening/voice/voice_mira.wav"), "text": "How long have I been asleep?"},
	"kael": {"stream": preload("res://awakening/voice/voice_kael.wav"), "text": "How long have I been asleep?"},

	"nudge_bend": {
		"stream": preload("res://awakening/voice/voice_nudge_bend.wav"),
		"text": "There's something unusual down by the river bend...",
	},
	"nudge_return": {
		"stream": preload("res://awakening/voice/voice_nudge_return.wav"),
		"text": "How did I break free? Maybe the cave where I woke up holds a clue.",
	},
	"nudge_tools": {
		"stream": preload("res://awakening/voice/voice_nudge_tools.wav"),
		"text": "I'll need basic tools and fire before night settles in.",
	},
	"nudge_dusk": {
		"stream": preload("res://awakening/voice/voice_nudge_dusk.wav"),
		"text": "It's getting dark fast... I should build a shelter to make it through the night.",
	},

	"awakening": {
		"stream": preload("res://awakening/voice/voice_awakening.wav"),
		"text": "Everything is so quiet. How long was I in there?",
	},
	"statue": {
		"stream": preload("res://awakening/voice/voice_statue.wav"),
		"text": "It isn't a carving... it's a person. Frozen in stone.",
	},
	"cave": {
		"stream": preload("res://awakening/voice/voice_cave.wav"),
		"text": "This water... it's been dripping on me for centuries. It's what dissolved the stone.",
	},
	"campfire": {
		"stream": preload("res://awakening/voice/voice_campfire.wav"),
		"text": "A fire at last. That should keep the chill off through the night.",
	},
	"shelter": {
		"stream": preload("res://awakening/voice/voice_shelter.wav"),
		"text": "Timber, vine, and pine boughs... enough to keep the night wind out.",
	},
	"morning": {
		"stream": preload("res://awakening/voice/voice_morning.wav"),
		"text": "Made it through the first night. With fire and shelter, I can finally test that cave water on the statue.",
	},
}

const NATURE_BUS := "AwakeningNature"

const NUDGE_DELAY := 165.0
var stage: String = ""
var elapsed: float = 0.0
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
	stage = ""
	elapsed = 0.0
	played_voices.clear()
	_player.stop()
	_ducking = 0.0
	_apply_duck(0.0)


func guide(next: String, dt: float, hud: Node) -> void:
	if next != stage:
		stage = next
		elapsed = 0.0
	if stage.is_empty() or played_voices.has(stage):
		return
	elapsed += dt
	if elapsed >= NUDGE_DELAY and not is_speaking() and hud.thought_time <= 0 and hud.memory_time <= 0:
		play_line(stage, hud)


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
	_player.volume_db = -6.0 if line_id.begins_with("nudge_") else -2.0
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
		AudioServer.set_bus_volume_db(idx, lerpf(0.0, -4.8, amount))
