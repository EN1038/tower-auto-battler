class_name BossPrep
extends RunScreen
## ชั้น 10: เตรียมก่อนสู้บอส ไม่บอกชื่อบอสถ้าไม่ได้ซื้อข้อมูล


func _build() -> void:
	var run := manager.run
	var boss_name: String = GameData.boss(run.rolled_boss_id).display_name() if run.boss_intel_bought else "???"
	_title(Loc.t("UI_BOSS_PREP_TITLE", {"floor": run.floor, "name": boss_name}), 56)
	if run.boss_intel_bought:
		BossIntelCard.full(_content, run, 800, 20).position = Vector2(240, 120)
	else:
		var note := UiKit.label(_content, Loc.t("UI_BOSS_UNKNOWN_NOTE"), 20, 1280, true)
		note.position = Vector2(0, 220)
	var button := UiKit.button(_content, Loc.t("UI_FIGHT_BOSS"), _on_start, Vector2(320, 56))
	button.position = Vector2(480, 424)
	var editor := QueueEditor.new()
	_content.add_child(editor)
	editor.setup(manager, true, true)
	_show_boss_queue(editor.preview)
	editor.queue_changed.connect(_show_boss_queue.bind(editor.preview))


## ช่องที่ยังไม่เปิดแสดง "?"
func _show_boss_queue(preview: EnemyQueueBar) -> void:
	var run := manager.run
	preview.update(run.queue, BossScout.queue(run), run.boss_slots_revealed)
	preview.set_caption(Loc.t("UI_BOSS_PREP_CAPTION"))


func _on_start() -> void:
	manager.start_boss()
