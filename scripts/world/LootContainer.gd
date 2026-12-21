class_name LootContainer
extends Node3D
## Interactive supply crate or locked cache transferring curated loot into the player's inventory.

signal opened(container_id: String)

@export var container_id: String = ""
@export var display_name: String = "Supply Crate"
@export var required_key_id: String = ""
@export var required_flag: String = ""
@export var locked_hint: String = "Locked — Requires decryption key."
@export var contents: Array[Dictionary] = []

var is_opened: bool = false
var _interactable: Interactable
var _sfx: AudioStreamPlayer3D
var _sfx_pickup: AudioStream = preload("res://assets/audio/pickup_item.wav")


func sync_from_gamestate() -> void:
	if container_id != "" and GameState.has_opened_container(container_id):
		is_opened = true
		if _interactable:
			_interactable.enabled = false
			_interactable.prompt_text = "%s (Empty)" % display_name


func _ready() -> void:
	add_to_group("persistent_world")
	if container_id != "" and GameState.has_opened_container(container_id):
		is_opened = true

	_interactable = Interactable.new()
	_interactable.prompt_text = ("[E] Open %s" % display_name) if not is_opened else ("%s (Empty)" % display_name)
	_interactable.enabled = not is_opened
	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(1.15, 1.05, 0.95)
	col.shape = sh
	col.position.y = 0.52
	_interactable.add_child(col)
	add_child(_interactable)
	_interactable.interacted.connect(_on_interacted)

	_sfx = AudioStreamPlayer3D.new()
	_sfx.stream = _sfx_pickup
	add_child(_sfx)

	var crate_sc := load("res://assets/models/crate_supply.glb") as PackedScene
	if crate_sc:
		add_child(crate_sc.instantiate())

	var body := StaticBody3D.new()
	var bcol := CollisionShape3D.new()
	var bsh := BoxShape3D.new()
	bsh.size = Vector3(0.95, 0.78, 0.78)
	bcol.shape = bsh
	bcol.position.y = 0.39
	body.add_child(bcol)
	add_child(body)


func _on_interacted(actor: Node3D) -> void:
	if is_opened:
		return
	var inv := actor.get_node_or_null("Inventory") as InventoryComponent
	if not inv:
		return

	if required_flag != "" and not bool(GameState.get_flag(required_flag, false)):
		GameState.record_toast("SEALED: " + locked_hint)
		return
	if required_key_id != "" and not inv.has_item(required_key_id, 1):
		var def := ItemDatabase.get_item(required_key_id)
		var req_name := def.display_name if def else required_key_id
		GameState.record_toast("LOCKED: Requires %s (%s)" % [req_name, locked_hint])
		return

	var added_summary: PackedStringArray = []
	for entry in contents:
		var iid := str(entry.get("item_id", ""))
		var qty := int(entry.get("qty", 1))
		if iid != "" and qty > 0:
			var rem := inv.add_item(iid, qty)
			var taken := qty - rem
			if taken > 0:
				var d := ItemDatabase.get_item(iid)
				added_summary.append("%s x%d" % [d.display_name if d else iid, taken])

	is_opened = true
	_interactable.enabled = false
	_interactable.prompt_text = "%s (Empty)" % display_name
	if container_id != "":
		GameState.mark_container_opened(container_id)
	_sfx.play()
	opened.emit(container_id)
	if not added_summary.is_empty():
		GameState.record_toast("Recovered: " + ", ".join(added_summary))
