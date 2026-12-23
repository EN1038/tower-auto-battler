class_name CombatEngine
extends RefCounted
## ตรรกะการต่อสู้ล้วน ๆ ไม่มีโหนด เดินทีละ STEP วินาที
## ทุกฝ่ายลงมือพร้อมกันทุกจังหวะกลาง (GameData.CLASH.beat) ด้วยช่องคิวเดียวกัน

@warning_ignore_start("unused_signal")
signal skill_cast(slot: int, skill_id: String, level: int)
## ชน Clash ชนะ kind = "shatter" / "deflect" / "interrupt" (ส่งก่อนฮีโร่ลงมือ)
signal clash_won(kind: String, opponent: CombatUnit, slot: int)
signal enemy_acted(enemy: CombatUnit, move: Dictionary)
## ไม่ได้ใช้ท่าในจังหวะนี้ reason = "stunned" / "shatter" / "interrupt"
signal enemy_skipped(enemy: CombatUnit, reason: String)
signal unit_damaged(target: CombatUnit, hp_loss: int, absorbed: int, kind: String)
signal direct_hit(attacker: CombatUnit, target: CombatUnit, damage: int, crit: bool)
signal poison_applied(target: CombatUnit, stacks: int)
signal poison_cleansed(unit: CombatUnit, stacks: int)
signal poison_damaged(target: CombatUnit, amount: int)
signal shield_gained(unit: CombatUnit, amount: int)
signal shield_broken(unit: CombatUnit)
signal healed(unit: CombatUnit, amount: int)
signal status_applied(unit: CombatUnit, kind: String, value: int)
signal unit_died(unit: CombatUnit)
signal passive_triggered(skill_id: String)
## ปราการเหล็กของอัศวิน: ตีหนักของศัตรูตัวอื่นในช่องที่สวนสำเร็จเบาลง
signal bulwark_triggered(enemy: CombatUnit)
signal sudden_death_changed(bonus: float)
signal hardened(unit: CombatUnit, def_bonus: int)
## โล่ถูกทำลายโดยท่าศัตรู (ไม่ใช่จากดาเมจ)
signal shield_crushed(unit: CombatUnit, amount: int)
## เส้นใยแค้นของบอส C เปลี่ยน / atk_gained > 0 = ครบแล้ว ATK เพิ่ม
signal threads_changed(unit: CombatUnit, atk_gained: int)
signal life_drained(unit: CombatUnit, halved: bool)
signal fight_ended(won: bool)
@warning_ignore_restore("unused_signal")

const STEP := 0.05
const TIME_EPSILON := 0.000001

var hero: CombatUnit
var enemies: Array[CombatUnit] = []
var time: float = 0.0
var crit_chance: float = 0.0
## ช่องคิวของจังหวะที่กำลังจะถึง (ใช้ร่วมกันทั้งฮีโร่และศัตรู)
var next_slot: int = 0
## tick ที่เหลือก่อนจังหวะถัดไป
var beat_in: int = 0
var clash_wins := {"shatter": 0, "deflect": 0, "interrupt": 0}
var sudden_death_active: bool = false
var sudden_death_bonus: float = 0.0
var ended: bool = false
var won: bool = false

