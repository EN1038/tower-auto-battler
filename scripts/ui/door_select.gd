class_name DoorSelect
extends RunScreen
## เลือก 1 ใน 2 ประตู + จัดลำดับคิว + Clash Preview กับคิวศัตรู

const DOOR_COLORS := {"normal": Color(0.14, 0.17, 0.22), "hard": Color(0.24, 0.14, 0.14)}
const PANEL_WIDTH := 596
const PANEL_HEIGHT := 420
const ROW_COLOR := Color(0, 0, 0, 0.25)
const CHIP_SIZE := Vector2(135, 22)

var queue_editor: QueueEditor

## ประตู -> [ศัตรูเรียงหน้าไปหลัง] / [กล่องของแต่ละตัว] / ป้ายจำนวนช่องที่แก้ทาง
var _enemies: Dictionary = {}
var _rows: Dictionary = {}
## ประตู -> [ช่องคิวของแต่ละตัว]
var _row_chips: Dictionary = {}
var _match_labels: Dictionary = {}
## ศัตรูที่กำลังดูคิวในพรีวิว
var _view_door: String
var _view_index: int


func _build() -> void:
	_enemies.clear()
	_rows.clear()
	_row_chips.clear()
	_match_labels.clear()
	_view_door = "normal"
	_view_index = 0
	_title(Loc.t("UI_CHOOSE_DOOR", {"floor": manager.run.floor}), 40)
	var options := DoorSystem.options(manager.run.floor)
	for i in options.size():
		_door_panel(options[i], Vector2(32 + i * (PANEL_WIDTH + 24), 82))
	queue_editor = QueueEditor.new()
	_content.add_child(queue_editor)
	queue_editor.setup(manager, true, true)
	queue_editor.queue_changed.connect(_update_preview)
	queue_editor.preview.bulwark = _has_bulwark()
	_update_preview()


## ข้อความในช่องคิวแบบย่อของศัตรู (มี ★ / ?★ นำหน้าถ้าถูกแก้ทาง)
func row_chip(door: String, index: int, slot: int) -> PanelContainer:
	return _row_chips[door][index][slot]


func enemy_row(door: String, index: int) -> Control:
	return _rows[door][index]


func _door_panel(option: Dictionary, pos: Vector2) -> void:
	var door: String = option.door
	var panel := UiKit.panel(_content, DOOR_COLORS[door])
	panel.position = pos
	panel.size = Vector2(PANEL_WIDTH, PANEL_HEIGHT)
	panel.custom_minimum_size = panel.size
	var box := UiKit.column(panel, 5)
	var width := PANEL_WIDTH - 32
	UiKit.label(box, option.title, 22, width, true)

	var enemies := GameData.floor_enemies(manager.run.floor, door)
	_enemies[door] = enemies
	_rows[door] = []
	_row_chips[door] = []
	for i in enemies.size():
		_rows[door].append(_enemy_row(box, door, i, enemies[i]))

	var matches := UiKit.label(box, "", 15, width, true)
	matches.add_theme_color_override("font_color", ClashUi.COUNTER_COLOR)
	_match_labels[door] = matches
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(spacer)
	var gold := UiKit.label(box, Loc.t("UI_GOLD_ON_WIN", {"n": option.gold}), 19, width, true)
	gold.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
	UiKit.label(box, option.draft, 15, width, true)
	UiKit.button(box, Loc.t("UI_ENTER_DOOR", {"door": option.title}), _on_choose.bind(door), Vector2(width, 42))


## แถวศัตรู 1 ตัว (คลิกเพื่อดูคิวในพรีวิว): ชื่อ ค่าพลัง และคิว 4 ช่องแบบย่อ
func _enemy_row(parent: Node, door: String, index: int, e: EnemyData) -> PanelContainer:
	var row := UiKit.panel(parent, ROW_COLOR)
	var style: StyleBoxFlat = row.get_theme_stylebox("panel")
	style.set_content_margin_all(4)
	row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	row.tooltip_text = e.signature_text()
	row.gui_input.connect(_on_row_input.bind(door, index))
	var box := UiKit.column(row, 2)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(head)
	if index == 0:
		var tag := UiKit.label(head, Loc.t("UI_TAG_OPPONENT"), 15)
		tag.add_theme_color_override("font_color", ClashUi.CURRENT_COLOR)
	UiKit.label(head, e.display_name(), 16)
	var key := "UI_ENEMY_STATS_SHIELD" if e.starting_shield > 0 else "UI_ENEMY_STATS"
	var stats := UiKit.label(head, Loc.t(key, {"hp": e.hp, "atk": e.atk, "def": e.def, "shield": e.starting_shield}), 14)
	stats.add_theme_color_override("font_color", Color(0.75, 0.75, 0.8))

	var strip := HBoxContainer.new()
	strip.add_theme_constant_override("separation", 4)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(strip)
	_row_chips[door].append(e.queue.map(func(_move: Dictionary) -> PanelContainer: return ClashUi.chip(strip, CHIP_SIZE, 13)))
	return row


func _has_bulwark() -> bool:
	return GameData.hero(manager.run.hero_id).has("bulwark_pct")


## ใส่ ★ ที่ช่องของศัตรูตัวที่จะโดนแก้ทาง หรือ ?★ ทุกตัวที่อาจโดนสุ่ม คืนจำนวนช่องที่แก้ทางได้
func _mark_rows(door: String) -> int:
	var count := 0
	for slot in manager.run.queue.size():
		var entry := manager.run.queue[slot]
		var found := ClashSystem.matching(entry, _enemies[door].map(func(e: EnemyData) -> Dictionary: return e.queue[slot]))
		count += int(not found.is_empty())
		for i in _enemies[door].size():
			var move: Dictionary = _enemies[door][i].queue[slot]
			var chip := row_chip(door, i, slot)
			var random: bool = i in found and found.size() > 1
			var mark := "" if i not in found else ("?★ " if random else "★ ")
			ClashUi.paint_chip(chip, mark + ClashUi.chip_line(move), ClashUi.INTENT_COLORS[move.intent])
			if i in found:
				(chip.get_theme_stylebox("panel") as StyleBoxFlat).border_color = ClashUi.COUNTER_COLOR
			ClashUi.set_tip(chip, move, ClashUi.random_tip(entry, _has_bulwark()) if random else "")
	return count


func _update_preview() -> void:
	for door: String in _enemies:
		_match_labels[door].text = Loc.t("UI_MATCHES", {"n": _mark_rows(door)})
		for i in _rows[door].size():
			var style: StyleBoxFlat = _rows[door][i].get_theme_stylebox("panel")
			var picked: bool = door == _view_door and i == _view_index
			style.border_color = ClashUi.CURRENT_COLOR if picked else ROW_COLOR

	var enemy: EnemyData = _enemies[_view_door][_view_index]
	var others := {}
	for i in _enemies[_view_door].size():
		if i != _view_index:
			others[i + 1] = _enemies[_view_door][i].queue
	queue_editor.preview.update(manager.run.queue, enemy.queue, [], -1, false, others)
	var note := Loc.t("UI_OPPONENT_FRONT" if _view_index == 0 else "UI_OPPONENT_LATER")
	queue_editor.preview.set_caption(Loc.t("UI_PREVIEW_CAPTION", {
			"name": enemy.display_name(), "door": DoorSystem.door_name(_view_door), "n": _view_index + 1, "note": note}))


func _on_row_input(event: InputEvent, door: String, index: int) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
		return
	_view_door = door
	_view_index = index
	_update_preview()


func _on_choose(door: String) -> void:
	manager.choose_door(door)
