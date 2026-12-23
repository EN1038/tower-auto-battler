class_name RunSummary
extends RefCounted
## ข้อความสรุปรอบสำหรับคัดลอกไปวางในแชต (ตรรกะล้วน)


static func text(manager: RunManager) -> String:
	var run := manager.run
	var wins := run.clash_wins
	return "\n".join(PackedStringArray([
		Loc.t("SUMMARY_RUN", {
			"version": GameData.VERSION, "seed": manager.rng.seed_used,
			"result": Loc.t("SUMMARY_WON" if manager.won else "SUMMARY_LOST"), "floor": run.floor,
			"time": _clock(manager.play_time()), "active": _clock(manager.clock.seconds),
			"boss": GameData.boss(run.rolled_boss_id).display_name(), "hard": run.hard_doors}),
		Loc.t("SUMMARY_SKILLS", {"hero": Loc.t(GameData.hero_key(run.hero_id)), "queue": _slots(run.queue), "passives": _slots(run.passives)}),
		Loc.t("SUMMARY_CLASH", {
			"total": clash_total(run), "shatter": wins.shatter, "deflect": wins.deflect, "interrupt": wins.interrupt,
			"open": run.boss_slots_revealed.count(true), "slots": run.boss_slots_revealed.size(), "cut": run.sabotage_count()}),
		Loc.t("SUMMARY_CAMP", {
			"intel": Loc.t("UI_YES_BOUGHT" if run.boss_intel_bought else "UI_NOT_BOUGHT"),
			"upgrades": run.camp_upgrades, "heals": run.camp_heals}),
	]))


static func _clock(time: float) -> String:
	var seconds := int(time)
	return "%02d:%02d" % [floori(seconds / 60.0), seconds % 60]


static func clash_total(run: RunState) -> int:
	return int(run.clash_wins.shatter + run.clash_wins.deflect + run.clash_wins.interrupt)


## "P-A1:2,-,S-A2:1" ช่องว่าง = - (ลำดับช่องมีความหมาย)
static func _slots(slots: Array[Dictionary]) -> String:
	return ",".join(PackedStringArray(slots.map(func(s: Dictionary) -> String:
		return "-" if s.is_empty() else "%s:%d" % [s.id, s.level])))
