class_name QuestDef
extends Resource
## Data-driven quest definition with ordered objectives and rewards.

@export var id: String = ""
@export var title: String = ""
@export_multiline var description: String = ""
@export var is_optional: bool = false
@export var reward_xp: int = 50
@export var reward_items: Array[Dictionary] = []
@export var next_quest_id: String = ""
# Objectives: {"id": String, "desc": String, "type": String, "target": String, "required": int, "current": int, "optional": bool}
@export var objectives: Array[Dictionary] = []
