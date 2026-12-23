class_name CombatScreen
extends Control
## หน้าต่อสู้: ขับ CombatEngine ตามเวลาจริง x ความเร็ว และแสดงผล

signal finished(won: bool, hero_hp: int, clash_wins: Dictionary)

const HERO_POS := Vector2(130, 40)
const ENEMY_X := 500
const ENEMY_GAP := 230
## กันเฟรมแรกหรือเฟรมค้างกระโดดข้ามเวลา
const MAX_FRAME_DELTA := 0.25
## หยุดภาพตอนชน Clash (วินาทีจริงที่ 1x, 2x เหลือครึ่ง) และสั่นสนาม
const CLASH_HITSTOP := 0.1
const SHAKE_OFFSETS: Array[Vector2] = [
	Vector2(10, -4), Vector2(-9, 3), Vector2(7, 3), Vector2(-5, -3), Vector2(3, 1), Vector2.ZERO,
]
const SHAKE_SECONDS := 0.15
const CLASH_TEXT_SECONDS := 0.9
const FLOAT_ROWS := 4
const DAMAGE_COLORS := {
	"direct": Color.WHITE, "poison": Color(0.55, 0.9, 0.35), "burst": Color(0.8, 0.45, 1.0),
	"thorns": Color(1.0, 0.65, 0.3), "reflect": Color(1.0, 0.65, 0.3),
	"clash": Color(1.0, 0.85, 0.3), "deflect": Color(1.0, 0.65, 0.25), "drain": Color(0.75, 0.45, 0.85),
}
var engine: CombatEngine

var _run: RunState
var _views: Dictionary = {}
var _top_info: RunTopBar
var _timer: Label
var _speed_button: Button
var _queue_bar: SkillQueueBar
var _enemy_bar: EnemyQueueBar
var _beat_bar: ProgressBar
var _beat_text: Label
## สนามต่อสู้ (สั่นได้)
var _arena: Control
var _shake: Tween
var _hitstop: float = 0.0
var _clash_text: Control
var _log: RichTextLabel
var _floating: Control
## แถวตัวเลขลอยถัดไปของแต่ละยูนิต
var _float_rows: Dictionary = {}
var _frenzy_label: Label
var _frenzy_border: Panel


## เรียกหลัง add_child
func start(run: RunState, enemy_data: Array[EnemyData], rng: GameRng, hero_start_shield: int = 0) -> void:
	_run = run
	engine = CombatEngine.new()
	engine.setup(run, enemy_data, rng, hero_start_shield)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_top_bar()
	_build_arena()
	_build_bottom()
	_build_overlays()
	_build_intel()
	_connect_engine()
	if run.floor == int(GameData.RUN.last_floor):
		_add_log(Loc.t("UI_BOSS_AT", {"floor": run.floor, "name": engine.enemies[0].display_name()}))
	if hero_start_shield > 0:
		_add_log(Loc.t("LOG_START_SHIELD", {"n": engine.hero.shield}))
	_refresh()


func _process(delta: float) -> void:
	if engine == null or engine.ended:
		return
	# หยุดภาพฝั่ง UI อย่างเดียว: แค่ไม่เรียก advance ผลใน engine ไม่เปลี่ยน
	if _hitstop > 0.0:
		_hitstop -= delta
		return
	engine.advance(minf(delta, MAX_FRAME_DELTA) * _run.speed_multiplier)
	_refresh()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and key.keycode == KEY_SPACE:
		_toggle_speed()
		get_viewport().set_input_as_handled()


# ---------- สร้างหน้าจอ ----------

func _build_top_bar() -> void:
	_top_info = RunTopBar.new()
	add_child(_top_info)
	_timer = _label(self, "", 22, Vector2(560, 326))
	_timer.size.x = 160
	_timer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_speed_button = Button.new()
	_speed_button.focus_mode = Control.FOCUS_NONE
	_speed_button.position = Vector2(1100, 8)
	_speed_button.size = Vector2(164, 40)
	_speed_button.pressed.connect(_toggle_speed)
	add_child(_speed_button)
	_update_speed_text()


func _build_arena() -> void:
	_arena = Control.new()
	_arena.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_arena)
	_add_view(engine.hero, HERO_POS)
	for i in engine.enemies.size():
		_add_view(engine.enemies[i], Vector2(ENEMY_X + i * ENEMY_GAP, HERO_POS.y))


