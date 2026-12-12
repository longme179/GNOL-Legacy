extends Node
## TranslationHelper — Day-1 i18n bootstrap + tiny formatting facade (Autoload #6).
##
## Godot 4 only registers CSV translations after the Editor imports translations.csv into
## *.translation files AND they are listed in Project Settings. To make tr("KEY") work on the
## very first boot (fresh clone, headless CI, no .import yet) this helper:
##   1. Parses res://data/i18n/translations.csv directly via FileAccess.get_csv_line()
##      and registers one runtime Translation per locale column into TranslationServer.
##   2. Falls back to the Editor-imported res://data/i18n/translations.<locale>.translation
##      (exported builds ship the imported resource, not the raw CSV).
##   3. Calls TranslationServer.set_locale("en").
## UI code calls TranslationHelper.t(&"KEY", {"turn": 3}) — never hardcoded English strings.

const CSV_PATH: String = "res://data/i18n/translations.csv"
const IMPORTED_TRANSLATION_PATTERN: String = "res://data/i18n/translations.%s.translation"
const DEFAULT_LOCALE: String = "en"
const KEY_COLUMN: String = "keys"

var loaded_key_count: int = 0
var loaded_locales: PackedStringArray = PackedStringArray()
var _runtime_translations: Dictionary = {} # locale String -> Translation


func _ready() -> void:
	loaded_key_count = _register_csv_translations(CSV_PATH)
	if loaded_key_count == 0:
		_register_imported_translation(DEFAULT_LOCALE)
	TranslationServer.set_locale(DEFAULT_LOCALE)


## tr(key) + String.format(params). Example: t(&"HUD_TURN_COUNTER", {"turn": 12}) -> "Turn: 12".
func t(key: StringName, params: Dictionary = {}) -> String:
	var text: String = tr(String(key))
	if params.is_empty():
		return text
	return text.format(params)


## True when the active locale has a translation for key (tr() returns the key itself otherwise).
func has_key(key: StringName) -> bool:
	return tr(key) != String(key)


func set_locale(locale: String) -> void:
	TranslationServer.set_locale(locale)


func _register_csv_translations(path: String) -> int:
	if not FileAccess.file_exists(path):
		return 0
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_warning("TranslationHelper: cannot open %s (error %d)." % [path, FileAccess.get_open_error()])
		return 0
	var header: PackedStringArray = file.get_csv_line()
	if header.size() < 2 or header[0].strip_edges().to_lower() != KEY_COLUMN:
		push_warning("TranslationHelper: %s must start with a 'keys,<locale>...' header." % path)
		return 0
	var locales: PackedStringArray = PackedStringArray()
	for column: int in range(1, header.size()):
		var locale: String = header[column].strip_edges()
		locales.append(locale)
		if not locale.is_empty() and not locale.begins_with("_"):
			var translation: Translation = Translation.new()
			translation.locale = locale
			_runtime_translations[locale] = translation
	var key_count: int = 0
	while not file.eof_reached():
		var row: PackedStringArray = file.get_csv_line()
		if row.is_empty() or row[0].strip_edges().is_empty() or row[0].begins_with("#"):
			continue
		var key: String = row[0].strip_edges()
		for column: int in range(1, mini(row.size(), header.size())):
			var locale: String = locales[column - 1]
			if not _runtime_translations.has(locale) or row[column].is_empty():
				continue
			var translation: Translation = _runtime_translations[locale] as Translation
			translation.add_message(key, row[column].c_unescape())
		key_count += 1
	file.close()
	for locale: String in _runtime_translations.keys():
		TranslationServer.add_translation(_runtime_translations[locale] as Translation)
		loaded_locales.append(locale)
	return key_count


func _register_imported_translation(locale: String) -> void:
	var path: String = IMPORTED_TRANSLATION_PATTERN % locale
	if not ResourceLoader.exists(path):
		push_warning("TranslationHelper: no CSV and no imported translation for '%s'." % locale)
		return
	var translation: Translation = load(path) as Translation
	if translation != null:
		TranslationServer.add_translation(translation)
		loaded_locales.append(locale)
