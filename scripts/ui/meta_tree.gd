class_name MetaTree
extends MenuScreen
## ต้นไม้ Soul Shard 9 Node ใช้ผลตั้งแต่รอบถัดไป

const NODE := Vector2(288, 128)
## แถวและคอลัมน์ของแต่ละ Node (คอลัมน์เป็นหน่วยความกว้างการ์ด)
const CELLS := {
	"MT-01": Vector2(0.5, 0), "MT-02": Vector2(2.5, 0),
	"MT-03": Vector2(0, 1), "MT-04": Vector2(1, 1), "MT-05": Vector2(2.5, 1),
	"MT-06": Vector2(0, 2), "MT-07": Vector2(1, 2), "MT-08": Vector2(2, 2), "MT-09": Vector2(3, 2),
}
const ORIGIN := Vector2(40, 122)
const STEP := Vector2(304, 172)


func _build() -> void:
	_text(Loc.t("UI_META_TREE"), Vector2(0, 26), 32, 1280)
	_text("%s: %d" % [Loc.t("UI_SHARDS"), meta.shards], Vector2(0, 74), 22, 1280, GOLD).name = "shards"
	for id: String in GameData.META:
		if GameData.META[id].needs != "":
			_link(GameData.META[id].needs, id)
	for id: String in GameData.META:
		_node(id)
	_back_button()


func _at(id: String) -> Vector2:
	return ORIGIN + CELLS[id] * STEP


func _link(from: String, to: String) -> void:
	var line := Line2D.new()
	line.width = 4
	line.default_color = GREEN if meta.level(from) > 0 else Color(0.35, 0.35, 0.4)
	line.add_point(_at(from) + Vector2(NODE.x / 2, NODE.y))
	line.add_point(_at(to) + Vector2(NODE.x / 2, 0))
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(line)
	add_child(holder)


func _node(id: String) -> void:
	var key := "META_" + id.replace("-", "_")
	var owned := meta.level(id)
	var steps: int = GameData.META[id].cost.size()
	var open := meta.has_needed(id) or owned > 0
	var panel := UiKit.panel(self, Color(0.15, 0.26, 0.18) if meta.is_maxed(id) else Color(0.15, 0.16, 0.21), GREEN if owned > 0 else Color(0.35, 0.37, 0.45))
	(panel.get_theme_stylebox("panel") as StyleBoxFlat).set_content_margin_all(7)
	panel.position = _at(id)
	panel.custom_minimum_size = NODE
	var box := UiKit.column(panel, 2)
	var width := NODE.x - 18
	var title := Loc.t(key + "_NAME")
	UiKit.label(box, "%s %d/%d" % [title, owned, steps] if steps > 1 else title, 17, width, true).add_theme_color_override("font_color", GOLD)
	var desc := UiKit.label(box, Loc.t(key + "_DESC"), 14, width, true)
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desc.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var button := UiKit.button(box, _button_text(id, open), _on_buy.bind(id), Vector2(width, 32))
	button.name = "buy_" + id
	button.add_theme_font_size_override("font_size", 15)
	button.disabled = not meta.can_buy(id)
	if not open:
		_lock(box, button)


func _button_text(id: String, open: bool) -> String:
	if meta.is_maxed(id):
		return Loc.t("META_MAXED")
	if not open:
		return Loc.t("META_REQUIRES", {"node": Loc.t("META_%s_NAME" % String(GameData.META[id].needs).replace("-", "_"))})
	return Loc.t("UI_NODE_BUY", {"cost": meta.next_cost(id)})


func _on_buy(id: String) -> void:
	if meta.buy(id):
		rebuild()
