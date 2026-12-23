class_name RunScreen
extends Control
## ฐานของหน้าจอในรอบ: แถบบน + เนื้อหาที่สร้างใหม่ได้

var manager: RunManager

var _giving_up := false
var _top_bar: RunTopBar
var _content: Control
var _strip: BossStrip


## เรียกหลัง add_child
func setup(run_manager: RunManager) -> void:
	manager = run_manager
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_top_bar = RunTopBar.new()
	add_child(_top_bar)
	rebuild()


func rebuild() -> void:
	if _content:
		_content.hide()
		_content.queue_free()
	_content = Control.new()
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_content)
	_content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var run := manager.run
	_top_bar.show_values(run.floor, run.gold, run.hero_hp, run.hero_max_hp)
	_build()
	_update_strip()
	if manager.state != RunManager.State.RUN_RESULT:
		_give_up_button()


## แถบคิวบอสอยู่เหนือ _content เสมอ หน้าต่างซ้อนจะไม่บัง
func _update_strip() -> void:
	if _strip:
		_strip.hide()
		_strip.queue_free()
	var ended := manager.state == RunManager.State.RUN_RESULT
	var fresh: Array[int] = []
	if manager.state == RunManager.State.REWARD:
		fresh = manager.scouted_slots
	_strip = BossStrip.create(self, manager.run, ended, false, fresh)


## ยอมแพ้ต้องกดซ้ำ ได้ Shard ตามชั้นที่ผ่าน
func _give_up_button() -> void:
	var button := UiKit.button(_content, Loc.t("UI_GIVE_UP_CONFIRM" if _giving_up else "UI_GIVE_UP"), _on_give_up, Vector2(150, 34))
	button.name = "give_up"
	button.position = Vector2(1112, 5)
	button.add_theme_font_size_override("font_size", 15)


func _on_give_up() -> void:
	if _giving_up:
		manager.abandon()
		return
	_giving_up = true
	var button: Button = _content.get_node("give_up")
	button.text = Loc.t("UI_GIVE_UP_CONFIRM")
	button.add_theme_color_override("font_color", Color(1.0, 0.5, 0.45))


## ให้คลาสลูกสร้างเนื้อหาใน _content
func _build() -> void:
	pass


func _title(text: String, y: float) -> Label:
	var label := UiKit.label(_content, text, 28, 1280, true)
	label.position = Vector2(0, y)
	return label
