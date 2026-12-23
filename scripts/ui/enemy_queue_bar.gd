class_name EnemyQueueBar
extends VBoxContainer
## คิว 4 ช่องของศัตรู + แถว ★ แก้ทาง วางเหนือ SkillQueueBar ให้ตรงคอลัมน์
## (โครงแถวเหมือน SkillQueueBar: 4 ช่อง + ช่องว่าง + พื้นที่เท่า Passive 3 ช่องไว้ใส่คำอธิบาย)

const CHIP_HEIGHT := 42
const STAR_HEIGHT := 20

var _chips: Array[PanelContainer] = []
var _stars: Array[Label] = []
var _caption: Label
## ท่าที่ผู้เล่นมองเห็น ({} = ไม่รู้/ไม่มี)
var _seen: Array[Dictionary] = []
## คิวของศัตรูตัวอื่นที่ยังมีชีวิต {ลำดับที่ (เริ่ม 1): คิว}
var _others: Dictionary = {}
## ฮีโร่มีปราการเหล็ก (ใช้ในคำอธิบายช่องที่สุ่ม)
var bulwark: bool = false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 2)
	var slots := int(GameData.HERO.queue_slots)
	var passives := int(GameData.HERO.passive_slots)
	var side_width := passives * SkillQueueBar.SLOT_SIZE.x + (passives - 1) * SkillQueueBar.SEPARATION

	var chips := _row()
	for i in slots:
		_chips.append(ClashUi.chip(chips, Vector2(SkillQueueBar.SLOT_SIZE.x, CHIP_HEIGHT), 14))
	_gap(chips, SkillQueueBar.GAP)
	_caption = _text(chips, Vector2(side_width, CHIP_HEIGHT), 14)
	_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	var stars := _row()
	for i in slots:
		var star := _text(stars, Vector2(SkillQueueBar.SLOT_SIZE.x, STAR_HEIGHT), 14)
		star.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		star.add_theme_color_override("font_color", ClashUi.COUNTER_COLOR)
		_stars.append(star)
	_gap(stars, SkillQueueBar.GAP)
	_gap(stars, side_width)


## revealed ว่าง = เห็นทุกช่อง / current = ช่องจังหวะถัดไป (-1 = ไม่ไฮไลต์) / stunned = ช่อง current ถูกข้าม / others ดู _others
func update(hero_queue: Array[Dictionary], moves: Array[Dictionary], revealed: Array = [],
		current: int = -1, stunned: bool = false, others: Dictionary = {}) -> void:
	_seen.clear()
	_others = others
	for i in _chips.size():
		var move: Dictionary = moves[i] if i < moves.size() else {}
		var lit := i == current
		var skipped := lit and stunned
		var hidden: bool = not revealed.is_empty() and not revealed[i]
		_seen.append({} if hidden or skipped else move)
		if hidden:
			ClashUi.paint_chip(_chips[i], "?", ClashUi.UNKNOWN_COLOR, lit)
		elif skipped:
			ClashUi.paint_chip(_chips[i], Loc.t("UI_CHIP_STUNNED"), ClashUi.UNKNOWN_COLOR, lit)
		elif move.is_empty():
			ClashUi.paint_chip(_chips[i], "-", ClashUi.UNKNOWN_COLOR, lit)
		else:
			ClashUi.paint_chip(_chips[i], ClashUi.chip_text(move), ClashUi.INTENT_COLORS[move.intent], lit)
		ClashUi.set_tip(_chips[i], {} if hidden else move, _random_tip(i, hero_queue[i]))
		_chips[i].modulate.a = 0.55 if skipped else 1.0
		_star(i, hero_queue[i])


## ช่องที่สกิลนี้แก้ทางศัตรูได้อย่างน้อย 1 ตัว (เฉพาะท่าที่มองเห็น)
func counter_slots(entry: Dictionary) -> Array[int]:
	var out: Array[int] = []
	for i in _seen.size():
		if ClashSystem.slot_result(entry, _seen[i]) != "" or not _rivals(i, entry).is_empty():
			out.append(i)
	return out


## ระหว่างหยิบสกิลจากช่อง from: ชี้ช่องที่ควรวาง / from = -1 กลับเป็น ★ ปกติ
func show_targets(hero_queue: Array[Dictionary], from: int) -> void:
	var targets: Array[int] = []
	if from >= 0:
		targets = counter_slots(hero_queue[from])
	for i in _seen.size():
		if i in targets and i != from:
			_stars[i].text = Loc.t("UI_DROP_HERE")
		else:
			_star(i, hero_queue[i])


## ลำดับที่ของศัตรูตัวอื่นที่ช่องนี้แก้ทางได้
func _rivals(index: int, entry: Dictionary) -> Array:
	return _others.keys().filter(func(n: int) -> bool: return ClashSystem.slot_result(entry, _others[n][index]) != "")


## ★ + ผลของสกิล = แก้ทางตัวที่กำลังดูแน่นอน / ?★ = ตรงหลายตัว สุ่ม 1 ตัว / ★ ตัวที่ n = ไปแก้ทางตัวอื่น
func _star(index: int, entry: Dictionary) -> void:
	var rivals := _rivals(index, entry)
	var text := ""
	if ClashSystem.slot_result(entry, _seen[index]) != "":
		text = "★ %s" % GameData.skill(entry.id).win_short(entry.get("level", 1)) if rivals.is_empty() else "?★ %s" % Loc.t("UI_RANDOM_COUNTER")
	elif not rivals.is_empty():
		text = Loc.t("UI_STAR_OTHER", {"mark": "★" if rivals.size() == 1 else "?★", "n": "/".join(PackedStringArray(rivals.map(str)))})
	_stars[index].text = text


func _random_tip(index: int, entry: Dictionary) -> String:
	if _rivals(index, entry).is_empty() or ClashSystem.slot_result(entry, _seen[index]) == "":
		return ""
	return ClashUi.random_tip(entry, bulwark)


func set_caption(text: String) -> void:
	_caption.text = text


func chip(index: int) -> Control:
	return _chips[index]


func chip_text(index: int) -> String:
	return (_chips[index].get_child(0) as Label).text


func star_text(index: int) -> String:
	return _stars[index].text


func _row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", SkillQueueBar.SEPARATION)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	return row


func _gap(row: HBoxContainer, width: float) -> void:
	var gap := Control.new()
	gap.custom_minimum_size.x = width
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(gap)


func _text(row: HBoxContainer, size: Vector2, font_size: int) -> Label:
	var label := Label.new()
	label.custom_minimum_size = size
	label.clip_text = true
	label.add_theme_font_size_override("font_size", font_size)
	row.add_child(label)
	return label
