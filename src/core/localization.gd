extends Node
## Loads the project's source-string translation tables and changes the active locale.

const LOCALE_PATHS := {
	"ja": "res://data/localization/ja.json",
	"en": "res://data/localization/en.json",
}

var active_locale: String = "ja"


func _ready() -> void:
	for locale_id in LOCALE_PATHS:
		var document: Variant = _load_document(str(LOCALE_PATHS[locale_id]))
		if not document is Dictionary or int(document.get("schemaVersion", 0)) != 1:
			push_error("Localization table is invalid: %s" % str(locale_id))
			continue
		var allowed_fields := ["schemaVersion", "locale", "messages"]
		var has_unknown_field := false
		for field in document:
			if str(field) not in allowed_fields:
				has_unknown_field = true
				push_error("Localization table has unknown field '%s': %s" % [str(field), str(locale_id)])
		if has_unknown_field or str(document.get("locale", "")) != str(locale_id) or not document.get("messages", {}) is Dictionary:
			push_error("Localization table metadata is invalid: %s" % str(locale_id))
			continue
		var invalid_message := false
		for source_text in document.messages:
			if not source_text is String or not document.messages[source_text] is String:
				push_error("Localization message must map strings to strings: %s" % str(locale_id))
				invalid_message = true
				break
		if invalid_message:
			continue
		var translation := Translation.new()
		translation.locale = str(locale_id)
		for source_text in document.messages:
			var translated_text: Variant = document.messages[source_text]
			if source_text is String and translated_text is String and str(source_text) != str(translated_text):
				translation.add_message(str(source_text), str(translated_text))
		TranslationServer.add_translation(translation)
	set_locale("ja")


func set_locale(locale_id: String) -> bool:
	if not LOCALE_PATHS.has(locale_id):
		return false
	active_locale = locale_id
	TranslationServer.set_locale(locale_id)
	return true


func translate_text(source_text: String) -> String:
	return TranslationServer.translate(source_text)


func _load_document(path: String) -> Variant:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	return parsed
