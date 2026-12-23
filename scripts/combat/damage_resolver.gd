class_name DamageResolver
extends RefCounted
## สูตรดาเมจและการหักโล่/HP

## กันเศษทศนิยมตอนปัดลง
const EPSILON := 0.0001


## ดาเมจที่ไม่ใช่การโจมตีตรง (พิษ หนาม สะท้อน ระเบิด) คูณโบนัสแล้วปัดลง
static func scaled(base: float, multiplier: float) -> int:
	return floori(base * multiplier + EPSILON)


static func direct_amount(raw: float, target: CombatUnit) -> int:
	var defense := maxi(0, target.def - target.armor_break)
	return maxi(int(GameData.COMBAT.min_damage), floori(raw + EPSILON - defense))


## คืน HP ที่เป้าเสียจริง
static func direct(engine: CombatEngine, attacker: CombatUnit, target: CombatUnit, raw: float, crit: bool) -> int:
	var amount := direct_amount(raw, target)
	target.shield_before_hit = target.shield
	var hp_loss := apply(engine, target, amount, "direct")
	engine.direct_hit.emit(attacker, target, amount, crit)
	return hp_loss


## พิษและระเบิดพิษทะลุโล่
static func apply(engine: CombatEngine, target: CombatUnit, amount: int, kind: String, ignore_shield: bool = false) -> int:
	if not target.is_alive():
		return 0
	var shield_before := target.shield
	var absorbed := 0 if ignore_shield else mini(target.shield, amount)
	target.shield -= absorbed
	var hp_loss := mini(target.hp, amount - absorbed)
	target.hp -= hp_loss
	engine.unit_damaged.emit(target, hp_loss, absorbed, kind)
	if shield_before > 0 and target.shield == 0:
		engine.shield_broken.emit(target)
	if not target.is_alive():
		engine.unit_died.emit(target)
	return hp_loss
