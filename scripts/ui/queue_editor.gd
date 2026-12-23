class_name QueueEditor
extends VBoxContainer
## กติกาแก้ทาง/คำแนะนำ + แถบคิว + บรรทัดอธิบายสกิลเมื่อชี้เมาส์

signal queue_changed

var bar: SkillQueueBar
## คิวศัตรูเหนือคิวฮีโร่ (null = หน้าที่ไม่มีพรีวิว)
var preview: EnemyQueueBar
var info: Label

var _manager: RunManager


func setup(run_manager: RunManager, editable: bool, with_preview: bool = false) -> void:
	_manager = run_manager
	position = Vector2(16, 510)
	size = Vector2(1248, 200)
	add_theme_constant_override("separation", 6)
	var hint := Loc.t("UI_HINT_EDIT" if editable else "UI_HINT_VIEW")
	if with_preview:
		ClashUi.legend(self)
		preview = EnemyQueueBar.new()
		add_child(preview)
	else:
		UiKit.label(self, hint, 16, 1248, true)
	bar = SkillQueueBar.new()
	bar.interactive = editable
	add_child(bar)
	bar.refresh(_manager.run.queue, _manager.run.passives)
	bar.swap_requested.connect(_on_swap)
	bar.slot_hovered.connect(_on_hover)
	info = UiKit.label(self, hint if with_preview else "", 17, 1248, true)
	if with_preview:
		bar.picked_changed.connect(_on_picked)


func _on_swap(a: int, b: int) -> void:
	if _manager.swap_queue(a, b):
		bar.update_queue(_manager.run.queue)
		_on_hover(bar.describe_queue(b))
		queue_changed.emit()


## ชี้ช่องให้เฉพาะชั้นแรก ๆ เพื่อสอน หลังจากนั้นผู้เล่นดูเอง
func _on_picked(index: int) -> void:
	if _manager.run.floor > int(GameData.CLASH.hint_last_floor):
		return
	preview.show_targets(_manager.run.queue, index)
	if index < 0:
		return
	var entry := _manager.run.queue[index]
	var targets := preview.counter_slots(entry)
	bar.set_targets(targets)
	if targets.is_empty():
		var id: String = entry.get("id", GameData.BASIC_ATTACK_ID)
		_on_hover(Loc.t("UI_NO_TARGET", {
				"role": ClashUi.role_tag(GameData.skill(id).clash_role), "name": GameData.skill(id).display_name()}))


## ข้อความยาวใช้ตัวเล็กลง ไม่ให้ตกขอบล่าง
func _on_hover(text: String) -> void:
	var width := info.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	info.add_theme_font_size_override("font_size", 17 if width <= 1240.0 else 14)
	info.text = text
