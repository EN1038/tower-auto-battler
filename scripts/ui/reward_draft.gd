class_name RewardDraft
extends RunScreen
## หน้ารางวัล: ดราฟต์ 3 เลือก 1 / Reroll / ฟื้นฟู + เลือกแทนที่เมื่อช่องเต็ม

const CARD_WIDTH := 392

var _choice: Control


func _build() -> void:
	_choice = null
	_title(Loc.t("UI_PICK_REWARD"), 40)
	if not manager.scouted_slots.is_empty():
		var slots := ", ".join(PackedStringArray(manager.scouted_slots.map(func(i: int) -> String: return str(i + 1))))
		var note := UiKit.label(_content, Loc.t("UI_SCOUTED", {"slots": slots}), 16, 440, true)
		note.position = Vector2(824, 52)
		note.add_theme_color_override("font_color", ClashUi.CURRENT_COLOR)
	for i in manager.draft_offers.size():
		_card(i, Vector2(32 + i * (CARD_WIDTH + 20), 86))

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 24)
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.position = Vector2(0, 434)
	actions.size = Vector2(1280, 56)
	_content.add_child(actions)
	var price := manager.reroll_price()
	var reroll := UiKit.button(actions, Loc.t("UI_REROLL_FREE") if price == 0 else Loc.t("UI_REROLL_CARDS", {"n": price}), _on_reroll, Vector2(360, 56))
	reroll.disabled = manager.run.gold < price
	UiKit.button(actions, Loc.t("UI_HEAL_NO_CARD", {"n": manager.heal_amount()}), _on_heal, Vector2(360, 56))

	var editor := QueueEditor.new()
	_content.add_child(editor)
	editor.setup(manager, false)


func _card(index: int, pos: Vector2) -> void:
	var offer := manager.draft_offers[index]
	var box := SkillCard.create(_content, manager.run, offer, Vector2(CARD_WIDTH, 332))
	box.get_parent().position = pos
	var width := CARD_WIDTH - 32
	if DraftSystem.is_blocked(manager.run, offer.id):
		UiKit.label(box, Loc.t("UI_BLOCKED_REWARD"), 15, width, true)
	UiKit.button(box, Loc.t("UI_TAKE"), _on_take.bind(index), Vector2(width, 46))


## หน้าต่างเลือกเมื่อช่องประเภทนั้นเต็ม
func open_choice(index: int) -> void:
	close_choice()
	_choice = ReplaceDialog.open(_content, manager.run, manager.draft_offers[index],
			_on_replace.bind(index), close_choice,
			Loc.t("UI_DISCARD_GOLD", {"n": GameData.RUN.discard_gold}), _on_discard.bind(index))


func close_choice() -> void:
	if _choice:
		_choice.hide()
		_choice.queue_free()
		_choice = null


func _on_take(index: int) -> void:
	if manager.take_offer(index) == "needs_choice":
		open_choice(index)


func _on_replace(slot: int, index: int) -> void:
	manager.take_offer(index, slot)


func _on_discard(index: int) -> void:
	manager.discard_offer(index)


func _on_reroll() -> void:
	if manager.reroll_draft():
		rebuild()


func _on_heal() -> void:
	manager.choose_heal()
