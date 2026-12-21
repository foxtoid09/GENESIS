class_name LocationTrigger
extends Area3D
## Triggers landmark discovery, zone banner, XP reward, Story MIRA lines, and location quest objectives.

signal entered_location(location_id: String)

@export var location_id: String = ""
@export var location_title: String = ""
@export var radius_m: float = 8.0
@export var xp_reward: int = 20
@export var once: bool = true
@export_multiline var discovery_message: String = ""

var _triggered: bool = false


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	monitoring = true
	monitorable = false
	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = radius_m
	col.shape = sph
	add_child(col)
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if not body.is_in_group("player"):
		return
	if once and (_triggered or GameState.discovered_locations.has(location_id)):
		return
	_triggered = true

	if location_id != "" and not GameState.discovered_locations.has(location_id):
		GameState.discovered_locations.append(location_id)
		var stats := body.get_node_or_null("PlayerStats") as PlayerStats
		if stats and xp_reward > 0:
			stats.grant_xp(xp_reward)

	if location_title != "":
		GameState.record_toast("DISCOVERED: %s (+%d XP)" % [location_title, xp_reward])
	if discovery_message != "":
		GameState.record_toast(discovery_message)
	QuestManager.report_event("location", location_id, 1)
	entered_location.emit(location_id)
