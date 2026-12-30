class_name Loc
extends RefCounted
## Lightweight runtime localization. Russian literals are the translation keys;
## English is a read-only lookup. Gameplay hot loops never call this module.

const CATALOG := preload("res://src/loc_en.gd")
const MODES: Array[String] = ["auto", "ru", "en"]
const RUSSIAN_LOCALES: Array[String] = ["ru", "be", "kk", "uk"]
static var mode: String = "auto"
static var active_lang: String = "ru"
static var locale_override: String = ""
# Opt-in QA only: Loc.t records exact fallbacks still containing Cyrillic in EN.
static var diagnostics: bool = false
static var diagnostic_missing: Dictionary = {}

static func resolve(requested: String, sys_locale: String = "") -> String:
	if requested == "ru" or requested == "en":
		return requested
	if requested == "auto":
		var raw: String = sys_locale
		if raw.is_empty():
			raw = Loc.locale_override
		if raw.is_empty():
			raw = OS.get_locale_language()
		var code: String = raw.to_lower().left(2)
		return "ru" if code in RUSSIAN_LOCALES else "en"
	return "ru"

static func apply(requested: String) -> void:
	Loc.mode = requested if requested in MODES else "auto"
	Loc.active_lang = Loc.resolve(Loc.mode)
	TranslationServer.set_locale(Loc.active_lang)

static func is_en() -> bool:
	return Loc.active_lang == "en"

static func t(ru_text: String) -> String:
	if Loc.active_lang != "en":
		return ru_text
	var translated: Variant = CATALOG.STRINGS.get(ru_text)
	if translated is String:
		return translated
	if Loc.diagnostics and Loc.has_cyrillic(ru_text):
		Loc.diagnostic_missing[ru_text] = true
	return ru_text

static func has_cyrillic(text: String) -> bool:
	for i: int in text.length():
		var code: int = text.unicode_at(i)
		if (code>=1040 and code<=1103) or code==1025 or code==1105:
			return true
	return false

static func has_px(text: String) -> bool:
	return text.to_lower().contains("px")

static func tf(ru_format: String, args: Array) -> String:
	return Loc.t(ru_format) % args
