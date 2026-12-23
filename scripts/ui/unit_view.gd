class_name UnitView
extends VBoxContainer
## กล่องยูนิตหนึ่งตัว: สถานะ ชื่อ กล่องสี (ป้ายคู่ปะทะ) แถบ HP และโล่

const WIDTH := 200
const HERO_COLOR := Color(0.25, 0.5, 0.85)
const ENEMY_COLOR := Color(0.65, 0.3, 0.3)
const HP_COLOR := Color(0.25, 0.65, 0.3)
const SHIELD_COLOR := Color(0.35, 0.6, 0.85)

var unit: CombatUnit

var _status: Label
var _box: ColorRect
var _hp_bar: ProgressBar
var _hp_text: Label
var _shield_bar: ProgressBar
var _shield_text: Label
var _front_tag: Label


func setup(target: CombatUnit) -> void:
	unit = target
	custom_minimum_size.x = WIDTH
	size.x = WIDTH
	add_theme_constant_override("separation", 4)

	_status = _label(13)
	_status.custom_minimum_size.y = 96
	_status.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_label(18).text = unit.display_name()

	_box = ColorRect.new()
	_box.color = HERO_COLOR if unit.is_hero else ENEMY_COLOR
	_box.custom_minimum_size = Vector2(110, 80)
	_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	add_child(_box)

	_front_tag = Label.new()
	_front_tag.text = Loc.t("CLASH_OPPONENT")
	_front_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_front_tag.add_theme_font_size_override("font_size", 16)
	_front_tag.add_theme_color_override("font_color", ClashUi.CURRENT_COLOR)
	_front_tag.add_theme_color_override("font_outline_color", Color.BLACK)
	_front_tag.add_theme_constant_override("outline_size", 6)
	_front_tag.visible = false
	_box.add_child(_front_tag)
	_front_tag.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)

	_hp_bar = _bar(HP_COLOR, 26)
	_hp_text = _overlay(_hp_bar, 15)
	_shield_bar = _bar(SHIELD_COLOR, 22)
	_shield_text = _overlay(_shield_bar, 13)
	refresh()


func refresh() -> void:
	_hp_bar.max_value = unit.max_hp
	_hp_bar.value = unit.hp
	_hp_text.text = "HP %d / %d" % [unit.hp, unit.max_hp]
	_shield_bar.max_value = floori(unit.max_hp * float(GameData.COMBAT.shield_cap_ratio))
	_shield_bar.value = unit.shield
	_shield_text.text = Loc.t("UI_SHIELD_VALUE", {"n": unit.shield})
	_status.text = "\n".join(_status_lines())
	modulate = Color.WHITE if unit.is_alive() else Color(1, 1, 1, 0.3)


func set_front(front: bool) -> void:
	_front_tag.visible = front


func is_front() -> bool:
	return _front_tag.visible


func status_text() -> String:
	return _status.text


## จุดกลางกล่อง สำหรับตัวเลขลอย
func box_center() -> Vector2:
	return _box.global_position + _box.size / 2.0


func _status_lines() -> PackedStringArray:
	var lines := PackedStringArray()
	if not unit.is_alive():
		lines.append(Loc.t("UI_DEAD"))
		return lines
	if unit.signature.has("threads_need"):
		lines.append(Loc.t("UI_ST_THREADS", {"n": unit.threads, "need": unit.signature.threads_need}))
	if unit.stunned:
		lines.append(Loc.t("UI_ST_STUNNED"))
	if unit.hardened:
		lines.append(Loc.t("UI_ST_HARDENED", {"n": unit.signature.harden_def}))
	if unit.curse_pct > 0:
		lines.append(Loc.t("UI_ST_CURSE", {"n": unit.curse_pct}))
	if unit.poison > 0:
		lines.append(_timed("UI_ST_POISON", unit.poison, unit.poison_decay_in))
	if unit.is_weakened():
		lines.append(Loc.t("UI_ST_WEAKENED", {"n": GameData.CLASH.weaken_pct}))
	if unit.thorns > 0:
		lines.append(_timed("UI_ST_THORNS", unit.thorns, unit.thorns_ticks))
	if unit.armor_break > 0:
		lines.append(_timed("UI_ST_BROKEN", unit.armor_break, unit.armor_break_ticks))
	if unit.mark_pct > 0:
		lines.append(_timed("UI_ST_MARK", unit.mark_pct, unit.mark_ticks))
	return lines


func _timed(key: String, value: int, ticks: int) -> String:
	return Loc.t(key, {"n": value, "t": "%.1f" % _seconds(ticks)})


func _seconds(ticks: int) -> float:
	return ticks * CombatEngine.STEP


func _label(font_size: int) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	add_child(label)
	return label


func _bar(color: Color, height: int) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size.y = height
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.12, 0.12, 0.14)
	bar.add_theme_stylebox_override("fill", fill)
	bar.add_theme_stylebox_override("background", back)
	add_child(bar)
	return bar


func _overlay(bar: ProgressBar, font_size: int) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_constant_override("outline_size", 4)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	bar.add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return label
