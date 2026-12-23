class_name RunTopBar
extends Label
## แถบบน: ชั้น ทอง HP (ใช้ร่วมทุกหน้าของรอบ)


func _init() -> void:
	position = Vector2(16, 11)
	add_theme_font_size_override("font_size", 18)


func show_values(floor_no: int, gold: int, hp: int, max_hp: int) -> void:
	text = Loc.t("UI_TOP_BAR", {"floor": floor_no, "gold": gold, "hp": hp, "max": max_hp})
