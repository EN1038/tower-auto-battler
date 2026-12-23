class_name UiKit
extends RefCounted
## ตัวช่วยสร้าง UI พื้นฐาน


## width > 0 = ตัดบรรทัดตามความกว้าง
static func label(parent: Node, text: String, font_size: int = 18, width: float = 0.0, centered: bool = false) -> Label:
	var out := Label.new()
	out.text = text
	out.add_theme_font_size_override("font_size", font_size)
	if width > 0.0:
		out.custom_minimum_size.x = width
		out.size.x = width
		out.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if centered:
		out.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(out)
	return out


## ไม่รับโฟกัส กัน Space/Enter กดปุ่มโดยไม่ตั้งใจ
static func button(parent: Node, text: String, on_press: Callable, min_size := Vector2(200, 44)) -> Button:
	var out := Button.new()
	out.text = text
	out.focus_mode = Control.FOCUS_NONE
	out.custom_minimum_size = min_size
	out.pressed.connect(on_press)
	parent.add_child(out)
	return out


static func panel(parent: Node, color: Color, border: Color = Color(0.35, 0.37, 0.45)) -> PanelContainer:
	var out := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = border
	style.set_border_width_all(2)
	style.set_content_margin_all(14)
	out.add_theme_stylebox_override("panel", style)
	parent.add_child(out)
	return out


static func column(parent: Node, separation: int = 8) -> VBoxContainer:
	var out := VBoxContainer.new()
	out.add_theme_constant_override("separation", separation)
	parent.add_child(out)
	return out


## ปุ่มสลับภาษา ภาษาปัจจุบันกดไม่ได้
static func language_row(parent: Node) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)
	for language: String in Loc.LANGUAGES:
		var pick := button(row, Loc.t("UI_LANG_" + language.to_upper()),
				func() -> void: row.get_node("/root/LocalizationManager").set_language(language), Vector2(140, 40))
		pick.disabled = language == Loc.language()
		pick.add_theme_color_override("font_disabled_color", ClashUi.CURRENT_COLOR)
	return row
