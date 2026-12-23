extends SceneTree
## ใช้: godot --headless --path . --script res://tools/verify_meta.gd
## Soul Shard ต้นไม้ 9 Node เซฟ/โหลด และผลของ Node ในรอบ (ใช้ไฟล์เซฟแยก ไม่แตะเซฟจริง)

const S := RunManager.State
const TEST_PATH := "user://verify_meta.json"
const BACKUP_PATH := "user://verify_meta.bak.json"

var _failed := 0


func _initialize() -> void:
	TranslationServer.set_locale("th")
	var real := FileAccess.get_file_as_string(MetaProgress.DEFAULT_PATH)
	_clean()
	_shards()
	_tree()
	_save()
	_broken_files()
	_rogue()
	_demo_end()
	_effects()
	_clean()
	_expect("เซฟจริงไม่ถูกแตะ", FileAccess.get_file_as_string(MetaProgress.DEFAULT_PATH) == real, true)
	print("ผลรวม: %s" % ("ผ่านทั้งหมด" if _failed == 0 else "ไม่ผ่าน %d ข้อ" % _failed))
	quit(0 if _failed == 0 else 1)


func _expect(label: String, actual: Variant, expected: Variant) -> void:
	var ok: bool = actual == expected
	if not ok:
		_failed += 1
	print("[%s] %s = %s%s" % ["OK" if ok else "FAIL", label, actual, "" if ok else " (ต้องเป็น %s)" % [expected]])


func _clean() -> void:
	for path in [TEST_PATH, BACKUP_PATH]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


## เล่นจนแพ้ที่ชั้น die_at (0 = ชนะบอส, -1 = แพ้บอส)
func _run_to(die_at: int, boss := "BOSS_A") -> RunManager:
	var m := RunManager.new()
	m.start_run(1)
	m.run.rolled_boss_id = boss
	while m.state != S.RUN_RESULT:
		match m.state:
			S.DOOR_SELECT:
				m.choose_door("normal")
				m.finish_fight(m.run.floor != die_at, 50)
			S.REWARD:
				m.choose_heal()
			S.SHOP:
				m.leave_shop()
			S.CAMP:
				m.leave_camp()
			S.BOSS_PREP:
				m.start_boss()
				m.finish_fight(die_at == 0, 50)
	return m


func _shards() -> void:
	_expect("ตายชั้น 1 / ชั้น 4 (รอบแรก)", [MetaProgress.new().finish_run(_run_to(1)).total, MetaProgress.new().finish_run(_run_to(4)).total], [0, 6])
	var p := MetaProgress.new()
	_expect("ตายชั้น 6 รอบแรก", p.finish_run(_run_to(6)).total, 15)
	_expect("ตายชั้น 6 รอบสอง ไม่มีโบนัสแรก", p.finish_run(_run_to(6)).total, 10)
	_expect("ตายชั้น 8 / แพ้บอส", [p.finish_run(_run_to(8)).total, p.finish_run(_run_to(-1)).total], [14, 21])
	_expect("ชนะบอส A ครั้งแรก / ซ้ำ / บอส C ครั้งแรก", [p.finish_run(_run_to(0)).total, p.finish_run(_run_to(0)).total,
			p.finish_run(_run_to(0, "BOSS_C")).total], [36, 31, 36])
	_expect("ยอดสะสม จำนวนรอบ จำนวนชนะ", [p.shards, p.shards_total, p.runs, p.total_wins()], [163, 163, 7, 3])

	var m := RunManager.new()
	m.start_run(1)
	_expect("ยอมแพ้กลางไฟต์ไม่ได้", [m.choose_door("normal"), m.abandon()], [true, false])
	m.finish_fight(true, 50)
	_expect("ยอมแพ้หลังผ่านชั้น 1 ได้ 2 Shard", [m.abandon(), m.state, m.won, MetaProgress.new().finish_run(m).total], [true, S.RUN_RESULT, false, 2])
	_expect("ยอมแพ้ซ้ำไม่ได้", m.abandon(), false)


