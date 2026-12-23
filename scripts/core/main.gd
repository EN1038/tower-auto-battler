extends Control
## สลับหน้าจอ: หน้าเริ่ม / รอบ 10 ชั้น (ตาม RunManager) / โหมดทดสอบ
## เริ่มไฟต์ตรงได้ด้วย: -- --floor=1 --door=normal --queue=P-A1:1,P-A2 --passives=S-P1:2 --speed=2 --seed=1
## เริ่มรอบทันที: -- --run --seed=1    เปิดหน้าใดหน้าหนึ่ง: -- --screen=hero|tree|settings|demo_end|door|door_intel|reward|reward_full|shop|shop_bought|camp|camp_poor|camp_boss|boss|boss_intel|result|result_lose
## ฮีโร่: --hero=knight|rogue    ไฟล์เซฟแยกสำหรับเทส: --meta-path=user://test_meta.json (หน้าที่เปิดด้วย --screen ไม่บันทึก)
## ไฟต์บอสตรง: -- --floor=10 --boss=BOSS_A|BOSS_B|BOSS_C    ภาษา: -- --lang=th|en

const FIGHT_ARGS := ["floor", "door", "boss", "queue", "passives", "seed", "hero"]

var manager := RunManager.new()

var meta: MetaProgress
## ชุดตรวจเปลี่ยนก่อน add_child เพื่อไม่แตะเซฟจริง
var meta_path := MetaProgress.DEFAULT_PATH

## หน้านอกรอบที่เปิดอยู่ (ชื่อเกม เลือกฮีโร่ ต้นไม้ ตั้งค่า จบ Demo)
var _menu: MenuScreen
## รายได้ Shard ของรอบที่เพิ่งจบ
var _gain: Dictionary = {}
var _setup: DebugFightSetup
var _combat: CombatScreen
var _screen: Control
var _speed: float = 1.0
var _focused := true


func _ready() -> void:
	theme = UiTheme.build()
	var args := _parse_args(OS.get_cmdline_user_args())
	var localization := get_node("/root/LocalizationManager")
	meta = MetaProgress.new() if args.has("screen") else MetaProgress.load_from(args.get("meta-path", meta_path))
	if args.has("lang"):
		localization.set_language(args.lang)
	elif meta.language != "":
		localization.set_language(meta.language)
	localization.language_changed.connect(_on_language_changed)
	if args.has("speed"):
		var speed := float(args.speed)
		if speed in GameData.COMBAT.speed_options:
			_speed = speed
		else:
			push_warning("ความเร็วไม่ถูกต้อง: %s" % args.speed)

	if args.has("screen"):
		_jump_to(args)
		return
	manager.state_changed.connect(_on_state_changed)
	if args.has("run"):
		_start_run(int(args.get("seed", "-1")), _hero_arg(args))
	elif FIGHT_ARGS.any(func(key: String) -> bool: return args.has(key)):
		_start_fight(_config_from_args(args))
	else:
		_show_start()


# ---------- ภาษา ----------

## วาดหน้าปัจจุบันใหม่ ไฟต์ที่กำลังสู้อยู่ไม่สร้างใหม่
func _on_language_changed(language: String) -> void:
	meta.language = language
	meta.save()
	var setup_open := _setup != null and _setup.visible
	if _setup and _combat == null:
		_setup.hide()
		_setup.queue_free()
		_setup = null
	if _combat:
		return
	if _menu:
		_menu.rebuild()
	elif _screen:
		(_screen as RunScreen).rebuild()
	elif setup_open:
		_show_test_mode()


# ---------- เวลาเล่นจริง ----------

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_focused = false
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_focused = true
		manager.clock.touch()


func _input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion == null or motion.relative != Vector2.ZERO:
		manager.clock.touch()


func _process(delta: float) -> void:
	if manager.state in [RunManager.State.RUN_START, RunManager.State.RUN_RESULT]:
		return
	# ไฟต์จบแล้วแต่ยังไม่กดไปต่อ = นับแบบหน้าจอทั่วไป
	var fighting := _combat != null and _combat.engine != null and not _combat.engine.ended
	manager.clock.tick(delta, _focused, fighting)