func _add_view(unit: CombatUnit, pos: Vector2) -> void:
	var view := UnitView.new()
	view.position = pos
	_arena.add_child(view)
	view.setup(unit)
	_views[unit] = view


func _build_bottom() -> void:
	_beat_bar = ProgressBar.new()
	_beat_bar.show_percentage = false
	_beat_bar.position = Vector2(58, 305)
	_beat_bar.size = Vector2(648, 17)
	_beat_bar.max_value = CombatEngine.beat_ticks()
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.6, 0.48, 0.15)
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.12, 0.12, 0.14)
	_beat_bar.add_theme_stylebox_override("fill", fill)
	_beat_bar.add_theme_stylebox_override("background", track)
	add_child(_beat_bar)
	_beat_text = _label(_beat_bar, "", 12, Vector2.ZERO)
	_beat_text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_beat_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_beat_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	_enemy_bar = EnemyQueueBar.new()
	_enemy_bar.bulwark = GameData.hero(_run.hero_id).has("bulwark_pct")
	_enemy_bar.position = Vector2(16, 362)
	_enemy_bar.size = Vector2(1248, 64)
	add_child(_enemy_bar)

	_queue_bar = SkillQueueBar.new()
	_queue_bar.position = Vector2(16, 432)
	_queue_bar.size = Vector2(1248, 76)
	add_child(_queue_bar)
	_queue_bar.refresh(_run.queue, _run.passives)

	_log = RichTextLabel.new()
	_log.position = Vector2(16, 516)
	_log.size = Vector2(1248, 196)
	_log.scroll_following = true
	_log.focus_mode = Control.FOCUS_NONE
	_log.add_theme_font_size_override("normal_font_size", 15)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.1, 0.1, 0.12)
	back.set_content_margin_all(8)
	_log.add_theme_stylebox_override("normal", back)
	add_child(_log)


func _build_overlays() -> void:
	_floating = Control.new()
	_floating.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_floating)

	_frenzy_border = Panel.new()
	_frenzy_border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var border := StyleBoxFlat.new()
	border.draw_center = false
	border.border_color = Color(0.9, 0.1, 0.1)
	border.set_border_width_all(8)
	_frenzy_border.add_theme_stylebox_override("panel", border)
	add_child(_frenzy_border)
	_frenzy_border.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_frenzy_border.visible = false

	_frenzy_label = _label(self, "", 24, Vector2(730, 324))
	_frenzy_label.size.x = 360
	_frenzy_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_frenzy_label.add_theme_color_override("font_color", Color(1.0, 0.3, 0.25))


## แถบคิวบอสด้านบน + การ์ดเต็มในไฟต์บอสถ้าซื้อข้อมูลแล้ว
func _build_intel() -> void:
	var is_boss := _run.floor == int(GameData.RUN.last_floor)
	BossStrip.create(self, _run, is_boss, is_boss)
	if is_boss and _run.boss_intel_bought:
		BossIntelCard.full(self, _run, 488, 16).position = Vector2(760, 72)


func _show_result(victory: bool) -> void:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.08, 0.1, 0.96)
	style.border_color = Color(0.9, 0.8, 0.4) if victory else Color(0.8, 0.25, 0.2)
	style.set_border_width_all(3)
	style.set_content_margin_all(20)
	panel.add_theme_stylebox_override("panel", style)
	panel.position = Vector2(440, 200)
	panel.custom_minimum_size = Vector2(400, 0)
	add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	for text: String in [Loc.t("UI_WIN" if victory else "UI_LOSE"),
			Loc.t("UI_HP_LEFT", {"time": "%.1f" % engine.time, "hp": engine.hero.hp})]:
		var label := _label(box, text, 24, Vector2.ZERO)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var button := Button.new()
	button.text = Loc.t("UI_CONTINUE")
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(_on_continue)
	box.add_child(button)


func _label(parent: Node, text: String, font_size: int, pos: Vector2) -> Label:
	var label := Label.new()
	label.text = text
	label.position = pos
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label


# ---------- อัปเดต ----------

