class_name ReplaceDialog
extends RefCounted
## หน้าต่างเลือกช่องที่จะแทนที่ (ใช้ร่วมหน้ารางวัลและร้าน)

const WIDTH := 868


## on_replace รับหมายเลขช่อง / extra = ปุ่มเสริมก่อนปุ่มกลับ (เว้นว่าง = ไม่มี)
static func open(parent: Control, run: RunState, offer: Dictionary, on_replace: Callable,
		on_back: Callable, extra_text: String = "", on_extra: Callable = Callable()) -> Control:
	var skill := GameData.skill(offer.id)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.85)
	parent.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := UiKit.panel(shade, Color(0.1, 0.1, 0.13), Color(0.9, 0.8, 0.4))
	panel.position = Vector2(190, 48)
	panel.custom_minimum_size = Vector2(900, 0)
	var box := UiKit.column(panel, 8)
	var full := "UI_FULL_QUEUE" if skill.type == SkillData.Type.ACTIVE else "UI_FULL_PASSIVE"
	UiKit.label(box, Loc.t(full), 24, WIDTH, true)
	UiKit.label(box, Loc.t("UI_NEW_SKILL", {"name": skill.display_name(), "level": offer.level, "effects": _effects(skill, offer.level)}), 17, WIDTH, true)
	var slots := DraftSystem.slots_for(run, offer.id)
	for i in slots.size():
		var old := GameData.skill(slots[i].id)
		var text := Loc.t("UI_REPLACE_SLOT", {
				"n": i + 1, "name": old.display_name(), "level": slots[i].level, "effects": _effects(old, slots[i].level)})
		var button := UiKit.button(box, text, on_replace.bind(i), Vector2(WIDTH, 84))
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.add_theme_font_size_override("font_size", 16)
	if extra_text != "":
		UiKit.button(box, extra_text, on_extra, Vector2(WIDTH, 44))
	UiKit.button(box, Loc.t("UI_BACK"), on_back, Vector2(WIDTH, 40))
	return shade


static func _effects(skill: SkillData, level: int) -> String:
	var win := ClashUi.win_text(skill, level)
	return skill.description(level) + ("" if win == "" else "\n" + win)
