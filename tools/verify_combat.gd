extends SceneTree
## ใช้: godot --headless --path . --script res://tools/verify_combat.gd
## ตัวเลขคาดหวังคำนวณมือจากสเปก v0.1 + จังหวะกลางของ v0.2 (ไม่ได้อ่านจาก engine)
## ศัตรูทุกตัวลงมือพร้อมฮีโร่ที่วินาที 2, 4, 6, ... ผลชน Clash ตรวจใน verify_clash.gd

const HIT := {"intent": EnemyData.Intent.STRIKE, "atk_pct": 100}

var _failed := 0


func _initialize() -> void:
	TranslationServer.set_locale("th")
	_basics()
	_poison()
	_shield()
	_burst()
	_passives()
	_enemies()
	_sudden_death()
	_full_fights()
	print("ผลรวม: %s" % ("ผ่านทั้งหมด" if _failed == 0 else "ไม่ผ่าน %d ข้อ" % _failed))
	quit(0 if _failed == 0 else 1)


func _expect(label: String, actual: Variant, expected: Variant) -> void:
	var ok: bool = actual == expected
	if not ok:
		_failed += 1
	print("[%s] %s = %s%s" % ["OK" if ok else "FAIL", label, actual, "" if ok else " (ต้องเป็น %s)" % [expected]])


## queue ว่าง = หุ่นที่ไม่ลงมือ
func _dummy(hp := 1000, def := 0, atk := 5, queue: Array = [], shield := 0) -> EnemyData:
	var e := EnemyData.new()
	e.id = "DUMMY"
	e.name_key = "หุ่น"
	e.hp = hp
	e.def = def
	e.atk = atk
	e.queue.assign(queue)
	e.starting_shield = shield
	return e