var _rng: GameRng
var _tick: int = 0
var _leftover: float = 0.0
var _queue: Array[Dictionary] = []
## id -> ค่าตามเลเวล
var _passives: Dictionary = {}
## โบนัสไล่ต้อนที่รอสกิลถัดไป / ของสกิลที่กำลังร่าย (%)
var _pending_bonus_pct: int = 0
var _cast_bonus_pct: int = 0
## โบนัส Clash-Chain ที่รอช่องถัดไป / ของสกิลที่กำลังร่าย (%)
var _pending_chain_pct: int = 0
var _cast_chain_pct: int = 0
## ฉวยจังหวะของโจรเงา: รอสกิลที่ทำดาเมจครั้งถัดไป / ของสกิลที่กำลังร่าย (%)
var _innate: String = ""
var _innate_pct: int = 0
var _pending_innate_pct: int = 0
var _cast_innate_pct: int = 0
## ปราการเหล็กของอัศวิน (% ที่ลด, 0 = ไม่มี)
var _bulwark_pct: int = 0
## คำสาปที่กดสกิลที่กำลังร่าย (%)
var _cast_curse_pct: int = 0
## ผลชนของจังหวะปัจจุบัน
var _clash: String = ""
## ศัตรูที่ถูกแก้ทางจังหวะนี้ (null = ไม่ชนะ)
var _opponent: CombatUnit
## ผลเพิ่มของสกิลที่ชนะ Clash จังหวะนี้ ({} = ไม่ชนะ)
var _win: Dictionary = {}
## % ATK ศัตรูที่สะท้อนในการสวนครั้งล่าสุด
var reflect_pct: int = 0
var _leech_ready_tick: int = 0


func setup(run: RunState, enemy_data: Array[EnemyData], rng: GameRng, hero_start_shield: int = 0) -> void:
	_rng = rng
	var hero_data := GameData.hero(run.hero_id)
	crit_chance = hero_data.crit_chance
	_innate = hero_data.get("innate", "")
	_innate_pct = hero_data.get("innate_pct", 0)
	_bulwark_pct = hero_data.get("bulwark_pct", 0)
	beat_in = beat_ticks()
	_queue = run.queue.duplicate(true)
	for slot in run.passives:
		if not slot.is_empty():
			_passives[slot.id] = GameData.skill(slot.id).values(slot.level)

	hero = CombatUnit.new()
	hero.id = "HERO"
	hero.name_key = GameData.hero_key(run.hero_id)
	hero.is_hero = true
	hero.max_hp = run.hero_max_hp
	hero.hp = run.hero_hp
	hero.atk = run.hero_atk
	hero.def = hero_data.def

	for data in enemy_data:
		var unit := CombatUnit.new()
		unit.id = data.id
		unit.name_key = data.name_key
		unit.max_hp = data.hp
		unit.hp = data.hp
		unit.atk = data.atk
		unit.def = data.def
		unit.signature = data.signature
		unit.queue = data.queue
		if data.signature.has("harden_time"):
			unit.harden_in = StatusEffects.ticks(data.signature.harden_time)
		enemies.append(unit)
		gain_shield(unit, data.starting_shield)
	gain_shield(hero, hero_start_shield)

	direct_hit.connect(_on_direct_hit)
	poison_damaged.connect(_on_poison_damaged)
	shield_broken.connect(_on_shield_broken)
	unit_died.connect(_on_unit_died)


func advance(delta: float) -> void:
	if ended:
		return
	_leftover += delta
	while _leftover >= STEP - TIME_EPSILON and not ended:
		_leftover -= STEP
		_step()


func run_to_end(max_time: float) -> Dictionary:
	while not ended and time < max_time - TIME_EPSILON:
		_step()
	return {"ended": ended, "won": won, "time": time, "hero_hp": hero.hp, "sudden_death": sudden_death_active}


func apply_poison(unit: CombatUnit, stacks: int) -> void:
	StatusEffects.apply_poison(self, unit, stacks)


func gain_shield(unit: CombatUnit, amount: int) -> void:
	var cap := floori(unit.max_hp * float(GameData.COMBAT.shield_cap_ratio))
	var gained := mini(amount, cap - unit.shield)
	if gained <= 0:
		return
	unit.shield += gained
	shield_gained.emit(unit, gained)


static func beat_ticks() -> int:
	return StatusEffects.ticks(GameData.CLASH.beat)


## หน้าสุดที่ยังมีชีวิต = เป้าโจมตีปกติ
func front_enemy() -> CombatUnit:
	for unit in enemies:
		if unit.is_alive():
			return unit
	return null


## หลังสุดที่ยังมีชีวิต
func rear_enemy() -> CombatUnit:
	for i in range(enemies.size() - 1, -1, -1):
		if enemies[i].is_alive():
			return enemies[i]
	return null


