extends SceneTree
## ใช้: godot --headless --path . --script res://tools/verify_demo_data.gd
## เนื้อหาใหม่ v0.3: สกิล 9 ใบ มอน 3 ตัว บอส C โจรเงา พูล Rare และข้อความสองภาษา
## ค่าคาดหวังคำนวณมือ (อัศวิน ATK 10 DEF 2 / โจรเงา ATK 11 DEF 1 ไม่คริ) จังหวะที่ 2, 4, 6, 8 วิ

const I := EnemyData.Intent
const HIT := {"intent": I.STRIKE, "atk_pct": 100}
const HEAVY := {"intent": I.HEAVY, "atk_pct": 150}
const GUARD := {"intent": I.GUARD, "shield": 10}
const HEX := {"intent": I.HEX, "poison": 2}
const CURSE := {"intent": I.HEX, "curse_pct": 25}

var _failed := 0


func _initialize() -> void:
	TranslationServer.set_locale("th")
	_shield_skills()
	_poison_skills()
	_combo_skills()
	_curse()
	_shield_breaker()
	_boss_c()
	_rogue()
	_rare_pool()
	_tables()
	_texts()
	print("ผลรวม: %s" % ("ผ่านทั้งหมด" if _failed == 0 else "ไม่ผ่าน %d ข้อ" % _failed))
	quit(0 if _failed == 0 else 1)


func _expect(label: String, actual: Variant, expected: Variant) -> void:
	var ok: bool = actual == expected
	if not ok:
		_failed += 1
	print("[%s] %s = %s%s" % ["OK" if ok else "FAIL", label, actual, "" if ok else " (ต้องเป็น %s)" % [expected]])


func _foe(queue: Array, atk := 20, hp := 1000) -> EnemyData:
	var e := EnemyData.new()
	e.id = "FOE"
	e.name_key = "หุ่น"
	e.hp = hp
	e.atk = atk
	e.queue.assign(queue)
	return e


