class_name SkillQueueBar
extends HBoxContainer
## ช่องคิว 4 ช่อง + Passive 3 ช่อง
## interactive = true: คลิก 2 ช่องหรือลากวางเพื่อสลับ (ในไฟต์ปิดไว้)

signal slot_clicked(index: int)
signal swap_requested(a: int, b: int)
signal slot_hovered(description: String)
## ช่องที่กำลังหยิบ (คลิกเลือกหรือลาก) -1 = วางแล้ว
signal picked_changed(index: int)

const SLOT_SIZE := Vector2(156, 76)
## ระยะห่างช่อง / ช่องว่างก่อน Passive (EnemyQueueBar ใช้ค่าเดียวกันเพื่อให้ตรงคอลัมน์)
const SEPARATION := 8
const GAP := 16
const QUEUE_COLOR := Color(0.18, 0.2, 0.25)
const PASSIVE_COLOR := Color(0.2, 0.17, 0.26)
## ช่องที่สกิลที่หยิบอยู่จะแก้ทางได้
const TARGET := Color(0.45, 0.95, 0.5)
const HIGHLIGHT := Color(1.0, 0.85, 0.3)
const FLASH_SECONDS := 0.4

var interactive: bool = false
## ช่องที่คลิกเลือกไว้รอสลับ
var selected: int = -1

var _pressed: int = -1
var _queue: Array[Dictionary] = []
var _queue_slots: Array[PanelContainer] = []
var _passive_slots: Array[PanelContainer] = []
var _passive_ids: Array[String] = []


func refresh(queue: Array[Dictionary], passives: Array[Dictionary]) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_queue_slots.clear()
	_passive_slots.clear()
	_passive_ids.clear()
	_queue = queue.duplicate(true)
	selected = -1
	add_theme_constant_override("separation", SEPARATION)
	alignment = BoxContainer.ALIGNMENT_CENTER

	for i in queue.size():
		var slot := _slot(_caption(i), _title(queue[i], GameData.BASIC_ATTACK_ID), _color(i))
		slot.gui_input.connect(_on_slot_input.bind(i))
		slot.mouse_entered.connect(_on_queue_hover.bind(i))
		slot.set_drag_forwarding(_drag_data.bind(i), _can_drop.bind(i), _drop.bind(i))
		if interactive:
			slot.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_queue_slots.append(slot)
	var gap := Control.new()
	gap.custom_minimum_size.x = GAP
	add_child(gap)
	for entry in passives:
		var slot := _slot(Loc.t("UI_PASSIVE"), _title(entry, ""), PASSIVE_COLOR)
		slot.mouse_entered.connect(_on_passive_hover.bind(entry.duplicate()))
		_passive_slots.append(slot)
		_passive_ids.append(entry.get("id", ""))


## เปลี่ยนข้อความช่องคิวโดยไม่สร้างโหนดใหม่ (เรียกระหว่างรับ input ได้)
func update_queue(queue: Array[Dictionary]) -> void:
	_queue = queue.duplicate(true)
	for i in _queue_slots.size():
		var label: Label = _queue_slots[i].get_child(0)
		label.text = "%s\n%s" % [_caption(i), _title(_queue[i], GameData.BASIC_ATTACK_ID)]
		var style: StyleBoxFlat = _queue_slots[i].get_theme_stylebox("panel")
		style.bg_color = _color(i)
		style.border_color = _color(i)


func queue_slot(index: int) -> Control:
	return _queue_slots[index]


func describe_queue(index: int) -> String:
	var entry := _queue[index]
	var id: String = entry.get("id", GameData.BASIC_ATTACK_ID)
	var skill := GameData.skill(id)
	var level: int = entry.get("level", 1)
	var role := ClashUi.role_tag(skill.clash_role)
	if ClashUi.beats(skill) != "" and not skill.win.is_empty():
		role = Loc.t("UI_VS_EFFECT", {"intent": ClashUi.beats(skill), "effect": skill.win_description(level)})
	return Loc.t("UI_DESC_EMPTY" if entry.is_empty() else "UI_DESC_SLOT",
			{"name": skill.display_name(), "desc": skill.description(level), "role": role})


func slot_text(index: int) -> String:
	return (_queue_slots[index].get_child(0) as Label).text


## กรอบเหลืองที่ช่องซึ่งกำลังจะร่าย
func set_highlight(index: int) -> void:
	for i in _queue_slots.size():
		_set_border(_queue_slots[i], i == index)