## พิษเข้มข้น (P-P3) ทำให้พิษบนศัตรูลดช้าลง
func poison_decay_seconds(unit: CombatUnit) -> float:
	if not unit.is_hero and _passives.has("P-P3"):
		return _passives["P-P3"].decay_seconds
	return GameData.COMBAT.poison_decay_interval


# ---------- ลำดับใน 1 tick ----------

func _step() -> void:
	_tick += 1
	time = _tick * STEP
	_update_sudden_death()

	var all: Array[CombatUnit] = [hero]
	all.append_array(enemies)
	for unit in all:
		StatusEffects.expire(unit)
	for unit in all:
		StatusEffects.tick_poison(self, unit)
	if _check_end():
		return

	for unit in enemies:
		_harden(unit)
	beat_in -= 1
	if beat_in == 0:
		beat_in = beat_ticks()
		_beat()
		_check_end()


# ---------- จังหวะกลาง ----------

func _beat() -> void:
	var slot := next_slot
	next_slot = (slot + 1) % _queue.size()
	var actors: Array[CombatUnit] = []
	var stunned: Array[CombatUnit] = []
	for unit in enemies:
		if not unit.is_alive():
			continue
		if unit.stunned:
			unit.stunned = false
			stunned.append(unit)
			enemy_skipped.emit(unit, "stunned")
		else:
			actors.append(unit)

	# actors ไม่มีตัวที่มึนงง: ช่องที่มึนงงถือว่าไม่มีท่า จึงไม่เกิด Clash
	_opponent = _pick_opponent(actors, slot)
	_clash = "" if _opponent == null else ClashSystem.slot_result(_queue[slot], _opponent.move(slot))
	if _clash != "":
		_win_clash(_opponent, slot)
	if _clash == "shatter" or _clash == "interrupt":
		actors.erase(_opponent)
		enemy_skipped.emit(_opponent, _clash)
		_hero_cast(slot)
		# ฮีโร่ลงมือก่อน ตัวที่ตายไปแล้วจึงไม่ได้ลงมือ
		actors = actors.filter(func(unit: CombatUnit) -> bool: return unit.is_alive())
	else:
		# พร้อมกัน: คิดผลฮีโร่ก่อน แต่ศัตรูที่เพิ่งตายในจังหวะนี้ยังออกท่าได้
		_hero_cast(slot)
	for unit in actors:
		if not hero.is_alive():
			break
		_enemy_move(unit, unit.move(slot), _clash == "deflect" and unit == _opponent)
	_clash = ""
	_opponent = null
	_win = {}


## ศัตรูที่ถูกแก้ทางในช่องนี้ ตรงหลายตัวสุ่ม 1 ตัว (ใช้ตัวสุ่มเฉพาะเมื่อตรงหลายตัว ไฟต์ 1 ต่อ 1 จึงเหมือนเดิมทุกค่า)
func _pick_opponent(actors: Array[CombatUnit], slot: int) -> CombatUnit:
	var found := ClashSystem.matching(_queue[slot], actors.map(func(unit: CombatUnit) -> Dictionary: return unit.move(slot)))
	if found.is_empty():
		return null
	return actors[found[0] if found.size() == 1 else _rng.pick(found)]


func _win_clash(opponent: CombatUnit, slot: int) -> void:
	clash_wins[_clash] += 1
	_win = GameData.skill(_queue[slot].id).win_values(_queue[slot].level)
	if _win.has("stun"):
		opponent.stunned = true
	# ตรวจก่อนฮีโร่ลงมือ เพราะการโจมตีใช้เครื่องหมายไป
	var debuffed := opponent.mark_pct > 0 or opponent.armor_break > 0
	reflect_pct = _win.get("deflect_reflect_debuffed_pct", 0) if debuffed else 0
	if reflect_pct == 0:
		reflect_pct = _win.get("deflect_reflect_pct", GameData.CLASH.deflect_reflect_pct)
	clash_won.emit(_clash, opponent, slot)
	if _clash == "interrupt" and _passives.has("P-P2"):
		passive_triggered.emit("P-P2")
		_heal_hero(_passives["P-P2"].interrupt_heal)
	# ได้โล่ก่อนโดนตี จึงช่วยรับท่าที่กำลังสวน
	if _clash == "deflect" and _passives.has("S-P3"):
		passive_triggered.emit("S-P3")
		gain_shield(hero, _passives["S-P3"].shield)
	if _clash == "interrupt" and opponent.signature.has("threads_need") and opponent.threads > 0:
		opponent.threads -= 1
		threads_changed.emit(opponent, 0)


