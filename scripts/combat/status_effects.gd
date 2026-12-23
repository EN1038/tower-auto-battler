class_name StatusEffects
extends RefCounted
## พิษ หนาม เจาะเกราะ หมายหัว คำสาป


static func ticks(seconds: float) -> int:
	return roundi(seconds / CombatEngine.STEP)


static func apply_poison(engine: CombatEngine, unit: CombatUnit, stacks: int) -> void:
	if stacks <= 0 or not unit.is_alive():
		return
	# เริ่มจับเวลาใหม่เฉพาะตอนจาก 0 เป็นมีพิษ
	if unit.poison == 0:
		unit.poison_tick_in = ticks(GameData.COMBAT.poison_tick)
		unit.poison_decay_in = ticks(engine.poison_decay_seconds(unit))
	unit.was_poisoned = true
	unit.poison = mini(int(GameData.COMBAT.poison_max_stacks), unit.poison + stacks)
	engine.poison_applied.emit(unit, stacks)


## ดาเมจก่อน แล้วค่อยลดสแตก
static func tick_poison(engine: CombatEngine, unit: CombatUnit) -> void:
	if unit.poison <= 0 or not unit.is_alive():
		return
	unit.poison_tick_in -= 1
	unit.poison_decay_in -= 1
	if unit.poison_tick_in <= 0:
		unit.poison_tick_in = ticks(GameData.COMBAT.poison_tick)
		var base: int = unit.poison * int(GameData.COMBAT.poison_damage_per_stack)
		var amount := DamageResolver.scaled(base, 1.0 + engine.sudden_death_bonus)
		DamageResolver.apply(engine, unit, amount, "poison", true)
		engine.poison_damaged.emit(unit, amount)
	if unit.poison_decay_in <= 0:
		unit.poison_decay_in = ticks(engine.poison_decay_seconds(unit))
		unit.poison = maxi(0, unit.poison - int(GameData.COMBAT.poison_decay_stacks))


## คืนจำนวนสแตกที่ล้างได้
static func cleanse(engine: CombatEngine, unit: CombatUnit, stacks: int) -> int:
	var removed := mini(unit.poison, stacks)
	if removed > 0:
		unit.poison -= removed
		engine.poison_cleansed.emit(unit, removed)
	return removed


static func apply_curse(engine: CombatEngine, unit: CombatUnit, pct: int) -> void:
	unit.curse_pct = maxi(unit.curse_pct, pct)
	unit.curse_ticks = ticks(GameData.COMBAT.curse_duration)
	engine.status_applied.emit(unit, "curse", unit.curse_pct)


# ใส่ซ้ำ: ต่อเวลาใหม่ เก็บค่าที่สูงกว่า ไม่บวกทับ
static func apply_thorns(engine: CombatEngine, unit: CombatUnit, value: int, duration: float) -> void:
	unit.thorns = maxi(unit.thorns, value)
	unit.thorns_ticks = ticks(duration)
	engine.status_applied.emit(unit, "thorns", unit.thorns)


static func apply_armor_break(engine: CombatEngine, unit: CombatUnit, value: int, duration: float) -> void:
	unit.was_armor_broken = true
	unit.armor_break = maxi(unit.armor_break, value)
	unit.armor_break_ticks = ticks(duration)
	engine.status_applied.emit(unit, "armor_break", unit.armor_break)


static func apply_mark(engine: CombatEngine, unit: CombatUnit, pct: int, duration: float, uses: int = 1) -> void:
	unit.mark_pct = maxi(unit.mark_pct, pct)
	unit.mark_ticks = ticks(duration)
	unit.mark_uses = maxi(unit.mark_uses, uses)
	engine.status_applied.emit(unit, "mark", unit.mark_pct)


static func consume_mark(unit: CombatUnit) -> void:
	unit.mark_uses -= 1
	if unit.mark_uses > 0:
		return
	unit.mark_pct = 0
	unit.mark_ticks = 0


static func expire(unit: CombatUnit) -> void:
	if unit.thorns_ticks > 0:
		unit.thorns_ticks -= 1
		if unit.thorns_ticks == 0:
			unit.thorns = 0
	if unit.armor_break_ticks > 0:
		unit.armor_break_ticks -= 1
		if unit.armor_break_ticks == 0:
			unit.armor_break = 0
	if unit.mark_ticks > 0:
		unit.mark_ticks -= 1
		if unit.mark_ticks == 0:
			unit.mark_pct = 0
			unit.mark_uses = 0
	if unit.curse_ticks > 0:
		unit.curse_ticks -= 1
		if unit.curse_ticks == 0:
			unit.curse_pct = 0
