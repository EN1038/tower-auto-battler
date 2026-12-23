extends Node
## Autoload "LocalizationManager": เลือกภาษาและแจ้งหน้าจอให้วาดใหม่

signal language_changed(language: String)


func _init() -> void:
	# ไม่มีค่าในเซฟ: เครื่องภาษาไทยใช้ไทย นอกนั้นอังกฤษ
	set_language("th" if OS.get_locale_language() == "th" else "en")


func set_language(language: String) -> void:
	if not language in Loc.LANGUAGES:
		push_warning("ไม่มีภาษา %s" % language)
		return
	if TranslationServer.get_locale() == language:
		return
	TranslationServer.set_locale(language)
	language_changed.emit(language)
