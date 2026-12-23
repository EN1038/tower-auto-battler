extends SceneTree
## ใช้: godot --headless --path . --script res://tools/verify_shop_boss.gd
## ร้านชั้น 5 และบอส 2 ตัว ค่าคาดหวังคำนวณมือจากสเปก v0.1 + จังหวะกลางและคิวบอสของ v0.2 (ข้อมูลบอส 35 → 30 ทองและเปิดคิวครบ)

const S := RunManager.State

var _failed := 0


func _initialize() -> void:
	TranslationServer.set_locale("th")
	_shop_entry()
	_shop_items()
	_shop_skills()
	_shop_reroll()
	_boss_a()
	_boss_b()
	_boss_flow()
	print("ผลรวม: %s" % ("ผ่านทั้งหมด" if _failed == 0 else "ไม่ผ่าน %d ข้อ" % _failed))
	quit(0 if _failed == 0 else 1)


func _expect(label: String, actual: Variant, expected: Variant) -> void:
	var ok: bool = actual == expected
	if not ok:
		_failed += 1
	print("[%s] %s = %s%s" % ["OK" if ok else "FAIL", label, actual, "" if ok else " (ต้องเป็น %s)" % [expected]])


## เดินถึงร้านด้วย HP และทองที่กำหนด (HP ก่อนฟื้นฟรี)
func _at_shop(hp := 50, gold := 500, seed_value := 1) -> RunManager:
	var m := RunManager.new()
	m.start_run(seed_value)
	m.run.floor = 4
	m.choose_door("normal")
	m.finish_fight(true, hp)
	m.run.queue[2] = {"id": "P-A1", "level": 1}
	m.draft_offers = [{"id": "P-A1", "level": 1}] as Array[Dictionary]
	m.take_offer(0)
	m.run.gold = gold
	return m


func _shop_entry() -> void:
	var m := _at_shop(50)
	_expect("เข้าร้านฟื้นฟรี 20%", [m.state, m.run.floor, m.run.hero_hp], [S.SHOP, 5, 74])
	_expect("ฟื้นไม่เกิน Max HP", _at_shop(118).run.hero_hp, 120)
	_expect("มีสกิลหายาก 2 ใบ", m.shop_offers.size(), 2)
	m.leave_shop()
	_expect("ออกร้านไปชั้น 6", [m.state, m.run.floor], [S.DOOR_SELECT, 6])
	_expect("ซื้อนอกร้านไม่ได้", [m.buy_item("atk"), m.run.hero_atk], [false, 10])


func _shop_items() -> void:
	var m := _at_shop(50)
	_expect("หัวใจแกร่ง", [m.buy_item("max_hp"), m.run.hero_max_hp, m.run.hero_hp, m.run.gold], [true, 145, 99, 470])
	_expect("หินลับคม", [m.buy_item("atk"), m.run.hero_atk, m.run.gold], [true, 13, 435])
	_expect("โล่ตั้งต้น", [m.hero_start_shield(), m.buy_item("start_shield"), m.hero_start_shield(), m.run.gold], [0, true, 15, 410])
	_expect("ข้อมูลบอส", [m.run.boss_intel_bought, m.buy_item("boss_intel"), m.run.boss_intel_bought, m.run.gold], [false, true, true, 380])
	_expect("ข้อมูลบอสเปิดคิวครบ 4 ช่อง", m.run.boss_slots_revealed, [true, true, true, true] as Array[bool])
	var again := ["max_hp", "atk", "start_shield", "boss_intel"].map(func(id: String) -> bool: return m.buy_item(id))
	_expect("ซื้อซ้ำไม่ได้ ทองไม่หาย", [again, m.run.gold, m.run.hero_atk, m.run.hero_max_hp], [[false, false, false, false], 380, 13, 145])
	_expect("ไม่มีสินค้าชื่อนี้", [m.buy_item("rare_skill"), m.buy_item("xx")], [false, false])
	var poor := _at_shop(50, 34)
	_expect("ทองไม่พอ", [poor.buy_item("atk"), poor.run.gold, poor.run.hero_atk], [false, 34, 10])
	poor.start_run(3)
	_expect("รอบใหม่ล้างของที่ซื้อ", [poor.run.hero_atk, poor.hero_start_shield(), poor.run.boss_intel_bought], [10, 0, false])


