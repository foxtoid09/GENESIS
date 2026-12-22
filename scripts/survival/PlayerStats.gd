class_name PlayerStats
extends Node
## Manages player survival vitals, suit energy, fall damage, and lightweight 4-branch RPG progression.

signal stats_changed
signal damaged(amount: float, source: String)
signal died
signal respawned
signal progression_changed

var config: SurvivalConfig = SurvivalConfig.new()

var health: float = 100.0
var max_health: float = 100.0
var recovery_scale: float = 1.0
var stamina: float = 100.0
var max_stamina: float = 100.0
var hunger: float = 100.0
var hydration: float = 100.0
var suit_energy: float = 100.0
var max_suit_energy: float = 100.0
var is_dead: bool = false

# Lightweight RPG Progression
var xp: int = 0
var skill_points: int = 0
var levels: Dictionary = {
	"combat": 0,
	"survival": 0,
	"engineering": 0,
	"exploration": 0,
}

var _stamina_delay_timer: float = 0.0
var _emit_accum: float = 0.0


func _ready() -> void:
	reset_vitals()


func reset_vitals() -> void:
	is_dead = false
	_recalc_caps()
	health = max_health
	stamina = max_stamina
	hunger = config.max_hunger
	hydration = config.max_hydration
	suit_energy = max_suit_energy
	stats_changed.emit()


func _recalc_caps() -> void:
	max_health = config.max_health + float(levels.get("survival", 0)) * 20.0
	max_stamina = config.max_stamina + float(levels.get("exploration", 0)) * 12.0
	max_suit_energy = config.max_suit_energy + float(levels.get("engineering", 0)) * 25.0


func tick(delta: float, is_sprinting: bool, flashlight_on: bool) -> void:
	if is_dead:
		return

	var surv_efficiency := 1.0 - minf(0.45, float(levels.get("survival", 0)) * 0.15)
	hunger = maxf(0.0, hunger - config.hunger_decay_per_sec * surv_efficiency * delta)
	hydration = maxf(0.0, hydration - config.hydration_decay_per_sec * surv_efficiency * delta)

	if hunger <= 0.0 or hydration <= 0.0:
		health = maxf(0.0, health - config.starvation_dps * delta)
		if health <= 0.0:
			_trigger_death()
			return

	if is_sprinting:
		consume_stamina(config.sprint_stamina_cost_per_sec * delta)
	elif _stamina_delay_timer > 0.0:
		_stamina_delay_timer = maxf(0.0, _stamina_delay_timer - delta)
	else:
		stamina = minf(max_stamina, stamina + config.stamina_regen_per_sec * recovery_scale * delta)

	if flashlight_on:
		var eng_eff := 1.0 - minf(0.4, float(levels.get("engineering", 0)) * 0.12)
		suit_energy = maxf(0.0, suit_energy - config.flashlight_energy_cost_per_sec * eng_eff * delta)
	elif suit_energy < config.emergency_reserve_cap:
		suit_energy = minf(config.emergency_reserve_cap, suit_energy + config.passive_reserve_regen_per_sec * delta)

	_emit_accum += delta
	if _emit_accum >= 0.12:
		_emit_accum = 0.0
		stats_changed.emit()


func can_sprint() -> bool:
	return not is_dead and stamina > 4.0


func consume_stamina(amount: float) -> bool:
	if stamina < amount and amount > 1.0:
		return false
	stamina = maxf(0.0, stamina - amount)
	_stamina_delay_timer = config.stamina_regen_delay
	stats_changed.emit()
	return true


func consume_suit_energy(amount: float) -> bool:
	if suit_energy < amount:
		return false
	suit_energy = maxf(0.0, suit_energy - amount)
	stats_changed.emit()
	return true


func take_damage(amount: float, source: String = "hazard") -> void:
	if is_dead or amount <= 0.0:
		return
	health = maxf(0.0, health - amount)
	damaged.emit(amount, source)
	stats_changed.emit()
	if health <= 0.0:
		_trigger_death()


func heal_full() -> void:
	health = max_health
	stamina = max_stamina
	suit_energy = maxf(suit_energy, max_suit_energy * 0.6)
	hunger = maxf(hunger, 85.0)
	hydration = maxf(hydration, 85.0)
	stats_changed.emit()


func apply_consumable(def: ItemDef) -> void:
	if def.heal_amount >= 0.0:
		health = minf(max_health, health + def.heal_amount)
	else:
		take_damage(-def.heal_amount, "contaminated")
	hunger = clampf(hunger + def.hunger_restore, 0.0, config.max_hunger)
	hydration = clampf(hydration + def.thirst_restore, 0.0, config.max_hydration)
	suit_energy = clampf(suit_energy + def.energy_restore, 0.0, max_suit_energy)
	stamina = clampf(stamina + def.stamina_restore, 0.0, max_stamina)
	stats_changed.emit()


func grant_xp(amount: int) -> void:
	if amount <= 0:
		return
	xp += amount
	while xp >= 100:
		xp -= 100
		skill_points += 1
	progression_changed.emit()


func upgrade_branch(branch: String) -> bool:
	if skill_points <= 0 or not levels.has(branch):
		return false
	var cur := int(levels[branch])
	if cur >= 3:
		return false
	levels[branch] = cur + 1
	skill_points -= 1
	_recalc_caps()
	health = minf(max_health, health + 15.0)
	stats_changed.emit()
	progression_changed.emit()
	return true


func get_damage_multiplier() -> float:
	return 1.0 + float(levels.get("combat", 0)) * 0.20


func get_speed_multiplier() -> float:
	return 1.0 + float(levels.get("exploration", 0)) * 0.08


func _trigger_death() -> void:
	is_dead = true
	died.emit()


func respawn() -> void:
	is_dead = false
	health = max_health
	stamina = max_stamina
	hunger = maxf(hunger, 65.0)
	hydration = maxf(hydration, 65.0)
	suit_energy = maxf(suit_energy, 50.0)
	respawned.emit()
	stats_changed.emit()


func serialize() -> Dictionary:
	return {
		"health": health,
		"stamina": stamina,
		"hunger": hunger,
		"hydration": hydration,
		"suit_energy": suit_energy,
		"xp": xp,
		"skill_points": skill_points,
		"levels": levels.duplicate(),
	}


func deserialize(data: Dictionary) -> void:
	var saved_lvls: Dictionary = data.get("levels", {})
	for k in levels.keys():
		levels[k] = int(saved_lvls.get(k, 0))
	_recalc_caps()
	is_dead = false
	health = clampf(float(data.get("health", max_health)), 1.0, max_health)
	stamina = clampf(float(data.get("stamina", max_stamina)), 0.0, max_stamina)
	hunger = clampf(float(data.get("hunger", config.max_hunger)), 0.0, config.max_hunger)
	hydration = clampf(float(data.get("hydration", config.max_hydration)), 0.0, config.max_hydration)
	suit_energy = clampf(float(data.get("suit_energy", max_suit_energy)), 0.0, max_suit_energy)
	xp = int(data.get("xp", 0))
	skill_points = int(data.get("skill_points", 0))
	stats_changed.emit()
	progression_changed.emit()
