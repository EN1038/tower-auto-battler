class_name RunResult
extends RunScreen
## สรุปผลรอบ + Shard ที่ได้ + คัดลอกสรุป + ไปต่อ

signal again_requested
signal tree_requested
signal title_requested

const COPIED_SECONDS := 1.5

const GAIN_PARTS := ["floors", "reach_boss", "boss_win", "first_shop", "first_boss"]

## จาก MetaProgress.finish_run กำหนดก่อน setup
var gain: Dictionary = {}
var shards: int = 0

var _copy: Button


func _build() -> void:
	var run := manager.run
	var title := _title(Loc.t("UI_WIN" if manager.won else "UI_LOSE"), 90)
	title.add_theme_font_size_override("font_size", 48)
	var box := UiKit.column(_content, 6)
	box.position = Vector2(290, 158)
	box.size.x = 700
	var seconds := int(manager.clock.seconds)
	for line: String in [
		Loc.t("UI_RES_FLOOR", {"floor": run.floor, "last": GameData.RUN.last_floor}),
		Loc.t("UI_RES_BOSS", {"floor": GameData.RUN.last_floor, "name": GameData.boss(run.rolled_boss_id).display_name()}),
		Loc.t("UI_RES_INTEL", {"value": Loc.t("UI_YES_BOUGHT" if run.boss_intel_bought else "UI_NOT_BOUGHT")}),
		Loc.t("UI_RES_SLOTS", {"open": run.boss_slots_revealed.count(true),
				"total": run.boss_slots_revealed.size(), "cut": run.sabotage_count()}),
		Loc.t("UI_RES_CLASH", {"total": RunSummary.clash_total(run), "shatter": run.clash_wins.shatter,
				"deflect": run.clash_wins.deflect, "interrupt": run.clash_wins.interrupt}),
		Loc.t("UI_RES_GOLD", {"n": run.gold}),
		Loc.t("UI_RES_TIME", {"m": floori(seconds / 60.0), "s": seconds % 60}),
	]:
		UiKit.label(box, line, 20, 700, true)
	_show_gain(box)
	_copy = _button("UI_COPY_SUMMARY", _on_copy, Vector2(308, 548))
	_button("UI_PLAY_AGAIN", func() -> void: again_requested.emit(), Vector2(652, 548))
	_button("UI_META_TREE", func() -> void: tree_requested.emit(), Vector2(308, 616))
	_button("DEMO_BACK_TITLE", func() -> void: title_requested.emit(), Vector2(652, 616))


func _button(key: String, on_press: Callable, at: Vector2) -> Button:
	var button := UiKit.button(_content, Loc.t(key), on_press, Vector2(320, 56))
	button.position = at
	return button


func _show_gain(box: Node) -> void:
	if gain.is_empty():
		return
	UiKit.label(box, Loc.t("UI_GAIN_TOTAL", {"n": gain.total, "have": shards}), 24, 700, true).add_theme_color_override("font_color", MenuScreen.GOLD)
	var parts := PackedStringArray()
	for part: String in GAIN_PARTS:
		if gain[part] > 0:
			parts.append(Loc.t("UI_GAIN_" + part.to_upper(), {"n": gain[part]}))
	UiKit.label(box, " + ".join(parts), 16, 700, true).add_theme_color_override("font_color", MenuScreen.DIM)
	if gain.rogue_unlocked:
		UiKit.label(box, Loc.t("UI_ROGUE_UNLOCKED"), 20, 700, true).add_theme_color_override("font_color", MenuScreen.GREEN)


func _on_copy() -> void:
	var text := RunSummary.text(manager)
	# headless ไม่มีคลิปบอร์ด
	if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		DisplayServer.clipboard_set(text)
	_copy.text = Loc.t("UI_COPIED")
	var tween := _copy.create_tween()
	tween.tween_interval(COPIED_SECONDS)
	tween.tween_callback(_copy.set_text.bind(Loc.t("UI_COPY_SUMMARY")))