func _shop_skills() -> void:
	var bad := []
	for i in 300:
		var m := _at_shop(50, 500, i)
		m.run.passives[0] = {"id": "P-P1", "level": 3}
		m.reroll_shop()
		var o := m.shop_offers
		if o.size() != 2 or o[0].id == o[1].id or o[0].level != 2 or o[1].level != 2:
			bad.append("ซ้ำ/ไม่ใช่ Lv.2")
		for x in o:
			if x.id == "P-P1" or not x.id in GameData.draft_ids():
				bad.append("ใบต้องห้าม")
	_expect("กฎสกิลหายาก 300 ร้าน", bad, [])

	var m := _at_shop()
	m.shop_offers[0] = {"id": "S-P1", "level": 2, "sold": false}
	m.shop_offers[1] = {"id": "P-A1", "level": 2, "sold": false}
	_expect("ซื้อลงช่องว่าง Lv.2", [m.buy_skill(0), m.run.passives[0], m.run.gold], ["placed", {"id": "S-P1", "level": 2}, 460])
	_expect("ขายแล้วซื้อซ้ำไม่ได้", [m.shop_offers[0].sold, m.buy_skill(0), m.run.gold], [true, "", 460])
	_expect("มีอยู่ Lv.2 → Lv.3", [m.buy_skill(1), m.run.queue[2].level, m.run.gold], ["upgraded", 3, 420])

	m = _at_shop()
	m.run.queue[3] = {"id": "S-A1", "level": 1}
	m.shop_offers[0] = {"id": "B-A3", "level": 2, "sold": false}
	_expect("ช่องเต็ม: ยังไม่หักทอง", [m.buy_skill(0), m.run.gold, m.shop_offers[0].sold], ["needs_choice", 500, false])
	_expect("แทนที่ช่อง 1", [m.buy_skill(0, 0), m.run.queue[0], m.run.gold], ["replaced", {"id": "B-A3", "level": 2}, 460])
	m.run.gold = 39
	_expect("ทองไม่พอซื้อสกิล", [m.buy_skill(1), m.run.gold], ["", 39])
	_expect("สลับคิวในร้านได้", m.swap_queue(0, 1), true)


func _shop_reroll() -> void:
	var m := _at_shop(50, 200)
	m.shop_offers[0].sold = true
	var prices := []
	for i in 4:
		prices.append(m.shop_reroll_price())
		m.reroll_shop()
	_expect("ราคา Reroll ร้าน", [prices, m.run.gold], [[8, 16, 28, 28], 120])
	_expect("Reroll ได้ 2 ใบใหม่พร้อมขาย", m.shop_offers.map(func(o: Dictionary) -> bool: return o.sold), [false, false])
	m.run.gold = 7
	_expect("ทองไม่พอ Reroll", [m.reroll_shop(), m.run.gold], [false, 7])


func _boss_fight(id: String, queue: Array, hp := 1000) -> CombatEngine:
	var run := RunState.create_new(GameRng.new(1))
	run.hero_max_hp = hp
	run.hero_hp = hp
	for i in 4:
		run.queue[i] = {"id": queue[i], "level": 1} if i < queue.size() and queue[i] != "" else {}
	var e := CombatEngine.new()
	e.setup(run, [GameData.boss(id)] as Array[EnemyData], GameRng.new(1))
	e.crit_chance = 0.0
	return e


