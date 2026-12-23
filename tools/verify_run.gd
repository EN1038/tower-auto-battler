extends SceneTree
## ใช้: godot --headless --path . --script res://tools/verify_run.gd
## ตรวจลูป 10 ชั้น ประตู ดราฟต์ ทอง แคมป์ และการเปิด/ตัดกำลังช่องบอส (ไม่ผ่านหน้าจอ)

const S := RunManager.State
const FIGHT_FLOORS := [1, 2, 3, 4, 6, 7, 8, 9]

var _failed := 0


func _initialize() -> void:
	TranslationServer.set_locale("th")
	_loop("normal", [18, 38, 60, 84, 108, 134, 162, 192])
	_loop("hard", [28, 60, 94, 130, 166, 206, 248, 294])
	_defeat()
	_guards()
	_draft_rules()
	_reroll()
	_slots()
	_heal()
	_scout()
	_camp()
	_sabotage()
	_summary()
	_play_clock()
	_bot_runs()
	print("ผลรวม: %s" % ("ผ่านทั้งหมด" if _failed == 0 else "ไม่ผ่าน %d ข้อ" % _failed))
	quit(0 if _failed == 0 else 1)


func _expect(label: String, actual: Variant, expected: Variant) -> void:
	var ok: bool = actual == expected
	if not ok:
		_failed += 1
	print("[%s] %s = %s%s" % ["OK" if ok else "FAIL", label, actual, "" if ok else " (ต้องเป็น %s)" % [expected]])


func _new_run(seed_value := 1) -> RunManager:
	var m := RunManager.new()
	m.start_run(seed_value)
	return m


## ชนะชั้นปัจจุบันจนถึงหน้ารางวัล
func _to_reward(m: RunManager, door := "normal") -> void:
	m.choose_door(door)
	m.finish_fight(true, m.run.hero_hp)


func _offer(id: String, level := 1) -> Dictionary:
	return {"id": id, "level": level}


func _loop(door: String, expected_gold: Array) -> void:
	var m := _new_run()
	_expect("[%s] เริ่มที่เลือกประตูชั้น 1" % door, [m.state, m.run.floor], [S.DOOR_SELECT, 1])
	var floors := []
	var gold := []
	var stops := []
	for i in 40:
		match m.state:
			S.DOOR_SELECT:
				floors.append(m.run.floor)
				m.choose_door(door)
				if m.state != S.FIGHTING or m.current_enemies().size() != GameData.FLOORS[m.run.floor][door].enemies.size():
					stops.append("ไฟต์ผิด")
				m.finish_fight(true, 100)
				gold.append(m.run.gold)
			S.REWARD:
				m.choose_heal()
			S.SHOP:
				stops.append(["ร้าน", m.run.floor])
				m.leave_shop()
			S.CAMP:
				stops.append(["แคมป์", m.run.floor])
				m.leave_camp()
			S.BOSS_PREP:
				stops.append(["บอส", m.run.floor])
				m.start_boss()
				m.finish_fight(true, 50)
			S.RUN_RESULT:
				break
	_expect("[%s] ชั้นต่อสู้" % door, floors, FIGHT_FLOORS)
	_expect("[%s] ทองสะสม" % door, gold, expected_gold)
	_expect("[%s] ร้านชั้น 5 / แคมป์ก่อนชั้น 8 / บอสชั้น 10" % door, stops, [["ร้าน", 5], ["แคมป์", 8], ["บอส", 10]])
	_expect("[%s] จบรอบชนะ" % door, [m.state, m.won, m.run.hero_hp], [S.RUN_RESULT, true, 50])


func _defeat() -> void:
	var m := _new_run()
	m.choose_door("hard")
	m.finish_fight(false, 0)
	_expect("ตายกลางทาง → สรุปผลแพ้ ไม่ได้ทอง", [m.state, m.won, m.run.gold, m.run.floor], [S.RUN_RESULT, false, 0, 1])
	m.run.gold = 99
	m.start_run(2)
	_expect("เล่นอีกครั้งเริ่มใหม่หมด", [m.state, m.run.floor, m.run.gold, m.run.hero_hp], [S.DOOR_SELECT, 1, 0, 120])


func _guards() -> void:
	var m := _new_run()
	_expect("สลับคิวหน้าประตูได้", [m.swap_queue(0, 3), m.run.queue[3].get("id", ""), m.run.queue[0]], [true, "ST-1", {}])
	m.choose_door("normal")
	_expect("สลับคิวระหว่างสู้ไม่ได้", [m.swap_queue(0, 3), m.run.queue[3].get("id", "")], [false, "ST-1"])
	m.choose_heal()
	m.leave_shop()
	_expect("คำสั่งผิดหน้าจอไม่มีผล", m.state, S.FIGHTING)


