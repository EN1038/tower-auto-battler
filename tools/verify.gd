extends SceneTree
## ใช้: godot --headless --path . --script res://tools/verify.gd
## ค่าคาดหวังเขียนแยกจาก game_data.gd ตามสเปก v0.1 และ v0.2

var _failed := 0


func _initialize() -> void:
	TranslationServer.set_locale("th")
	_check_skills()
	_check_enemies()
	_check_floors()
	_check_economy()
	_check_run_state()
	_check_clash_data()
	_check_v02_values()
	print("ผลรวม: %s" % ("ผ่านทั้งหมด" if _failed == 0 else "ไม่ผ่าน %d ข้อ" % _failed))
	quit(0 if _failed == 0 else 1)


func _expect(label: String, actual: Variant, expected: Variant) -> void:
	var ok: bool = actual == expected
	if not ok:
		_failed += 1
	print("[%s] %s = %s%s" % ["OK" if ok else "FAIL", label, actual, "" if ok else " (ต้องเป็น %s)" % [expected]])


func _check_skills() -> void:
	var active := 0
	var passive := 0
	var per_arch := {}
	var bad: Array[String] = []
	for id in GameData.draft_ids(true):
		var s := GameData.skill(id)
		if s.type == SkillData.Type.ACTIVE:
			active += 1
		else:
			passive += 1
			if s.trigger == SkillData.Trigger.NONE:
				bad.append(id + " ไม่มี trigger")
		per_arch[s.archetype] = per_arch.get(s.archetype, 0) + 1
		if s.max_level() != 3:
			bad.append(id + " เลเวลไม่ครบ 3")
	for id: String in GameData.SKILLS:
		var s := GameData.skill(id)
		for lv in range(1, s.max_level() + 1):
			if s.description(lv).contains("{"):
				bad.append("%s Lv.%d ข้อความมีตัวแปรค้าง" % [id, lv])
	_expect("สกิลดราฟต์ รวม Rare", active + passive, 24)
	_expect("พูลปกติไม่มี Rare", [GameData.draft_ids().size(), "S-P3" in GameData.draft_ids()], [21, false])
	_expect("Active", active, 15)
	_expect("Passive", passive, 9)
	_expect("สกิลต่อสาย", per_arch.values(), [8, 8, 8])
	_expect("สกิลเริ่มต้น", GameData.STARTING_QUEUE.size(), 2)
	_expect("สกิลที่ผิดปกติ", bad, [] as Array[String])


func _check_enemies() -> void:
	_expect("มอน", GameData.ENEMIES.size(), 8)
	_expect("บอส", GameData.BOSSES.size(), 3)
	for id: String in GameData.BOSSES:
		var b := GameData.boss(id)
		_expect("การ์ดข้อมูล %s ตรงชื่อและครบ 5 บรรทัด" % id,
			b.intel_card().begins_with("บอสชั้น 10: " + b.display_name()) and b.intel_card().split("\n").size() == 5, true)


func _check_floors() -> void:
	_expect("ชั้นต่อสู้", GameData.FLOORS.keys(), [1, 2, 3, 4, 6, 7, 8, 9])
	var normal := 0
	var hard := 0
	for f in [1, 2, 3, 4]:
		normal += GameData.FLOORS[f].normal.gold
		hard += GameData.FLOORS[f].hard.gold
	_expect("ทองถึงชั้น 5 ประตูปกติ", normal, 84)
	_expect("ทองถึงชั้น 5 ประตูยาก", hard, 130)
	_expect("ตัวคูณชั้น 9 ของ 100", GameData.scale_stat(100, 9), 164)
	var slime := GameData.floor_enemies(1, "normal")[0]
	var knight := GameData.floor_enemies(9, "hard")[1]
	_expect("ความยากท้าทาย: สไลม์ชั้น 1 / อัศวินชั้น 9", [slime.hp, slime.atk, knight.hp, knight.atk], [22, 4, 98, 15])
	var a := GameData.boss_enemies("BOSS_A")[0]
	var b := GameData.boss_enemies("BOSS_B")[0]
	_expect("ความยากท้าทาย: บอส A / B", [a.hp, a.atk, b.hp, b.atk], [308, 18, 308, 9])
	var ids := GameData.floor_enemies(7, "normal").map(func(e: EnemyData) -> String: return e.id)
	_expect("ชั้น 7 ปกติ: M6 ยืนหลัง", ids, ["M4", "M1", "M6"])