func _tree() -> void:
	var total := 0
	for id: String in GameData.META:
		for cost: int in GameData.META[id].cost:
			total += cost
	_expect("ต้นไม้ 9 Node รวม 200", [GameData.META.size(), total], [9, 200])
	var needs := {}
	for id: String in GameData.META:
		needs[id] = GameData.META[id].needs
	_expect("ลำดับการปลด", needs, {"MT-01": "", "MT-02": "", "MT-03": "MT-01", "MT-04": "MT-01", "MT-05": "MT-02",
			"MT-06": "MT-03", "MT-07": "MT-04", "MT-08": "MT-05", "MT-09": "MT-05"})
	var p := MetaProgress.new()
	p.shards = 9
	_expect("Shard ไม่พอ / ยังไม่ปลดตัวก่อน", [p.buy("MT-01"), p.buy("MT-03"), p.shards], [false, false, 9])
	p.shards = 28
	_expect("ซื้อ MT-02 สองระดับ 8+12 แล้วเต็ม", [p.next_cost("MT-02"), p.buy("MT-02"), p.next_cost("MT-02"), p.buy("MT-02"), p.buy("MT-02"), p.shards],
			[8, true, 12, true, false, 8])
	p.shards = 500
	for id: String in GameData.META:
		while p.buy(id):
			pass
	_expect("ซื้อครบทั้งต้น", [p.shards, roundi(p.tree_ratio() * 100.0), p.rogue_unlocked], [320, 100, true])


func _save() -> void:
	var p := MetaProgress.load_from(TEST_PATH)
	_expect("ไม่มีไฟล์ = ค่าเริ่มต้น", [p.shards, p.nodes, p.last_hero, p.language], [0, {}, "knight", ""])
	p.finish_run(_run_to(0))
	p.buy("MT-01")
	p.language = "en"
	p.select_hero("rogue")
	var q := MetaProgress.load_from(TEST_PATH)
	_expect("โหลดกลับได้ครบ", [q.shards, q.shards_total, q.nodes, q.rogue_unlocked, q.last_hero, q.shop_reached, q.boss_wins, q.runs, q.language],
			[31, 41, {"MT-01": 1, "MT-08": 1}, true, "rogue", true, {"BOSS_A": 1}, 1, "en"])
	_expect("ไฟล์เป็น JSON ธรรมดา", JSON.parse_string(FileAccess.get_file_as_string(TEST_PATH)) is Dictionary, true)
	q.reset()
	q = MetaProgress.load_from(TEST_PATH)
	_expect("ล้างความคืบหน้า เก็บภาษาไว้", [q.shards, q.nodes, q.rogue_unlocked, q.runs, q.last_hero, q.language], [0, {}, false, 0, "knight", "en"])


func _write(text: String) -> void:
	var file := FileAccess.open(TEST_PATH, FileAccess.WRITE)
	file.store_string(text)


func _broken_files() -> void:
	for text: String in ["{ \"shards\": 12, ", "", "[1, 2]"]:
		_clean()
		_write(text)
		var p := MetaProgress.load_from(TEST_PATH)
		_expect("ไฟล์เสีย \"%s\": เริ่มใหม่ เก็บของเดิม" % text, [p.shards, FileAccess.file_exists(TEST_PATH), FileAccess.get_file_as_string(BACKUP_PATH) == text],
				[0, false, true])
		p.shards = 5
		p.save()
		_expect("บันทึกใหม่ได้", MetaProgress.load_from(TEST_PATH).shards, 5)
	_write(JSON.stringify({"shards": -5, "nodes": {"MT-02": 99, "MT-01": "x", "OLD": 1}, "last_hero": "rogue", "language": "xx", "boss_wins": [1], "runs": "a"}))
	var odd := MetaProgress.load_from(TEST_PATH)
	_expect("ค่าผิดชนิดหรือเกินเพดานถูกแก้", [odd.shards, odd.nodes, odd.last_hero, odd.language, odd.boss_wins, odd.runs], [0, {"MT-02": 2}, "knight", "", {}, 0])