func _draft_rules() -> void:
	var bad := []
	var hard_ok := 0
	for i in 500:
		var m := _new_run(i)
		m.run.passives[0] = {"id": "P-P1", "level": 3}
		m.run.queue[2] = {"id": "P-A1", "level": 2}
		_to_reward(m, "hard" if i % 2 else "normal")
		var ids := m.draft_offers.map(func(o: Dictionary) -> String: return o.id)
		if ids.size() != 3 or ids[0] == ids[1] or ids[1] == ids[2] or ids[0] == ids[2]:
			bad.append("ใบซ้ำ/ไม่ครบ")
		if "P-P1" in ids or "ST-1" in ids or "ST-2" in ids or "BASIC" in ids:
			bad.append("มีใบต้องห้าม")
		var lv2 := m.draft_offers.filter(func(o: Dictionary) -> bool: return o.level == 2).size()
		if i % 2 == 0 and lv2 != 0:
			bad.append("ประตูปกติมี Lv.2")
		elif i % 2 == 1 and lv2 >= 1:
			hard_ok += 1
	_expect("กฎดราฟต์ 500 หน้า", bad, [])
	_expect("ประตูยากมี Lv.2 ทุกหน้า", hard_ok, 250)


func _reroll() -> void:
	var m := _new_run()
	m.run.gold = 1000 - 18
	_to_reward(m)
	var prices := []
	for i in 5:
		prices.append(m.reroll_price())
		m.reroll_draft()
	_expect("ราคา Reroll", prices, [10, 20, 35, 55, 55])
	_expect("หักทองตรง", m.run.gold, 1000 - 175)
	m.choose_heal()
	_to_reward(m)
	_expect("หน้าใหม่กลับเป็น 10", m.reroll_price(), 10)
	m.run.gold = 9
	var before := m.draft_offers.duplicate(true)
	_expect("ทองไม่พอ Reroll ไม่ได้", [m.reroll_draft(), m.run.gold, m.draft_offers == before], [false, 9, true])
	var hard := _new_run()
	hard.run.gold = 500
	_to_reward(hard, "hard")
	hard.reroll_draft()
	_expect("Reroll ประตูยากยังมี Lv.2", hard.draft_offers.any(func(o: Dictionary) -> bool: return o.level == 2), true)


func _slots() -> void:
	var m := _new_run()
	_to_reward(m)
	m.draft_offers = [_offer("P-A1", 2), _offer("P-P1"), _offer("S-A1")] as Array[Dictionary]
	_expect("Active ลงช่องว่างแรก Lv.2", [m.take_offer(0), m.run.queue[2], m.state], ["placed", {"id": "P-A1", "level": 2}, S.DOOR_SELECT])
	_to_reward(m)
	m.draft_offers = [_offer("P-P1"), _offer("P-A1"), _offer("S-A1")] as Array[Dictionary]
	_expect("Passive ลงถาด Passive", [m.take_offer(0), m.run.passives[0]], ["placed", {"id": "P-P1", "level": 1}])
	_to_reward(m, "hard")
	m.draft_offers = [_offer("P-A1", 2), _offer("S-A2"), _offer("S-A1")] as Array[Dictionary]
	_expect("หยิบซ้ำอัป +1 เป็น Lv.3 ไม่กินช่อง", [m.take_offer(0), m.run.queue[2].level, m.run.queue[3]], ["upgraded", 3, {}])

	m.run.queue[3] = {"id": "S-A1", "level": 1}
	_to_reward(m)
	m.draft_offers = [_offer("B-A3"), _offer("B-A1"), _offer("S-A2")] as Array[Dictionary]
	_expect("ช่องเต็มต้องเลือกก่อน", [m.take_offer(0), m.state], ["needs_choice", S.REWARD])
	_expect("แทนที่ช่อง 1", [m.take_offer(0, 0), m.run.queue[0], m.state], ["replaced", {"id": "B-A3", "level": 1}, S.SHOP])

	m.leave_shop()
	_to_reward(m)
	m.draft_offers = [_offer("B-A1"), _offer("B-A2"), _offer("S-A2")] as Array[Dictionary]
	var gold := m.run.gold
	var queue := m.run.queue.duplicate(true)
	m.discard_offer(0)
	_expect("ทิ้งใบใหม่รับ 10 ทอง", [m.run.gold - gold, m.run.queue == queue, m.state], [10, true, S.DOOR_SELECT])
	_to_reward(m)
	m.draft_offers = [_offer("P-P2"), _offer("B-A2"), _offer("S-A2")] as Array[Dictionary]
	gold = m.run.gold
	m.discard_offer(0)
	_expect("ทิ้งรับทองไม่ได้ถ้ายังมีช่องว่าง", [m.run.gold - gold, m.state], [0, S.REWARD])


