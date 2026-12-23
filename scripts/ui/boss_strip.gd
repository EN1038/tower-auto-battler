class_name BossStrip
extends PanelContainer
## แถบบนทุกหน้าจอ: บอสชั้น 10 + คิว 4 ช่อง (? = ยังไม่เปิด) ชี้แล้วเห็นการ์ดเต็มถ้าซื้อข้อมูลแล้ว

const POS := Vector2(288, 3)
const SIZE := Vector2(804, 38)
const NAME_WIDTH := 200
const CHIP_SIZE := Vector2(147, 34)
const POPUP_WIDTH := 640

## การ์ดเต็มเมื่อชี้เมาส์ (null = ยังไม่ซื้อข้อมูล)
var popup: PanelContainer

var _name: Label
var _chips: Array[PanelContainer] = []


## identified = รู้ตัวบอสแล้วแม้ไม่ซื้อข้อมูล / all_open = เห็นครบทุกช่อง (ระหว่างไฟต์บอส) / fresh = ช่องที่เพิ่งเปิด
static func create(parent: Node, run: RunState, identified := false, all_open := false, fresh: Array[int] = []) -> BossStrip:
	var out := BossStrip.new()
	var style := StyleBoxFlat.new()
	style.bg_color = BossIntelCard.COLOR
	style.set_content_margin_all(2)
	out.add_theme_stylebox_override("panel", style)
	out.position = POS
	out.custom_minimum_size = SIZE
	parent.add_child(out)
	out._fill(run, identified or run.boss_intel_bought, all_open, fresh)
	if run.boss_intel_bought:
		out._add_popup(run)
	return out


func name_text() -> String:
	return _name.text


func chip_text(index: int) -> String:
	return (_chips[index].get_child(0) as Label).text


func _fill(run: RunState, identified: bool, all_open: bool, fresh: Array[int]) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	var title := Loc.t("BOSS_BAR_HIDDEN")
	if identified:
		title = Loc.t("UI_BOSS_AT", {"floor": GameData.RUN.last_floor, "name": GameData.boss(run.rolled_boss_id).display_name()})
	_name = UiKit.label(row, title, 14)
	_name.custom_minimum_size.x = NAME_WIDTH
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var queue := BossScout.queue(run)
	for i in queue.size():
		var chip := ClashUi.chip(row, CHIP_SIZE, 12)
		if all_open or run.boss_slots_revealed[i]:
			ClashUi.paint_chip(chip, ClashUi.chip_text(queue[i]), ClashUi.INTENT_COLORS[queue[i].intent], i in fresh)
			ClashUi.set_tip(chip, queue[i])
		else:
			ClashUi.paint_chip(chip, "?", ClashUi.UNKNOWN_COLOR)
		_chips.append(chip)


func _add_popup(run: RunState) -> void:
	# ใส่ใน Control คั่น ไม่ให้ PanelContainer จัดตำแหน่งการ์ด
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	popup = BossIntelCard.full(holder, run, POPUP_WIDTH)
	popup.z_index = 30
	popup.position = Vector2((SIZE.x - POPUP_WIDTH) / 2.0, SIZE.y + 4.0)
	popup.hide()
	mouse_entered.connect(popup.show)
	mouse_exited.connect(popup.hide)