func _rogue() -> void:
	var p := MetaProgress.new()
	var first := p.finish_run(_run_to(4))
	_expect("ตายก่อนชั้น 5: โจรเงายังล็อก", [first.rogue_unlocked, p.is_hero_unlocked("rogue"), p.is_hero_unlocked("knight")], [false, false, true])
	var second := p.finish_run(_run_to(6))
	_expect("ผ่านชั้น 5: ปลดฟรี MT-08 ถือว่าปลดแล้ว", [second.rogue_unlocked, p.is_hero_unlocked("rogue"), p.level("MT-08"), p.shards], [true, true, 1, 21])
	_expect("แจ้งปลดครั้งเดียว", p.finish_run(_run_to(6)).rogue_unlocked, false)
	p = MetaProgress.new()
	p.shards = 45
	_expect("ปลดด้วย MT-08", [p.buy("MT-08"), p.buy("MT-02"), p.buy("MT-05"), p.buy("MT-08"), p.is_hero_unlocked("rogue"), p.shards], [false, true, true, true, true, 0])


func _demo_end() -> void:
	var p := MetaProgress.new()
	for i in 11:
		p.finish_run(_run_to(1))
	var before := p.demo_end_due()
	p.finish_run(_run_to(1))
	_expect("หน้าจบ Demo หลังรอบที่ 12", [before, p.demo_end_due()], [false, true])
	p.demo_end_seen = true
	_expect("แสดงครั้งเดียว", p.demo_end_due(), false)
	p = MetaProgress.new()
	var due := []
	for id in ["BOSS_A", "BOSS_B", "BOSS_B", "BOSS_C"]:
		p.finish_run(_run_to(0, id))
		due.append(p.demo_end_due())
	_expect("หน้าจบ Demo เมื่อชนะครบ 3 บอส", due, [false, false, false, true])


func _start(meta: Dictionary, hero := "knight") -> RunManager:
	var m := RunManager.new()
	m.start_run(1, hero, meta)
	return m


func _effects() -> void:
	var m := _start({})
	_expect("ไม่มี Node = v0.2.2", [m.run.hero_max_hp, m.run.gold, m.run.boss_slots_revealed.count(true), m.run.rare_pool_unlocked], [120, 0, 0, false])
	m = _start({"MT-02": 2, "MT-03": 1, "MT-04": 2, "MT-06": 1})
	_expect("MT-02/03/04/06", [m.run.hero_max_hp, m.run.hero_hp, m.run.gold, m.run.boss_slots_revealed.count(true), m.run.rare_pool_unlocked], [130, 130, 16, 1, true])
	_expect("MT-02 กับโจรเงา", _start({"MT-02": 1}, "rogue").run.hero_max_hp, 110)
	var opened := {}
	for i in 100:
		var r := RunManager.new()
		r.start_run(i, "knight", {"MT-03": 1})
		opened[r.run.boss_slots_revealed.find(true)] = true
	_expect("MT-03 สุ่มได้ทุกช่อง", opened.size(), 4)

	var prices := []
	m = _start({"MT-01": 1})
	for screen in 2:
		m.choose_door("normal")
		m.finish_fight(true, 100)
		m.run.gold = 100
		for i in 3:
			prices.append(m.reroll_price())
			m.reroll_draft()
		prices.append(m.run.gold)
		m.choose_heal()
	_expect("MT-01 ครั้งแรกของทุกหน้าฟรี แล้ว 10, 20", prices, [0, 10, 20, 70, 0, 10, 20, 70])

	var run := _start({"MT-05": 1, "MT-09": 2}).run
	_expect("MT-05 ราคาแคมป์", ["upgrade", "sabotage", "heal"].map(func(id: String) -> int: return CampSystem.price(run, id)), [36, 32, 16])
	run.gold = 100
	run.hero_hp = 1
	_expect("MT-09 ฟื้น 45% ของ 120", [CampSystem.heal(run), run.hero_hp, run.gold], [true, 55, 84])
	run = _start({"MT-07": 1}).run
	run.gold = 40
	_expect("MT-07 ช่องปิดยังตัดไม่ได้", CampSystem.sabotage(run, 0), false)
	run.boss_slots_revealed.fill(true)
	_expect("MT-07 ครั้งแรกฟรี ครั้งสอง 40 รวมไม่เกิน 2", [CampSystem.sabotage(run, 0), run.gold, CampSystem.sabotage(run, 1), run.gold, CampSystem.sabotage(run, 2)],
			[true, 40, true, 0, false])