func _update_sudden_death() -> void:
	if not SuddenDeath.is_active(_tick, STEP):
		return
	var bonus := SuddenDeath.bonus_at(_tick, STEP)
	if sudden_death_active and is_equal_approx(bonus, sudden_death_bonus):
		return
	sudden_death_active = true
	sudden_death_bonus = bonus
	sudden_death_changed.emit(bonus)


## ฮีโร่ตาย = แพ้ แม้ศัตรูตายหมดพร้อมกัน
func _check_end() -> bool:
	if not hero.is_alive():
		_finish(false)
	elif front_enemy() == null:
		_finish(true)
	return ended


func _finish(victory: bool) -> void:
	ended = true
	won = victory
	fight_ended.emit(victory)


# ---------- ท่าตามเวลาของศัตรู ----------

## ครบเวลาแล้วไม่เคยติดพิษหรือโดนเจาะเกราะ: DEF เพิ่มถาวร
func _harden(unit: CombatUnit) -> void:
	if not unit.is_alive() or unit.harden_in <= 0:
		return
	unit.harden_in -= 1
	if unit.harden_in == 0 and not unit.was_poisoned and not unit.was_armor_broken:
		unit.def += int(unit.signature.harden_def)
		unit.hardened = true
		hardened.emit(unit, int(unit.signature.harden_def))


# ---------- ฮีโร่ ----------

func _hero_cast(slot: int) -> void:
	var entry := _queue[slot]
	var id: String = entry.get("id", GameData.BASIC_ATTACK_ID)
	var level: int = entry.get("level", 1)
	# โบนัสไล่ต้อนหมดไปกับสกิลนี้ แม้ไม่ได้ทำดาเมจ
	_cast_bonus_pct = _pending_bonus_pct
	_pending_bonus_pct = 0
	# โบนัสช่องถัดไปหมดไปกับช่องนี้ แล้วตั้งใหม่ถ้าช่องนี้ชนะ Clash
	_cast_chain_pct = _pending_chain_pct
	if _cast_chain_pct > 0:
		_emit_chain_passive()
	_pending_chain_pct = _next_slot_bonus()
	var skill := GameData.skill(id)
	var values := skill.values(level)
	# ฉวยจังหวะค้างไว้จนกว่าจะถึงสกิลที่ทำดาเมจ
	_cast_innate_pct = 0
	if _pending_innate_pct > 0 and (values.has("atk_pct") or values.has("damage_per_stack")):
		_cast_innate_pct = _pending_innate_pct
		_pending_innate_pct = 0
		passive_triggered.emit(_innate)
	if _clash != "":
		_pending_innate_pct = _innate_pct
	_cast_curse_pct = hero.curse_pct
	hero.curse_pct = 0
	hero.curse_ticks = 0
	skill_cast.emit(slot, id, level)
	_cast(skill, values)


## Clash-Chain (B-P1) กับจังหวะสังหาร (B-P3) ใช้ค่าที่สูงกว่า ส่วนผลชนะของสกิลเอง (B-A4) บวกเพิ่ม
func _next_slot_bonus() -> int:
	if _clash == "":
		return 0
	return maxi(_chain_pct("B-P1"), _chain_pct("B-P3")) + int(_win.get("next_pct", 0))


func _chain_pct(id: String) -> int:
	return _passives[id].chain_pct if _passives.has(id) else 0


