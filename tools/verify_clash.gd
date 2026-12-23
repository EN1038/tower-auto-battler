extends SceneTree
## ใช้: godot --headless --path . --script res://tools/verify_clash.gd
## ผล Clash ตามสเปก v0.2 ข้อ 3-4 ค่าคาดหวังคำนวณมือ (ฮีโร่ ATK 10 DEF 2 ไม่คริ)

const I := EnemyData.Intent
const HIT := {"intent": I.STRIKE, "atk_pct": 100}
const HEAVY := {"intent": I.HEAVY, "atk_pct": 150}
const GUARD := {"intent": I.GUARD, "shield": 10}
const HEX := {"intent": I.HEX, "poison": 2}

var _failed := 0


func _initialize() -> void:
	TranslationServer.set_locale("th")
	_table()
	_shatter()
	_deflect()
	_interrupt()
	_opponent()
	_fallback()
	_tie()
	_bulwark()
	_order()
	_chain()
	_survival()
	_boss_moves()
	_stats_and_stuck()
	print("ผลรวม: %s" % ("ผ่านทั้งหมด" if _failed == 0 else "ไม่ผ่าน %d ข้อ" % _failed))
	quit(0 if _failed == 0 else 1)


func _expect(label: String, actual: Variant, expected: Variant) -> void:
	var ok: bool = actual == expected
	if not ok:
		_failed += 1
	print("[%s] %s = %s%s" % ["OK" if ok else "FAIL", label, actual, "" if ok else " (ต้องเป็น %s)" % [expected]])


func _foe(queue: Array, atk := 20, hp := 1000, def := 0, shield := 0) -> EnemyData:
	var e := EnemyData.new()
	e.id = "FOE"
	e.name_key = "หุ่น"
	e.hp = hp
	e.atk = atk
	e.def = def
	e.starting_shield = shield
	e.queue.assign(queue)
	return e