# ---------- รอบ 10 ชั้น ----------

func _start_run(seed_value: int = -1, hero_id: String = GameData.DEFAULT_HERO) -> void:
	_close_screens()
	manager.start_run(seed_value, hero_id, meta.nodes)


func _on_state_changed(state: RunManager.State) -> void:
	# ความเร็วที่เลือกไว้จำข้ามรอบ
	if state == RunManager.State.RUN_START:
		manager.run.speed_multiplier = _speed
		return
	if state == RunManager.State.RUN_RESULT:
		_gain = meta.finish_run(manager)
	_show_state()


func _show_state() -> void:
	_close_screens()
	match manager.state:
		RunManager.State.DOOR_SELECT:
			_open(DoorSelect.new())
		RunManager.State.REWARD:
			_open(RewardDraft.new())
		RunManager.State.SHOP:
			_open(ShopFloor5.new())
		RunManager.State.CAMP:
			_open(Camp.new())
		RunManager.State.BOSS_PREP:
			_open(BossPrep.new())
		RunManager.State.RUN_RESULT:
			_open_result()
		RunManager.State.FIGHTING:
			_combat = CombatScreen.new()
			_combat.finished.connect(_on_run_fight_finished)
			add_child(_combat)
			_combat.start(manager.run, manager.current_enemies(), manager.rng, manager.hero_start_shield())


func _open(screen: RunScreen) -> void:
	_screen = screen
	add_child(screen)
	screen.setup(manager)


func _open_result() -> void:
	var result := RunResult.new()
	result.gain = _gain
	result.shards = meta.shards
	result.again_requested.connect(_leave_result.bind(_show_heroes))
	result.title_requested.connect(_leave_result.bind(_show_start))
	result.tree_requested.connect(_show_tree.bind(_show_state))
	_open(result)


## ครบเงื่อนไขแล้วแวะหน้าจบ Demo ก่อนครั้งเดียว
func _leave_result(next: Callable) -> void:
	if not meta.demo_end_due():
		next.call()
		return
	meta.demo_end_seen = true
	meta.save()
	_open_menu(DemoEnd.new(), _show_start)


func _on_run_fight_finished(won: bool, hero_hp: int, clash_wins: Dictionary) -> void:
	_speed = manager.run.speed_multiplier
	manager.finish_fight(won, hero_hp, clash_wins)


func _close_screens() -> void:
	for node: Control in [_screen, _combat, _menu]:
		if node:
			node.hide()
			node.queue_free()
	_screen = null
	_combat = null
	_menu = null
	if _setup:
		_setup.hide()


# ---------- หน้านอกรอบและโหมดทดสอบ ----------

func _open_menu(menu: MenuScreen, back: Callable) -> void:
	_close_screens()
	_menu = menu
	menu.back_requested.connect(back)
	add_child(menu)
	menu.setup(meta)


func _show_start() -> void:
	var start := StartScreen.new()
	start.run_requested.connect(_show_heroes)
	start.tree_requested.connect(_show_tree.bind(_show_start))
	start.settings_requested.connect(func() -> void: _open_menu(SettingsScreen.new(), _show_start))
	start.test_requested.connect(_show_test_mode)
	_open_menu(start, _show_start)


func _show_heroes() -> void:
	var heroes := HeroSelect.new()
	heroes.hero_chosen.connect(_on_hero_chosen)
	_open_menu(heroes, _show_start)


func _on_hero_chosen(id: String) -> void:
	meta.select_hero(id)
	_start_run(-1, id)


func _show_tree(back: Callable) -> void:
	_open_menu(MetaTree.new(), back)


func _show_test_mode() -> void:
	_close_screens()
	if _setup == null:
		_setup = DebugFightSetup.new()
		_setup.start_requested.connect(_start_fight)
		_setup.back_requested.connect(_show_start)
		add_child(_setup)
	_setup.show()


