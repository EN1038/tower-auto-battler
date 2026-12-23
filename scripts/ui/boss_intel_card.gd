class_name BossIntelCard
extends RefCounted
## การ์ดข้อมูลบอสที่ซื้อแล้ว (ข้อความ + คิวบอส)

const COLOR := Color(0.2, 0.15, 0.08)
const BORDER := Color(0.9, 0.8, 0.4)


static func full(parent: Node, run: RunState, width: float, font_size: int = 17) -> PanelContainer:
	var panel := UiKit.panel(parent, COLOR, BORDER)
	panel.custom_minimum_size.x = width
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := UiKit.column(panel, 4)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.label(box, GameData.boss(run.rolled_boss_id).intel_card(), font_size, width - 28)
	UiKit.label(box, queue_line(run), font_size, width - 28)
	return panel


static func queue_line(run: RunState) -> String:
	return Loc.t("UI_BOSS_QUEUE", {"queue": ClashUi.queue_text(BossScout.queue(run))})
