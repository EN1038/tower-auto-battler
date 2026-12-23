class_name MenuScreen
extends Control
## ฐานของหน้านอกรอบ (เลือกฮีโร่ ต้นไม้ ตั้งค่า จบ Demo): วาดใหม่ได้เมื่อเปลี่ยนภาษาหรือซื้อของ

signal back_requested

const GOLD := Color(1.0, 0.85, 0.35)
const GREEN := Color(0.55, 0.9, 0.6)
const DIM := Color(0.62, 0.62, 0.68)

var meta: MetaProgress


## เรียกหลัง add_child
func setup(progress: MetaProgress) -> void:
	meta = progress
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rebuild()


func rebuild() -> void:
	for child: Control in get_children():
		# คืนชื่อให้โหนดใหม่ใช้ได้ทันที
		child.name = "_old"
		child.hide()
		child.queue_free()
	_build()


## ให้คลาสลูกสร้างเนื้อหา
func _build() -> void:
	pass


func _text(text: String, at: Vector2, font_size: int, width: float, color := Color.WHITE) -> Label:
	var label := UiKit.label(self, text, font_size, width, true)
	label.position = at
	label.add_theme_color_override("font_color", color)
	return label


## หรี่เนื้อหาการ์ดที่ยังล็อก แต่ปุ่มที่บอกเงื่อนไขยังอ่านชัด
func _lock(box: Node, button: Button) -> void:
	for child: Node in box.get_children():
		if child is CanvasItem and child != button:
			child.modulate = Color(0.5, 0.5, 0.5)
	button.add_theme_color_override("font_disabled_color", Color(0.95, 0.75, 0.5))


func _back_button(key: String = "UI_BACK") -> void:
	UiKit.button(self, Loc.t(key), func() -> void: back_requested.emit(), Vector2(200, 48)).position = Vector2(540, 652)
