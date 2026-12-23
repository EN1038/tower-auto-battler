class_name ClashUi
extends RefCounted
## ชื่อ สี และข้อความของ Intent / Clash Role / ผลชน (ตารางชนอ่านจาก ClashSystem เท่านั้น)

const INTENT_COLORS := {
	EnemyData.Intent.GUARD: Color(0.16, 0.36, 0.62), EnemyData.Intent.HEAVY: Color(0.62, 0.18, 0.16),
	EnemyData.Intent.STRIKE: Color(0.33, 0.34, 0.38), EnemyData.Intent.HEX: Color(0.45, 0.2, 0.56),
}
const KIND_COLORS := {
	"shatter": Color(0.55, 0.82, 1.0), "deflect": Color(1.0, 0.65, 0.25), "interrupt": Color(0.88, 0.6, 1.0),
}
const COUNTER_COLOR := Color(0.45, 0.95, 0.5)
const UNKNOWN_COLOR := Color(0.14, 0.14, 0.17)
const CURRENT_COLOR := Color(1.0, 0.85, 0.3)


static func intent_name(intent: EnemyData.Intent) -> String:
	return Loc.t("INTENT_" + EnemyData.Intent.keys()[intent])


## "SHATTER!" คำเดียว / คำบรรยายเต็มใช้ kind_text
static func kind_name(kind: String) -> String:
	return kind_text(kind).get_slice(" ", 0)


static func kind_text(kind: String) -> String:
	return Loc.t("CLASH_" + kind.to_upper())


static func base_effect(kind: String) -> String:
	return Loc.t("UI_CLASH_BASE_" + kind.to_upper())