func _check_economy() -> void:
	var draft := range(5).map(func(i: int) -> int: return GameData.reroll_price(GameData.REROLL_DRAFT, i))
	var shop := range(4).map(func(i: int) -> int: return GameData.reroll_price(GameData.REROLL_SHOP, i))
	_expect("ราคา Reroll ดราฟต์", draft, [10, 20, 35, 55, 55])
	_expect("ราคา Reroll ร้าน", shop, [8, 16, 28, 28])


func _check_run_state() -> void:
	var a := RunState.create_new(GameRng.new(42))
	_expect("HP/ATK เริ่มรอบ", [a.hero_hp, a.hero_max_hp, a.hero_atk], [120, 120, 10])
	_expect("ช่องคิว/Passive", [a.queue.size(), a.passives.size()], [4, 3])
	_expect("คิวเริ่มต้น", a.queue.map(func(q: Dictionary) -> String: return q.get("id", "")), ["ST-1", "ST-2", "", ""])
	var deck := range(20)
	_expect("seed เดิมได้ผลเดิม", GameRng.new(7).shuffled(deck) == GameRng.new(7).shuffled(deck), true)
	var counts := {}
	for i in 3000:
		var id := RunState.create_new(GameRng.new(i)).rolled_boss_id
		counts[id] = counts.get(id, 0) + 1
	_expect("บอสสุ่มราว 1/3 (%s จาก 3000)" % counts, counts.size() == 3 and counts.values().min() > 900, true)


# ---------- v0.2 ----------

func _check_clash_data() -> void:
	var expected := {
		"BASIC": "STANDARD", "ST-1": "STANDARD", "ST-2": "COUNTER",
		"P-A1": "FAST", "P-A2": "STANDARD", "P-A3": "BREAKER",
		"S-A1": "STANDARD", "S-A2": "COUNTER", "S-A3": "BREAKER",
		"B-A1": "BREAKER", "B-A2": "FAST", "B-A3": "COUNTER",
		"S-A4": "FAST", "S-A5": "COUNTER", "P-A4": "FAST", "P-A5": "BREAKER", "B-A4": "FAST", "B-A5": "COUNTER",
		"R-ST1": "FAST", "R-ST2": "BREAKER", "R-ST3": "COUNTER", "R-ST4": "STANDARD",
	}
	var actual := {}
	var passive_roles: Array[String] = []
	for id: String in GameData.SKILLS:
		if GameData.skill(id).type == SkillData.Type.PASSIVE:
			if GameData.SKILLS[id].has("clash"):
				passive_roles.append(id)
		elif GameData.SKILLS[id].has("clash"):
			actual[id] = SkillData.ClashRole.find_key(GameData.skill(id).clash_role)
	_expect("Clash Role ของ Active", actual, expected)
	_expect("Passive ไม่มี Clash Role", passive_roles, [] as Array[String])

	# ย่อท่าเป็นข้อความเพื่อเทียบกับตารางสเปกตรง ๆ
	var queues := {
		"M1": "STRIKE 100 | STRIKE 100 | GUARD 6 | STRIKE 100",
		"M2": "STRIKE 100 | STRIKE 100 | HEAVY 150 | GUARD 8",
		"M3": "STRIKE 100 | STRIKE 100 | STRIKE 100 | HEAVY 130",
		"M4": "STRIKE 100 | HEX 1 | STRIKE 100 | HEX 1",
		"M5": "GUARD 10 | STRIKE 100 | HEAVY 140 | STRIKE 100",
		"BOSS_A": "GUARD 20/60 | STRIKE 100 | HEAVY 150 | GUARD 20/60",
		"BOSS_B": "STRIKE 70x2 | HEX 3 | STRIKE 70x2 | HEAVY 180",
	}
	for id: String in queues:
		var unit: EnemyData = GameData.boss(id) if id.begins_with("BOSS") else GameData.enemy(id)
		_expect("คิว %s" % id, " | ".join(unit.queue.map(_move_text)), queues[id])
	_expect("คิวยังอยู่หลังคูณความยาก", GameData.boss_enemies("BOSS_A")[0].queue.size() + GameData.floor_enemies(9, "hard")[0].queue.size(), 8)


