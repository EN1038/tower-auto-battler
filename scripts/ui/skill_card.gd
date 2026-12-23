class_name SkillCard
extends RefCounted
## การ์ดสกิล (ใช้ร่วมหน้ารางวัลและร้าน)

const ARCHETYPE_COLORS := {
	SkillData.Archetype.POISON: Color(0.13, 0.22, 0.14), SkillData.Archetype.SHIELD: Color(0.13, 0.19, 0.27),
	SkillData.Archetype.BURST: Color(0.26, 0.17, 0.12),
}


## คืนคอลัมน์ในการ์ด ให้ผู้เรียกเติมปุ่มต่อ (ตัวการ์ดคือ parent ของคอลัมน์)
static func create(parent: Node, run: RunState, offer: Dictionary, size: Vector2, desc_size: int = 18,
		got_level: int = 0) -> VBoxContainer:
	var skill := GameData.skill(offer.id)
	var panel := UiKit.panel(parent, ARCHETYPE_COLORS[skill.archetype])
	panel.custom_minimum_size = size
	var box := UiKit.column(panel, 4)
	var width := size.x - 32
	UiKit.label(box, skill.display_name(), 26, width, true)
	var kind := "%s · %s" % [Loc.t("UI_TYPE_" + SkillData.Type.keys()[skill.type]), _archetype_name(skill.archetype)]
	if skill.rarity == SkillData.Rarity.RARE:
		kind += " · " + Loc.t("RARITY_RARE")
	UiKit.label(box, kind, 15, width, true)
	var owned := DraftSystem.owned_level(run, offer.id)
	var level := DraftSystem.resulting_level(run, offer)
	var level_text := Loc.t("UI_LEVEL_UP", {"from": owned, "to": level}) if owned > 0 else Loc.t("UI_LEVEL_NEW", {"n": level})
	if got_level > 0:
		level = got_level
		level_text = Loc.t("UI_LEVEL_GOT", {"n": level})
	var level_label := UiKit.label(box, level_text, 20, width, true)
	level_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
	var desc := UiKit.label(box, skill.description(level), desc_size, width, true)
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desc.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if skill.type == SkillData.Type.ACTIVE:
		_counter_box(box, skill, level, width, desc_size - 2)
	return box


static func _archetype_name(archetype: SkillData.Archetype) -> String:
	if archetype == SkillData.Archetype.STARTER:
		return Loc.t("RARITY_STARTER")
	return Loc.t("ARCH_" + ("COMBO" if archetype == SkillData.Archetype.BURST else SkillData.Archetype.keys()[archetype]))


## กล่องสีเดียวกับท่าศัตรู: วางตรงช่องไหน แล้วเกิดอะไรขึ้น
static func _counter_box(box: Node, skill: SkillData, level: int, width: float, font_size: int) -> void:
	var panel := UiKit.panel(box, ClashUi.role_color(skill.clash_role, ClashUi.UNKNOWN_COLOR), Color.TRANSPARENT)
	(panel.get_theme_stylebox("panel") as StyleBoxFlat).set_content_margin_all(4)
	var text := Loc.t("UI_NO_COUNTER")
	if ClashUi.beats(skill) != "":
		text = Loc.t("UI_COUNTER_CARD", {"intent": ClashUi.beats(skill), "effect": ClashUi.win_effect(skill, level)})
	UiKit.label(panel, text, font_size, width - 8, true)