func _boss_a() -> void:
	var e := _boss_fight("BOSS_A", [])
	var boss := e.enemies[0]
	_expect("อัศวินศิลาโล่เริ่ม 45", boss.shield, 45)
	e.advance(7.9)
	# ฟัน 3 ทุกช่อง: 45 -> 42 -> การ์ดเต็ม 60 -> 57 -> 54 / ช่อง 2 ตี 23 ช่อง 3 ทุบ 35
	_expect("ก่อน 8 วิ โล่ 54 / โดน 23+35", [boss.shield, 1000 - e.hero.hp], [54, 58])
	e.advance(0.11)
	_expect("ช่อง 4 การ์ดได้แค่ถึง 60 ไม่ตี", [boss.shield, 1000 - e.hero.hp], [60, 58])
	e.advance(6.9)
	_expect("ก่อน 15 วิ DEF 7", boss.def, 7)
	e.advance(0.1)
	_expect("15 วิ ไม่เคยติดพิษ/เจาะเกราะ DEF 10", boss.def, 10)
	e.advance(30.0)
	_expect("เพิ่ม DEF ครั้งเดียว", boss.def, 10)

	e = _boss_fight("BOSS_A", ["P-A1"])
	e.advance(15.1)
	_expect("เคยติดพิษ ไม่เพิ่ม DEF", e.enemies[0].def, 7)
	e = _boss_fight("BOSS_A", ["B-A1"])
	e.advance(15.1)
	_expect("เคยโดนเจาะเกราะ ไม่เพิ่ม DEF", e.enemies[0].def, 7)

	e = _boss_fight("BOSS_A", ["ST-2", "ST-2", "ST-2", "ST-2"])
	e.enemies[0].shield = 0
	e.advance(2.01)
	_expect("การ์ดครั้งละ 20", e.enemies[0].shield, 20)


func _boss_b() -> void:
	# ฟัน 8 (10-2) แล้วโดนกัด 7+7 ดูด 40% = 5
	var e := _boss_fight("BOSS_B", [])
	e.enemies[0].hp = 200
	e.advance(2.01)
	_expect("กัดคู่ 7+7 ดูดเลือด 5", [1000 - e.hero.hp, e.enemies[0].hp], [14, 197])

	e = _boss_fight("BOSS_B", ["ST-2", "ST-2", "ST-2", "ST-2"])
	e.enemies[0].hp = 200
	e.advance(2.01)
	_expect("โล่รับ 8 ดูดเฉพาะ HP ที่เสีย 6 = 2", [1000 - e.hero.hp, e.hero.shield, e.enemies[0].hp], [6, 0, 202])
	e.advance(2.0)
	_expect("ช่อง 2 ฉกพิษ 3", e.hero.poison, 3)

	# พิษลงวินาที 1 และ 2 แล้วโดนฟัน 8 ดูด 20% = 2
	e = _boss_fight("BOSS_B", [])
	e.enemies[0].hp = 200
	e.apply_poison(e.enemies[0], 1)
	e.advance(2.01)
	_expect("บอสติดพิษ ดูดเลือดเหลือครึ่ง", e.enemies[0].hp, 192)

	# ฟันได้แค่ 1 จึงดูดได้แค่ 1
	e = _boss_fight("BOSS_B", [])
	e.hero.atk = 1
	e.advance(2.01)
	_expect("ดูดเลือดไม่เกิน Max HP", e.enemies[0].hp, 440)

	var run := RunState.create_new(GameRng.new(1))
	run.passives[0] = {"id": "S-P1", "level": 1}
	e = CombatEngine.new()
	e.setup(run, [GameData.boss("BOSS_B")] as Array[EnemyData], GameRng.new(1), 15)
	e.crit_chance = 0.0
	e.advance(2.01)
	_expect("โล่ตั้งต้น 15 / สะท้อน 2 ครั้ง", [e.hero.shield, e.enemies[0].hp], [1, 418])


func _boss_flow() -> void:
	var seen := {}
	for i in 40:
		var m := _at_shop(100, 500, i)
		m.buy_item("boss_intel")
		var card: String = GameData.boss(m.run.rolled_boss_id).intel_card()
		m.run.floor = 9
		m.leave_shop()
		m.run.floor = 9
		m.choose_door("normal")
		m.finish_fight(true, 100)
		m.choose_heal()
		m.start_boss()
		var boss := m.current_enemies()[0]
		seen[boss.id] = true
		if m.current_enemies().size() != 1 or not card.contains(boss.display_name()):
			_expect("การ์ดตรงกับบอสจริง (seed %d)" % i, false, true)
		m.finish_fight(i % 2 == 0, 10)
		if m.state != S.RUN_RESULT or m.won != (i % 2 == 0):
			_expect("จบบอสไปหน้าสรุป (seed %d)" % i, false, true)
	_expect("เจอบอสครบ 3 ตัว การ์ดตรงทั้ง 40 รอบ", seen.size(), 3)