func _slots(skills: Array, size: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in size:
		var text: String = skills[i] if i < skills.size() else ""
		out.append({} if text == "" else {"id": text.get_slice(":", 0), "level": int(text.get_slice(":", 1)) if text.contains(":") else 1})
	return out


func _fight(queue: Array, foes: Array, passives: Array = [], hero := "knight", shield := 0, hp := 0) -> CombatEngine:
	var run := RunState.create_new(GameRng.new(1), hero)
	run.queue = _slots(queue, 4)
	run.passives = _slots(passives, 3)
	if hp > 0:
		run.hero_max_hp = hp
		run.hero_hp = hp
	var typed: Array[EnemyData] = []
	typed.assign(foes)
	var e := CombatEngine.new()
	e.setup(run, typed, GameRng.new(1), shield)
	e.crit_chance = 0.0
	return e


func _lost(e: CombatEngine, index := 0) -> int:
	return e.enemies[index].max_hp - e.enemies[index].hp


func _hurt(e: CombatEngine) -> int:
	return e.hero.max_hp - e.hero.hp


func _shield_skills() -> void:
	var e := _fight(["S-A4"], [_foe([HEX])])
	e.advance(2.01)
	_expect("S-A4 ขัดร่าย: โล่ 6+6 ไม่ติดพิษ", [e.hero.shield, e.hero.poison], [12, 0])
	var left := []
	for lv in [1, 2, 3]:
		e = _fight(["S-A4:%d" % lv], [_foe([GUARD])])
		e.apply_poison(e.hero, 5)
		e.advance(2.01)
		left.append([e.hero.shield, e.hero.poison])
	_expect("S-A4 โล่ 6/9/12 ล้างพิษ 1/2/ทั้งหมด", left, [[6, 4], [9, 3], [12, 0]])

	e = _fight(["S-A5"], [_foe([HIT])])
	e.advance(2.01)
	_expect("S-A5 ไม่ชนะ Clash: โล่อย่างเดียว ไม่มีหนาม", [_hurt(e), e.hero.thorns, _lost(e)], [8, 0, 0])
	# ตีหนัก 30 เหลือครึ่ง 15 - DEF 2 = 13 โล่ 10 รับ เสีย 3 / หนาม 3 + สะท้อน 25% ของ 20 = 5
	e = _fight(["S-A5"], [_foe([HEAVY])])
	e.advance(2.01)
	_expect("S-A5 สวนตีหนัก: หนาม 3", [_hurt(e), e.hero.thorns, _lost(e)], [3, 3, 8])
	e.advance(5.9)
	var before := e.hero.thorns
	e.advance(0.2)
	_expect("S-A5 หนามนาน 6 วิ", [before, e.hero.thorns], [3, 0])
	e = _fight(["S-A5:3"], [_foe([HEAVY])])
	e.advance(2.01)
	_expect("S-A5 Lv.3: โล่ 18 หนาม 5", [e.hero.shield, e.hero.thorns], [5, 5])

	e = _fight(["B-A5"], [_foe([HEAVY])], ["S-P3:2"])
	e.advance(2.01)
	_expect("S-P3 Lv.2: ได้โล่ 6 ก่อนโดนตี", [_hurt(e), e.hero.shield], [7, 0])
	e = _fight(["P-A1"], [_foe([HEX])], ["S-P3:2"])
	e.advance(2.01)
	_expect("S-P3 ไม่ทำงานเมื่อขัดร่าย", e.hero.shield, 0)


func _poison_skills() -> void:
	var e := _fight(["P-A4"], [_foe([HIT]), _foe([HIT]), _foe([HIT])])
	e.advance(2.01)
	_expect("P-A4 โดนตัวหลังสุดเท่านั้น", [_lost(e, 0), _lost(e, 1), _lost(e, 2), e.enemies[2].poison], [0, 0, 5, 2])
	e = _fight(["P-A4"], [_foe([HEX]), _foe([HIT]), _foe([HIT], 20, 0)])
	e.advance(2.01)
	_expect("P-A4 ขัดร่าย: ตัวหน้าโดน 30% / ข้ามตัวที่ตาย", [_lost(e, 0), _lost(e, 1), e.enemies[1].poison, e.enemies[0].poison], [3, 5, 2, 0])
	e = _fight(["P-A4:3"], [_foe([HEX])])
	e.advance(2.01)
	_expect("P-A4 เหลือตัวเดียว: โดนทั้งสองส่วน", [_lost(e), e.enemies[0].poison], [8, 4])

	var got := []
	for foe: Dictionary in [HIT, GUARD]:
		for lv in [1, 3]:
			e = _fight(["P-A5:%d" % lv], [_foe([foe])])
			e.advance(2.01)
			got.append([e.enemies[0].poison, e.enemies[0].armor_break, _lost(e)])
	_expect("P-A5 พิษ 2/4 ลด DEF 2 ทุบโล่แตกรวม 4", got, [[2, 2, 0], [4, 2, 0], [2, 4, 0], [4, 4, 0]])

	var decay := []
	for passives: Array in [[], ["P-P3:1"], ["P-P3:2"], ["P-P3:3"]]:
		e = _fight([], [_foe([GUARD])], passives)
		e.apply_poison(e.enemies[0], 5)
		e.apply_poison(e.hero, 5)
		var at := 0.0
		while e.enemies[0].poison == 5:
			e.advance(0.1)
			at += 0.1
		decay.append(roundi(at))
	_expect("P-P3 พิษศัตรูลดทุก 3 → 5/6/7 วิ", decay, [3, 5, 6, 7])
	e = _fight([], [_foe([GUARD])], ["P-P3:3"])
	e.apply_poison(e.hero, 5)
	e.advance(3.01)
	_expect("P-P3 ไม่มีผลกับพิษบนฮีโร่", e.hero.poison, 4)


func _combo_skills() -> void:
	var e := _fight(["B-A4", "ST-1"], [_foe([HEX, GUARD])])
	e.advance(2.01)
	_expect("B-A4: 110% + โล่ 6", [_lost(e), e.hero.shield], [11, 6])
	e.enemies[0].queue = [HEX, HEX]
	e.advance(2.0)
	_expect("B-A4 ขัดร่าย: ช่องถัดไป 12 +25% = 15", _lost(e), 26)
	e = _fight(["B-A4", "ST-1"], [_foe([HIT])])
	e.advance(4.01)
	_expect("B-A4 ไม่ชนะ: ช่องถัดไปปกติ", _lost(e), 23)

	var got := []
	for foe: Dictionary in [HIT, HEAVY]:
		e = _fight(["B-A5"], [_foe([foe])])
		e.advance(2.01)
		got.append(_lost(e))
	_expect("B-A5: 15.5 → 15 / สวนตีหนัก 15.5 +30% = 20 + สะท้อน 5", got, [15, 25])

	got = []
	for passives: Array in [["B-P3:1"], ["B-P3:3"], ["B-P3:1", "B-P1:1"], ["B-P3:3", "B-P1:1"], ["B-P3:1", "B-P1:3"]]:
		e = _fight(["P-A1", "ST-1"], [_foe([HEX, HIT])], passives)
		e.advance(3.9)
		var before := _lost(e)
		var hit := [0]
		e.direct_hit.connect(func(_a: CombatUnit, target: CombatUnit, amount: int, _c: bool) -> void: if not target.is_hero: hit[0] = amount)
		e.advance(0.2)
		got.append(hit[0])
		assert(before >= 0)
	_expect("B-P3 +15/25% ไม่ซ้อน B-P1 ใช้ค่าที่สูงกว่า", got, [13, 15, 15, 15, 18])


func _curse() -> void:
	var e := _fight(["ST-1", "ST-1", "ST-1"], [_foe([CURSE, GUARD, HIT])])
	var hits: Array[int] = []
	e.direct_hit.connect(func(_a: CombatUnit, target: CombatUnit, amount: int, _c: bool) -> void: if not target.is_hero: hits.append(amount))
	e.advance(2.01)
	_expect("คำสาปติด 25% นาน 4 วิ", [e.hero.curse_pct, e.hero.curse_ticks], [25, StatusEffects.ticks(4.0)])
	e.advance(4.0)
	_expect("คำสาปลดช่องถัดไปช่องเดียว", [hits, e.hero.curse_pct], [[12, 9, 12] as Array[int], 0])
	e = _fight(["ST-1", "S-A1"], [_foe([CURSE, GUARD])])
	e.advance(4.01)
	_expect("คำสาปลดโล่ 12 → 9", e.hero.shield, 9)
	e = _fight(["P-A1"], [_foe([CURSE])])
	e.advance(2.01)
	_expect("ขัดร่ายคำสาปได้", e.hero.curse_pct, 0)
	e = _fight([], [_foe([{"intent": I.HEX, "curse_pct": 30}]), _foe([CURSE])])
	e.advance(2.01)
	_expect("คำสาปไม่ซ้อน ใช้ค่าที่แรงกว่า", e.hero.curse_pct, 30)
	e.advance(0.5)
	e.enemies.clear()
	for i in StatusEffects.ticks(4.0):
		StatusEffects.expire(e.hero)
	_expect("คำสาปหมดเวลา", e.hero.curse_pct, 0)


func _shield_breaker() -> void:
	var smash := {"intent": I.HEAVY, "atk_pct": 130, "break_shield_pct": 50}
	# 13 - 2 = 11 โล่ 20 เหลือ 9 แล้วทำลาย 4
	var e := _fight([], [_foe([smash], 10)], [], "knight", 20)
	e.advance(2.01)
	_expect("ทำลายโล่ที่เหลือครึ่งหนึ่ง ปัดลง", [e.hero.shield, _hurt(e)], [5, 0])
	# สวนได้: ก้าวหลบโล่ 7 + 20 = 27 โดน 6.5 - 2 = 4
	e = _fight(["R-ST3"], [_foe([smash], 10)], [], "knight", 20)
	e.advance(2.01)
	_expect("DEFLECT แล้วโล่ไม่ถูกทำลาย", e.hero.shield, 23)


func _boss_c() -> void:
	var boss := GameData.boss("BOSS_C")
	_expect("บอส C: HP/ATK/DEF/โล่", [boss.hp, boss.atk, boss.def, boss.starting_shield], [420, 16, 3, 0])
	var e := _fight([], [boss], [], "knight", 0, 5000)
	var log := []
	for i in 5:
		e.advance(8.0 + (0.01 if i == 0 else 0.0))
		log.append([e.enemies[0].threads, e.enemies[0].atk])
	_expect("เส้นใยแค้น: ครบ 3 → ATK +3 สูงสุด 2 ครั้ง", log, [[2, 16], [1, 19], [0, 22], [0, 22], [0, 22]])
	e = _fight(["", "P-A1"], [boss], [], "knight", 0, 5000)
	e.advance(8.01)
	var first := e.enemies[0].threads
	e.advance(4.0)
	_expect("INTERRUPT ลดสายใย 1", [first, e.enemies[0].threads], [1, 0])
	e = _fight([], [boss], [], "knight", 0, 5000)
	e.advance(7.9)
	e.hero.shield = 40
	e.hero.poison = 0
	e.enemies[0].hp = 100
	var hp := e.hero.hp
	e.advance(0.15)
	# โจมตีพื้นฐานของฮีโร่ในช่องเดียวกันโดนก่อน 10 - 3 = 7 (คำสาปช่อง 2 หมดไปช่อง 3) โล่บอส 15 รับหมด
	_expect("ช่อง 4: ดูด 6 ทะลุโล่ ฟื้นบอส 6 พิษ 2", [hp - e.hero.hp, e.hero.shield, e.enemies[0].hp, e.hero.poison], [6, 40, 106, 2])

	var run := RunState.create_new(GameRng.new(1))
	run.rolled_boss_id = "BOSS_C"
	run.boss_slots_sabotaged.fill(true)
	var q := BossScout.queue(run)
	_expect("ตัดกำลังบอส C: ตี 75% / คำสาป 15% / โล่ 7 / พิษ 1 ดูด 3",
			[q[0].atk_pct, q[1].curse_pct, q[2].shield, q[3].poison, q[3].drain], [75.0, 15, 7, 1, 3])


func _rogue() -> void:
	var run := RunState.create_new(GameRng.new(1), "rogue")
	_expect("โจรเงา: HP/ATK", [run.hero_max_hp, run.hero_hp, run.hero_atk], [105, 105, 11])
	_expect("โจรเงา: คิวเริ่มต้น", run.queue.map(func(q: Dictionary) -> String: return q.id), ["R-ST1", "R-ST2", "R-ST3", "R-ST4"])
	run.gold = 999
	_expect("สกิลเริ่มต้นไม่อยู่ในพูล อัปไม่ได้", [GameData.draft_ids(true).any(func(id: String) -> bool: return id.contains("ST-") or id.begins_with("R-")),
			CampSystem.can_upgrade(run, "R-ST1")], [false, false])
	run.hero_hp = 1
	_expect("ฟื้นแคมป์ 37 / ร้าน 21", [CampSystem.heal_amount(run), ShopSystem.heal_amount(run)], [37, 21])
	var raw := CombatEngine.new()
	raw.setup(run, [_foe([HIT])] as Array[EnemyData], GameRng.new(1), 80)
	_expect("DEF 2 / คริ 10% / เพดานโล่ 52", [raw.hero.def, raw.crit_chance, raw.hero.shield], [2, 0.10, 52])

	var hits: Array[int] = []
	var e := _fight(["R-ST1", "R-ST3", "R-ST2", "R-ST4"], [_foe([HEX, HIT, HIT, HIT])], [], "rogue")
	e.direct_hit.connect(func(_a: CombatUnit, target: CombatUnit, amount: int, _c: bool) -> void: if not target.is_hero: hits.append(amount))
	e.advance(2.01)
	_expect("กริชอาบพิษขัดร่าย: 7 + พิษ 2", [hits, e.enemies[0].poison], [[7] as Array[int], 2])
	e.advance(6.0)
	_expect("ฉวยจังหวะ: ข้ามก้าวหลบ ไปเพิ่มแทงไขว้ 5+5 แล้วหมด", hits, [7, 5, 5, 12] as Array[int])
	e = _fight(["R-ST2"], [_foe([GUARD])], [], "rogue")
	e.advance(2.01)
	_expect("แทงไขว้ทุบโล่แตก: 4+4 แล้วลด DEF 2 นาน 6 วิ", [_lost(e), e.enemies[0].armor_break, e.enemies[0].armor_break_ticks], [8, 2, StatusEffects.ticks(6.0)])
	e = _fight(["R-ST3"], [_foe([HEAVY])], [], "rogue")
	e.advance(2.01)
	_expect("ก้าวหลบสวน: โดน 15-2-7 / สะท้อน 50% ของ 20", [_hurt(e), _lost(e)], [6, 10])
	e = _fight(["P-A1", "ST-1"], [_foe([HEX, HIT])])
	e.advance(3.9)
	hits.clear()
	e.direct_hit.connect(func(_a: CombatUnit, target: CombatUnit, amount: int, _c: bool) -> void: if not target.is_hero: hits.append(amount))
	e.advance(0.2)
	_expect("อัศวินไม่มีฉวยจังหวะ", hits, [12] as Array[int])


func _rare_pool() -> void:
	var run := RunState.create_new(GameRng.new(1))
	var rng := GameRng.new(1)
	var counts := []
	for open in [false, true]:
		run.rare_pool_unlocked = open
		var rare := 0
		var bad := 0
		for i in 2000:
			var offers := DraftSystem.roll_offers(run, rng, 3, 0)
			var ids := offers.map(func(o: Dictionary) -> String: return o.id)
			bad += int(ids.size() != 3 or ids[0] == ids[1] or ids[1] == ids[2] or ids[0] == ids[2])
			for id: String in ids:
				rare += int(GameData.skill(id).rarity == SkillData.Rarity.RARE)
		counts.append([rare, bad])
	# น้ำหนัก 3 ต่อ 45 ≈ 6.7% ของ 6000 ใบ = 400
	_expect("Rare โผล่เฉพาะตอนปลด น้ำหนักครึ่งหนึ่ง (%s)" % [counts], [counts[0], counts[1][0] > 320 and counts[1][0] < 500, counts[1][1]], [[0, 0], true, 0])


func _tables() -> void:
	var stats := {}
	for id in ["M6", "M7", "M8"]:
		var m := GameData.enemy(id)
		stats[id] = [m.hp, m.atk, m.def, m.prefers_back]
	_expect("มอนใหม่ HP/ATK/DEF/ยืนหลัง", stats, {"M6": [32, 6, 0, true], "M7": [55, 11, 2, false], "M8": [95, 15, 5, false]})
	_expect("คิว M6", GameData.enemy("M6").queue, [CURSE, HIT, {"intent": I.HEX, "poison": 1}, {"intent": I.GUARD, "shield": 6}] as Array[Dictionary])
	_expect("คิว M7", GameData.enemy("M7").queue, [HIT, {"intent": I.HEAVY, "atk_pct": 130, "break_shield_pct": 50},
			{"intent": I.STRIKE, "atk_pct": 60, "hits": 2}, {"intent": I.GUARD, "shield": 8}] as Array[Dictionary])
	_expect("คิว M8", GameData.enemy("M8").queue, [HIT, {"intent": I.GUARD, "shield": 12}, {"intent": I.HEAVY, "atk_pct": 170},
			{"intent": I.HEX, "poison": 2, "curse_pct": 25}] as Array[Dictionary])
	var floors := {}
	for f: int in GameData.FLOORS:
		floors[f] = [GameData.FLOORS[f].normal.enemies, GameData.FLOORS[f].hard.enemies].map(func(a: Array) -> String: return "+".join(PackedStringArray(a)))
	for f: int in [3, 4, 7, 8, 9]:
		print("    ชั้น %d: %s" % [f, floors[f]])
	_expect("ตารางชั้นใหม่", [floors[3][1], floors[4], floors[7], floors[8][1], floors[9]],
			["M2+M6+M1", ["M2+M6", "M7+M3"], ["M6+M4+M1", "M7+M3+M3"], "M8+M4+M2", ["M5+M2", "M8+M5+M3"]])


## ทุกข้อความมีครบสองภาษา ตัวแปรตรงกัน และทุกคีย์ที่โค้ดเรียกมีจริง
func _texts() -> void:
	var file := FileAccess.open("res://localization/strings.csv", FileAccess.READ)
	var header := file.get_csv_line()
	_expect("หัวตาราง", header, PackedStringArray(["keys", "en", "th"]))
	var bad := []
	var keys := {}
	var vars := RegEx.create_from_string("\\{\\w+\\}")
	var thai := RegEx.create_from_string("[\\x{0E00}-\\x{0E7F}]")
	while not file.eof_reached():
		var row := file.get_csv_line()
		if row.size() < 3:
			continue
		if keys.has(row[0]) or row[1] == "" or row[2] == "":
			bad.append(row[0] + " ซ้ำ/ว่าง")
		keys[row[0]] = true
		var found := [row[1], row[2]].map(func(text: String) -> Array:
			var names := vars.search_all(text).map(func(r: RegExMatch) -> String: return r.get_string())
			names.sort()
			return names)
		if found[0] != found[1]:
			bad.append("%s ตัวแปรไม่ตรง %s" % [row[0], found])
		if row[0] != "UI_LANG_TH" and thai.search(row[1]) != null:
			bad.append(row[0] + " มีไทยในอังกฤษ")
		if (row[1] + row[2]).contains("อ่านฟรี"):
			bad.append(row[0] + " คำต้องห้าม")
	_expect("ตารางข้อความ %d คีย์" % keys.size(), bad, [])

	var missing := []
	var used := RegEx.create_from_string("Loc\\.t\\(\"([A-Z0-9_]+)\"")
	for path in _scripts("res://scripts"):
		for hit in used.search_all(FileAccess.get_file_as_string(path)):
			var key := hit.get_string(1)
			# ลงท้าย _ = คำนำหน้าที่โค้ดต่อท้ายเอง ต้องมีคีย์ในกลุ่มนั้น
			if not (keys.keys().any(func(k: String) -> bool: return k.begins_with(key)) if key.ends_with("_") else keys.has(key)):
				missing.append("%s: %s" % [path.get_file(), key])
	_expect("คีย์ที่โค้ดเรียกมีครบ", missing, [])

	for lang: String in Loc.LANGUAGES:
		TranslationServer.set_locale(lang)
		var broken := []
		for id: String in GameData.SKILLS:
			var s := GameData.skill(id)
			for lv in range(1, s.max_level() + 1):
				var text := "%s|%s|%s|%s" % [s.display_name(), s.description(lv), s.win_description(lv), s.win_short(lv)]
				if text.contains("{") or text.contains("SKILL_"):
					broken.append("%s Lv.%d" % [id, lv])
		for id: String in GameData.ENEMIES.keys() + GameData.BOSSES.keys():
			var u: EnemyData = GameData.boss(id) if id.begins_with("BOSS") else GameData.enemy(id)
			if u.display_name() == u.name_key or u.signature_text().ends_with("_SIG"):
				broken.append(id)
			if u is BossData and u.intel_card().split("\n").size() != 5:
				broken.append(id + " การ์ดข้อมูล")
		for id: String in GameData.HEROES:
			if not Loc.has(GameData.hero_key(id)):
				broken.append(id)
		for id: String in GameData.META:
			for suffix in ["NAME", "DESC"]:
				if not Loc.has("META_%s_%s" % [id.replace("-", "_"), suffix]):
					broken.append(id + suffix)
		_expect("ชื่อและคำอธิบายครบ (%s)" % lang, broken, [])
	TranslationServer.set_locale("th")


func _scripts(folder: String) -> Array[String]:
	var out: Array[String] = []
	for f in DirAccess.get_files_at(folder):
		if f.ends_with(".gd"):
			out.append(folder.path_join(f))
	for d in DirAccess.get_directories_at(folder):
		out.append_array(_scripts(folder.path_join(d)))
	return out