## skills เป็น "ID" หรือ "ID:level", "" = ช่องว่าง
func _slots(skills: Array, size: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in size:
		var text: String = skills[i] if i < skills.size() else ""
		if text == "":
			out.append({})
		else:
			var parts := text.split(":")
			out.append({"id": parts[0], "level": int(parts[1]) if parts.size() > 1 else 1})
	return out


func _fight(queue: Array, enemies: Array, passives: Array = [], hp := 120, seed_value := 1, crit := false) -> CombatEngine:
	var run := RunState.create_new(GameRng.new(seed_value))
	run.queue = _slots(queue, 4)
	run.passives = _slots(passives, 3)
	run.hero_hp = hp
	var typed: Array[EnemyData] = []
	typed.assign(enemies)
	var engine := CombatEngine.new()
	engine.setup(run, typed, GameRng.new(seed_value))
	if not crit:
		engine.crit_chance = 0.0
	return engine


func _lost(engine: CombatEngine, index := 0) -> int:
	return engine.enemies[index].max_hp - engine.enemies[index].hp


func _basics() -> void:
	var e := _fight([], [_dummy()])
	e.advance(1.9)
	_expect("ก่อนวินาที 2 ฮีโร่ยังไม่ร่าย", _lost(e), 0)
	e.advance(0.11)
	_expect("ช่องว่าง = ฟันพื้นฐาน 10 ที่วินาที 2", _lost(e), 10)

	var slots := []
	e = _fight(["ST-1", "ST-2", "", "ST-1"], [_dummy(1000, 2)])
	e.skill_cast.connect(func(slot: int, id: String, _lv: int) -> void: slots.append([slot, id]))
	e.advance(10.01)
	_expect("คิววนซ้ายไปขวา", slots, [[0, "ST-1"], [1, "ST-2"], [2, "BASIC"], [3, "ST-1"], [0, "ST-1"]])
	_expect("หัก DEF 2: 10+8+10+10", _lost(e), 38)

	e = _fight(["ST-1"], [_dummy(1000, 50)])
	e.advance(2.01)
	_expect("ดาเมจต่ำสุด 1", _lost(e), 1)

	e = _fight([], [_dummy(10), _dummy(1000)])
	e.advance(4.01)
	_expect("หน้าสุดตายแล้วตีตัวถัดไป", [e.enemies[0].is_alive(), _lost(e, 1)], [false, 10])


func _poison() -> void:
	var combo := _fight(["P-A1", "P-A2", "P-A3"], [_dummy()])
	combo.advance(6.01)
	_expect("เขี้ยวพิษ→ทวีพิษ→ระเบิดพิษ", _lost(combo), 35)
	var reverse := _fight(["P-A3", "P-A2", "P-A1"], [_dummy()])
	reverse.advance(6.01)
	_expect("ลำดับกลับด้าน (ต้องเบากว่า)", _lost(reverse), 13)

	var e := _fight(["P-A1", "ST-2"], [_dummy(1000, 0, 5, [], 50)])
	e.advance(4.01)
	_expect("พิษทะลุโล่: HP เสีย 4 โล่เหลือ 44", [_lost(e), e.enemies[0].shield], [4, 44])

	e = _fight(["ST-2", "ST-2", "ST-2", "ST-2"], [_dummy(1000, 20)])
	e.apply_poison(e.enemies[0], 2)
	e.advance(10.01)
	_expect("พิษ 2 ลดเองจนหมด รวม 9 (ไม่สน DEF)", [_lost(e), e.enemies[0].poison], [9, 0])

	e = _fight(["P-A2:3"], [_dummy()])
	e.apply_poison(e.enemies[0], 8)
	e.advance(2.01)
	_expect("พิษไม่เกิน 10", e.enemies[0].poison, 10)


func _shield() -> void:
	var e := _fight(["S-A1:3", "S-A1:3", "S-A1:3", "S-A1:3"], [_dummy()])
	e.advance(6.01)
	_expect("โล่ไม่เกิน 50% Max HP", e.hero.shield, 60)

	e = _fight(["S-A3"], [_dummy()])
	e.gain_shield(e.hero, 20)
	e.advance(2.01)
	_expect("ทุบด้วยโล่ 16+10 ไม่เสียโล่", [_lost(e), e.hero.shield], [26, 20])

	# หนามได้ที่ 2 หมดที่ 8 ศัตรูตีช่อง 1 และ 2 จึงโดน 2 ครั้ง x3 = 6 โล่รับ 4
	e = _fight(["S-A2", "ST-2", "ST-2", "ST-2"], [_dummy(1000, 9, 5, [HIT, HIT, {}, {}], 4)])
	e.advance(9.9)
	_expect("หนาม 6 ไม่สน DEF แต่โดนโล่ผู้โจมตี", [_lost(e), e.enemies[0].shield], [2, 0])
	_expect("หนามหมดเวลา", e.hero.thorns, 0)


func _burst() -> void:
	var e := _fight(["B-A1", "B-A2", "B-A3"], [_dummy(1000, 8)])
	e.advance(6.01)
	_expect("เจาะเกราะ→หมายหัว→ปิดฉาก: 1+41", _lost(e), 42)
	_expect("เครื่องหมายหายหลังโดนตี", e.enemies[0].mark_pct, 0)
	e.advance(2.0)
	_expect("ตีต่อขณะยังเจาะเกราะ +5", _lost(e), 47)

	e = _fight(["B-A3"], [_dummy(1000, 8)])
	e.advance(2.01)
	_expect("ปิดฉากเปล่า ๆ 22-8", _lost(e), 14)


func _passives() -> void:
	var e := _fight(["B-A1", "B-A2", "B-A3"], [_dummy(1000, 8)], ["B-P1"])
	e.advance(8.01)
	_expect("ฉวยโอกาส +3: 1+47+8", _lost(e), 56)

	e = _fight(["", "ST-1", "ST-1"], [_dummy(10), _dummy(1000)], ["B-P2"])
	e.advance(6.01)
	_expect("ไล่ต้อน +30% เฉพาะสกิลถัดไป: 15+12", _lost(e, 1), 27)

	e = _fight([], [_dummy(1000, 0, 10, [HIT])], ["S-P1", "S-P2"], 100)
	e.gain_shield(e.hero, 5)
	e.advance(2.01)
	_expect("ฟัน 10 + สะท้อน 6 / โล่แตกฟื้น 6: 100-3+6", [_lost(e), e.hero.hp, e.hero.shield], [16, 103, 0])

	e = _fight([], [_dummy()], ["P-P2"])
	e.apply_poison(e.enemies[0], 10)
	e.advance(3.01)
	_expect("เลือดพิษ: โล่ +1 ทุกวินาที", e.hero.shield, 3)
	e = _fight(["P-A3"], [_dummy()], ["P-P2"])
	e.apply_poison(e.enemies[0], 5)
	e.advance(2.01)
	_expect("เลือดพิษไม่เกิน 1 ครั้งต่อวินาที", e.hero.shield, 2)

	e = _fight([], [_dummy(100000000)], ["P-P1:3"])
	var procs := [0]
	e.passive_triggered.connect(func(id: String) -> void: procs[0] += 1 if id == "P-P1" else 0)
	e.advance(2000.0)
	_expect("พิษซึม Lv.3 ราว 50%% (%d จาก 1000)" % procs[0], absi(procs[0] - 500) < 80, true)


## ช่องฮีโร่ว่าง = ปะทะปกติทุกช่อง (STANDARD)
func _enemies() -> void:
	var e := _fight([], [GameData.enemy("M2")])
	e.advance(6.01)
	_expect("M2 ช่อง 3 แรง 150%: 8+8+13", 120 - e.hero.hp, 29)
	# ฮีโร่ฟันช่องละ 9 ช่อง 4 ได้โล่ 8 หลังโดนฟัน 40-36
	e.advance(2.0)
	_expect("M2 ช่อง 4 ตั้งการ์ด: ไม่ตี ได้โล่ 8", [120 - e.hero.hp, e.enemies[0].hp, e.enemies[0].shield], [29, 4, 8])
	# ช่อง 1 ตี 3, ช่อง 2 พิษ 1 (วินาที 4), พิษลง 1 ที่ 5 และ 6, ช่อง 3 ตี 3
	e = _fight(["ST-2", "", "", ""], [GameData.enemy("M4")])
	e.hero.shield = 0
	e.advance(4.01)
	_expect("M4 ช่อง 2 ใส่พิษ 1 ไม่ตี", [e.hero.poison, e.hero.hp], [1, 120])
	e = _fight([], [GameData.enemy("M5")])
	_expect("M5 เริ่มด้วยโล่ 15", e.enemies[0].shield, 15)
	e.advance(4.01)
	# 15-6+10-6 = 13, ตีช่อง 2: 12-2
	_expect("M5 ช่อง 1 การ์ด +10 ช่อง 2 ตี 12", [e.enemies[0].shield, 120 - e.hero.hp], [13, 12])
	e = _fight(["ST-2", "ST-2", "ST-2", "ST-2"], [GameData.enemy("M3"), GameData.enemy("M1")])
	var acted := []
	e.enemy_acted.connect(func(u: CombatUnit, _m: Dictionary) -> void: acted.append(u.id))
	e.advance(4.01)
	_expect("ทุกตัวลงมือทุกจังหวะ", acted, ["M3", "M1", "M3", "M1"])


func _sudden_death() -> void:
	var e := _fight([], [_dummy()])
	e.advance(35.9)
	_expect("ก่อน 36 วิ ยังไม่คลั่ง", e.sudden_death_active, false)
	e.advance(0.11)
	_expect("36 วิ เข้าคลั่ง โบนัสยัง 0", [e.sudden_death_active, e.sudden_death_bonus], [true, 0.0])
	var before := _lost(e)
	e.advance(8.0)
	_expect("40 วิ +25% / 44 วิ +50%: 10+12+12+15", _lost(e) - before, 49)


func _full_fights() -> void:
	var start := ["ST-1", "ST-2"]
	var r := _fight(start, GameData.floor_enemies(1, "normal"), [], 120, 1, true).run_to_end(600.0)
	_expect("ชั้น 1 ปกติชนะ (%.1f วิ)" % r.time, r.won, true)
	r = _fight(start, GameData.floor_enemies(9, "hard"), [], 120, 1, true).run_to_end(600.0)
	_expect("ชั้น 9 ยากด้วยสกิลเริ่มต้นแพ้ (%.1f วิ)" % r.time, r.won, false)
	# ใช้ชั้น 8 เพราะไม่มีพิษ (พิษทะลุโล่ ฆ่าฮีโร่ก่อน 36 วิได้)
	r = _fight(["S-A1:3", "S-A1:3", "S-A1:3", "S-A1:3"], GameData.floor_enemies(8, "normal"), [], 120, 1, true).run_to_end(600.0)
	_expect("โล่ล้วนจบได้หลังคลั่ง (%.1f วิ)" % r.time, r.ended and r.time > 36.0, true)
	var a := _fight(start, GameData.floor_enemies(4, "hard"), ["P-P1"], 120, 5, true).run_to_end(600.0)
	var b := _fight(start, GameData.floor_enemies(4, "hard"), ["P-P1"], 120, 5, true).run_to_end(600.0)
	_expect("seed เดิมผลเดิม", a, b)
