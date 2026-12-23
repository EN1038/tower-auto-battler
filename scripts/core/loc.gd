class_name Loc
extends RefCounted
## ข้อความตามภาษาปัจจุบัน ใช้ได้ทั้งในโหนด ฟังก์ชัน static และชุดตรวจ
## ข้อความอยู่ใน localization/strings.csv ค่าที่แทรกใช้ {ชื่อ}

const LANGUAGES := ["th", "en"]


static func t(key: String, args: Dictionary = {}) -> String:
	var text := String(TranslationServer.translate(key))
	if args.is_empty():
		return text
	# 6.0 → 6
	var shown := args.duplicate()
	for name: String in shown:
		if shown[name] is float and shown[name] == floorf(shown[name]):
			shown[name] = int(shown[name])
	return text.format(shown)


static func has(key: String) -> bool:
	return t(key) != key


## "th" หรือ "en"
static func language() -> String:
	return "th" if TranslationServer.get_locale().begins_with("th") else "en"
