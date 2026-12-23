class_name SkillData
extends Resource

enum Type { ACTIVE, PASSIVE }
enum Archetype { POISON, SHIELD, BURST, STARTER }
enum TargetMode { FRONT, LOWEST_HP, BACK, ALL }
## บทบาทตอนชนคิวศัตรู (v0.2)
enum ClashRole { STANDARD, BREAKER, COUNTER, FAST }
enum Trigger { NONE, DIRECT_HIT, POISON_DAMAGED, HERO_HIT_SHIELDED, SHIELD_BROKEN, HIT_MARKED_OR_BROKEN, UNIT_KILLED, CLASH_WON, POISON_DECAY }
enum Rarity { COMMON, RARE, STARTER }

@export var id: String
@export var type: Type
@export var archetype: Archetype
@export var rarity: Rarity = Rarity.COMMON
## ค่าต่อเลเวล: index 0 = Lv.1
@export var levels: Array[Dictionary] = []
@export var target_mode: TargetMode = TargetMode.FRONT
@export var clash_role: ClashRole = ClashRole.STANDARD
## ผลเพิ่มเมื่อสกิลนี้ชนะ Clash (ค่าที่เป็น Array = ต่างกันตามเลเวล)
@export var win: Dictionary = {}
@export var trigger: Trigger = Trigger.NONE


func max_level() -> int:
	return levels.size()


func values(level: int) -> Dictionary:
	return levels[clampi(level, 1, levels.size()) - 1]


func win_values(level: int) -> Dictionary:
	var out := win.duplicate()
	for key: String in out:
		if out[key] is Array:
			out[key] = out[key][clampi(level, 1, out[key].size()) - 1]
	return out


func text_key(suffix: String) -> String:
	return "SKILL_%s_%s" % [id.replace("-", "_"), suffix]


func display_name() -> String:
	return Loc.t(text_key("NAME"))


func description(level: int) -> String:
	return Loc.t(text_key("DESC"), values(level))


func win_description(level: int = 1) -> String:
	return "" if win.is_empty() else Loc.t(text_key("WIN"), win_values(level))


func win_short(level: int = 1) -> String:
	return "" if win.is_empty() else Loc.t(text_key("WIN_SHORT"), win_values(level))