func _emit_chain_passive() -> void:
	var best := "B-P1" if _chain_pct("B-P1") >= _chain_pct("B-P3") else "B-P3"
	if _passives.has(best):
		passive_triggered.emit(best)


## ผลของสกิลอ่านจากคีย์ในข้อมูลเลเวล + ผลชนะ Clash (_win)
func _cast(skill: SkillData, values: Dictionary) -> void:
	var front := front_enemy()
	var target := rear_enemy() if skill.target_mode == SkillData.TargetMode.BACK else front
	# แก้ทางตัวที่ไม่ใช่ตัวหน้าสุด: ทั้งสกิลย้ายไปลงตัวนั้น
	if _opponent != null and _opponent != front:
		target = _opponent
	if values.has("poison_mult"):
		_multiply_poison(target, values)
		return
	if values.has("damage_per_stack"):
		_detonate(target, values)
		return

	if values.has("atk_pct"):
		var flat: float = hero.shield * float(values.get("shield_pct", 0)) / 100.0
		for i in int(values.get("hits", 1)):
			_hero_attack(target, values.atk_pct, flat, values.get("condition_bonus_pct", 0))
			if not target.is_alive():
				_heal_hero(_cursed(values.get("kill_heal", 0)))
				break
	if target != null and target.is_alive():
		_apply_debuffs(target, values)
	if _win.has("front_atk_pct") and front.is_alive():
		# ดาเมจแยก หัก DEF ไม่คริ ไม่กินเครื่องหมาย ไม่กระตุ้น Passive
		var bonus := hero.atk * float(_win.front_atk_pct) / 100.0 * _cast_multiplier()
		DamageResolver.apply(self, front, DamageResolver.direct_amount(bonus, front), "clash")
	if values.has("shield"):
		# ช่องที่ไม่ทำดาเมจ โบนัสช่องถัดไปเพิ่มโล่แทน
		var chain := 0 if values.has("atk_pct") else _cast_chain_pct
		var amount: int = int(values.shield) + int(_win.get("shield", 0))
		gain_shield(hero, _cursed(DamageResolver.scaled(amount, 1.0 + chain / 100.0)))
	if values.has("cleanse"):
		StatusEffects.cleanse(self, hero, values.cleanse)
	if values.has("thorns"):
		StatusEffects.apply_thorns(self, hero, values.thorns, values.duration * float(_win.get("thorns_duration_mult", 1)))
	elif _win.has("thorns"):
		StatusEffects.apply_thorns(self, hero, _win.thorns, _win.thorns_seconds)
	if values.has("bonus_pct") and target != null:
		StatusEffects.apply_mark(self, target, values.bonus_pct, values.duration, _win.get("mark_uses", 1))


func _apply_debuffs(target: CombatUnit, values: Dictionary) -> void:
	if values.has("def_down"):
		var amount: int = int(values.def_down) * int(_win.get("def_down_mult", 1)) + int(_win.get("def_down_add", 0))
		StatusEffects.apply_armor_break(self, target, amount, values.duration)
	elif _win.has("def_down"):
		StatusEffects.apply_armor_break(self, target, _win.def_down, _win.def_down_seconds)
	if values.has("poison"):
		apply_poison(target, values.poison + int(_win.get("poison", 0)))


## โล่/ฮีลของช่องที่โดนคำสาป
func _cursed(amount: int) -> int:
	return DamageResolver.scaled(amount, 1.0 - _cast_curse_pct / 100.0)


func _multiply_poison(target: CombatUnit, values: Dictionary) -> void:
	if target == null:
		return
	if target.poison == 0:
		apply_poison(target, values.poison_if_none)
	else:
		apply_poison(target, target.poison * (int(values.poison_mult) - 1) + int(values.poison_add))


func _detonate(target: CombatUnit, values: Dictionary) -> void:
	if target.poison == 0:
		_hero_attack(target, values.fallback_atk_pct, 0.0, 0)
		return
	var base: int = target.poison * int(values.damage_per_stack)
	var amount := DamageResolver.scaled(base, _cast_multiplier())
	target.poison = floori(target.poison * float(_win.get("keep_poison_pct", 0)) / 100.0)
	DamageResolver.apply(self, target, amount, "burst", true)
	poison_damaged.emit(target, amount)


