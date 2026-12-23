class_name DemoEnd
extends MenuScreen
## หน้าขอบคุณเมื่อชนะครบทุกบอสหรือเล่นครบจำนวนรอบ เล่นต่อได้ ปุ่มที่ยังไม่มีลิงก์ถูกซ่อน


func _build() -> void:
	_text(Loc.t("DEMO_END_TITLE"), Vector2(0, 160), 42, 1280, GOLD)
	_text(Loc.t("DEMO_END_BODY"), Vector2(290, 250), 22, 700)
	_text(Loc.t("DEMO_END_STATS", {"runs": meta.runs, "wins": meta.total_wins(), "shards": meta.shards_total}), Vector2(0, 360), 20, 1280)
	var box := UiKit.column(self, 12)
	box.position = Vector2(440, 420)
	for link: Array in [["DEMO_WISHLIST", GameData.DEMO.wishlist_url], ["DEMO_FEEDBACK", GameData.DEMO.feedback_url]]:
		if link[1] != "":
			UiKit.button(box, Loc.t(link[0]), OS.shell_open.bind(link[1]), Vector2(400, 52))
	_back_button("DEMO_BACK_TITLE")
