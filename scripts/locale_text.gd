class_name LocaleText
extends RefCounted
## Locale-aware number text for ordinary labels. The engine call
## `TextServer.format_number()` is a passthrough on this build (it returns
## "4.0" for every locale), so the decimal separator comes from the CSV row
## `DECIMAL_SEPARATOR` instead. Callers own precision and layout.

static func number(value: float, decimals := 1) -> String:
	var text := String.num(value, decimals)
	return text.replace(".", TranslationServer.translate("DECIMAL_SEPARATOR"))
