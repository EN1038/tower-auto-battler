class_name UiTheme
extends RefCounted
## ธีมกลาง: ใช้ฟอนต์ระบบที่รองรับภาษาไทย เครื่องที่ไม่มีใช้ Sarabun (OFL) ที่แนบมา

const FONT_NAMES := ["Leelawadee UI", "Tahoma", "Noto Sans Thai", "Thonburi", "Norasi"]


static func build() -> Theme:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(FONT_NAMES)
	font.fallbacks = [load("res://fonts/Sarabun-Regular.ttf")] as Array[Font]
	var theme := Theme.new()
	theme.default_font = font
	theme.default_font_size = 18
	return theme