func _move_text(move: Dictionary) -> String:
	var out := "%s %d" % [EnemyData.Intent.find_key(move.intent), move.get("atk_pct", move.get("shield", move.get("poison", -1)))]
	if move.has("hits"):
		out += "x%d" % move.hits
	if move.has("shield_cap"):
		out += "/%d" % move.shield_cap
	return out


func _check_v02_values() -> void:
	var c := GameData.CLASH
	_expect("Clash: จังหวะ/สวนรับ/สวนสะท้อน/อ่อนแรง/ชี้ช่องถึงชั้น",
		[c.beat, c.deflect_reduction_pct, c.deflect_reflect_pct, c.weaken_poison_stacks, c.weaken_pct, c.hint_last_floor],
		[2.0, 50, 25, 3, 20, 2])
	var bad := []
	var shorts := {}
	for id: String in GameData.SKILLS:
		var s := GameData.skill(id)
		var counters := s.type == SkillData.Type.ACTIVE and s.clash_role != SkillData.ClashRole.STANDARD
		if counters:
			shorts[s.win_short()] = true
		if counters == s.win.is_empty() or (s.win_description() + s.win_short()).contains("{") or (counters and (s.win_description() == "" or s.win_short() == "")):
			bad.append(id)
	_expect("ทุกสกิลที่แก้ทางได้มีผลชนะของตัวเอง ไม่ซ้ำกัน", [bad, shorts.size()], [[], 17])
	_expect("แคมป์: ราคาอัปเกรด/Sabotage/ฟื้นฟู", [GameData.CAMP.upgrade.price, GameData.CAMP.sabotage.price, GameData.CAMP.heal.price], [45, 40, 20])
	_expect("แคมป์: หลังชั้น/สูงสุด/ฟื้น", [GameData.CAMP.after_floor, GameData.CAMP.sabotage.max_per_run, GameData.CAMP.heal.ratio], [7, 2, 0.35])
	_expect("P-P2 ฟื้น/ขัดร่าย", [_values("P-P2", "heal"), _values("P-P2", "interrupt_heal")], [[1, 1, 2], [3, 4, 5]])
	_expect("ฟื้นเมื่อฆ่า B-A3 / B-P2", [_values("B-A3", "kill_heal"), _values("B-P2", "kill_heal")], [[8, 8, 8], [4, 6, 8]])
	_expect("Clash-Chain B-P1", _values("B-P1", "chain_pct"), [25, 40, 55])
	_expect("ความยากท้าทายไม่ถูกแก้", GameData.DIFFICULTY, {"enemy_hp": 0.8, "enemy_atk": 0.7, "boss_hp": 0.7, "boss_atk": 0.7})
	var a := RunState.create_new(GameRng.new(1))
	var b: RunState = a.duplicate(true)
	b.boss_slots_revealed[0] = true
	b.boss_slots_sabotaged[0] = true
	b.clash_wins.shatter += 1
	_expect("รอบใหม่: ช่องบอสปิดหมด ไม่แชร์กับสำเนา",
		[a.boss_slots_revealed.count(true), a.sabotage_count(), a.clash_wins.shatter, b.sabotage_count()], [0, 0, 0, 1])


func _values(id: String, key: String) -> Array:
	return GameData.skill(id).levels.map(func(v: Dictionary) -> int: return v[key])