func _cast_multiplier() -> float:
	return (1.0 + _cast_bonus_pct / 100.0) * (1.0 + _cast_chain_pct / 100.0) * (1.0 + _cast_innate_pct / 100.0) \
			* (1.0 + int(_win.get("damage_pct", 0)) / 100.0) * (1.0 - _cast_curse_pct / 100.0) * (1.0 + sudden_death_bonus)


func _hero_attack(target: CombatUnit, atk_pct: int, flat: float, condition_bonus_pct: int) -> void:
	# เงื่อนไขตรวจก่อนตีโดน
	var debuffed := target.mark_pct > 0 or target.armor_break > 0
	if debuffed and _passives.has("B-P1"):
		flat += float(_passives["B-P1"].flat_bonus)
		passive_triggered.emit("B-P1")
	var raw := hero.atk * atk_pct / 100.0 + flat
	var crit := _rng.chance(crit_chance)
	if crit:
		raw *= float(GameData.HERO.crit_mult)
	if target.mark_pct > 0:
		raw *= 1.0 + target.mark_pct / 100.0
		StatusEffects.consume_mark(target)
	if debuffed:
		raw *= 1.0 + condition_bonus_pct / 100.0
	raw *= _cast_multiplier()
	DamageResolver.direct(self, hero, target, raw, crit)


# ---------- ศัตรู ----------

func _enemy_move(unit: CombatUnit, move: Dictionary, deflected: bool) -> void:
	if move.is_empty():
		return
	enemy_acted.emit(unit, move)
	match move.intent:
		EnemyData.Intent.GUARD:
			if unit.is_alive():
				gain_shield(unit, mini(move.shield, int(move.get("shield_cap", GameData.NO_CAP)) - unit.shield))
		EnemyData.Intent.HEX:
			_enemy_hex(unit, move)
		_:
			_enemy_attack(unit, move, deflected)


## พิษ คำสาป และดูด HP ทะลุโล่
func _enemy_hex(unit: CombatUnit, move: Dictionary) -> void:
	apply_poison(hero, move.get("poison", 0))
	if move.has("curse_pct"):
		StatusEffects.apply_curse(self, hero, move.curse_pct)
	if move.has("drain"):
		var lost := DamageResolver.apply(self, hero, DamageResolver.scaled(move.drain, 1.0 + sudden_death_bonus), "drain", true)
		_heal_enemy(unit, lost)
	if unit.signature.has("threads_need") and unit.is_alive() and unit.grudges < int(unit.signature.threads_max):
		unit.threads += 1
		var gained := 0
		if unit.threads >= int(unit.signature.threads_need):
			unit.threads = 0
			unit.grudges += 1
			gained = unit.signature.threads_atk
			unit.atk += gained
		threads_changed.emit(unit, gained)


func _heal_enemy(unit: CombatUnit, amount: int) -> void:
	var gained := mini(amount, unit.max_hp - unit.hp)
	if unit.is_alive() and gained > 0:
		unit.hp += gained
		healed.emit(unit, gained)