func _refresh() -> void:
	_top_info.show_values(_run.floor, _run.gold, engine.hero.hp, engine.hero.max_hp)
	_timer.text = Loc.t("UI_SECONDS", {"time": "%.1f" % engine.time})
	var front := engine.front_enemy()
	for view: UnitView in _views.values():
		view.refresh()
		view.set_front(view.unit == front)
	_queue_bar.set_highlight(engine.next_slot)
	_beat_bar.value = CombatEngine.beat_ticks() - engine.beat_in
	_beat_text.text = Loc.t("UI_NEXT_BEAT", {"n": engine.next_slot + 1})
	if front:
		_enemy_bar.update(_run.queue, front.queue, [], engine.next_slot, front.stunned, _other_queues(front))
		_enemy_bar.set_caption(Loc.t("UI_ENEMY_CAPTION", {"name": front.display_name()}))


## คิวของศัตรูตัวอื่นที่ยังมีชีวิต ตัวที่มึนงงไม่มีท่าในช่องถัดไป
func _other_queues(front: CombatUnit) -> Dictionary:
	var out := {}
	for i in engine.enemies.size():
		var unit := engine.enemies[i]
		if unit == front or not unit.is_alive():
			continue
		var moves := unit.queue
		if unit.stunned:
			moves = moves.duplicate()
			moves[engine.next_slot] = {}
		out[i + 1] = moves
	return out


func _toggle_speed() -> void:
	var options: Array = GameData.COMBAT.speed_options
	var next := (options.find(_run.speed_multiplier) + 1) % options.size()
	_run.speed_multiplier = options[next]
	_update_speed_text()


func _update_speed_text() -> void:
	_speed_button.text = Loc.t("UI_SPEED", {"n": int(_run.speed_multiplier)})


func _on_continue() -> void:
	finished.emit(engine.won, engine.hero.hp, engine.clash_wins.duplicate())


func _float_text(unit: CombatUnit, text: String, color: Color) -> void:
	var view: UnitView = _views[unit]
	var label := _label(_floating, text, 24, Vector2.ZERO)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 6)
	# ทุกฝ่ายลงมือพร้อมกัน จึงเรียงตัวเลขของกล่องเดียวกันเป็นชั้น ๆ ไม่ให้ทับกัน
	var row: int = _float_rows.get(unit, 0)
	_float_rows[unit] = (row + 1) % FLOAT_ROWS
	label.position = view.box_center() + Vector2(-label.get_minimum_size().x / 2.0, 8.0 - row * 22.0)
	var tween := label.create_tween()
	tween.tween_property(label, "position:y", label.position.y - 44, 0.8)
	tween.parallel().tween_property(label, "modulate:a", 0.0, 0.8).set_ease(Tween.EASE_IN)
	tween.tween_callback(label.queue_free)


## ข้อความ Clash ตัวใหญ่ลอยขึ้น มีได้ทีละอัน
func _show_clash_text(kind: String, result: String) -> void:
	if _clash_text:
		_clash_text.queue_free()
	var box := VBoxContainer.new()
	box.name = "clash_text"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", -6)
	box.position = Vector2(340, 66)
	box.size.x = 600
	box.z_index = 20
	add_child(box)
	for line: Array in [[ClashUi.kind_name(kind), 64], [result, 28]]:
		var label := _label(box, line[0], line[1], Vector2.ZERO)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_color_override("font_color", ClashUi.KIND_COLORS[kind])
		label.add_theme_color_override("font_outline_color", Color.BLACK)
		label.add_theme_constant_override("outline_size", 12)
	var tween := box.create_tween()
	tween.tween_property(box, "position:y", box.position.y - 40, CLASH_TEXT_SECONDS)
	tween.parallel().tween_property(box, "modulate:a", 0.0, CLASH_TEXT_SECONDS).set_ease(Tween.EASE_IN)
	# ถูกแทนที่ก่อนจบ tween จะหยุดไปพร้อมโหนด
	tween.tween_callback(func() -> void:
		_clash_text = null
		box.queue_free())
	_clash_text = box


func _shake_arena() -> void:
	if _shake:
		_shake.kill()
	_arena.position = Vector2.ZERO
	_shake = create_tween()
	for offset in SHAKE_OFFSETS:
		_shake.tween_property(_arena, "position", offset, SHAKE_SECONDS / SHAKE_OFFSETS.size())


func _add_log(text: String) -> void:
	_log.add_text("[%5.1f] %s\n" % [engine.time, text])


# ---------- signal จาก engine ----------