func _slots(skills: Array, size: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in size:
		var text: String = skills[i] if i < skills.size() else ""
		out.append({} if text == "" else {"id": text.get_slice(":", 0), "level": int(text.get_slice(":", 1)) if text.contains(":") else 1})
	return out


func _fight(queue: Array, foes: Array, passives: Array = [], hp := 120, hero := "knight", seed_value := 1) -> CombatEngine:
	var run := RunState.create_new(GameRng.new(1), hero)
	run.queue = _slots(queue, 4)
	run.passives = _slots(passives, 3)
	run.hero_hp = hp
	var typed: Array[EnemyData] = []
	typed.assign(foes)
	var e := CombatEngine.new()
	e.setup(run, typed, GameRng.new(seed_value))
	e.crit_chance = 0.0
	return e


func _lost(e: CombatEngine, index := 0) -> int:
	return e.enemies[index].max_hp - e.enemies[index].hp


## บันทึกเหตุการณ์ย่อ
func _watch(e: CombatEngine) -> Array:
	var log := []
	# จับเฉพาะรายชื่อศัตรู ถ้าจับ e จะอ้างวนกันเอง
	var foes := e.enemies
	e.clash_won.connect(func(kind: String, _u: CombatUnit, slot: int) -> void: log.append("%s@%d" % [kind, slot + 1]))
	e.enemy_acted.connect(func(u: CombatUnit, _m: Dictionary) -> void: log.append("act%d" % foes.find(u)))
	e.enemy_skipped.connect(func(u: CombatUnit, why: String) -> void: log.append("skip%d:%s" % [foes.find(u), why]))
	e.skill_cast.connect(func(_s: int, id: String, _l: int) -> void: log.append(id))
	return log


func _table() -> void:
	var wins := []
	for role: String in SkillData.ClashRole:
		for intent: String in I:
			var kind := ClashSystem.result(SkillData.ClashRole[role], I[intent])
			if kind != "":
				wins.append("%s>%s=%s" % [role, intent, kind])
	_expect("ตาราง Clash มีแค่ 3 คู่", wins, ["BREAKER>GUARD=shatter", "COUNTER>HEAVY=deflect", "FAST>HEX=interrupt"])
	_expect("ช่องว่าง/ไม่มีท่า = ปกติ", [ClashSystem.slot_result({}, GUARD), ClashSystem.slot_result({"id": "B-A1", "level": 1}, {})], ["", ""])


func _shatter() -> void:
	# ทุบด้วยโล่ 80% = 8 การ์ดถูกยกเลิก แล้วศัตรูข้ามช่อง 2
	var e := _fight(["S-A3"], [_foe([GUARD, HIT, HIT, HIT])])
	var log := _watch(e)
	e.advance(2.01)
	_expect("ทุบด้วยโล่: ดาเมจ 16 ไม่ได้การ์ด ไม่มีโล่ฟรี ศัตรูมึน", [_lost(e), e.enemies[0].shield, e.hero.shield, e.enemies[0].stunned], [16, 0, 0, true])
	e.advance(2.0)
	_expect("มึนงงข้ามช่อง 2 ฮีโร่ไม่โดนตี", [e.hero.hp, e.enemies[0].stunned], [120, false])
	e.advance(2.0)
	_expect("ช่อง 3 กลับมาตี 18", e.hero.hp, 102)
	_expect("ลำดับเหตุการณ์", log, ["shatter@1", "skip0:shatter", "S-A3", "skip0:stunned", "BASIC", "BASIC", "act0"])

	# การ์ดติดกันสองช่อง: ช่อง 2 มึนอยู่ ไม่เกิด SHATTER ซ้ำและไม่ต่อเวลา
	e = _fight(["S-A3", "S-A3", "", ""], [_foe([GUARD, GUARD, HIT, HIT])])
	log = _watch(e)
	e.advance(6.01)
	_expect("มึนอยู่ไม่ชนซ้ำ ไม่ต่อเวลา", log, ["shatter@1", "skip0:shatter", "S-A3", "skip0:stunned", "S-A3", "BASIC", "act0"])

	# เจาะเกราะ: 6-4 = 2 แล้วลด DEF 3x2 = 6 ไม่มึน / ไม่ชนะลด 3
	e = _fight(["B-A1"], [_foe([GUARD, HIT], 20, 1000, 4)])
	e.advance(2.01)
	_expect("เจาะเกราะชนะ: ลด DEF 6 ไม่มึน", [_lost(e), e.enemies[0].armor_break, e.enemies[0].stunned], [2, 6, false])
	e.advance(2.0)
	_expect("เจาะเกราะชนะ: ช่อง 2 โดนตี 18", e.hero.hp, 102)
	e = _fight(["B-A1"], [_foe([HIT])])
	e.advance(2.01)
	_expect("เจาะเกราะไม่ชนะ: ลด DEF 3", e.enemies[0].armor_break, 3)

	# ระเบิดพิษ 5x6=30 บวกพิษวินาที 1 และ 2 (5+5) เหลือครึ่งปัดลง 2
	for pair: Array in [[GUARD, 2], [HIT, 0]]:
		e = _fight(["P-A3"], [_foe([pair[0]])])
		e.apply_poison(e.enemies[0], 5)
		e.advance(2.01)
		_expect("ระเบิดพิษเจอ%s: 40 พิษเหลือ" % ("การ์ด" if pair[0] == GUARD else "โจมตี"), [_lost(e), e.enemies[0].poison], [40, pair[1]])


func _deflect() -> void:
	# HEAVY 20x1.5=30 ครึ่งหนึ่ง 15-2=13, โล่ 8 ทะลุ 5, หนาม 3, สะท้อน 25% ของ ATK = 5
	var e := _fight(["S-A2"], [_foe([HEAVY], 20, 1000, 50)])
	e.advance(2.01)
	_expect("เกราะหนาม: ทะลุโล่ 5 ศัตรูเสีย 3+5 ไม่สน DEF", [e.hero.hp, e.hero.shield, _lost(e)], [115, 0, 8])
	_expect("เกราะหนามชนะ: หนาม 12 วิ", e.hero.thorns_ticks, 240)
	e = _fight(["S-A2"], [_foe([HIT])])
	e.advance(2.01)
	_expect("เกราะหนามไม่ชนะ: หนาม 6 วิ", e.hero.thorns_ticks, 120)
	# ยกโล่สวน 30x0.25 = 7.5-2 = 5 โล่ 8 เหลือ 3
	e = _fight(["ST-2"], [_foe([HEAVY])])
	e.advance(2.01)
	_expect("ยกโล่สวน: รับ 1 ใน 4 สะท้อน 5", [e.hero.hp, e.hero.shield, _lost(e)], [120, 3, 5])
	# ปิดฉาก 22 ลงโล่ 25 เหลือ 3 แล้วสะท้อน 5 ลงโล่ 3 เข้า HP 2
	e = _fight(["B-A3"], [_foe([HEAVY], 20, 1000, 0, 25)])
	e.advance(2.01)
	_expect("สะท้อนโดนโล่ศัตรู / ฮีโร่โดน 13", [_lost(e), e.enemies[0].shield, e.hero.hp], [2, 0, 107])
	# หมายหัว 40% + เงื่อนไข 50%: 22x1.4x1.5 = 46.2 แล้วสะท้อน 100% = 20 แม้เครื่องหมายถูกใช้ไปแล้ว
	e = _fight(["B-A2", "B-A3"], [_foe([{}, HEAVY])])
	e.advance(4.01)
	_expect("ปิดฉากใส่เป้าหมายหัว: 46 + สะท้อน 20", [_lost(e), e.enemies[0].mark_pct], [66, 0])
	# ตัวหลังตีปกติ 18 ไม่ถูกลด (สองตัวตีหนักพร้อมกันดู _bulwark)
	e = _fight(["B-A3"], [_foe([HEAVY]), _foe([HIT])])
	e.advance(2.01)
	_expect("ลดดาเมจเฉพาะตัวที่ถูกสวน 13+18", 120 - e.hero.hp, 31)


func _interrupt() -> void:
	var e := _fight(["P-A1"], [_foe([HEX])], ["P-P2:2"], 100)
	var log := _watch(e)
	e.advance(2.01)
	_expect("เขี้ยวพิษชนะ: ดาเมจ 6 พิษ 2+2 ฮีโร่ไม่ติดพิษ ฟื้น 4", [_lost(e), e.enemies[0].poison, e.hero.poison, e.hero.shield, e.hero.hp], [6, 4, 0, 0, 104])
	_expect("ขัดร่ายไม่ทำให้มึน", [log, e.enemies[0].stunned], [["interrupt@1", "skip0:interrupt", "P-A1"], false])
	# หมายหัวชนะ: ฟัน 10x1.4 = 14 สองครั้ง แล้วกลับเป็น 10
	e = _fight(["B-A2"], [_foe([HEX, {}, {}, {}])])
	e.advance(2.01)
	_expect("หมายหัวชนะ: ไม่มีดาเมจ ใช้ได้ 2 ครั้ง", [_lost(e), e.enemies[0].mark_uses], [0, 2])
	e.advance(6.0)
	_expect("หมายหัว 2 ครั้ง: 14+14+10", [_lost(e), e.enemies[0].mark_pct], [38, 0])
	e = _fight(["B-A2"], [_foe([{}])])
	e.advance(8.01)
	_expect("หมายหัวไม่ชนะ: 14+10+10", _lost(e), 34)


func _opponent() -> void:
	# ไม่มีใครแพ้ทาง: ตีตัวหน้าตามปกติ
	var e := _fight(["B-A1", "B-A1"], [_foe([HIT, HIT], 5, 7), _foe([HEAVY, HEX])])
	var log := _watch(e)
	e.advance(2.01)
	_expect("ไม่ตรงทั้งสองตัว ไม่เกิด Clash ตีตัวหน้า", [log, _lost(e), _lost(e, 1)], [["B-A1", "act0", "act1"], 6, 0])
	e.advance(2.0)
	_expect("ช่อง 2 ตัวหน้าตาย", e.enemies[0].is_alive(), false)
	e = _fight(["", "B-A1"], [_foe([HIT, HIT], 5, 10), _foe([HIT, GUARD])])
	log = _watch(e)
	e.advance(4.01)
	_expect("ตัวหน้าตายแล้วตัวถัดไปเป็นคู่ปะทะ", log, ["BASIC", "act0", "act1", "shatter@2", "skip1:shatter", "B-A1"])


## ตัวหน้าไม่ตรง ตัวหลังตรง: แก้ทางตัวหลัง และสกิลย้ายไปลงตัวนั้น
func _fallback() -> void:
	# ทุบ 6 ลงตัวหลัง + ลด DEF 6 ตัวหลังไม่ได้โล่ ตัวหน้ายังตี 18
	var e := _fight(["B-A1"], [_foe([HIT]), _foe([GUARD])])
	var log := _watch(e)
	e.advance(2.01)
	_expect("SHATTER ตัวที่ 2", [log, _lost(e), _lost(e, 1), e.enemies[1].shield, e.enemies[1].armor_break, e.enemies[0].armor_break, e.hero.hp],
			[["shatter@1", "skip1:shatter", "B-A1", "act0"], 0, 6, 0, 6, 0, 102])
	# ปิดฉาก 22 + สะท้อน 5 ลงตัวหลัง / โดน 18 + 13
	e = _fight(["B-A3"], [_foe([HIT]), _foe([HEAVY])])
	e.advance(2.01)
	_expect("DEFLECT ตัวที่ 2", [_lost(e), _lost(e, 1), 120 - e.hero.hp, e.clash_wins.deflect], [0, 27, 31, 1])
	# เขี้ยวพิษ 6 + พิษ 4 ลงตัวหลัง ฮีโร่ไม่ติดพิษ
	e = _fight(["P-A1"], [_foe([HIT]), _foe([HEX])])
	e.advance(2.01)
	_expect("INTERRUPT ตัวที่ 2", [_lost(e), _lost(e, 1), e.enemies[0].poison, e.enemies[1].poison, e.hero.poison], [0, 6, 0, 4, 0])
	# 3 ตัว ตรงตัวกลาง: สกิลเล็งหลังสุด (P-A4) ก็ย้ายมาตัวกลาง
	e = _fight(["P-A4"], [_foe([HIT]), _foe([HEX]), _foe([HIT])])
	e.advance(2.01)
	_expect("สกิลเล็งหลังย้ายไปตัวกลางที่ถูกแก้ทาง", [e.enemies[1].poison > 0, e.enemies[2].poison, _lost(e, 2)], [true, 0, 0])
	# ตัวหน้าตรงแต่มึนอยู่ → ไปแก้ทางตัวหลัง
	e = _fight(["B-A1"], [_foe([GUARD]), _foe([GUARD])])
	e.enemies[0].stunned = true
	log = _watch(e)
	e.advance(2.01)
	_expect("ตัวที่มึนงงไม่นับ ไม่ต้องสุ่ม", log, ["skip0:stunned", "shatter@1", "skip1:shatter", "B-A1"])
	# ฉวยจังหวะของโจรเงาทำงานเมื่อแก้ทางตัวที่ 2 ด้วย: ฟันพื้นฐาน 11 x1.2 = 13
	e = _fight(["B-A1", ""], [_foe([HIT, {}]), _foe([GUARD, {}])], [], 100, "rogue")
	e.advance(4.01)
	_expect("ฉวยจังหวะจากตัวที่ 2", _lost(e), 13)


## ตรงทั้งสองตัว: สุ่ม 1 ตัวจาก seed ของไฟต์
func _tie() -> void:
	var picked := [0, 0]
	var wrong := 0
	for s in 200:
		var logs := []
		for again in 2:
			var e := _fight(["S-A3", "", "", ""], [_foe([GUARD, {}, {}, {}]), _foe([GUARD, {}, {}, {}])], ["S-P3", "P-P2"], 120, "knight", s)
			var log := _watch(e)
			e.advance(2.01)
			logs.append(log)
			if again == 0:
				var hit := 0 if _lost(e) > 0 else 1
				picked[hit] += 1
				# ตัวที่โดน: 16 มึน ไม่มีโล่ / อีกตัวได้โล่ 10 ไม่เสีย HP / นับชนะ 1 ครั้ง
				wrong += int([_lost(e, hit), e.enemies[hit].stunned, e.enemies[hit].shield, _lost(e, 1 - hit), e.enemies[1 - hit].stunned,
						e.enemies[1 - hit].shield, e.clash_wins.shatter] != [16, true, 0, 0, false, 10, 1])
		wrong += int(logs[0] != logs[1])
	_expect("ตรง 2 ตัว: ผลครบที่ตัวเดียว ชนะ 1 ครั้ง seed เดิมผลเดิม", wrong, 0)
	_expect("สุ่มได้ทั้งสองตัวใกล้เคียงกัน %s" % [picked], picked[0] > 70 and picked[1] > 70, true)
	# โบนัสโล่ (S-P3) ครั้งเดียวแม้ตรง 2 ตัว: เทียบกับไฟต์ที่ตรงตัวเดียว
	var gains := []
	for second: Dictionary in [{}, HEAVY]:
		var e := _fight(["B-A3"], [_foe([HEAVY]), _foe([second])], ["S-P3"])
		var passive := []
		e.passive_triggered.connect(func(id: String) -> void: passive.append(id))
		e.advance(2.01)
		gains.append(passive.count("S-P3"))
	_expect("โบนัสเมื่อชนะทริกเกอร์ 1 ครั้งต่อช่อง", gains, [1, 1])
	# ตัวสุ่มไม่ถูกใช้เมื่อไม่ต้องสุ่ม (1 ต่อ 1 จึงเหมือน v0.3.0)
	var rng := GameRng.new(7)
	var solo := CombatEngine.new()
	var run := RunState.create_new(GameRng.new(1))
	run.queue = _slots(["S-A1"], 4)
	solo.setup(run, [_foe([HIT]), _foe([HEAVY])] as Array[EnemyData], rng)
	solo.advance(2.01)
	_expect("สวนตัวเดียวไม่ใช้ตัวสุ่ม", rng.range_int(0, 1000000), GameRng.new(7).range_int(0, 1000000))


## ปราการเหล็ก: ตีหนักตัวที่ไม่ได้ถูกสวน 20x1.5x0.5-2 = 13 (เต็ม 28)
func _bulwark() -> void:
	for pair: Array in [["knight", 26, 1], ["rogue", 41, 0]]:
		var e := _fight(["B-A3"], [_foe([HEAVY]), _foe([HEAVY])], [], 100, pair[0])
		var shown := []
		e.bulwark_triggered.connect(func(u: CombatUnit) -> void: shown.append(u.is_alive()))
		e.advance(2.01)
		_expect("ตีหนักพร้อมกัน 2 ตัว (%s)" % pair[0], [100 - e.hero.hp, shown.size(), e.clash_wins.deflect], [pair[1], pair[2], 1])
	var e := _fight(["B-A3"], [_foe([HEAVY]), _foe([HEAVY]), _foe([HEAVY])], [], 100)
	e.advance(2.01)
	_expect("3 ตัว: ลดทั้งสองตัวที่เหลือ 13x3", 100 - e.hero.hp, 39)
	e = _fight(["B-A3"], [_foe([HEAVY]), _foe([HIT])], [], 100)
	e.advance(2.01)
	_expect("ตีปกติไม่ถูกลด 13+18", 100 - e.hero.hp, 31)
	e = _fight(["B-A1"], [_foe([GUARD]), _foe([HEAVY])], [], 100)
	e.advance(2.01)
	_expect("ชนะ SHATTER ไม่ใช่ DEFLECT: ตีหนักเต็ม 28", 100 - e.hero.hp, 28)


func _order() -> void:
	# ปะทะปกติ = พร้อมกัน: ตัวที่ตายในจังหวะนี้ยังตี 18
	var e := _fight([""], [_foe([HIT], 20, 10)])
	e.advance(2.01)
	_expect("ปกติ: ศัตรูที่ตายยังตี และฮีโร่ชนะ", [e.hero.hp, e.ended, e.won], [102, true, true])
	e = _fight(["ST-1"], [_foe([HIT], 20, 1000)], [], 5)
	e.advance(2.01)
	_expect("ฮีโร่ตาย สกิลยังออกผล", [_lost(e), e.ended, e.won], [12, true, false])
	# SHATTER ฆ่าตัวหน้า ตัวหลังยังลงมือ
	e = _fight(["B-A1"], [_foe([GUARD], 20, 6), _foe([HIT], 20)])
	e.advance(2.01)
	_expect("SHATTER: ฮีโร่ก่อน ตัวอื่นตามหลัง 18", [e.enemies[0].is_alive(), e.hero.hp], [false, 102])
	# ได้โล่ก่อนโดนตี
	e = _fight(["ST-2"], [_foe([HIT], 20)])
	e.advance(2.01)
	_expect("โล่ในจังหวะเดียวกันรับดาเมจได้ 18-8", e.hero.hp, 110)


func _chain() -> void:
	# 6 แล้วช่อง 2 = 12+3(ฉวยโอกาส)=15 x1.25 = 18, ช่อง 3 = 15 (หมดแล้ว)
	var e := _fight(["B-A1", "ST-1", "ST-1"], [_foe([GUARD, {}, {}, {}])], ["B-P1"])
	var hits := []
	e.unit_damaged.connect(func(_u: CombatUnit, hp: int, _a: int, _k: String) -> void: hits.append(hp))
	e.advance(6.01)
	_expect("Clash-Chain +25% เฉพาะช่องถัดไป", hits, [6, 18, 15])
	# โล่ 12 x1.4 = 16
	e = _fight(["B-A1", "S-A1"], [_foe([GUARD, {}, {}, {}])], ["B-P1:2"])
	e.advance(4.01)
	_expect("ช่องถัดไปไม่ทำดาเมจ: โล่ +40%", e.hero.shield, 16)
	# ช่อง 4 ต่อช่อง 1
	e = _fight(["ST-1", "", "", "B-A1"], [_foe([{}, {}, {}, GUARD])], ["B-P1"])
	hits.clear()
	e.unit_damaged.connect(func(_u: CombatUnit, hp: int, _a: int, _k: String) -> void: hits.append(hp))
	e.advance(10.01)
	_expect("ช่อง 4 ต่อช่อง 1", hits, [12, 10, 10, 6, 18])


func _survival() -> void:
	# พิษ 3: 20 x0.8 - 2 = 14 / พิษ 2: 18
	for pair: Array in [[3, 14], [2, 18]]:
		var e := _fight([""], [_foe([HIT])])
		e.enemies[0].poison = pair[0]
		e.enemies[0].poison_tick_in = 999
		e.enemies[0].poison_decay_in = 999
		e.advance(2.01)
		_expect("พิษ %d สแตก ฮีโร่โดน" % pair[0], 120 - e.hero.hp, pair[1])
	var f := _fight([""], [_foe([{}])], ["P-P2:3"], 100)
	f.apply_poison(f.enemies[0], 5)
	f.advance(1.9)
	_expect("เลือดพิษ Lv.3: โล่ 3 ฟื้น 2", [f.hero.shield, f.hero.hp], [3, 102])
	f = _fight(["B-A3"], [_foe([{}], 1, 20), _foe([{}])], ["B-P2:2"], 80)
	f.advance(2.01)
	_expect("ปิดฉากฆ่าได้ 8 + ไล่ต้อน 6", f.hero.hp, 94)
	f = _fight(["B-A3"], [_foe([{}], 1, 30)], [], 80)
	f.advance(2.01)
	_expect("ปิดฉากไม่ตาย ไม่ฟื้น", f.hero.hp, 80)


func _boss_moves() -> void:
	# ฟันพื้นฐาน 10-7=3 ลงโล่ 45 เหลือ 42 แล้วการ์ด +20 ติดเพดาน 60
	var e := _fight([], [GameData.boss("BOSS_A")])
	e.advance(2.01)
	_expect("บอส A การ์ดไม่เกิน 60", e.enemies[0].shield, 60)
	e.advance(4.0)
	_expect("บอส A ช่อง 2 ตี 23 ช่อง 3 ทุบ 35", 120 - e.hero.hp, 58)
	e.advance(9.1)
	_expect("บอส A ครบ 15 วิ DEF +3", [e.enemies[0].hardened, e.enemies[0].def], [true, 10])
	# บอส B ATK 13: 9.1-2=7 x2 = 14, ดูด 40% = 5 แต่ HP เต็มก่อนโดนฟัน 8 จึงฟื้นได้
	e = _fight([], [GameData.boss("BOSS_B")])
	e.advance(2.01)
	_expect("บอส B กัดคู่ 14 ดูดเลือด 5", [120 - e.hero.hp, _lost(e)], [14, 3])
	e.advance(2.0)
	_expect("บอส B ช่อง 2 ใส่พิษ 3", e.hero.poison, 3)


func _stats_and_stuck() -> void:
	var e := _fight(["S-A3", "B-A2", "B-A3", ""], [_foe([GUARD, HEX, HEAVY, HIT], 5)])
	e.advance(8.01)
	# ช่อง 2 มึนจากทุบด้วยโล่ จึงไม่เกิด INTERRUPT
	_expect("สถิติ Clash รอบคิวแรก", e.clash_wins, {"shatter": 1, "deflect": 1, "interrupt": 0})
	var stuck := 0
	var fights := 0
	for floor_no: int in GameData.FLOORS:
		for door in ["normal", "hard"]:
			for q: Array in [["ST-1", "ST-2"], ["S-A1:3", "S-A2:3", "S-A1:3", "S-A2:3"], ["B-A1", "B-A2", "B-A3", "P-A3"]]:
				fights += 1
				stuck += int(not _fight(q, GameData.floor_enemies(floor_no, door)).run_to_end(600.0).ended)
	for id: String in GameData.BOSSES:
		fights += 1
		stuck += int(not _fight(["S-A1:3", "S-A1:3", "S-A2:3", "S-A2:3"], GameData.boss_enemies(id)).run_to_end(600.0).ended)
	_expect("ไฟต์ไม่ค้าง (%d ไฟต์)" % fights, stuck, 0)
	# เดินทีละเฟรมไม่เท่ากันต้องได้ผลเท่ารันรวด
	var a := _fight(["B-A1", "P-A1", "S-A2", "B-A3"], GameData.floor_enemies(8, "hard"), ["B-P1", "P-P1"])
	var b := _fight(["B-A1", "P-A1", "S-A2", "B-A3"], GameData.floor_enemies(8, "hard"), ["B-P1", "P-P1"])
	var r := a.run_to_end(600.0)
	var n := 0
	while not b.ended and n < 100000:
		b.advance([0.016, 0.031, 0.007][n % 3])
		n += 1
	_expect("ผลไม่ขึ้นกับเฟรม", [r.won, r.time, r.hero_hp], [b.won, b.time, b.hero.hp])