func _start_fight(config: Dictionary) -> void:
	var rng := GameRng.new(config.seed)
	var run := RunState.create_new(rng, config.get("hero", GameData.DEFAULT_HERO))
	run.floor = config.floor
	run.hero_hp = config.hp
	run.queue = config.queue
	run.passives = config.passives
	run.speed_multiplier = _speed
	_close_screens()
	_combat = CombatScreen.new()
	_combat.finished.connect(_on_test_fight_finished.bind(run))
	add_child(_combat)
	var enemies: Array[EnemyData] = []
	if config.floor == int(GameData.RUN.last_floor):
		run.rolled_boss_id = config.boss
		enemies.append_array(GameData.boss_enemies(config.boss))
	else:
		enemies = GameData.floor_enemies(config.floor, config.door)
	_combat.start(run, enemies, rng)


func _on_test_fight_finished(_won: bool, _hero_hp: int, _clash_wins: Dictionary, run: RunState) -> void:
	_speed = run.speed_multiplier
	_show_test_mode()


# ---------- กระโดดไปหน้าจอ (สำหรับถ่ายภาพ) ----------

## --floor= (หน้าเลือกประตู) และ --queue= ใช้ทับค่าตัวอย่างได้
func _jump_to(args: Dictionary) -> void:
	var screen: String = args.screen
	if _jump_to_menu(screen):
		return
	manager.start_run(int(args.get("seed", "1")), _hero_arg(args))
	manager.run.speed_multiplier = _speed
	var run := manager.run
	run.queue[2] = {"id": "P-A1", "level": 2}
	run.passives[0] = {"id": "P-P1", "level": 1}
	run.hero_hp = 74
	run.floor = 3
	run.gold = 38
	match screen:
		"door":
			pass
		"door_intel":
			run.floor = 7
			_give_intel()
		"reward", "reward_full":
			manager.choose_door("hard")
			manager.finish_fight(true, run.hero_hp)
			manager.draft_offers = [
				{"id": "P-A1", "level": 1}, {"id": "S-A2", "level": 2}, {"id": "P-P2", "level": 1},
			] as Array[Dictionary]
		"shop", "shop_bought":
			run.floor = 4
			manager.choose_door("normal")
			manager.finish_fight(true, run.hero_hp)
			manager.choose_heal()
			run.gold = 130
			if screen == "shop_bought":
				manager.buy_item("boss_intel")
				manager.buy_item("max_hp")
				manager.buy_skill(0)
		"camp", "camp_poor", "camp_boss":
			run.queue[3] = {"id": "S-A1", "level": 3}
			run.floor = 7
			manager.choose_door("normal")
			manager.finish_fight(true, run.hero_hp)
			manager.choose_heal()
			if screen != "camp_poor":
				run.gold = 130
				run.boss_slots_revealed.assign([true, false, true, true])
				manager.camp_sabotage(2)
			# ไฟต์บอสที่ถูกตัดกำลังแล้ว
			if screen == "camp_boss":
				run.floor = 9
				manager.leave_camp()
				manager.choose_door("normal")
				manager.finish_fight(true, run.hero_hp)
				manager.choose_heal()
				manager.start_boss()
		"boss", "boss_intel", "result", "result_lose":
			if screen == "boss_intel":
				_give_intel()
			run.floor = 9
			manager.choose_door("normal")
			manager.finish_fight(true, run.hero_hp)
			manager.choose_heal()
			if screen.begins_with("result"):
				manager.start_boss()
				manager.finish_fight(screen == "result", run.hero_hp if screen == "result" else 0)
		_:
			push_warning("ไม่มีหน้าจอ %s" % screen)
	if screen == "reward_full":
		run.queue[3] = {"id": "S-A1", "level": 3}
		run.passives[1] = {"id": "S-P1", "level": 2}
		run.passives[2] = {"id": "B-P2", "level": 1}
		manager.draft_offers[0] = {"id": "B-A3", "level": 2}
	if args.has("queue"):
		run.queue = _parse_slots(args.queue, GameData.HERO.queue_slots, SkillData.Type.ACTIVE)
	if args.has("floor") and screen.begins_with("door"):
		var floor_no := int(args.floor)
		if GameData.FLOORS.has(floor_no):
			run.floor = floor_no
		else:
			push_warning("ไม่มีชั้นต่อสู้ %d" % floor_no)
	if manager.state == RunManager.State.RUN_RESULT:
		_gain = meta.finish_run(manager)
	manager.state_changed.connect(_on_state_changed)
	_show_state()
	if screen == "reward_full":
		(_screen as RewardDraft).open_choice(0)


