class_name SuddenDeath
extends RefCounted
## คำนวณช่วงคลั่งจาก tick ของไฟต์


static func is_active(tick: int, step: float) -> bool:
	return tick >= roundi(float(GameData.COMBAT.sudden_death_start) / step)


static func bonus_at(tick: int, step: float) -> float:
	if not is_active(tick, step):
		return 0.0
	var start := roundi(float(GameData.COMBAT.sudden_death_start) / step)
	var every := roundi(float(GameData.COMBAT.sudden_death_step) / step)
	@warning_ignore("integer_division")
	var steps := (tick - start) / every
	return steps * float(GameData.COMBAT.sudden_death_bonus)
