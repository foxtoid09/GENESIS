class_name DataTerminal
extends Node3D
## Interactive facility terminal displaying environmental lore records.

@export var log_id: String = "vault04_boot"
@export var log_title: String = "VAULT 04 // STASIS RECOVERY LOG"
@export_multiline var log_body: String = "SUBJECT VITALS: STABILIZED.\nFACILITY POWER: 11% (AUXILIARY).\nEXTERNAL BIO-INDEX: OVERGROWTH EXCEEDS CONTAINMENT PARAMETERS.\nNOTE: AIRLOCK OVERRIDE REMAINS FUNCTIONAL."

@onready var interactable: Interactable = $Interactable
@onready var audio_player: AudioStreamPlayer3D = $AudioStreamPlayer3D

var _beep_sfx: AudioStream = preload("res://assets/audio/terminal_beep.wav")


func _ready() -> void:
	audio_player.stream = _beep_sfx
	if interactable:
		interactable.interacted.connect(_on_interacted)


func _on_interacted(_actor: Node3D) -> void:
	audio_player.play()
	GameState.record_log(log_id, log_title, log_body)
