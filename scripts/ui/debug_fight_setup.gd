class_name DebugFightSetup
extends Control
## โหมดทดสอบ: เลือกชั้น ประตู สกิล HP และ seed แล้วเริ่มไฟต์เดี่ยว

## {floor, door, boss, queue, passives, hp, seed}
signal start_requested(config: Dictionary)
signal back_requested

const DOORS := ["normal", "hard"]
const DOOR_NAMES := ["ประตูปกติ", "ประตูยาก"]

var _floor: OptionButton
var _door: OptionButton
var _boss: OptionButton
var _door_row: HBoxContainer
var _boss_row: HBoxContainer
var _hp: SpinBox
var _seed: SpinBox
var _preview: Label
## แต่ละแถว {"skill": OptionButton, "level": OptionButton}
var _queue_rows: Array[Dictionary] = []
var _passive_rows: Array[Dictionary] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 32)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 20)
	margin.add_child(page)
	_text(page, "โหมดทดสอบการต่อสู้", 30)

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 64)
	page.add_child(columns)
	_build_fight_column(_column(columns))
	_build_skill_column(_column(columns))

	var start := Button.new()
	start.text = "เริ่มไฟต์"
	start.custom_minimum_size = Vector2(260, 52)
	start.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	start.focus_mode = Control.FOCUS_NONE
	start.pressed.connect(_on_start)
	page.add_child(start)
	var back := UiKit.button(self, "กลับ", _on_back, Vector2(140, 40))
	back.position = Vector2(1108, 16)
	_update_preview()


func _on_back() -> void:
	back_requested.emit()


func _build_fight_column(box: VBoxContainer) -> void:
	_floor = OptionButton.new()
	for floor_no: int in GameData.FLOORS:
		_floor.add_item("ชั้น %d" % floor_no, floor_no)
	_floor.add_item("ชั้น %d (บอส)" % GameData.RUN.last_floor, GameData.RUN.last_floor)
	_floor.item_selected.connect(_on_fight_changed)
	_row(box, "ชั้น", _floor)
	_door = OptionButton.new()
	for door_name: String in DOOR_NAMES:
		_door.add_item(door_name)
	_door.item_selected.connect(_on_fight_changed)
	_door_row = _row(box, "ประตู", _door)
	_boss = OptionButton.new()
	for id: String in GameData.BOSSES:
		_boss.add_item(GameData.boss(id).display_name())
		_boss.set_item_metadata(_boss.item_count - 1, id)
	_boss.item_selected.connect(_on_fight_changed)
	_boss_row = _row(box, "บอส", _boss)
	_hp = _spin(1, GameData.hero(GameData.DEFAULT_HERO).max_hp, GameData.hero(GameData.DEFAULT_HERO).max_hp)
	_row(box, "HP ฮีโร่", _hp)
	_seed = _spin(-1, 999999, -1)
	_row(box, "seed (-1 = สุ่ม)", _seed)
	_preview = _text(box, "", 17)
	_preview.custom_minimum_size.x = 480
	_preview.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _build_skill_column(box: VBoxContainer) -> void:
	for i in int(GameData.HERO.queue_slots):
		var row := _skill_row(box, "คิวช่อง %d" % (i + 1), SkillData.Type.ACTIVE, "ว่าง (ฟันพื้นฐาน)")
		_queue_rows.append(row)
		if i < GameData.STARTING_QUEUE.size():
			_select(row, GameData.STARTING_QUEUE[i])
	for i in int(GameData.HERO.passive_slots):
		_passive_rows.append(_skill_row(box, "Passive %d" % (i + 1), SkillData.Type.PASSIVE, "ว่าง"))


func _skill_row(box: VBoxContainer, caption: String, type: SkillData.Type, empty_text: String) -> Dictionary:
	var pick := OptionButton.new()
	pick.custom_minimum_size.x = 260
	pick.add_item(empty_text)
	pick.set_item_metadata(0, "")
	for id: String in GameData.SKILLS:
		var skill := GameData.skill(id)
		if skill.type == type and id != GameData.BASIC_ATTACK_ID:
			pick.add_item(skill.display_name())
			pick.set_item_metadata(pick.item_count - 1, id)
	var level := OptionButton.new()
	level.custom_minimum_size.x = 90
	var row := {"skill": pick, "level": level}
	pick.item_selected.connect(_on_skill_changed.bind(row))
	_fill_levels(row)
	var line := _row(box, caption, pick)
	line.add_child(level)
	return row


func _select(row: Dictionary, id: String) -> void:
	var pick: OptionButton = row.skill
	for i in pick.item_count:
		if pick.get_item_metadata(i) == id:
			pick.select(i)
	_fill_levels(row)


func _fill_levels(row: Dictionary) -> void:
	var id: String = row.skill.get_selected_metadata() if row.skill.selected >= 0 else ""
	var level: OptionButton = row.level
	level.clear()
	var count := GameData.skill(id).max_level() if id != "" else 1
	for i in count:
		level.add_item("Lv.%d" % (i + 1))
	level.disabled = id == ""


func _entries(rows: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for row in rows:
		var id: String = row.skill.get_selected_metadata()
		out.append({} if id == "" else {"id": id, "level": row.level.selected + 1})
	return out


func _update_preview() -> void:
	var is_boss := _floor.get_selected_id() == int(GameData.RUN.last_floor)
	_door_row.visible = not is_boss
	_boss_row.visible = is_boss
	var enemies: Array[EnemyData] = []
	if is_boss:
		enemies.append_array(GameData.boss_enemies(_boss.get_selected_metadata()))
	else:
		enemies = GameData.floor_enemies(_floor.get_selected_id(), DOORS[_door.selected])
	var lines := PackedStringArray(["ศัตรู (หน้าสุดก่อน):"])
	for e in enemies:
		lines.append("%s  HP %d  ATK %d  DEF %d\n    %s\n    คิว: %s" % [
				e.display_name(), e.hp, e.atk, e.def, e.signature_text(), ClashUi.queue_text(e.queue)])
	_preview.text = "\n".join(lines)


func _on_fight_changed(_index: int) -> void:
	_update_preview()


func _on_skill_changed(_index: int, row: Dictionary) -> void:
	_fill_levels(row)


func _on_start() -> void:
	start_requested.emit({
		"floor": _floor.get_selected_id(), "door": DOORS[_door.selected], "boss": _boss.get_selected_metadata(),
		"queue": _entries(_queue_rows), "passives": _entries(_passive_rows),
		"hp": int(_hp.value), "seed": int(_seed.value),
	})


func _column(parent: Node) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	parent.add_child(box)
	return box


func _row(parent: Node, caption: String, control: Control) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	parent.add_child(line)
	_text(line, caption, 18).custom_minimum_size.x = 150
	line.add_child(control)
	return line


func _spin(from: int, to: int, value: int) -> SpinBox:
	var spin := SpinBox.new()
	spin.min_value = from
	spin.max_value = to
	spin.value = value
	spin.custom_minimum_size.x = 160
	return spin


func _text(parent: Node, text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label
