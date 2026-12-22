class_name ItemDef
extends Resource
## Data-driven item definition resource used by inventories, loot tables, crafting, and trading.

enum Category { CONSUMABLE, WEAPON, AMMO, RESOURCE, ARTIFACT, KEY }
enum Rarity { COMMON, UNCOMMON, RARE, RELIC }

@export var id: String = ""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var category: Category = Category.RESOURCE
@export var rarity: Rarity = Rarity.COMMON
@export var max_stack: int = 20
@export var value: int = 10
@export var badge_color: Color = Color(0.55, 0.72, 0.68)

# Field guide metadata, in game seconds. A zero interval denotes finite stock.
@export var source: String = ""
@export var regeneration: float = 0
@export var yield_count: int = 1
@export var collect_tool: String = ""
@export var scene_path: String = ""

# Consumable / equipment fields
@export var usable: bool = false
@export var heal_amount: float = 0.0
@export var hunger_restore: float = 0.0
@export var thirst_restore: float = 0.0
@export var energy_restore: float = 0.0
@export var stamina_restore: float = 0.0
@export var weapon_id: String = ""