func _connect_engine() -> void:
	engine.skill_cast.connect(_on_skill_cast)
	engine.clash_won.connect(_on_clash_won)
	engine.enemy_acted.connect(_on_enemy_acted)
	engine.enemy_skipped.connect(_on_enemy_skipped)
	engine.unit_damaged.connect(_on_unit_damaged)
	engine.direct_hit.connect(_on_direct_hit)
	engine.poison_applied.connect(_on_poison_applied)
	engine.shield_gained.connect(_on_shield_gained)
	engine.shield_broken.connect(_on_shield_broken)
	engine.healed.connect(_on_healed)
	engine.status_applied.connect(_on_status_applied)
	engine.unit_died.connect(_on_unit_died)
	engine.passive_triggered.connect(_on_passive_triggered)
	engine.bulwark_triggered.connect(_on_bulwark_triggered)
	engine.sudden_death_changed.connect(_on_sudden_death_changed)
	engine.hardened.connect(_on_hardened)
	engine.life_drained.connect(_on_life_drained)
	engine.poison_cleansed.connect(_on_poison_cleansed)
	engine.shield_crushed.connect(_on_shield_crushed)
	engine.threads_changed.connect(_on_threads_changed)
	engine.fight_ended.connect(_on_fight_ended)


func _on_skill_cast(slot: int, skill_id: String, level: int) -> void:
	_add_log(Loc.t("LOG_CAST", {"name": GameData.skill(skill_id).display_name(), "level": level, "slot": slot + 1}))


func _on_clash_won(kind: String, opponent: CombatUnit, slot: int) -> void:
	# ตั้งค่าใหม่ ไม่บวกสะสม
	_hitstop = CLASH_HITSTOP / _run.speed_multiplier
	_shake_arena()
	_show_clash_text(kind, _win_result(kind, slot))
	# บอกว่าตัวไหนโดน เพราะอาจไม่ใช่ตัวหน้าสุด
	if engine.enemies.size() > 1:
		_float_text(opponent, "★ " + ClashUi.kind_name(kind), ClashUi.KIND_COLORS[kind])
	_add_log(Loc.t("LOG_CLASH", {"clash": ClashUi.kind_text(kind), "name": opponent.display_name(),
			"slot": slot + 1, "effect": _win_result(kind, slot)}))


## สิ่งที่เกิดขึ้นจริงจากการแก้ทางครั้งนี้
func _win_result(kind: String, slot: int) -> String:
	var entry := _run.queue[slot]
	var skill := GameData.skill(entry.get("id", GameData.BASIC_ATTACK_ID))
	if skill.win.has("deflect_reflect_debuffed_pct"):
		return Loc.t("UI_REFLECT_EXTRA", {"base": ClashUi.base_effect(kind), "pct": engine.reflect_pct})
	return ClashUi.win_effect(skill, entry.get("level", 1))


func _on_enemy_acted(enemy: CombatUnit, move: Dictionary) -> void:
	_add_log(Loc.t("LOG_ENEMY_USES", {"name": enemy.display_name(), "move": ClashUi.describe(move)}))


func _on_enemy_skipped(enemy: CombatUnit, reason: String) -> void:
	_add_log(Loc.t("LOG_SKIP_" + reason.to_upper(), {"name": enemy.display_name()}))


func _on_hardened(unit: CombatUnit, def_bonus: int) -> void:
	_float_text(unit, "DEF +%d" % def_bonus, Color(0.75, 0.75, 0.85))
	_add_log(Loc.t("LOG_HARDENED", {"name": unit.display_name(), "n": def_bonus}))


func _on_life_drained(unit: CombatUnit, halved: bool) -> void:
	_add_log(Loc.t("LOG_DRAIN_HALVED" if halved else "LOG_DRAIN", {"name": unit.display_name()}))


func _on_unit_damaged(target: CombatUnit, hp_loss: int, absorbed: int, kind: String) -> void:
	var text := "-%d" % hp_loss
	if absorbed > 0:
		var key := "UI_FLOAT_SHIELD" if hp_loss == 0 else "UI_FLOAT_BOTH"
		text = Loc.t(key, {"hp": hp_loss, "n": absorbed})
	_float_text(target, text, DAMAGE_COLORS[kind])
	# ดาเมจโจมตีตรงไม่ต้องบอกแหล่ง
	var log_key := "LOG_DMG" if kind == "direct" else "LOG_DMG_FROM"
	if absorbed > 0:
		log_key += "_BLOCKED"
	_add_log(Loc.t(log_key, {"name": target.display_name(), "hp": hp_loss, "absorbed": absorbed,
			"source": "" if kind == "direct" else Loc.t("UI_SRC_" + kind.to_upper())}))