## ความคืบหน้าตัวอย่าง ไม่บันทึก
func _jump_to_menu(screen: String) -> bool:
	if not screen in ["start", "hero", "tree", "settings", "demo_end"]:
		return false
	meta.shards = 40
	meta.shards_total = 128
	meta.runs = 12
	meta.nodes = {"MT-01": 1, "MT-02": 1, "MT-04": 1}
	match screen:
		"start":
			_show_start()
		"hero":
			_show_heroes()
		"tree":
			_show_tree(_show_start)
		"settings":
			_open_menu(SettingsScreen.new(), _show_start)
		"demo_end":
			_open_menu(DemoEnd.new(), _show_start)
	return true


func _give_intel() -> void:
	manager.run.boss_intel_bought = true
	manager.run.status_bought.append("boss_intel")
	BossScout.reveal_all(manager.run)


# ---------- อาร์กิวเมนต์ ----------

func _parse_args(raw: PackedStringArray) -> Dictionary:
	var out := {}
	for text in raw:
		if text == "--run":
			out["run"] = ""
		elif text.begins_with("--") and text.contains("="):
			out[text.get_slice("=", 0).trim_prefix("--")] = text.get_slice("=", 1)
	return out


func _hero_arg(args: Dictionary) -> String:
	var id: String = args.get("hero", GameData.DEFAULT_HERO)
	if GameData.HEROES.has(id):
		return id
	push_warning("ไม่มีฮีโร่ %s" % id)
	return GameData.DEFAULT_HERO


func _config_from_args(args: Dictionary) -> Dictionary:
	var hero_id := _hero_arg(args)
	var floor_no := int(args.get("floor", "1"))
	if not GameData.FLOORS.has(floor_no) and floor_no != int(GameData.RUN.last_floor):
		push_warning("ไม่มีชั้นต่อสู้ %d ใช้ชั้น 1" % floor_no)
		floor_no = 1
	var door: String = args.get("door", "normal")
	if not door in DebugFightSetup.DOORS:
		push_warning("ไม่มีประตู %s ใช้ normal" % door)
		door = "normal"
	var boss: String = args.get("boss", GameData.BOSSES.keys()[0])
	if not GameData.BOSSES.has(boss):
		push_warning("ไม่มีบอส %s" % boss)
		boss = GameData.BOSSES.keys()[0]
	var queue: String = args.get("queue", ",".join(PackedStringArray(GameData.hero(hero_id).queue)))
	return {
		"floor": floor_no, "door": door, "boss": boss,
		"queue": _parse_slots(queue, GameData.HERO.queue_slots, SkillData.Type.ACTIVE),
		"passives": _parse_slots(args.get("passives", ""), GameData.HERO.passive_slots, SkillData.Type.PASSIVE),
		"hero": hero_id, "hp": GameData.hero(hero_id).max_hp, "seed": int(args.get("seed", "-1")),
	}


## "ID:level,ID" ช่องว่าง = ""
func _parse_slots(text: String, count: int, type: SkillData.Type) -> Array[Dictionary]:
	var parts := text.split(",")
	var out: Array[Dictionary] = []
	for i in count:
		var part := parts[i].strip_edges() if i < parts.size() else ""
		var id := part.get_slice(":", 0)
		if id == "":
			out.append({})
		elif not GameData.SKILLS.has(id) or GameData.skill(id).type != type:
			push_warning("สกิลใช้ในช่องนี้ไม่ได้: %s" % id)
			out.append({})
		else:
			var level := int(part.get_slice(":", 1)) if part.contains(":") else 1
			out.append({"id": id, "level": clampi(level, 1, GameData.skill(id).max_level())})
	return out
