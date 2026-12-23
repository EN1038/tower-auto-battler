extends SceneTree
## ใช้: godot --headless --path . --script res://tools/verify_ui.gd
## เล่นผ่านหน้าจอด้วยเหตุการณ์เมาส์จริง (ข้ามเวลาไฟต์ด้วย engine.advance)

const S := RunManager.State
const STRONG := 100000
const META_PATH := "user://verify_ui_meta.json"

var _failed := 0
var _main: Node
var _m: RunManager
var _mouse := Vector2.ZERO


func _initialize() -> void:
	_run_all()


func _run_all() -> void:
	root.size = Vector2i(1280, 720)
	# autoload พร้อมหลังเฟรมแรก บังคับภาษาไทยก่อนสร้างหน้าจอ
	await process_frame
	root.get_node("LocalizationManager").set_language("th")
	# ใช้เซฟแยก ไม่แตะเซฟจริง
	var real_save := FileAccess.get_file_as_string(MetaProgress.DEFAULT_PATH)
	DirAccess.remove_absolute(META_PATH)
	_main = load("res://scenes/main.tscn").instantiate()
	_main.meta_path = META_PATH
	root.add_child(_main)
	await _frames(3)
	root.notify_mouse_entered()
	_m = _main.manager

	await _test_mode()
	await _clash_fight()
	await _winning_run()
	await _losing_run()
	await _no_intel_run()
	await _scout_run()
	await _english_walk()
	await _menus()
	_expect("เซฟจริงไม่ถูกแตะ", FileAccess.get_file_as_string(MetaProgress.DEFAULT_PATH) == real_save, true)
	DirAccess.remove_absolute(META_PATH)

	_main.queue_free()
	_m = null
	await _frames(3)
	print("ผลรวม: %s" % ("ผ่านทั้งหมด" if _failed == 0 else "ไม่ผ่าน %d ข้อ" % _failed))
	quit(0 if _failed == 0 else 1)


func _test_mode() -> void:
	await _click_text("โหมดทดสอบ")
	_expect("เข้าโหมดทดสอบ", _nodes(DebugFightSetup).size(), 1)
	# บอสในโหมดทดสอบ
	var setup: DebugFightSetup = _nodes(DebugFightSetup)[0]
	var floor_pick: OptionButton = setup._floor
	floor_pick.select(floor_pick.get_item_index(10))
	floor_pick.item_selected.emit(floor_pick.selected)
	setup._boss.select(1)
	setup._boss.item_selected.emit(1)
	await _click_text("เริ่มไฟต์")
	var screen: CombatScreen = _nodes(CombatScreen)[0]
	_expect("โหมดทดสอบเลือกบอสได้", screen.engine.enemies[0].id, "BOSS_B")
	await _finish_fight()
	await _click_text("กลับ")
	_expect("กลับหน้าเริ่ม", _nodes(StartScreen).size(), 1)


## หน้าเลือกประตู: ตรงคอลัมน์, ★ ตามการสลับคิว, คลิกดูคิวศัตรูตัวอื่น, ป้ายคู่ปะทะ, Clash Role
func _clash_preview() -> void:
	var saved: Array[Dictionary] = _m.run.queue.duplicate(true)
	_expect("พรีวิวตรงคอลัมน์กับคิวฮีโร่ (คลาดไม่เกิน 1px)", _misaligned(), [])
	_expect("พรีวิวอยู่เหนือคิวฮีโร่", _preview().get_global_rect().end.y <= _slot(0).global_position.y, true)

	_m.run.queue.assign([{"id": "B-A1", "level": 1}, {}, {}, {}])
	await _reopen_door()
	_expect("ช่องคิวบอก Clash Role", [_bar().slot_text(0).contains("[ทุบ]"), _bar().slot_text(1).contains("[ปกติ]")], [true, true])
	await _move(_center(_slot(0)))
	_expect("ชี้แล้วบอกว่าแก้ทางอะไร",
			(_nodes(QueueEditor)[0] as QueueEditor).info.text.contains("เจอ ตั้งการ์ด → ลด DEF ได้ 2 เท่า"), true)
	# สไลม์ตั้งการ์ดช่อง 3
	_expect("ทุบอยู่ช่อง 1: ยังไม่มี ★", _star_slots(), [])
	var guard_color: Color = ClashUi.INTENT_COLORS[EnemyData.Intent.GUARD]
	_expect("สกิล [ทุบ] สีเดียวกับตั้งการ์ด ช่องปกติไม่มีสี", [_bar().slot_color(0), _bar().slot_color(1)], [guard_color, SkillQueueBar.QUEUE_COLOR])
	await _click(_slot(0))
	_expect("หยิบสกิลทุบ → ช่อง 3 เรืองพร้อมป้าย", [_preview().star_text(2), _bar().slot_border(2), _bar().slot_border(1)],
			["▼ วางช่องนี้", SkillQueueBar.TARGET, SkillQueueBar.QUEUE_COLOR])
	await _click(_slot(0))
	_expect("วางคืน → ป้ายหาย", [_preview().star_text(2), _bar().slot_border(2)], ["", SkillQueueBar.QUEUE_COLOR])
	await _click(_slot(1))
	_expect("หยิบสกิลปกติ → ไม่มีช่องเรือง และบอกเหตุผล", [_preview().star_text(2), _bar().slot_border(2), (_nodes(QueueEditor)[0] as QueueEditor).info.text.contains("ไม่มีช่องที่แก้ทางได้")],
			["", SkillQueueBar.QUEUE_COLOR, true])
	await _click(_slot(1))
	await _click(_slot(0))
	await _click(_slot(2))
	_expect("คลิกสลับมาช่อง 3 → ★ ช่อง 3", [_star_slots(), _preview().star_text(2)], [[2], "★ ลด DEF 2 เท่า"])
	await _drag(_slot(2), _slot(1))
	_expect("ลากออกจากช่อง 3 → ★ หาย", _star_slots(), [])
	await _drag(_slot(1), _slot(2))
	_expect("ลากกลับ → ★ กลับมา", _star_slots(), [2])
	_m.run.queue.assign([{"id": "B-A1", "level": 1}, {}, {"id": "S-A3", "level": 1}, {}])
	await _reopen_door()
	_expect("สีเดียวกันคนละสกิล ป้ายผลต่างกัน", _preview().star_text(2), "★ มึนงง ข้ามช่องถัดไป")
	var cut := []
	for id: String in GameData.SKILLS:
		var label: Label = _preview()._stars[2]
		var text := "★ %s" % GameData.skill(id).win_short()
		if label.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x > label.size.x:
			cut.append(id)
	_expect("ป้ายผลชนะไม่ถูกตัด", cut, [])
	var long := []
	var info: Label = (_nodes(QueueEditor)[0] as QueueEditor).info
	for id: String in GameData.SKILLS:
		var skill := GameData.skill(id)
		if skill.type != SkillData.Type.ACTIVE:
			continue
		_m.run.queue.assign([{"id": id, "level": skill.max_level()}, {}, {}, {}])
		_bar().update_queue(_m.run.queue)
		if info.get_theme_font("font").get_string_size(_bar().describe_queue(0), HORIZONTAL_ALIGNMENT_LEFT, -1, info.get_theme_font_size("font_size")).x > 1248.0:
			long.append(id)
	_expect("คำอธิบายสกิลอยู่ในบรรทัดเดียว ไม่ล้นจอ", long, [])
	_m.run.floor = 3
	_m.run.queue.assign([{"id": "B-A1", "level": 1}, {}, {}, {}])
	await _reopen_door()
	await _click(_slot(0))
	_expect("หลังชั้น 2 ไม่ชี้ช่องให้แล้ว", [_preview().star_text(2), _bar().slot_border(2)], ["", SkillQueueBar.QUEUE_COLOR])
	await _click(_slot(0))

	_m.run.floor = 3
	_m.run.queue.assign(saved)
	await _reopen_door()
	var door: DoorSelect = _nodes(DoorSelect)[0]
	var tags := []
	for name: String in ["normal", "hard"]:
		for i in GameData.floor_enemies(3, name).size():
			if _labels(door.enemy_row(name, i)).contains("[ตัวหน้าสุด]"):
				tags.append([name, i])
	_expect("ป้ายตัวหน้าสุดอยู่ที่ตัวแรกของทั้ง 2 ประตู", tags, [["normal", 0], ["hard", 0]])
	_expect("ค่าเริ่มต้น: คิวคู่ปะทะประตูปกติ", _preview()._caption.text.contains("สไลม์หิน (ประตูปกติ ตัวที่ 1)"), true)
	var before := range(4).map(_preview().chip_text)
	await _click(door.enemy_row("hard", 2))
	_expect("คลิกศัตรูตัวอื่น → พรีวิวเปลี่ยน",
			[range(4).map(_preview().chip_text) != before, _preview().chip_text(0),
					_preview()._caption.text.contains("หมอผีคำสาป (ประตูยาก ตัวที่ 3)")],
			[true, "ร่ายพิษ/คำสาป\nสาป 25%", true])
	_expect("ทุกอย่างอยู่ในจอ ไม่ทับพรีวิว", [
			Rect2(0, 0, 1280, 720).encloses(_nodes(QueueEditor)[0].get_global_rect()),
			door.enemy_row("hard", 2).get_parent().get_parent().get_global_rect().end.y <= _preview().global_position.y],
			[true, true])
	await _multi_preview()
	_m.run.queue.assign(saved)
	_m.run.floor = 1
	await _reopen_door()


