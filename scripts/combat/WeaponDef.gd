class_name WeaponDef
extends Resource
## Data-driven weapon specification resource for first-person melee and firearm handling.

@export var id: String = ""
@export var display_name: String = ""
@export var is_melee: bool = false
@export var damage: float = 25.0
@export var damage_type: String = "kinetic" # "kinetic" or "electrical"
@export var pellets: int = 1
@export var spread_deg: float = 0.8
@export var range_m: float = 65.0
@export var fire_cooldown: float = 0.35
@export var reload_time: float = 1.25
@export var mag_size: int = 12
@export var ammo_item_id: String = ""
@export var stamina_cost: float = 0.0
@export var recoil_pitch: float = 0.028
@export var recoil_kick_z: float = 0.08
@export var noise_radius: float = 24.0
@export var model_path: String = ""