func _enemy_attack(unit: CombatUnit, move: Dictionary, deflected: bool) -> void:
	var raw := unit.atk * float(move.atk_pct) / 100.0 * (1.0 + sudden_death_bonus)
	if unit.is_weakened():
		raw *= 1.0 - float(GameData.CLASH.weaken_pct) / 100.0
	if deflected:
		raw *= 1.0 - float(_win.get("deflect_reduction_pct", GameData.CLASH.deflect_reduction_pct)) / 100.0
	elif _clash == "deflect" and _bulwark_pct > 0 and move.intent == EnemyData.Intent.HEAVY:
		raw *= 1.0 - _bulwark_pct / 100.0
		bulwark_triggered.emit(unit)
	# แต่ละฮิตคิด DEF โล่ หนาม และสะท้อนแยกกัน
	var was_alive := unit.is_alive()
	var hp_lost := 0
	for i in int(move.get("hits", 1)):
		hp_lost += DamageResolver.direct(self, unit, hero, raw, false)
		if not hero.is_alive() or (was_alive and not unit.is_alive()):
			break
	if unit.signature.has("lifesteal"):
		_lifesteal(unit, hp_lost)
	if deflected:
		var base := unit.atk * reflect_pct / 100.0
		DamageResolver.apply(self, unit, DamageResolver.scaled(base, 1.0 + sudden_death_bonus), "deflect")
	elif move.has("break_shield_pct") and hero.is_alive():
		_crush_shield(int(move.break_shield_pct))


## ทำลายโล่ที่เหลือหลังคิดดาเมจแล้ว
func _crush_shield(pct: int) -> void:
	var amount := floori(hero.shield * pct / 100.0)
	if amount <= 0:
		return
	hero.shield -= amount
	shield_crushed.emit(hero, amount)
	if hero.shield == 0:
		shield_broken.emit(hero)


func _lifesteal(unit: CombatUnit, hp_lost: int) -> void:
	if not unit.is_alive():
		return
	var halved := unit.poison > 0
	var ratio := float(unit.signature.lifesteal)
	if halved:
		ratio *= float(unit.signature.lifesteal_poisoned_mult)
	var amount := mini(DamageResolver.scaled(hp_lost, ratio), unit.max_hp - unit.hp)
	if amount <= 0:
		return
	unit.hp += amount
	life_drained.emit(unit, halved)
	healed.emit(unit, amount)


# ---------- หนามและ Passive (ฟังจาก signal) ----------

func _on_direct_hit(attacker: CombatUnit, target: CombatUnit, _damage: int, _crit: bool) -> void:
	if target == hero:
		if hero.thorns > 0:
			_strike_back(attacker, hero.thorns, "thorns")
		if _passives.has("S-P1") and hero.shield_before_hit > 0:
			passive_triggered.emit("S-P1")
			_strike_back(attacker, _passives["S-P1"].reflect, "reflect")
	elif attacker == hero and _passives.has("P-P1") and target.is_alive():
		if _rng.chance(float(_passives["P-P1"].chance_pct) / 100.0):
			passive_triggered.emit("P-P1")
			apply_poison(target, _passives["P-P1"].poison)


## ไม่สน DEF โดนโล่ได้ และไม่สะท้อนซ้อน
func _strike_back(attacker: CombatUnit, base: int, kind: String) -> void:
	DamageResolver.apply(self, attacker, DamageResolver.scaled(base, 1.0 + sudden_death_bonus), kind)


func _on_poison_damaged(target: CombatUnit, _amount: int) -> void:
	if target == hero or not _passives.has("P-P2") or _tick < _leech_ready_tick:
		return
	_leech_ready_tick = _tick + StatusEffects.ticks(_passives["P-P2"].cooldown)
	passive_triggered.emit("P-P2")
	gain_shield(hero, _passives["P-P2"].shield)
	_heal_hero(_passives["P-P2"].heal)


func _on_shield_broken(unit: CombatUnit) -> void:
	if unit != hero or not hero.is_alive() or not _passives.has("S-P2"):
		return
	passive_triggered.emit("S-P2")
	_heal_hero(_passives["S-P2"].heal)


func _on_unit_died(unit: CombatUnit) -> void:
	if unit == hero or not _passives.has("B-P2"):
		return
	_pending_bonus_pct = _passives["B-P2"].bonus_pct
	passive_triggered.emit("B-P2")
	_heal_hero(_passives["B-P2"].kill_heal)


func _heal_hero(amount: int) -> void:
	var healed_hp := mini(amount, hero.max_hp - hero.hp)
	if healed_hp <= 0 or not hero.is_alive():
		return
	hero.hp += healed_hp
	healed.emit(hero, healed_hp)