func _heal() -> void:
	var m := _new_run()
	m.choose_door("normal")
	m.finish_fight(true, 50)
	m.choose_heal()
	_expect("ฟื้นฟู 30% ของ 120", m.run.hero_hp, 86)
	m.run.hero_max_hp = 145
	m.choose_door("normal")
	m.finish_fight(true, 50)
	m.choose_heal()
	_expect("ปัดขึ้น 30% ของ 145", m.run.hero_hp, 94)
	m.choose_door("normal")
	m.finish_fight(true, 140)
	m.choose_heal()
	_expect("ไม่เกิน Max HP", m.run.hero_hp, 145)


func _scout() -> void:
	var bad := []
	var counts := [0, 0, 0, 0]
	for i in 200:
		var m := _new_run(i)
		_to_reward(m)
		if m.run.boss_slots_revealed.has(true) or not m.scouted_slots.is_empty():
			bad.append("ประตูปกติเปิดช่อง")
		m.choose_heal()
		for n in 4:
			m.run.floor = n + 1
			_to_reward(m, "hard")
			if m.scouted_slots.size() != 1 or m.run.boss_slots_revealed.count(true) != n + 1:
				bad.append("ประตูยากครั้งที่ %d" % (n + 1))
			if n == 0:
				counts[m.scouted_slots[0]] += 1
			m.choose_heal()
			m.leave_shop()
		_to_reward(m, "hard")
		if not m.scouted_slots.is_empty():
			bad.append("เปิดเกิน 4 ช่อง")
	_expect("Scout: ประตูยากเปิดทีละ 1 ช่องจนครบ 4 ประตูปกติไม่เปิด", bad, [])
	_expect("Scout: สุ่มได้ทุกช่อง (%s)" % [counts], counts.min() > 25, true)
	var lost := _new_run()
	lost.choose_door("hard")
	lost.finish_fight(false, 0)
	_expect("Scout: แพ้ประตูยากไม่เปิดช่อง", lost.run.boss_slots_revealed.has(true), false)


## ถึงแคมป์ด้วย HP และทองที่กำหนด
func _at_camp(gold := 500, hp := 50) -> RunManager:
	var m := _new_run()
	m.run.floor = 7
	m.choose_door("normal")
	m.finish_fight(true, hp)
	m.run.queue[2] = _offer("P-A1")
	m.run.passives[0] = _offer("P-P1", 2)
	m.draft_offers = [_offer("P-A1"), _offer("S-A1"), _offer("S-A2")] as Array[Dictionary]
	m.take_offer(0)
	m.run.gold = gold
	return m