func _on_direct_hit(_attacker: CombatUnit, target: CombatUnit, _damage: int, crit: bool) -> void:
	if crit:
		_float_text(target, Loc.t("UI_FLOAT_CRIT"), Color(1.0, 0.85, 0.2))
		_add_log(Loc.t("LOG_CRIT"))


func _on_poison_applied(target: CombatUnit, stacks: int) -> void:
	_add_log(Loc.t("LOG_POISONED", {"name": target.display_name(), "n": stacks, "total": target.poison}))


func _on_poison_cleansed(unit: CombatUnit, stacks: int) -> void:
	_add_log(Loc.t("LOG_CLEANSED", {"name": unit.display_name(), "n": stacks, "total": unit.poison}))


func _on_shield_gained(unit: CombatUnit, amount: int) -> void:
	_add_log(Loc.t("LOG_SHIELD_GAIN", {"name": unit.display_name(), "n": amount}))


func _on_shield_crushed(unit: CombatUnit, amount: int) -> void:
	_float_text(unit, Loc.t("UI_FLOAT_SHIELD", {"n": amount}), ClashUi.KIND_COLORS.shatter)
	_add_log(Loc.t("LOG_SHIELD_CRUSHED", {"name": unit.display_name(), "n": amount}))


func _on_shield_broken(unit: CombatUnit) -> void:
	_add_log(Loc.t("LOG_SHIELD_BROKEN", {"name": unit.display_name()}))


func _on_healed(unit: CombatUnit, amount: int) -> void:
	_float_text(unit, "+%d" % amount, Color(0.4, 1.0, 0.5))
	_add_log(Loc.t("LOG_HEAL", {"name": unit.display_name(), "n": amount}))


func _on_status_applied(unit: CombatUnit, kind: String, value: int) -> void:
	var shown := "%d%%" % value if kind in ["mark", "curse"] else str(value)
	_add_log(Loc.t("LOG_STATUS", {"name": unit.display_name(), "status": Loc.t("STATUS_" + kind.to_upper()), "value": shown}))


func _on_threads_changed(unit: CombatUnit, atk_gained: int) -> void:
	if atk_gained > 0:
		_float_text(unit, "ATK +%d" % atk_gained, ClashUi.KIND_COLORS.interrupt)
		_add_log(Loc.t("LOG_GRUDGE", {"name": unit.display_name(), "n": atk_gained}))
	else:
		_add_log(Loc.t("LOG_THREADS", {"name": unit.display_name(), "n": unit.threads, "need": unit.signature.threads_need}))


func _on_unit_died(unit: CombatUnit) -> void:
	_add_log(Loc.t("LOG_DIED", {"name": unit.display_name()}))


func _on_passive_triggered(skill_id: String) -> void:
	_queue_bar.flash_passive(skill_id)
	# ความสามารถติดตัวฮีโร่ไม่อยู่ในตารางสกิล
	var passive := Loc.t("PASSIVE_R_INNATE_NAME") if skill_id == "R-INNATE" else GameData.skill(skill_id).display_name()
	_add_log(Loc.t("LOG_PASSIVE", {"name": passive}))


func _on_bulwark_triggered(enemy: CombatUnit) -> void:
	_float_text(enemy, Loc.t("COMBAT_IRON_BULWARK_TRIGGER"), ClashUi.KIND_COLORS.shatter)
	_add_log(Loc.t("LOG_BULWARK", {"text": Loc.t("COMBAT_IRON_BULWARK_TRIGGER"), "name": enemy.display_name()}))


func _on_sudden_death_changed(bonus: float) -> void:
	_frenzy_border.visible = true
	_frenzy_label.text = Loc.t("UI_FRENZY", {"n": roundi(bonus * 100.0)})
	_add_log(Loc.t("LOG_FRENZY", {"n": roundi(bonus * 100.0)}))


func _on_fight_ended(victory: bool) -> void:
	_add_log(Loc.t("LOG_HERO_WON" if victory else "LOG_HERO_LOST"))
	_show_result(victory)
