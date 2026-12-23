class_name DoorSystem
extends RefCounted
## ข้อมูลตัวเลือกประตูสำหรับหน้าจอ

const DOORS := ["normal", "hard"]


static func door_name(door: String) -> String:
	return Loc.t("UI_DOOR_%s" % door.to_upper())


## [{"door", "title", "enemies": [{"data", "count"}] เรียงหน้าไปหลัง, "gold", "draft"}]
static func options(floor_no: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for door: String in DOORS:
		var groups: Array[Dictionary] = []
		for e in GameData.floor_enemies(floor_no, door):
			if not groups.is_empty() and groups.back().data.id == e.id:
				groups.back().count += 1
			else:
				groups.append({"data": e, "count": 1})
		out.append({
			"door": door, "title": door_name(door), "enemies": groups,
			"gold": GameData.FLOORS[floor_no][door].gold, "draft": draft_quality(door),
		})
	return out


static func draft_quality(door: String) -> String:
	if door == "hard":
		return Loc.t("UI_DRAFT_HARD", {"level": GameData.RUN.hard_draft_level, "n": GameData.RUN.hard_draft_min_count})
	return Loc.t("UI_DRAFT_NORMAL", {"level": GameData.RUN.normal_draft_level})
