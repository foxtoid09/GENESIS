class_name SurvivalConfig
extends Resource
## Tunable survival & progression parameters so mechanics can be balanced cleanly without code rewrites.

@export var max_health: float = 100.0
@export var max_stamina: float = 100.0
@export var max_hunger: float = 100.0
@export var max_hydration: float = 100.0
@export var max_suit_energy: float = 100.0

@export var hunger_decay_per_sec: float = 0.08
@export var hydration_decay_per_sec: float = 0.11
@export var starvation_dps: float = 0.8

@export var sprint_stamina_cost_per_sec: float = 16.0
@export var stamina_regen_per_sec: float = 22.0
@export var stamina_regen_delay: float = 0.65

@export var flashlight_energy_cost_per_sec: float = 0.65
@export var echo_energy_cost: float = 18.0
@export var emergency_reserve_cap: float = 25.0
@export var passive_reserve_regen_per_sec: float = 1.6
