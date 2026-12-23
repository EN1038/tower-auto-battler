class_name ShopFloor5
extends RunScreen
## ชั้น 5: ร้านค้า ของเสริมพลัง สกิลหายาก ข้อมูลบอส

const ITEM_WIDTH := 396
const CARD_SIZE := Vector2(236, 344)
const INTEL_POS := Vector2(916, 80)
const INTEL_WIDTH := 348
const GOLD_COLOR := Color(1.0, 0.85, 0.35)
const DONE_COLOR := Color(0.55, 0.9, 0.55)
const POOR_COLOR := Color(1.0, 0.5, 0.45)

var _choice: Control


func _build() -> void:
	_choice = null
	_title(Loc.t("UI_SHOP"), 40)
	var note := UiKit.label(_content, Loc.t("UI_SHOP_HEAL", {"n": manager.shop_healed}), 18, 440, true)
	note.position = Vector2(824, 50)
	note.add_theme_color_override("font_color", DONE_COLOR)

	var items := UiKit.column(_content, 6)
	items.position = Vector2(16, 80)
	for id: String in ShopSystem.ITEM_IDS:
		_item(items, id)
	for i in manager.shop_offers.size():
		_card(i, Vector2(424 + i * (CARD_SIZE.x + 8), 80))
	_intel()

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 24)
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.position = Vector2(0, 448)
	actions.size = Vector2(1280, 52)
	_content.add_child(actions)
	var price := manager.shop_reroll_price()
	var reroll := UiKit.button(actions, Loc.t("UI_SHOP_REROLL", {"n": price}), _on_reroll, Vector2(360, 52))
	reroll.name = "reroll"
	reroll.disabled = manager.run.gold < price
	UiKit.button(actions, Loc.t("UI_GO_FLOOR_6"), _on_leave, Vector2(360, 52)).name = "leave"

	var editor := QueueEditor.new()
	_content.add_child(editor)
	editor.setup(manager, true)


func _item(parent: Node, id: String) -> void:
	var item: Dictionary = GameData.SHOP[id]
	var panel := UiKit.panel(parent, Color(0.15, 0.16, 0.2))
	panel.custom_minimum_size = Vector2(ITEM_WIDTH, 82)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	panel.add_child(line)
	var text := UiKit.column(line, 2)
	UiKit.label(text, Loc.t(item.name_key), 19, 224)
	UiKit.label(text, _effect(id, item), 14, 224)
	var bought := ShopSystem.is_bought(manager.run, id)
	var button := _buy_button(line, int(item.price), bought, Vector2(136, 48), _on_item.bind(id))
	button.name = "buy_" + id


func _effect(id: String, item: Dictionary) -> String:
	match id:
		"boss_intel":
			return Loc.t("UI_FX_INTEL")
		"max_hp":
			return Loc.t("UI_FX_MAX_HP", {"max": item.max_hp, "heal": item.heal})
		"atk":
			return Loc.t("UI_FX_ATK", {"n": item.atk})
		_:
			return Loc.t("UI_FX_SHIELD", {"n": item.shield})


func _card(index: int, pos: Vector2) -> void:
	var offer := manager.shop_offers[index]
	var box := SkillCard.create(_content, manager.run, offer, CARD_SIZE, 15, offer.get("got_level", 0))
	var panel: Control = box.get_parent()
	panel.position = pos
	var width := CARD_SIZE.x - 32
	if not offer.sold and DraftSystem.is_blocked(manager.run, offer.id):
		UiKit.label(box, Loc.t("UI_BLOCKED_SHOP"), 14, width, true)
	var price := int(GameData.SHOP.skill_lv2.price)
	var button := _buy_button(box, price, offer.sold, Vector2(width, 46), _on_skill.bind(index))
	button.name = "buy_skill_%d" % index
	if offer.sold:
		panel.modulate = Color(1, 1, 1, 0.55)


## ปุ่มซื้อ 3 สถานะ: ซื้อได้ / ซื้อแล้ว / ทองไม่พอ
func _buy_button(parent: Node, price: int, bought: bool, size: Vector2, on_press: Callable) -> Button:
	var poor := manager.run.gold < price
	var text := Loc.t("UI_BUY", {"n": price})
	if bought:
		text = Loc.t("UI_BOUGHT")
	elif poor:
		text = Loc.t("UI_TOO_POOR", {"n": price})
	var button := UiKit.button(parent, text, on_press, size)
	button.add_theme_font_size_override("font_size", 16)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.disabled = bought or poor
	if bought:
		button.add_theme_color_override("font_disabled_color", DONE_COLOR)
	elif poor:
		button.add_theme_color_override("font_disabled_color", POOR_COLOR)
	else:
		button.add_theme_color_override("font_color", GOLD_COLOR)
	return button


func _intel() -> void:
	if manager.run.boss_intel_bought:
		BossIntelCard.full(_content, manager.run, INTEL_WIDTH, 15).position = INTEL_POS
		return
	var panel := UiKit.panel(_content, Color(0.1, 0.1, 0.12))
	panel.position = INTEL_POS
	panel.custom_minimum_size = Vector2(INTEL_WIDTH, 120)
	var label := UiKit.label(panel, Loc.t("UI_INTEL_NONE", {"floor": GameData.RUN.last_floor}), 18, INTEL_WIDTH - 28, true)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


func _on_item(id: String) -> void:
	if manager.buy_item(id):
		rebuild()


func _on_skill(index: int) -> void:
	var result := manager.buy_skill(index)
	if result == "needs_choice":
		close_choice()
		_choice = ReplaceDialog.open(_content, manager.run, manager.shop_offers[index],
				_on_replace.bind(index), close_choice)
	elif result != "":
		rebuild()


func _on_replace(slot: int, index: int) -> void:
	if manager.buy_skill(index, slot) != "":
		rebuild()


func close_choice() -> void:
	if _choice:
		_choice.hide()
		_choice.queue_free()
		_choice = null


func _on_reroll() -> void:
	if manager.reroll_shop():
		rebuild()


func _on_leave() -> void:
	manager.leave_shop()