## กรอบเขียวที่ช่องเป้าหมาย (ไม่ทับช่องที่เลือกอยู่)
func set_targets(slots: Array[int]) -> void:
	for i in slots:
		if i != selected:
			(_queue_slots[i].get_theme_stylebox("panel") as StyleBoxFlat).border_color = TARGET


func slot_color(index: int) -> Color:
	return (_queue_slots[index].get_theme_stylebox("panel") as StyleBoxFlat).bg_color


func slot_border(index: int) -> Color:
	return (_queue_slots[index].get_theme_stylebox("panel") as StyleBoxFlat).border_color


func flash_passive(id: String) -> void:
	var i := _passive_ids.find(id)
	if i < 0:
		return
	var slot := _passive_slots[i]
	slot.modulate = HIGHLIGHT
	slot.create_tween().tween_property(slot, "modulate", Color.WHITE, FLASH_SECONDS)


## "ช่อง 1 [ทุบ]" ช่องว่างใช้บทบาทของฟันพื้นฐาน
func _caption(index: int) -> String:
	var id: String = _queue[index].get("id", GameData.BASIC_ATTACK_ID)
	return Loc.t("UI_SLOT_CAPTION", {"n": index + 1, "role": ClashUi.role_tag(GameData.skill(id).clash_role)})


func _color(index: int) -> Color:
	return ClashUi.role_color(GameData.skill(_queue[index].get("id", GameData.BASIC_ATTACK_ID)).clash_role, QUEUE_COLOR)


func _title(entry: Dictionary, empty_id: String) -> String:
	if entry.is_empty():
		return Loc.t("UI_EMPTY") if empty_id == "" else GameData.skill(empty_id).display_name()
	return "%s Lv.%d" % [GameData.skill(entry.id).display_name(), entry.level]


func _slot(caption: String, title: String, color: Color) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = SLOT_SIZE
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_border_width_all(3)
	style.border_color = color
	style.set_content_margin_all(4)
	panel.add_theme_stylebox_override("panel", style)
	var label := Label.new()
	label.text = "%s\n%s" % [caption, title]
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 15)
	panel.add_child(label)
	add_child(panel)
	return panel


func _set_border(panel: PanelContainer, lit: bool) -> void:
	var style: StyleBoxFlat = panel.get_theme_stylebox("panel")
	style.border_color = HIGHLIGHT if lit else style.bg_color


func _on_slot_input(event: InputEvent, index: int) -> void:
	var click := event as InputEventMouseButton
	if click == null or click.button_index != MOUSE_BUTTON_LEFT:
		return
	if click.pressed:
		_pressed = index
		slot_clicked.emit(index)
		return
	# นับเป็นคลิกเมื่อปล่อยบนช่องเดิมและไม่ได้ลาก
	var released_inside := Rect2(Vector2.ZERO, _queue_slots[index].size).has_point(click.position)
	if interactive and _pressed == index and released_inside and not get_viewport().gui_is_dragging():
		_click(index)
	_pressed = -1


func _click(index: int) -> void:
	if selected < 0:
		_select(index)
		return
	var first := selected
	_select(-1)
	if first != index:
		swap_requested.emit(first, index)


func _select(index: int) -> void:
	selected = index
	set_highlight(index)
	picked_changed.emit(index)


func _drag_data(_at: Vector2, index: int) -> Variant:
	if not interactive:
		return null
	_select(-1)
	_pressed = -1
	var preview := Label.new()
	preview.text = _title(_queue[index], GameData.BASIC_ATTACK_ID)
	_queue_slots[index].set_drag_preview(preview)
	picked_changed.emit(index)
	return {"queue_slot": index}


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END and interactive:
		_select(-1)


func _can_drop(_at: Vector2, data: Variant, _index: int) -> bool:
	return interactive and data is Dictionary and data.has("queue_slot")


func _drop(_at: Vector2, data: Variant, index: int) -> void:
	if data.queue_slot != index:
		swap_requested.emit(data.queue_slot, index)


func _on_queue_hover(index: int) -> void:
	slot_hovered.emit(describe_queue(index))


func _on_passive_hover(entry: Dictionary) -> void:
	if entry.is_empty():
		slot_hovered.emit(Loc.t("UI_PASSIVE_EMPTY"))
		return
	var skill := GameData.skill(entry.id)
	slot_hovered.emit(Loc.t("UI_NAME_DESC", {"name": skill.display_name(), "desc": skill.description(entry.level)}))
