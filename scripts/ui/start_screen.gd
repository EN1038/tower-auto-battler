class_name StartScreen
extends MenuScreen
## หน้าชื่อเกม

signal run_requested
signal tree_requested
signal settings_requested
signal test_requested

const BUTTON := Vector2(400, 52)


func _build() -> void:
	_text(Loc.t("UI_GAME_TITLE"), Vector2(0, 110), 44, 1280)
	_text("%s · %s" % [Loc.t("UI_DEMO_TAG"), GameData.VERSION], Vector2(0, 172), 18, 1280, DIM)
	var box := UiKit.column(self, 12)
	box.position = Vector2(440, 226)
	UiKit.button(box, Loc.t("UI_PLAY"), func() -> void: run_requested.emit(), BUTTON)
	UiKit.button(box, "%s (%d)" % [Loc.t("UI_META_TREE"), meta.shards], func() -> void: tree_requested.emit(), BUTTON)
	UiKit.button(box, Loc.t("UI_SETTINGS"), func() -> void: settings_requested.emit(), BUTTON)
	# ไฟล์ .exe ที่ส่งให้คนนอกไม่แสดงโหมดทดสอบ
	if OS.is_debug_build():
		UiKit.button(box, Loc.t("UI_TEST_MODE"), func() -> void: test_requested.emit(), BUTTON)
	UiKit.button(box, Loc.t("UI_QUIT"), func() -> void: get_tree().quit(), BUTTON)
	UiKit.language_row(box)
