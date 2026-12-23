class_name Camp
extends RunScreen
## แคมป์ก่อนชั้น 8: อัปเกรดสกิล / แทรกแซงช่องบอส / ฟื้นฟู

const TOP := 88
const HEIGHT := 404
const PANEL_COLOR := Color(0.15, 0.16, 0.2)
const GOLD_COLOR := Color(1.0, 0.85, 0.35)
const NOTE_COLOR := Color(1.0, 0.65, 0.45)


func _build() -> void:
	_title(Loc.t("UI_CAMP_TITLE", {"floor": manager.run.floor}), 42)
	_upgrades(_panel(16, 560))
	_sabotage(_panel(588, 396))
	_heal(_panel(996, 268))
	var editor := QueueEditor.new()
	_content.add_child(editor)
	editor.setup(manager, true)


func _panel(x: float, width: float) -> VBoxContainer:
	var panel := UiKit.panel(_content, PANEL_COLOR)
	panel.position = Vector2(x, TOP)
	panel.custom_minimum_size = Vector2(width, HEIGHT)
	return UiKit.column(panel, 5)


func _header(box: Node, item: String, width: float, key := "UI_CAMP_HEADER", extra := {}) -> void:
	var args := {"name": Loc.t(GameData.CAMP[item].name_key), "price": CampSystem.price(manager.run, item)}
	args.merge(extra)
	UiKit.label(box, Loc.t(key, args), 18, width, true).add_theme_color_override("font_color", GOLD_COLOR)


func _upgrades(box: VBoxContainer) -> void:
	var run := manager.run
	_header(box, "upgrade", 532)
	for entry: Dictionary in run.queue + run.passives:
		if entry.is_empty():
			continue
		var skill := GameData.skill(entry.id)
		var text := Loc.t("UI_SKILL_MAXED", {"name": skill.display_name(), "level": entry.level})
		if entry.level < skill.max_level():
			text = "%s Lv.%d → Lv.%d\n%s" % [skill.display_name(), entry.level, entry.level + 1, skill.description(entry.level + 1)]
		var button := UiKit.button(box, text, _on_upgrade.bind(entry.id), Vector2(532, 44))
		button.name = "upgrade_" + entry.id
		button.disabled = not CampSystem.can_upgrade(run, entry.id)
		button.add_theme_font_size_override("font_size", 13)
		button.clip_text = true
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		# คำอธิบายยาวถูกตัดบนปุ่ม อ่านเต็มได้ตอนชี้
		button.tooltip_text = text + ("" if ClashUi.beats(skill) == "" else "\n" + ClashUi.win_text(skill, entry.level))


func _sabotage(box: VBoxContainer) -> void:
	var run := manager.run
	var limit := int(GameData.CAMP.sabotage.max_per_run)
	var free := CampSystem.price(run, "sabotage") == 0
	_header(box, "sabotage", 368, "UI_CAMP_HEADER_FREE" if free else "UI_CAMP_HEADER_COUNT", {"used": run.sabotage_count(), "max": limit})
	var original := GameData.boss_enemies(run.rolled_boss_id)[0].queue
	for i in original.size():
		var text := Loc.t("UI_SLOT_UNKNOWN", {"n": i + 1})
		if run.boss_slots_revealed[i]:
			text = Loc.t("UI_SLOT_MOVE", {"n": i + 1, "move": ClashUi.move_text(original[i])})
			text += "\n" + Loc.t("UI_SABOTAGED_LEFT" if run.boss_slots_sabotaged[i] else "UI_SABOTAGE_PREVIEW",
					{"move": ClashUi.move_text(BossScout.sabotaged_move(original[i]))})
		var button := UiKit.button(box, text, _on_sabotage.bind(i), Vector2(368, 56))
		button.name = "sabotage_%d" % i
		button.disabled = not CampSystem.can_sabotage(run, i)
		button.add_theme_font_size_override("font_size", 15)
		button.clip_text = true
		if run.boss_slots_revealed[i]:
			button.tooltip_text = ClashUi.describe(original[i])
	var note := ""
	if not run.boss_slots_revealed.has(true):
		note = Loc.t("UI_SABOTAGE_NEED_REVEAL")
	elif run.sabotage_count() >= limit:
		note = Loc.t("UI_SABOTAGE_DONE", {"n": limit})
	elif run.gold < CampSystem.price(run, "sabotage"):
		note = Loc.t("UI_NO_GOLD")
	UiKit.label(box, note, 15, 368, true).add_theme_color_override("font_color", NOTE_COLOR)


func _heal(box: VBoxContainer) -> void:
	var run := manager.run
	_header(box, "heal", 240)
	var amount := CampSystem.heal_amount(run)
	UiKit.label(box, "HP %d / %d" % [run.hero_hp, run.hero_max_hp], 18, 240, true)
	var text := Loc.t("UI_HEAL_AMOUNT", {"n": amount}) if amount > 0 else Loc.t("UI_HP_FULL")
	var button := UiKit.button(box, text, _on_heal, Vector2(240, 56))
	button.name = "camp_heal"
	button.disabled = not CampSystem.can_heal(run)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(spacer)
	UiKit.label(box, Loc.t("UI_GOLD_LEFT", {"n": run.gold}), 20, 240, true).add_theme_color_override("font_color", GOLD_COLOR)
	UiKit.button(box, Loc.t("UI_GO_FLOOR_8"), _on_leave, Vector2(240, 60)).name = "leave_camp"


func _on_upgrade(skill_id: String) -> void:
	if manager.camp_upgrade(skill_id):
		rebuild()


func _on_sabotage(slot: int) -> void:
	if manager.camp_sabotage(slot):
		rebuild()


func _on_heal() -> void:
	if manager.camp_heal():
		rebuild()


func _on_leave() -> void:
	manager.leave_camp()