## ★ อยู่ที่ศัตรูตัวที่จะโดนแก้ทางจริง / ?★ ทุกตัวเมื่อต้องสุ่ม ทั้ง 2 ภาษา
func _multi_preview() -> void:
	var texts := {
		"th": ["★ ตัวที่ 2", "★ ลด DEF 2 เท่า", "?★ สุ่มแก้ทาง 1 ตัว", "ปราการเหล็ก: อีกตัวลดดาเมจ 50%"],
		"en": ["★ Enemy 2", "", "?★ Randomly counters 1", "Iron Bulwark: other -50% dmg"],
	}
	var old_hero := _m.run.hero_id
	for lang: String in texts:
		TranslationServer.set_locale(lang)
		var want: Array = texts[lang]
		# ชั้น 9 ปกติ: M5 การ์ด/ตี/หนัก/ตี + M2 ตี/ตี/หนัก/การ์ด
		_m.run.floor = 9
		_m.run.hero_id = "knight"
		_m.run.queue.assign([{}, {}, {"id": "ST-2", "level": 1}, {"id": "B-A1", "level": 1}])
		await _reopen_door()
		var door: DoorSelect = _nodes(DoorSelect)[0]
		var mark := func(i: int, slot: int) -> String:
			var text := (door.row_chip("normal", i, slot).get_child(0) as Label).text
			return text.get_slice(" ", 0) if text.contains("★") else ""
		_expect("Fallback %s: ★ ที่แถวตัวที่ 2 ช่อง 4" % lang, [mark.call(0, 3), mark.call(1, 3), _preview().star_text(3)], ["", "★", want[0]])
		_expect("Tie %s: ?★ ทั้งสองตัว ช่อง 3" % lang, [mark.call(0, 2), mark.call(1, 2), _preview().star_text(2)], ["?★", "?★", want[2]])
		_expect("Tie %s: tooltip บอกสุ่มและปราการเหล็ก" % lang, [door.row_chip("normal", 1, 2).tooltip_text.contains(want[2].trim_prefix("?★ ")),
				door.row_chip("normal", 1, 2).tooltip_text.contains(want[3]), _preview().chip(2).tooltip_text.contains(want[3])], [true, true, true])
		_expect("นับช่องที่แก้ทางได้รวมทุกตัว %s" % lang, door._match_labels["normal"].text.contains("2"), true)
		var cut := []
		for name: String in ["normal", "hard"]:
			for i in door._enemies[name].size():
				for slot in 4:
					var label: Label = door.row_chip(name, i, slot).get_child(0)
					if label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x > label.size.x:
						cut.append(label.text)
		for i in 4:
			var star: Label = _preview()._stars[i]
			if star.get_theme_font("font").get_string_size(star.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x > star.size.x:
				cut.append(star.text)
		_expect("ข้อความ ★ ไม่ถูกตัด %s" % lang, cut, [])
		await _click(door.enemy_row("normal", 1))
		_expect("ดูตัวที่ 2 %s: ★ บอกผลที่ช่อง 4" % lang, _preview().star_text(3).begins_with("★ ") and not _preview().star_text(3).contains(want[0]), true)
		if lang == "th":
			_expect("ผลของสกิล", _preview().star_text(3), want[1])
		_expect("หน้าประตูอยู่ในจอ %s" % lang, _outside(), [])
	TranslationServer.set_locale("th")
	_m.run.hero_id = "rogue"
	await _reopen_door()
	var tip: String = (_nodes(DoorSelect)[0] as DoorSelect).row_chip("normal", 1, 2).tooltip_text
	_expect("โจรเงาไม่มีบรรทัดปราการเหล็ก", [tip.contains("สุ่มแก้ทาง 1 ตัว"), tip.contains("ปราการเหล็ก")], [true, false])
	_m.run.hero_id = old_hero


## ไฟต์จริง: ข้อความ Clash, Hitstop, สั่นฉาก, มึนงง, เปลี่ยนคู่ปะทะ และผลไม่เปลี่ยน
func _clash_fight() -> void:
	var config := {"floor": 6, "door": "hard", "boss": "BOSS_A", "hp": 120, "seed": 1,
			"queue": [{"id": "S-A3", "level": 1}, {"id": "ST-1", "level": 1}, {}, {}] as Array[Dictionary],
			"passives": [{}, {}, {}] as Array[Dictionary]}
	_main._start_fight(config)
	await _frames(3)
	var screen := _combat()
	var engine := screen.engine
	_expect("ไฟต์: คิวคู่ปะทะตรงคอลัมน์", _misaligned(), [])
	_expect("ไฟต์: ป้ายคู่ปะทะที่ตัวหน้าสุด", [screen._views[engine.enemies[0]].is_front(), screen._views[engine.enemies[1]].is_front()], [true, false])
	_expect("ไฟต์: ★ ช่อง 1", _star_slots(), [0])

	engine.advance(float(GameData.CLASH.beat))
	screen._refresh()
	_expect("ชน Clash: ข้อความใหญ่", [screen._clash_text.get_child(0).text, screen._clash_text.get_child(1).text],
			["SHATTER!", "ศัตรูไม่ได้โล่ + ศัตรูมึนงง ข้ามท่าช่องถัดไป"])
	_expect("Hitstop 0.1 วิ และสนามสั่น", [is_equal_approx(screen._hitstop, 0.1), screen._shake.is_running()], [true, true])
	var time := engine.time
	screen._process(0.05)
	screen._process(0.06)
	_expect("ระหว่าง Hitstop เวลาไฟต์หยุด", engine.time, time)
	screen._process(0.1)
	_expect("หมด Hitstop เวลาเดินต่อ", engine.time > time, true)
	_expect("มึนงง: ช่องถัดไปและสถานะ", [_preview().chip_text(1), screen._views[engine.enemies[0]].status_text().contains("มึนงง")],
			["มึนงง\nข้ามท่า", true])
	_expect("log บอกผลชน", _texts().contains("ชนะ Clash! SHATTER! ทุบโล่แตก"), true)
	await create_timer(0.4).timeout
	_expect("สั่นจบแล้วสนามกลับที่เดิม", screen._arena.position, Vector2.ZERO)

	screen._toggle_speed()
	engine.clash_won.emit("deflect", engine.front_enemy(), 0)
	engine.clash_won.emit("deflect", engine.front_enemy(), 0)
	_expect("2x: Hitstop ครึ่งเดียว ไม่สะสม", is_equal_approx(screen._hitstop, 0.05), true)
	screen._toggle_speed()

	engine.bulwark_triggered.emit(engine.enemies[1])
	_expect("ป๊อปอัปปราการเหล็กและ log", [_labels(screen._floating).contains("ปราการเหล็ก -50%!"), _texts().contains("ปราการเหล็ก -50%! (")], [true, true])
	_expect("★ เหนือตัวที่ถูกแก้ทาง", _labels(screen._floating).contains("★ DEFLECT!"), true)

	engine.enemies[0].hp = 0
	screen._refresh()
	_expect("ตัวหน้าตาย → คู่ปะทะและคิวเปลี่ยน", [screen._views[engine.enemies[1]].is_front(),
			_preview()._caption.text.contains(engine.enemies[1].display_name())], [true, true])
	await _finish_fight()

	# เล่นผ่าน _process (มี Hitstop) ต้องได้ผลเท่ากับจำลองตรง ๆ
	var rng := GameRng.new(config.seed)
	var run := RunState.create_new(rng)
	run.floor = config.floor
	run.queue = config.queue
	run.passives = config.passives
	var headless := CombatEngine.new()
	headless.setup(run, GameData.floor_enemies(config.floor, config.door), rng)
	var expected := headless.run_to_end(600.0)
	_main._start_fight(config)
	screen = _combat()
	var stops := 0
	for i in 20000:
		if screen.engine.ended:
			break
		var held := screen._hitstop > 0.0
		screen._process(0.05)
		stops += int(held)
	_expect("Hitstop ไม่เปลี่ยนผลไฟต์", [screen.engine.ended, screen.engine.won, screen.engine.hero.hp, stops > 0,
			is_equal_approx(screen.engine.time, expected.time)], [true, expected.won, expected.hero_hp, true, true])
	await _frames(2)
	await _click_text("ไปต่อ")
	await _click_text("กลับ")


func _winning_run() -> void:
	await _play("เล่น")
	_expect("เริ่มรอบ → เลือกประตูชั้น 1", [_m.state, _m.run.floor], [S.DOOR_SELECT, 1])
	_strengthen()

	# จัดคิว: คลิกสลับ / ยกเลิก / ลากวาง
	await _click(_slot(0))
	await _click(_slot(1))
	_expect("คลิก 2 ช่องสลับคิว", _ids(), ["ST-2", "ST-1", "", ""])
	await _click(_slot(0))
	await _click(_slot(0))
	await _click(_slot(2))
	_expect("คลิกช่องเดิมซ้ำ = ยกเลิก", [_ids(), _bar().selected], [["ST-2", "ST-1", "", ""], 2])
	await _click(_slot(2))
	await _drag(_slot(0), _slot(3))
	_expect("ลากวางสลับคิว", _ids(), ["", "ST-1", "", "ST-2"])
	_expect("ลากเสร็จไม่มีช่องค้างเรือง", range(4).all(func(i: int) -> bool: return _bar().slot_border(i) == _bar().slot_color(i)), true)
	await _move(_center(_slot(1)))
	var editor: QueueEditor = _nodes(QueueEditor)[0]
	_expect("ชี้ช่องแล้วเห็นคำอธิบาย", editor.info.text.contains("ฟันเฉือน: ดาเมจ 120%"), true)

	await _clash_preview()

	# ชั้น 1: ไฟต์ + หยิบการ์ด
	await _click_text("เข้าประตูปกติ")
	_expect("เลือกประตู → ต่อสู้", [_m.state, _nodes(CombatScreen).size()], [S.FIGHTING, 1])
	var speed := _m.run.speed_multiplier
	await _click_text("ความเร็ว")
	_expect("ปุ่มความเร็ว", _m.run.speed_multiplier != speed, true)
	var before := _ids()
	await _click(_slot(1))
	await _click(_slot(3))
	await _drag(_slot(1), _slot(2))
	_expect("ระหว่างสู้สลับคิวไม่ได้", [_ids(), _bar().selected], [before, -1])
	await _finish_fight()
	_expect("ชนะ → หน้ารางวัล ได้ทอง", [_m.state, _m.run.gold], [S.REWARD, 18])
	var owned := _owned()
	_expect("การ์ดรางวัลบอก Clash Role ตรงกับสกิล", _missing_roles(_m.draft_offers), [])
	await _click(_buttons("เลือก")[0])
	_expect("หยิบการ์ด → ชั้น 2", [_m.state, _m.run.floor, _owned() > owned], [S.DOOR_SELECT, 2, true])

	# ชั้น 2: reroll + ฟื้นฟู
	await _fight("เข้าประตูปกติ")
	var gold := _m.run.gold
	await _click_text("สุ่มการ์ดใหม่")
	_expect("Reroll หักทอง ราคาขยับ", [gold - _m.run.gold, _m.reroll_price()], [10, 20])
	_expect("ปุ่มแสดงราคาถัดไป", _buttons("สุ่มการ์ดใหม่ (20 ทอง)").size(), 1)
	_m.run.hero_hp = 1000
	await _click_text("ฟื้นฟู")
	_expect("ฟื้นฟู 30%", [_m.run.hero_hp, _m.run.floor], [1000 + STRONG * 3 / 10, 3])

	# ชั้น 3: ช่องเต็ม กลับ แล้วแทนที่
	_fill_slots()
	await _fight("เข้าประตูปกติ")
	var index := await _open_choice()
	await _click_text("กลับ")
	_expect("กลับจากหน้าต่างเลือก", [_m.state, _buttons("แทนที่ช่อง").size()], [S.REWARD, 0])
	var offer: Dictionary = _m.draft_offers[index].duplicate()
	await _click(_buttons("เลือก")[index])
	await _click_text("แทนที่ช่อง 1")
	_expect("แทนที่ช่อง 1", [DraftSystem.slots_for(_m.run, offer.id)[0].id, _m.run.floor], [offer.id, 4])

	# ชั้น 4: ช่องเต็ม ทิ้งรับทอง → ร้าน
	_fill_slots()
	await _fight("เข้าประตูปกติ")
	await _open_choice()
	gold = _m.run.gold
	await _click_text("ทิ้งรับ")
	_expect("ทิ้งรับ 10 ทอง → ร้านชั้น 5", [_m.run.gold - gold, _m.state, _m.run.floor], [10, S.SHOP, 5])

	await _shop()
	var intel := _intel_text()
	var boss_name: String = GameData.boss(_m.run.rolled_boss_id).display_name()

	# ชั้น 6: แถบข้อมูลบอสที่ประตู ไฟต์ (โล่ตั้งต้น) และรางวัล
	await _check_banner("ประตู")
	await _click_text("เข้าประตูยาก")
	_expect("แถบคิวบอสในไฟต์ปกติ", [_strip().name_text().contains(boss_name), range(4).map(_strip().chip_text).has("?")], [true, false])
	_expect("โล่ตั้งต้นเข้าไฟต์", _combat().engine.hero.shield, 15)
	await _finish_fight()
	await _check_banner("รางวัล")
	await _click_text("ฟื้นฟู")
	await _fight("เข้าประตูปกติ")
	await _click_text("ฟื้นฟู")
	await _camp()
	for floor_no in [8, 9]:
		await _fight("เข้าประตูปกติ")
		await _click_text("ฟื้นฟู")
	_expect("หลังชั้น 9 → เตรียมบอส", [_m.state, _m.run.floor], [S.BOSS_PREP, 10])
	_expect("หน้าเตรียมบอสมีชื่อและการ์ดตรงตัว", [_texts().contains("บอส: " + boss_name), _texts().contains(intel)], [true, true])
	var preview := _preview()
	var queue := BossScout.queue(_m.run)
	_expect("ซื้อข้อมูล: หน้าเตรียมบอสเห็น Intent ครบ 4 ช่อง", range(4).map(preview.chip_text),
			queue.map(ClashUi.chip_text))
	_expect("เตรียมบอส: ช่องที่ตัดกำลังมีป้ายทั้งแถบบนและพรีวิว",
			[_sabotage_tags(_strip()), _sabotage_tags(preview)], [[0, 2], [0, 2]])
	_expect("ซื้อข้อมูล: ★ ตรงตาราง Clash", range(4).map(preview.star_text), _expected_stars(queue))
	_expect("หน้าเตรียมบอส: คอลัมน์ตรงกับคิวฮีโร่", _misaligned(), [])
	await _click_text("เริ่มสู้กับบอส")
	var engine := _combat().engine
	_expect("ไฟต์บอส: เห็นคิวบอสครบ 4 ช่อง", range(4).any(func(i: int) -> bool: return _preview().chip_text(i) == "?"), false)
	_expect("ไฟต์บอส: ป้ายถูกตัดกำลังทั้งแถบบนและคิวบอส", [_sabotage_tags(_strip()), _sabotage_tags(_preview())], [[0, 2], [0, 2]])
	_expect("ไฟต์บอสใช้ท่าที่ตัดกำลังจริง", engine.enemies[0].queue, queue)
	_expect("บอสตรงกับการ์ด", engine.enemies[0].id, _m.run.rolled_boss_id)
	_expect("การ์ดเต็มในไฟต์บอส", _texts().contains(intel), true)
	await _finish_fight()
	_expect("จบรอบชนะ", [_m.state, _m.won, _nodes(RunResult).size()], [S.RUN_RESULT, true, 1])
	_expect("สรุปผลบอกบอสและการซื้อ", [_texts().contains(boss_name), _texts().contains("ซื้อข้อมูลบอส: ซื้อ")], [true, true])
	await _copy_summary("ชนะ")
	await _play("เล่นอีกครั้ง")
	_expect("เล่นอีกครั้ง", [_m.state, _m.run.floor, _m.run.gold, _m.run.hero_hp], [S.DOOR_SELECT, 1, 0, 120])
	_expect("รอบใหม่ล้างของร้าน", [_m.run.hero_atk, _m.run.boss_intel_bought, _m.hero_start_shield()], [10, false, 0])


## หน้าจอหลักเดินนาฬิกา: จบรอบแล้วหยุด, เสียโฟกัสหยุด, กลับมานับต่อ
func _clock_on_screen() -> void:
	var clock := _m.clock
	var before := clock.seconds
	await create_timer(0.2).timeout
	_expect("จบรอบแล้วเวลาเล่นจริงหยุด", [before > 0.0, clock.seconds == before], [true, true])
	_m.start_run(5)
	await create_timer(0.2).timeout
	_expect("รอบใหม่เริ่มนับจาก 0", clock.seconds > 0.0 and clock.seconds < before + 0.4, true)
	_main.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	before = clock.seconds
	await create_timer(0.2).timeout
	_expect("สลับหน้าต่าง: หยุดนับ", clock.seconds, before)
	_main.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	await create_timer(0.2).timeout
	_expect("กลับมา: นับต่อ", clock.seconds > before, true)
	clock._idle = 1000.0
	await _click(_slot(0))
	_expect("คลิกแล้วเลิกนับว่าพักจอ", clock._idle < 1.0, true)
	await _click(_slot(0))
	_m.choose_door("normal")
	_m.finish_fight(false, 0)
	await _frames(3)


func _copy_summary(where: String) -> void:
	await _click_text(Loc.t("UI_COPY_SUMMARY"))
	_expect("%s: กดคัดลอกแล้วปุ่มเปลี่ยนข้อความ" % where, [_buttons("คัดลอกแล้ว").size(), _buttons(Loc.t("UI_COPY_SUMMARY")).size()], [1, 0])
	await create_timer(RunResult.COPIED_SECONDS + 0.3).timeout
	_expect("%s: ปุ่มกลับเป็นเดิม" % where, _buttons(Loc.t("UI_COPY_SUMMARY")).size(), 1)


func _losing_run() -> void:
	_m.run.hero_hp = 1
	await _fight("เข้าประตูยาก")
	_expect("แพ้ → สรุปผล", [_m.state, _m.won, _m.run.gold], [S.RUN_RESULT, false, 0])
	_expect("มีหน้าสรุปผลแพ้", _nodes(RunResult).size(), 1)
	await _copy_summary("แพ้")
	await _clock_on_screen()


## ไม่ซื้อข้อมูล: ห้ามเห็นชื่อบอสก่อนเริ่มไฟต์ แล้วสู้บอสจริงจนแพ้
func _no_intel_run() -> void:
	await _play("เล่นอีกครั้ง")
	_strengthen()
	var boss_name: String = GameData.boss(_m.run.rolled_boss_id).display_name()
	var leaks := []
	while _m.state != S.BOSS_PREP and _m.state != S.RUN_RESULT:
		if _texts().contains(boss_name) or _texts().contains("แพ้ทาง:") or range(4).map(_strip().chip_text) != ["?", "?", "?", "?"]:
			leaks.append([_m.state, _m.run.floor])
		match _m.state:
			S.DOOR_SELECT:
				await _fight("เข้าประตูปกติ")
			S.REWARD:
				await _click_text("ฟื้นฟู")
			S.SHOP:
				await _click_text("ไปชั้น 6")
			S.CAMP:
				_expect("แคมป์ไม่มีช่องเปิด: ปุ่มแทรกแซงกดไม่ได้และบอกเหตุผล",
						[range(4).all(func(i: int) -> bool: return _named("sabotage_%d" % i).disabled), _texts().contains(Loc.t("UI_SABOTAGE_NEED_REVEAL"))], [true, true])
				await _click_text("ไปชั้น 8")
	_expect("ไม่ซื้อ: หน้าเตรียมบอสแสดง ???", _texts().contains("บอส: ???"), true)
	if _texts().contains(boss_name):
		leaks.append("prep")
	var preview := _preview()
	_expect("ไม่ซื้อ: คิวบอสเป็น ? ทุกช่อง ไม่มี ★",
			[range(4).map(preview.chip_text), range(4).map(preview.star_text)], [["?", "?", "?", "?"], ["", "", "", ""]])
	_expect("ไม่มีชื่อบอสรั่วก่อนไฟต์", leaks, [])
	_m.run.hero_hp = 1
	_m.run.hero_atk = 1
	await _click_text("เริ่มสู้กับบอส")
	_expect("เริ่มไฟต์แล้วเห็นชื่อบอสทันที", _texts().contains(boss_name), true)
	_expect("ไม่ซื้อ: ไม่มีการ์ดในไฟต์", _texts().contains("แพ้ทาง:"), false)
	await _finish_fight()
	_expect("แพ้บอส → สรุปผล", [_m.state, _m.won, _m.run.floor], [S.RUN_RESULT, false, 10])
	_expect("สรุปผลแพ้", [_texts().contains(boss_name), _texts().contains("ไม่ได้ซื้อ")], [true, true])


func _shop() -> void:
	var run := _m.run
	_expect("เข้าร้านเห็นยอดฟื้นฟรี", _texts().contains("ฟื้น HP +%d" % _m.shop_healed), true)
	_expect("ยังไม่ซื้อ ไม่เห็นชื่อบอส", _texts().contains(GameData.boss(run.rolled_boss_id).display_name()), false)
	run.hero_max_hp = 1000
	run.hero_hp = 500
	run.hero_atk = 100000
	run.gold = 1000
	await _reopen()
	await _click_name("buy_max_hp")
	_expect("ซื้อหัวใจแกร่ง", [run.hero_max_hp, run.hero_hp, run.gold], [1025, 525, 970])
	await _click_name("buy_atk")
	_expect("ซื้อหินลับคม", [run.hero_atk, run.gold], [100003, 935])
	await _click_name("buy_start_shield")
	_expect("ซื้อโล่ตั้งต้น", [_m.hero_start_shield(), run.gold], [15, 910])
	await _click_name("buy_boss_intel")
	_expect("ซื้อข้อมูลบอส", [run.boss_intel_bought, run.gold], [true, 880])
	_expect("ซื้อแล้วแถบบนเปิดชื่อและครบ 4 ช่อง", [_strip().name_text().contains("???"), range(4).map(_strip().chip_text)],
			[false, BossScout.queue(run).map(ClashUi.chip_text)])
	_expect("การ์ดมีบรรทัดคิวบอส", _texts().contains("คิวบอส: "), true)
	_expect("การ์ดตรงกับบอสของรอบ", _texts().contains(_intel_text()), true)
	_expect("ของที่ซื้อแล้วกดไม่ได้", _buttons("ซื้อแล้ว").map(func(b: Button) -> bool: return b.disabled), [true, true, true, true])

	# เคลียร์ช่องให้มีที่ว่าง
	for i in [2, 3]:
		run.queue[i] = {}
	for i in 3:
		run.passives[i] = {}
	var offer: Dictionary = _m.shop_offers[0].duplicate()
	await _click_name("buy_skill_0")
	_expect("ซื้อสกิลหายาก", [run.gold, _m.shop_offers[0].sold, DraftSystem.owned_level(run, offer.id) >= 2], [840, true, true])
	_expect("สกิลที่ขายแล้วกดไม่ได้", _named("buy_skill_0").disabled, true)

	var gold := run.gold
	await _click_name("reroll")
	_expect("Reroll ร้าน ราคาขยับ ใบใหม่พร้อมขาย",
			[gold - run.gold, _m.shop_reroll_price(), _m.shop_offers[0].sold, _named("reroll").text.contains("16 ทอง")],
			[8, 16, false, true])

	_fill_slots()
	_m.shop_offers[0] = {"id": "S-A1", "level": 2, "sold": false}
	await _reopen()
	gold = run.gold
	await _click_name("buy_skill_0")
	_expect("ร้าน: ช่องเต็มเปิดหน้าต่าง ไม่มีปุ่มทิ้ง", [_buttons("แทนที่ช่อง").size(), _buttons("ทิ้งรับ").size()], [4, 0])
	await _click_text("กลับ")
	_expect("กลับโดยไม่เสียทอง", [run.gold, _m.shop_offers[0].sold, _buttons("แทนที่ช่อง").size()], [gold, false, 0])
	await _click_name("buy_skill_0")
	await _click_text("แทนที่ช่อง 2")
	_expect("ร้าน: แทนที่แล้วหักทอง", [run.queue[1], gold - run.gold], [{"id": "S-A1", "level": 2}, 40])

	var before := _ids()
	await _click(_slot(0))
	await _click(_slot(1))
	_expect("สลับคิวในร้านได้", _ids()[0], before[1])

	run.gold = 0
	run.status_bought.erase("atk")
	_m.shop_offers[1].sold = false
	await _reopen()
	_expect("ทองไม่พอ: ปุ่มกดไม่ได้", [_named("buy_atk").disabled, _named("buy_skill_1").disabled, _named("reroll").disabled], [true, true, true])
	var atk := run.hero_atk
	await _click_name("buy_atk")
	await _click_name("reroll")
	_expect("กดตอนทองไม่พอไม่มีผล", [run.hero_atk, run.gold], [atk, 0])
	run.status_bought.append("atk")
	await _click_name("leave")
	_expect("ออกร้าน → ชั้น 6", [_m.state, _m.run.floor], [S.DOOR_SELECT, 6])


func _check_banner(where: String) -> void:
	var strip := _strip()
	_expect("%s: แถบบนบอกชื่อบอส" % where, strip.name_text().contains(GameData.boss(_m.run.rolled_boss_id).display_name()), true)
	await _move(_center(strip))
	await _frames(2)
	_expect("%s: ชี้แล้วเห็นการ์ดเต็มในจอ" % where,
			[strip.popup.visible, Rect2(0, 0, 1280, 720).encloses(strip.popup.get_global_rect())], [true, true])
	await _move(Vector2(5, 700))
	_expect("%s: เอาเมาส์ออกแล้วการ์ดหาย" % where, strip.popup.visible, false)


## แคมป์ด้วยเมาส์จริง (ซื้อข้อมูลบอสมาแล้ว ช่องเปิดครบ)
func _camp() -> void:
	var run := _m.run
	_expect("หลังรางวัลชั้น 7 → แคมป์", [_m.state, run.floor, _nodes(Camp).size()], [S.CAMP, 8, 1])
	run.queue[1] = {"id": "P-A1", "level": 1}
	run.passives[0] = {"id": "P-P1", "level": 2}
	run.hero_hp = 1
	run.gold = 300
	(_nodes(Camp)[0] as Camp).rebuild()
	await _frames(3)
	await _click_name("upgrade_P-A1")
	await _click_name("upgrade_P-P1")
	_expect("แคมป์: อัปเกรด Active และ Passive", [run.queue[1].level, run.passives[0].level, run.gold], [2, 3, 210])
	_expect("แคมป์: เลเวลสูงสุดกดไม่ได้", _named("upgrade_P-P1").disabled, true)
	await _click_name("camp_heal")
	_expect("แคมป์: ฟื้น 35%", [run.hero_hp, run.gold], [1 + ceili(run.hero_max_hp * 0.35 - 0.000001), 190])
	await _click_name("sabotage_0")
	await _click_name("sabotage_0")
	_expect("แคมป์: ตัดกำลังช่อง 1 กดซ้ำไม่เสียทอง", [run.boss_slots_sabotaged[0], run.gold, _sabotage_tags(_strip())], [true, 150, [0]])
	await _click_name("sabotage_2")
	await _click_name("sabotage_1")
	_expect("แคมป์: ครบ 2 ครั้งแล้วกดเพิ่มไม่ได้", [run.sabotage_count(), run.gold, _named("sabotage_3").disabled], [2, 110, true])
	var before := _ids()
	await _click(_slot(0))
	await _click(_slot(1))
	_expect("แคมป์: สลับคิวได้", _ids()[0], before[1])
	_expect("แคมป์: แผงไม่ทับแถบคิว", _named("leave_camp").get_parent().get_parent().get_global_rect().end.y <= _nodes(QueueEditor)[0].global_position.y, true)
	run.hero_hp = run.hero_max_hp
	await _click_name("leave_camp")
	_expect("แคมป์ → ประตูชั้น 8", [_m.state, run.floor], [S.DOOR_SELECT, 8])


## ประตูยากเปิดช่องบอสและแจ้งบนหน้ารางวัล
func _scout_run() -> void:
	await _play("เล่นอีกครั้ง")
	_strengthen()
	_expect("เริ่มรอบ: แถบบนเป็น ???", [_strip().name_text(), range(4).map(_strip().chip_text)], ["บอสชั้น 10: ???", ["?", "?", "?", "?"]])
	await _click_text("เข้าประตูยาก")
	_expect("ในไฟต์ก็เห็นแถบบน", _nodes(BossStrip).size(), 1)
	await _finish_fight()
	var slot: int = _m.scouted_slots[0]
	_expect("ชนะประตูยาก: เปิด 1 ช่อง แจ้งเลขช่อง ชื่อยังไม่เปิด",
			[range(4).filter(func(i: int) -> bool: return _strip().chip_text(i) != "?"),
					_texts().contains("เปิดคิวบอสช่อง %d แล้ว" % (slot + 1)), _strip().name_text().contains("???")], [[slot], true, true])
	_m.run.hero_hp = 1
	_m.run.hero_atk = 1
	await _click_text("เลือก")
	_m.run.hero_hp = 1
	await _fight("เข้าประตูยาก")
	_expect("แพ้แล้วสรุปผลบอกช่องที่เปิด", [_m.state, _texts().contains("ช่องบอสที่เปิด: 1 / 4")], [S.RUN_RESULT, true])


## สลับเป็นอังกฤษจากหน้าเริ่ม แล้วเดินหน้าหลัก: ไม่มีไทย ไม่มีคีย์ดิบ ไม่ล้นจอ
func _english_walk() -> void:
	_main._show_start()
	await _frames(2)
	await _click_text("English")
	_expect("สลับเป็นอังกฤษ", [Loc.language(), _buttons("Play").size(), _buttons("English")[0].disabled], ["en", 1, true])
	await _click_text("ไทย")
	_expect("สลับกลับเป็นไทย", [Loc.language(), _buttons("เล่น").size()], ["th", 1])
	await _click_text("English")
	_check_english("start")

	await _click_text("Play")
	_check_english("hero select")
	await _click_name("pick_knight")
	_check_english("door")
	await _move(_center(_slot(0)))
	_check_english("door hover")
	_strengthen()
	await _click_text("Enter Hard Door")
	_check_english("combat")
	_combat().engine.advance(600.0)
	await _frames(2)
	_check_english("combat end")
	await _click_text("Continue")
	_check_english("reward")
	_fill_slots()
	await _open_choice()
	_check_english("replace dialog")
	await _click_text("Back")

	_m.run.floor = 4
	_m.run.gold = 500
	await _click_text("Recover")
	_check_english("shop")
	await _click_name("buy_boss_intel")
	_check_english("shop intel")
	# รอบนี้สุ่ม seed: กำหนดการ์ดเอง ไม่งั้นอาจได้สกิลที่มีแล้วและไม่เปิดหน้าต่างแทนที่
	_m.shop_offers[0] = {"id": "S-A1", "level": 2, "sold": false}
	await _reopen()
	await _click_name("buy_skill_0")
	_check_english("shop dialog")
	await _click_text("Back")
	await _move(_center(_strip()))
	await _frames(2)
	_check_english("boss popup")
	await _move(Vector2(5, 700))
	await _click_name("leave")

	_m.run.floor = 7
	_m.run.gold = 500
	await _fight_en()
	await _click_text("Recover")
	_check_english("camp")
	await _click_name("sabotage_0")
	_check_english("camp sabotaged")
	await _click_name("leave_camp")
	_m.run.floor = 9
	await _fight_en()
	await _click_text("Recover")
	_check_english("boss prep")
	await _click_text("Fight the Boss")
	_check_english("boss fight")
	_combat().engine.advance(600.0)
	await _frames(2)
	_check_english("boss fight end")
	await _click_text("Continue")
	_check_english("result")
	_expect("EN: สรุปรอบไม่มีไทย", _has_thai(RunSummary.text(_m)), false)

	# ไฟต์บอสทุกตัว เพื่อไล่ข้อความ log
	for boss: String in GameData.BOSSES:
		_main._start_fight(_main._config_from_args({"floor": "10", "boss": boss, "seed": "3",
				"queue": "P-A1:3,S-A5:3,B-A2,S-A4:3", "passives": "P-P2,S-P3,B-P3"}))
		await _frames(2)
		for i in 40:
			_combat().engine.advance(2.0)
			_combat()._refresh()
		await _frames(2)
		_check_english("fight " + boss)

	_main._show_start()
	await _frames(2)
	_long_descriptions()
	root.get_node("LocalizationManager").set_language("th")


func _fight_en() -> void:
	_strengthen()
	await _click_text("Enter Normal Door")
	await _finish_fight_en()


func _finish_fight_en() -> void:
	_combat().engine.advance(600.0)
	await _frames(2)
	await _click_text("Continue")


func _has_thai(text: String) -> bool:
	var thai := RegEx.create_from_string("[\\x{0E00}-\\x{0E7F}]")
	return thai.search(text) != null


func _check_english(where: String) -> void:
	var key := RegEx.create_from_string("^[A-Z]+(_[A-Z0-9]+)+$")
	var screen := Rect2(0, 0, 1280, 720)
	var bad := []
	for node: Control in _nodes(Control):
		var texts: Array[String] = [node.tooltip_text]
		if node is Label or node is Button:
			texts.append(node.text)
			if node.text != "" and not screen.grow(1.0).encloses(node.get_global_rect()):
				bad.append(["outside", node.text, node.get_global_rect()])
		elif node is RichTextLabel:
			texts.append(node.get_parsed_text())
		for text in texts:
			if text != "ไทย" and (_has_thai(text) or key.search(text) != null or text.contains("{")):
				bad.append(text)
	_expect("EN %s" % where, bad, [])


## ทุกข้อความของสกิลมีคำแปล
func _long_descriptions() -> void:
	var missing := []
	for id: String in GameData.SKILLS:
		var skill := GameData.skill(id)
		for level in range(1, skill.max_level() + 1):
			for text: String in [skill.display_name(), skill.description(level), skill.win_description(level), skill.win_short(level)]:
				if _has_thai(text) or text.contains("{") or text.begins_with("SKILL_"):
					missing.append([id, text])
	_expect("EN: ข้อความสกิลครบ", missing, [])


## หน้านอกรอบ: ต้นไม้ เลือกฮีโร่ ตั้งค่า ยอมแพ้ จบ Demo และเปิดเกมใหม่แล้วเซฟยังอยู่
func _menus() -> void:
	var meta: MetaProgress = _main.meta
	meta.reset()
	meta.shards = 30
	_main._show_start()
	await _frames(2)
	await _click_text("ต้นไม้ Shard (30)")
	_expect("ต้นไม้ครบ 9 Node", _buttons("").filter(func(b: Button) -> bool: return b.name.begins_with("buy_")).size(), 9)
	_expect("Node ที่ยังไม่ปลดตัวก่อนกดไม่ได้และบอกเหตุผล", [_named("buy_MT-03").disabled, _named("buy_MT-03").text], [true, "ต้องปลดก่อน: มือไวจัดไพ่"])
	await _click_name("buy_MT-01")
	await _click_name("buy_MT-04")
	_expect("ซื้อแล้วอัปเดตทันที", [meta.nodes, meta.shards, _texts().contains("เศษวิญญาณ: 10")], [{"MT-01": 1, "MT-04": 1}, 10, true])
	_expect("ต้นไม้อยู่ในจอ", _outside(), [])
	await _click_text("กลับ")
	await _click_text("เล่น")
	_expect("โจรเงาล็อกพร้อมเงื่อนไข", [_named("pick_rogue").disabled, _named("pick_rogue").text.contains("ผ่านชั้น 5")], [true, true])
	_expect("หน้าเลือกฮีโร่อยู่ในจอ", _outside(), [])
	_expect("การ์ดฮีโร่บอกความสามารถประจำตัว", ["hero_knight", "hero_rogue"].map(func(id: String) -> bool: return _labels(_main.find_child(id, true, false)).contains("ปราการเหล็ก: เมื่อสวนกลับ (DEFLECT)" if id == "hero_knight" else "ฉวยจังหวะ: ")), [true, true])
	await _click_name("pick_knight")
	_expect("รอบใหม่ใช้ผล Node", [_m.run.gold, _m.run.hero_id], [8, "knight"])
	_strengthen()
	await _fight("เข้าประตูปกติ")
	_expect("Reroll ครั้งแรกฟรี", _buttons("สุ่มการ์ดใหม่ (ฟรี)").size(), 1)
	await _click_text("ฟื้นฟู")
	await _click_name("give_up")
	_expect("ยอมแพ้ต้องกดซ้ำ", _m.state, S.DOOR_SELECT)
	await _click_name("give_up")
	_expect("ยอมแพ้ → สรุปผลพร้อม Shard", [_m.state, _texts().contains("ได้รับ Shard: 2 "), meta.shards], [S.RUN_RESULT, true, 12])
	await _click_text("ต้นไม้ Shard")
	await _click_text("กลับ")
	_expect("กลับจากต้นไม้มาหน้าสรุป ไม่ได้ Shard ซ้ำ", [_nodes(RunResult).size(), meta.shards, meta.runs], [1, 12, 1])

	meta.rogue_unlocked = true
	await _click_text("เล่นอีกครั้ง")
	await _click_name("pick_rogue")
	_expect("เล่นโจรเงา", [_m.run.hero_id, _ids(), _m.run.hero_max_hp], ["rogue", ["R-ST1", "R-ST2", "R-ST3", "R-ST4"], 105])
	_strengthen()
	await _click_text("เข้าประตูปกติ")
	_expect("ไฟต์โจรเงาอยู่ในจอ", _outside(), [])
	await _finish_fight()
	await _click_text("ฟื้นฟู")
	meta.runs = 11
	_m.run.hero_max_hp = 100
	_m.run.hero_hp = 1
	_m.run.hero_atk = 1
	await _fight("เข้าประตูยาก")
	_expect("โจรเงาแพ้ → สรุปผล", [_m.state, _m.won], [S.RUN_RESULT, false])
	await _click_text("เล่นอีกครั้ง")
	_expect("ครบ 12 รอบ → หน้าจบ Demo ซ่อนปุ่มที่ไม่มีลิงก์", [_nodes(DemoEnd).size(), _buttons("เพิ่มในรายการ").size(), _texts().contains("จำนวนรอบ: 12")], [1, 0, true])
	await _click_text("กลับหน้าหลัก")
	_expect("เล่นต่อได้", _nodes(StartScreen).size(), 1)

	# เปิดเกมใหม่ด้วยเซฟเดิม
	await _click_text("English")
	var again: Node = load("res://scenes/main.tscn").instantiate()
	again.meta_path = META_PATH
	root.add_child(again)
	await _frames(2)
	_expect("เปิดเกมใหม่ ความคืบหน้าและภาษายังอยู่", [again.meta.shards, again.meta.nodes, again.meta.last_hero, again.meta.runs, again.meta.language],
			[meta.shards, meta.nodes, "rogue", 12, "en"])
	again.queue_free()
	await _frames(2)
	for screen: Array in [["Shard Tree", "Back"], ["Settings", "Back"]]:
		await _click_text(screen[0])
		_check_english(screen[0])
		await _click_text(screen[1])
	_main._open_menu(DemoEnd.new(), _main._show_start)
	await _frames(2)
	_check_english("demo end")
	await _click_text("Back to Title")

	await _click_text("Settings")
	await _click_text("ไทย")
	await _click_name("reset")
	_expect("ล้างความคืบหน้ากดครั้งแรกยังไม่ล้าง", [meta.runs, _named("reset").text], [12, "กดอีกครั้งเพื่อยืนยันการล้าง"])
	await _click_name("reset")
	_expect("กดยืนยันแล้วล้าง ภาษาอยู่", [meta.runs, meta.nodes, meta.language], [0, {}, "th"])
	await _click_text("กลับ")


## ข้อความหรือปุ่มที่ล้นจอ
func _outside() -> Array:
	return _nodes(Control).filter(func(c: Control) -> bool:
		return (c is Label or c is Button) and c.text != "" and not Rect2(-1, -1, 1282, 722).encloses(c.get_global_rect())).map(func(c: Control) -> String: return c.text)


# ---------- ตัวช่วย ----------


## กดเล่นแล้วเลือกอัศวิน
func _play(button: String) -> void:
	await _click_text(button)
	await _click_name("pick_knight")



func _strip() -> BossStrip:
	return _nodes(BossStrip)[0]


## ช่องที่มีป้ายถูกตัดกำลังใน BossStrip หรือ EnemyQueueBar
func _sabotage_tags(bar: Control) -> Array:
	return range(4).filter(func(i: int) -> bool: return bar.chip_text(i).contains("[ถูกตัดกำลัง]"))


func _preview() -> EnemyQueueBar:
	return _nodes(EnemyQueueBar)[0]


func _reopen_door() -> void:
	(_nodes(DoorSelect)[0] as DoorSelect).rebuild()
	await _frames(3)


## ช่องที่ขอบซ้ายหรือความกว้างของคิวศัตรูไม่ตรงกับคิวฮีโร่
func _misaligned() -> Array:
	return range(4).filter(func(i: int) -> bool:
		var top := _preview().chip(i).get_global_rect()
		var bottom := _slot(i).get_global_rect()
		return absf(top.position.x - bottom.position.x) > 1.0 or absf(top.size.x - bottom.size.x) > 1.0)


func _star_slots() -> Array:
	return range(4).filter(func(i: int) -> bool: return _preview().star_text(i) != "")


func _expected_stars(queue: Array[Dictionary]) -> Array:
	return range(4).map(func(i: int) -> String:
		var kind := ClashSystem.slot_result(_m.run.queue[i], queue[i])
		return "" if kind == "" else "★ %s" % GameData.skill(_m.run.queue[i].id).win_short(_m.run.queue[i].level))


## การ์ดที่ควรบอกการแก้ทางแต่ไม่มีข้อความ
func _missing_roles(offers: Array[Dictionary]) -> Array:
	return offers.filter(func(o: Dictionary) -> bool:
		var text := ClashUi.win_effect(GameData.skill(o.id), o.level)
		return text != "" and not _texts().contains(text)).map(func(o: Dictionary) -> String: return o.id)


func _labels(node: Node) -> String:
	return "\n".join(PackedStringArray(node.find_children("*", "Label", true, false).map(
			func(l: Label) -> String: return l.text)))


func _intel_text() -> String:
	return GameData.boss(_m.run.rolled_boss_id).intel_card()


func _combat() -> CombatScreen:
	return _nodes(CombatScreen)[0]


## ข้อความทั้งหมดที่มองเห็น รวม tooltip และ log
func _texts() -> String:
	var out := PackedStringArray()
	for node: Control in _nodes(Control):
		if node is Label or node is Button:
			out.append(node.text)
		elif node is RichTextLabel:
			out.append(node.get_parsed_text())
		if node.tooltip_text != "":
			out.append(node.tooltip_text)
	return "\n".join(out)


func _named(node_name: String) -> Button:
	return _nodes(Button).filter(func(b: Button) -> bool: return b.name == node_name)[0]


func _click_name(node_name: String) -> void:
	await _click(_named(node_name))


## สร้างหน้าร้านใหม่หลังแก้ค่าตรง ๆ
func _reopen() -> void:
	(_nodes(ShopFloor5)[0] as ShopFloor5).rebuild()
	await _frames(2)

func _expect(label: String, actual: Variant, expected: Variant) -> void:
	var ok: bool = actual == expected
	if not ok:
		_failed += 1
	print("[%s] %s = %s%s" % ["OK" if ok else "FAIL", label, actual, "" if ok else " (ต้องเป็น %s)" % [expected]])


func _strengthen() -> void:
	_m.run.hero_max_hp = STRONG
	_m.run.hero_hp = STRONG
	_m.run.hero_atk = STRONG


## คิวเต็มด้วยสกิลเริ่มต้น + Passive เต็ม เพื่อให้เจอกฎช่องเต็ม
func _fill_slots() -> void:
	for i in _m.run.queue.size():
		_m.run.queue[i] = {"id": GameData.STARTING_QUEUE[i % 2], "level": 1}
	var passives := ["P-P1", "S-P1", "B-P1"]
	for i in passives.size():
		_m.run.passives[i] = {"id": passives[i], "level": 1}


## กดเลือกการ์ดใบแรกที่ช่องเต็ม คืนลำดับการ์ด
func _open_choice() -> int:
	for attempt in 8:
		for i in _m.draft_offers.size():
			if DraftSystem.is_blocked(_m.run, _m.draft_offers[i].id):
				await _click(_buttons(Loc.t("UI_TAKE"))[i])
				_expect("ช่องเต็มเปิดหน้าต่างเลือก", _buttons(Loc.t("UI_DISCARD_GOLD", {"n": GameData.RUN.discard_gold})).size(), 1)
				return i
		_m.run.gold += _m.reroll_price()
		(_nodes(RewardDraft)[0] as RewardDraft).rebuild()
		await _frames(2)
		await _click_text(Loc.t("UI_REROLL_CARDS", {"n": _m.reroll_price()}))
	_expect("หาการ์ดที่ช่องเต็ม", false, true)
	return 0


func _fight(door_button: String) -> void:
	await _click_text(door_button)
	await _finish_fight()


func _finish_fight() -> void:
	var screens := _nodes(CombatScreen)
	if screens.is_empty():
		_expect("มีหน้าต่อสู้", false, true)
		return
	screens[0].engine.advance(600.0)
	await _frames(2)
	await _click_text("ไปต่อ")


func _ids() -> Array:
	return _m.run.queue.map(func(e: Dictionary) -> String: return e.get("id", ""))


## ผลรวมเลเวลของสกิลที่ถือ
func _owned() -> int:
	var total := 0
	for entry in _m.run.queue + _m.run.passives:
		total += int(entry.get("level", 0))
	return total


func _bar() -> SkillQueueBar:
	return _nodes(SkillQueueBar)[0]


func _slot(index: int) -> Control:
	return _bar().queue_slot(index)


## โหนดที่มองเห็นอยู่ของคลาสที่ระบุ
func _nodes(type: Variant) -> Array:
	return _main.find_children("*", "Control", true, false).filter(
			func(n: Node) -> bool: return is_instance_of(n, type) and n.is_visible_in_tree() and not _dying(n))


func _dying(node: Node) -> bool:
	while node != null:
		if node.is_queued_for_deletion():
			return true
		node = node.get_parent()
	return false


func _buttons(prefix: String) -> Array:
	return _nodes(Button).filter(func(b: Button) -> bool: return b.text.begins_with(prefix))


func _click_text(prefix: String) -> void:
	var found := _buttons(prefix)
	if found.is_empty():
		_expect("มีปุ่ม %s" % prefix, false, true)
		return
	# ปุ่มบนสุด (เพิ่มทีหลัง) คือหน้าต่างที่ซ้อนอยู่
	await _click(found.back())


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _center(control: Control) -> Vector2:
	return control.get_global_rect().get_center()


func _move(to: Vector2, held: bool = false) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = to
	motion.global_position = to
	motion.relative = to - _mouse
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	_mouse = to
	root.push_input(motion, true)
	await _frames(1)


func _button_event(pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	event.pressed = pressed
	event.position = _mouse
	event.global_position = _mouse
	root.push_input(event, true)
	await _frames(1)


func _click(control: Control) -> void:
	await _frames(2)
	await _move(_center(control))
	await _button_event(true)
	await _button_event(false)
	await _frames(2)


func _drag(from: Control, to: Control) -> void:
	await _frames(2)
	var start := _center(from)
	var end := _center(to)
	await _move(start)
	await _button_event(true)
	for i in range(1, 6):
		await _move(start.lerp(end, i / 5.0), true)
	await _button_event(false)
	await _frames(2)
