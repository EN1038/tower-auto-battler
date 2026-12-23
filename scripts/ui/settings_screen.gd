class_name SettingsScreen
extends MenuScreen
## ตั้งค่า: ภาษา และล้างความคืบหน้า (กดยืนยันอีกครั้ง)

var _confirming := false


func _build() -> void:
	_text(Loc.t("UI_SETTINGS"), Vector2(0, 110), 34, 1280)
	_text(Loc.t("UI_LANGUAGE"), Vector2(0, 210), 20, 1280)
	UiKit.language_row(self).position = Vector2(494, 246)
	var reset := UiKit.button(self, Loc.t("UI_RESET_CONFIRM" if _confirming else "UI_RESET_PROGRESS"), _on_reset, Vector2(400, 52))
	reset.name = "reset"
	reset.position = Vector2(440, 380)
	if _confirming:
		reset.add_theme_color_override("font_color", Color(1.0, 0.5, 0.45))
	_back_button()


func _on_reset() -> void:
	if _confirming:
		meta.reset()
	_confirming = not _confirming
	rebuild()
