class_name HeroSelect
extends MenuScreen
## เลือกฮีโร่ก่อนเริ่มรอบ: ค่าสถานะ Passive ประจำตัว และสกิลเริ่มต้น

signal hero_chosen(id: String)

const CARD := Vector2(560, 520)
const COLORS := {"knight": Color(0.2, 0.34, 0.56), "rogue": Color(0.36, 0.2, 0.46)}


func _build() -> void:
	_text(Loc.t("UI_HERO_SELECT"), Vector2(0, 40), 34, 1280)
	var x := 70.0
	for id: String in GameData.HEROES:
		_card(id).position = Vector2(x, 108)
		x += CARD.x + 20
	_back_button()


func _card(id: String) -> PanelContainer:
	var data := GameData.hero(id)
	var open := meta.is_hero_unlocked(id)
	var panel := UiKit.panel(self, Color(0.13, 0.14, 0.18), GOLD if id == meta.last_hero else Color(0.35, 0.37, 0.45))
	panel.name = "hero_" + id
	panel.custom_minimum_size = CARD
	var box := UiKit.column(panel, 7)
	var width := CARD.x - 32
	var picture := ColorRect.new()
	picture.color = COLORS[id]
	picture.custom_minimum_size = Vector2(width, 64)
	box.add_child(picture)
	UiKit.label(box, Loc.t(GameData.hero_key(id)), 28, width, true)
	UiKit.label(box, Loc.t("HERO_%s_DESC" % id.to_upper()), 16, width, true).add_theme_color_override("font_color", DIM)
	UiKit.label(box, Loc.t("UI_HERO_STATS", {
		"hp": int(data.max_hp) + int(GameData.META["MT-02"].value) * meta.level("MT-02"), "atk": data.atk, "def": data.def,
		"crit": roundi(float(data.crit_chance) * 100.0)}), 20, width, true).add_theme_color_override("font_color", GOLD)
	var innate := Loc.t("UI_INNATE", {"name": Loc.t(data.innate_key + "_NAME"), "effect": Loc.t(data.innate_key + "_DESC")})
	UiKit.label(box, innate, 16, width, true)
	for i in int(GameData.HERO.queue_slots):
		_starter(box, i, data.queue[i] if i < data.queue.size() else "", width)
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(gap)
	var pick := UiKit.button(box, Loc.t("UI_PICK_HERO") if open else Loc.t("UI_LOCKED"), _on_pick.bind(id), Vector2(width, 48))
	pick.name = "pick_" + id
	if not open:
		pick.disabled = true
		pick.text = "%s · %s" % [Loc.t("UI_LOCKED"), Loc.t("HERO_%s_UNLOCK" % id.to_upper())]
		_lock(box, pick)
	return panel


## แถวสกิลเริ่มต้น สีตามท่าที่แก้ทางได้
func _starter(box: Node, index: int, id: String, width: float) -> void:
	var text := Loc.t("UI_STARTER_EMPTY", {"n": index + 1})
	var color := ClashUi.UNKNOWN_COLOR
	if id != "":
		var skill := GameData.skill(id)
		text = Loc.t("UI_STARTER", {"n": index + 1, "role": ClashUi.role_tag(skill.clash_role), "name": skill.display_name(), "effect": skill.description(1)})
		color = ClashUi.role_color(skill.clash_role, color)
	ClashUi.paint_chip(ClashUi.chip(box, Vector2(width, 30), 15), text, color)


func _on_pick(id: String) -> void:
	hero_chosen.emit(id)