func _camp() -> void:
	var m := _at_camp()
	_expect("หลังรางวัลชั้น 7 → แคมป์", [m.state, m.run.floor], [S.CAMP, 8])
	_expect("อัปเกรด Active 45", [m.camp_upgrade("P-A1"), m.run.queue[2], m.run.gold], [true, _offer("P-A1", 3), 455])
	_expect("อัปเกรด Passive ซื้อซ้ำได้", [m.camp_upgrade("P-P1"), m.run.passives[0], m.run.gold], [true, _offer("P-P1", 3), 410])
	_expect("เลเวลสูงสุด/ไม่มีสกิล/สกิลเริ่มต้น อัปไม่ได้", [m.camp_upgrade("P-A1"), m.camp_upgrade("S-A1"), m.camp_upgrade("ST-1"), m.run.gold],
			[false, false, false, 410])
	_expect("ฟื้นฟู 35% ราคา 20", [m.camp_heal(), m.run.hero_hp, m.run.gold], [true, 92, 390])
	_expect("ฟื้นซ้ำไม่เกิน Max HP", [m.camp_heal(), m.run.hero_hp, m.run.gold], [true, 120, 370])
	_expect("เลือดเต็มซื้อฟื้นไม่ได้", [m.camp_heal(), m.run.gold], [false, 370])
	m.run.hero_hp = 1
	m.run.hero_max_hp = 145
	m.camp_heal()
	_expect("ฟื้น 35% ปัดขึ้น", m.run.hero_hp, 52)

	_expect("ช่องปิดอยู่ตัดกำลังไม่ได้", [range(4).map(m.camp_sabotage), m.run.gold], [[false, false, false, false], 350])
	m.run.boss_slots_revealed.assign([true, true, false, true])
	_expect("ตัดกำลังช่อง 1 ราคา 40", [m.camp_sabotage(0), m.run.gold], [true, 310])
	_expect("ช่องเดิม/ช่องปิด/นอกช่วง ตัดไม่ได้", [m.camp_sabotage(0), m.camp_sabotage(2), m.camp_sabotage(-1), m.camp_sabotage(4), m.run.gold],
			[false, false, false, false, 310])
	_expect("สูงสุด 2 ครั้งต่อรอบ", [m.camp_sabotage(3), m.camp_sabotage(1), m.run.sabotage_count(), m.run.gold], [true, false, 2, 270])
	_expect("นับการซื้อในแคมป์", [m.run.camp_upgrades, m.run.camp_heals], [2, 3])
	_expect("สลับคิวในแคมป์ได้", m.swap_queue(0, 1), true)
	_expect("ออกแคมป์ → ประตูชั้น 8", [m.leave_camp(), m.state, m.run.floor], [true, S.DOOR_SELECT, 8])
	_expect("ซื้อนอกแคมป์ไม่ได้", [m.camp_upgrade("P-P1"), m.camp_sabotage(1), m.camp_heal(), m.leave_camp()], [false, false, false, false])

	var poor := _at_camp(19)
	poor.run.boss_slots_revealed.fill(true)
	_expect("ทองไม่พอทุกอย่าง", [poor.camp_heal(), poor.camp_sabotage(0), poor.camp_upgrade("P-A1"), poor.run.gold], [false, false, false, 19])
	poor.start_run(5)
	_expect("รอบใหม่ล้างช่องบอสและแคมป์", [poor.run.boss_slots_revealed.has(true), poor.run.sabotage_count(), poor.run.camp_heals], [false, 0, 0])


func _sabotage() -> void:
	var run := RunState.create_new(GameRng.new(1))
	run.boss_slots_sabotaged.fill(true)
	run.rolled_boss_id = "BOSS_A"
	var a := BossScout.queue(run)
	_expect("ตัดกำลังอัศวินศิลา: โล่ 10 / ตี 75% / ทุบเป็นตี 100% / โล่ 10",
			[a[0].shield, a[1].atk_pct, a[2].intent, a[2].atk_pct, a[3].shield], [10, 75.0, EnemyData.Intent.STRIKE, 100, 10])
	run.rolled_boss_id = "BOSS_B"
	var b := BossScout.queue(run)
	_expect("ตัดกำลังอสรพิษ: กัด 52.5% ×2 / พิษ 1 / ฉกหนักเป็นตี 100%",
			[b[0].atk_pct, b[0].hits, b[1].poison, b[3].intent, b[3].atk_pct], [52.5, 2, 1, EnemyData.Intent.STRIKE, 100])
	_expect("ข้อมูลบอสต้นฉบับไม่เปลี่ยน", GameData.boss("BOSS_B").queue[1].poison, 3)

	# ไฟต์จริง: อสรพิษช่อง 2 พิษ 3 → 1 และตัดช่องเดียวไม่กระทบช่องอื่น
	var m := _new_run()
	m.run.rolled_boss_id = "BOSS_B"
	m.run.floor = 10
	m.run.boss_slots_sabotaged[1] = true
	var foes := m.current_enemies()
	var engine := CombatEngine.new()
	m.run.hero_atk = 1
	engine.setup(m.run, foes, GameRng.new(1))
	engine.advance(4.01)
	_expect("ไฟต์บอสใช้คิวที่ตัดกำลังแล้ว", [engine.hero.poison, foes[0].queue[0].has("sabotaged"), foes[0].queue[1].has("sabotaged")],
			[1, false, true])


