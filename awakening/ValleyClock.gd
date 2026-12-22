extends RefCounted
## Time starts at handoff. All timings are in unpaused gameplay seconds.
const DAY := 900.0
const DUSK := 150.0
const NIGHT := 270.0
const DAWN := 45.0
const NIGHT_START := DAY + DUSK
const DAWN_START := NIGHT_START + NIGHT
const PERIOD := DAWN_START + DAWN
var seconds: float = 0.0
var first_day: bool = true


func advance(dt: float) -> int:
	seconds += dt
	var days: int = floori(seconds / PERIOD)
	if days > 0:
		seconds = fmod(seconds, PERIOD)
		first_day = false
	return days


func reset(morning: bool) -> void:
	seconds = 0
	first_day = not morning


func night() -> bool:
	return seconds >= NIGHT_START and seconds < DAWN_START


func dusk() -> float:
	if seconds < DAY:
		return 0.0
	if seconds >= DAWN_START:
		return .8 * (1.0 - smoothstep(DAWN_START, PERIOD, seconds))
	return .8 * clampf((seconds - DAY) / DUSK, 0.0, 1.0)


func morning() -> float:
	if seconds >= DAWN_START:
		return smoothstep(DAWN_START, PERIOD, seconds)
	if first_day:
		return 0.0
	return 1.0 - smoothstep(15.0, 210.0, seconds)


func restore(flags: Dictionary) -> void:
	first_day = int(flags.get("day_count", 1)) == 1
	if flags.has("day_seconds"):
		seconds = clampf(float(flags.day_seconds), 0.0, PERIOD)
		return
	# Older saves stored lighting, with no clock. Keep the current phase.
	var shade: float = float(flags.get("dusk_progress", 0))
	if shade >= .74:
		seconds = NIGHT_START
	elif shade > .18:
		seconds = DAY + DUSK * shade / .8
	else:
		seconds = 0.0
