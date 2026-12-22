class_name RecipeDef
extends Resource
## Data-driven crafting recipe resource.

@export var id: String = ""
@export var display_name: String = ""
@export var output_item_id: String = ""
@export var output_qty: int = 1
@export var ingredients: Dictionary = {} # {item_id: qty}
@export var requires_workbench: bool = false
@export var is_primitive: bool = false
@export var is_placeable: bool = false