func _summary() -> void:
	var m := _at_camp()
	m.start_run(1234)
	m.run.rolled_boss_id = "BOSS_A"
	m.choose_door("hard")
	m.finish_fight(true, 100, {"shatter": 4, "deflect": 2, "interrupt": 3})
	m.choose_heal()
	m.choose_door("normal")
	m.run.floor = 10
	m.run.queue.assign([_offer("P-A1", 2), {}, _offer("P-A3"), _offer("S-A2")])
	m.run.passives.assign([_offer("P-P2"), _offer("B-P1"), {}])
	m.run.boss_slots_revealed.fill(true)
	m.run.boss_slots_sabotaged[0] = true
	m.run.boss_intel_bought = true
	m.run.camp_upgrades = 1
	m._start_msec = Time.get_ticks_msec() - 312000
	m.clock.seconds = 250.9
	m.finish_fight(true, 5)
	_expect("ข้อความสรุปรอบ (ชนะ)", RunSummary.text(m).split("\n"), PackedStringArray([
		"Tower Auto-Battler v0.3.1-demo | seed=1234 | ผล=ชนะ | ชั้น=10 | เวลา=05:12 (เล่นจริง 04:10) | บอส=อัศวินศิลา | ประตูยาก=1",
		"ฮีโร่=อัศวินฝึกหัด | คิว=P-A1:2,-,P-A3:1,S-A2:1 | Passive=P-P2:1,B-P1:1,-",
		"Clash ชนะ=9 (SHATTER 4 / DEFLECT 2 / INTERRUPT 3) | ช่องบอสเปิด=4/4 | ตัดกำลัง=1",
		"ข้อมูลบอส=ซื้อ | แคมป์: อัปเกรด=1 ฟื้นฟู=0"]))
	m.start_run()
	m.choose_door("normal")
	m.finish_fight(false, 0)
	var text := RunSummary.text(m)
	_expect("ข้อความสรุปรอบ (แพ้) รอบใหม่ล้างสถิติ", [text.contains("ผล=แพ้ | ชั้น=1 |"), text.contains("ประตูยาก=0") and text.contains("(เล่นจริง 00:00)"),
			text.contains("Clash ชนะ=0 "), text.contains("ข้อมูลบอส=ไม่ได้ซื้อ")], [true, true, true, true])
	# seed สุ่มต้องเอามาเล่นซ้ำได้
	var used := m.rng.seed_used
	var again := _new_run(used)
	_expect("seed สุ่มเป็นบวกและเล่นซ้ำได้รอบเดิม", [used >= 0, again.run.rolled_boss_id == m.run.rolled_boss_id,
			again.rng.range_int(0, 1000000) == _new_run(used).rng.range_int(0, 1000000)], [true, true, true])


func _play_clock() -> void:
	var c := PlayClock.new()
	var run := func(times: int, focused: bool, fighting: bool) -> float:
		for i in times:
			c.tick(0.5, focused, fighting)
		return c.seconds
	_expect("นั่งคิดไม่แตะอะไร นับแค่ 30 วิแรก", run.call(200, true, false), 30.0)
	c.touch()
	_expect("ขยับเมาส์แล้วนับต่อ", run.call(20, true, false), 40.0)
	_expect("อยู่หน้าต่างอื่น ไม่นับแม้กำลังสู้", run.call(200, false, true), 40.0)
	_expect("ดูไฟต์ 60 วิ นับหมด", run.call(120, true, true), 100.0)
	_expect("ไฟต์จบแล้วลุกไป นับอีก 30 วิ", run.call(200, true, false), 130.0)
	c.touch()
	c.tick(600.0, true, false)
	_expect("เครื่องหลับ 10 นาที นับไม่เกิน 1 วิ", c.seconds, 131.0)


## เล่นจริงด้วย engine แบบสุ่ม ตรวจว่าไม่ค้าง
func _bot_runs() -> void:
	var reached := {}
	var stuck := 0
	for i in 60:
		var m := _new_run(1000 + i)
		var bot := GameRng.new(i)
		for step in 60:
			match m.state:
				S.DOOR_SELECT:
					m.swap_queue(bot.range_int(0, 3), bot.range_int(0, 3))
					m.choose_door("hard" if bot.chance(0.3) else "normal")
					var engine := CombatEngine.new()
					engine.setup(m.run, m.current_enemies(), m.rng)
					var r := engine.run_to_end(600.0)
					if not r.ended:
						stuck += 1
					m.finish_fight(r.won, r.hero_hp)
				S.REWARD:
					if m.run.hero_hp < m.run.hero_max_hp * 0.6:
						m.choose_heal()
					elif m.take_offer(0) == "needs_choice":
						m.take_offer(0, 0)
				S.SHOP:
					m.leave_shop()
				S.CAMP:
					for slot in 4:
						m.camp_sabotage(slot)
					m.leave_camp()
				S.BOSS_PREP:
					m.start_boss()
					m.finish_fight(true, m.run.hero_hp)
				S.RUN_RESULT:
					break
		if m.state != S.RUN_RESULT:
			stuck += 1
		reached[m.run.floor] = reached.get(m.run.floor, 0) + 1
	reached.sort()
	print("    บอตสุ่ม 60 รอบ ไปถึงชั้น: %s" % reached)
	_expect("ไม่มีรอบค้าง", stuck, 0)