## ค่าสั้น ๆ ของท่า แยกเป็นผลละชิ้น
static func _values(move: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	match move.intent:
		EnemyData.Intent.GUARD:
			out.append(Loc.t("UI_VAL_SHIELD", {"n": move.shield}))
		EnemyData.Intent.HEX:
			for pair: Array in [["poison", "UI_VAL_POISON"], ["curse_pct", "UI_VAL_CURSE"], ["drain", "UI_VAL_DRAIN"]]:
				if move.has(pair[0]):
					out.append(Loc.t(pair[1], {"n": move[pair[0]]}))
		_:
			var hits := int(move.get("hits", 1))
			out.append("%d%%%s" % [move.atk_pct, " ×%d" % hits if hits > 1 else ""])
			if move.has("break_shield_pct"):
				out.append(Loc.t("UI_VAL_BREAK_SHIELD", {"n": move.break_shield_pct}))
	return out


## เช่น "โล่ 10" "150%" "70% ×2" "พิษ 2 · สาป 25%"
static func move_value(move: Dictionary) -> String:
	return " · ".join(_values(move))


static func move_text(move: Dictionary) -> String:
	return "%s %s" % [intent_name(move.intent), move_value(move)]


## บรรทัดเดียวในช่องแคบ: ท่า HEX หรือหลายผลบอกแค่ค่า (สีบอกชนิดท่าอยู่แล้ว)
static func chip_line(move: Dictionary) -> String:
	if move.intent == EnemyData.Intent.HEX or _values(move).size() > 1:
		return move_value(move)
	return move_text(move)


## ชื่อท่าของบอส (ถ้ามี) พร้อมผล
static func describe(move: Dictionary) -> String:
	if not move.has("name_key"):
		return move_text(move)
	return Loc.t("UI_MOVE_NAMED", {"name": Loc.t(move.name_key), "effect": move_text(move)})


## ข้อความในช่องคิวศัตรู 2 บรรทัด ท่าที่ถูกตัดกำลังมีป้ายแทนบรรทัดล่าง
static func chip_text(move: Dictionary) -> String:
	if move.has("sabotaged"):
		return "%s\n%s" % [chip_line(move), Loc.t("BOSS_SLOT_SABOTAGED")]
	return "%s\n%s" % [intent_name(move.intent), move_value(move)]


static func queue_text(queue: Array[Dictionary]) -> String:
	return " / ".join(PackedStringArray(queue.map(move_text)))


## สีเดียวกับท่าศัตรูที่บทบาทนี้ชนะ ("วางสีเดียวกันให้ตรงช่อง" = แก้ทาง)
static func role_color(role: SkillData.ClashRole, fallback: Color) -> Color:
	return INTENT_COLORS[ClashSystem.WINS[role].intent] if ClashSystem.WINS.has(role) else fallback


## แถวกติกา: หลักการ + ป้ายสี 3 คู่
static func legend(parent: Node) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(row)
	UiKit.label(row, Loc.t("UI_LEGEND"), 16)
	for role: SkillData.ClashRole in ClashSystem.WINS:
		var intent: EnemyData.Intent = ClashSystem.WINS[role].intent
		var text := Loc.t("UI_ROLE_BEATS", {"role": role_tag(role), "intent": intent_name(intent)})
		paint_chip(chip(row, Vector2(180, 24), 15), text, INTENT_COLORS[intent])
	return row


static func role_tag(role: SkillData.ClashRole) -> String:
	return "[%s]" % Loc.t("ROLE_" + SkillData.ClashRole.keys()[role])


## ท่าศัตรูที่สกิลนี้แก้ทาง เช่น "ตั้งการ์ด" / "" ถ้าแก้ทางไม่ได้
static func beats(skill: SkillData) -> String:
	return intent_name(ClashSystem.WINS[skill.clash_role].intent) if ClashSystem.WINS.has(skill.clash_role) else ""


## ทุกอย่างที่เกิดขึ้นเมื่อสกิลนี้แก้ทางสำเร็จ (ผลกลาง + ผลของสกิล)
static func win_effect(skill: SkillData, level: int = 1) -> String:
	if beats(skill) == "":
		return ""
	# สกิลที่เปลี่ยนตัวเลขกันดาเมจเอง ไม่ต้องบอกค่ากลางซ้ำ
	if skill.win.has("deflect_reduction_pct"):
		return skill.win_description(level)
	return Loc.t("UI_WIN_COMBO", {
			"base": base_effect(ClashSystem.WINS[skill.clash_role].kind), "extra": skill.win_description(level)})


## บรรทัดเดียว: "เจอ ตั้งการ์ด → ศัตรูไม่ได้โล่ + ..."
static func win_text(skill: SkillData, level: int = 1) -> String:
	if beats(skill) == "":
		return ""
	return Loc.t("UI_VS_EFFECT", {"intent": beats(skill), "effect": win_effect(skill, level)})


## คำอธิบายช่องที่ตรงหลายตัว (สุ่มแก้ทาง 1 ตัว)
static func random_tip(entry: Dictionary, bulwark: bool) -> String:
	var skill := GameData.skill(entry.get("id", GameData.BASIC_ATTACK_ID))
	var lines := PackedStringArray([Loc.t("UI_RANDOM_COUNTER"), win_text(skill, entry.get("level", 1))])
	if bulwark and skill.clash_role == SkillData.ClashRole.COUNTER:
		lines.append(Loc.t("UI_BULWARK_TIP"))
	return "\n".join(lines)


## กล่องสีบรรทัดข้อความของช่องคิวศัตรู ({} = ไม่รู้)
static func chip(parent: Node, size: Vector2, font_size: int) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.set_border_width_all(2)
	panel.add_theme_stylebox_override("panel", style)
	var label := Label.new()
	label.clip_text = true
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_constant_override("line_spacing", -2)
	panel.add_child(label)
	parent.add_child(panel)
	return panel


static func paint_chip(panel: PanelContainer, text: String, color: Color, lit: bool = false) -> void:
	var style: StyleBoxFlat = panel.get_theme_stylebox("panel")
	style.bg_color = color
	style.border_color = CURRENT_COLOR if lit else color
	style.set_border_width_all(3 if lit else 2)
	(panel.get_child(0) as Label).text = text


## ท่าที่มีชื่อ: ชี้ช่องแล้วเห็นชื่อกับผล / extra = บรรทัดเพิ่มของช่องที่สุ่มแก้ทาง
static func set_tip(panel: PanelContainer, move: Dictionary, extra: String = "") -> void:
	var lines := PackedStringArray()
	if move.has("name_key"):
		lines.append(describe(move))
	if extra != "":
		lines.append(extra)
	panel.tooltip_text = "\n".join(lines)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE if lines.is_empty() else Control.MOUSE_FILTER_PASS
