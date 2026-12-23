class_name ClashSystem
extends RefCounted
## ตารางชน: Clash Role ของสกิลฮีโร่ x Intent ของช่องศัตรู (ใช้ร่วมกันทั้งไฟต์ หน้าพรีวิว และบอต)

const WINS := {
	SkillData.ClashRole.BREAKER: {"intent": EnemyData.Intent.GUARD, "kind": "shatter"},
	SkillData.ClashRole.COUNTER: {"intent": EnemyData.Intent.HEAVY, "kind": "deflect"},
	SkillData.ClashRole.FAST: {"intent": EnemyData.Intent.HEX, "kind": "interrupt"},
}


## คืน "shatter" / "deflect" / "interrupt" หรือ "" ถ้าปะทะปกติ
static func result(role: SkillData.ClashRole, intent: EnemyData.Intent) -> String:
	var rule: Dictionary = WINS.get(role, {})
	return rule.kind if not rule.is_empty() and rule.intent == intent else ""


## ผลชนของช่องคิวฮีโร่ {"id","level"} ({} = ฟันพื้นฐาน) กับท่าศัตรู ({} = ไม่มีท่า)
static func slot_result(entry: Dictionary, move: Dictionary) -> String:
	if move.is_empty():
		return ""
	return result(GameData.skill(entry.get("id", GameData.BASIC_ATTACK_ID)).clash_role, move.intent)


## ลำดับของศัตรูที่ช่องฮีโร่นี้แก้ทางได้ moves = ท่าของศัตรูแต่ละตัวในช่องเดียวกัน ({} = ตาย มึนงง หรือมองไม่เห็น)
## 1 ตัว = แก้ทางตัวนั้นแน่นอน / 2 ตัวขึ้นไป = ไฟต์สุ่มเลือก 1 ตัว
static func matching(entry: Dictionary, moves: Array) -> Array[int]:
	var out: Array[int] = []
	for i in moves.size():
		if slot_result(entry, moves[i]) != "":
			out.append(i)
	return out
