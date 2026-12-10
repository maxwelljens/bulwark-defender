@icon("res://addons/at-icons/control/heart_broken.svg")
class_name HurtOverlay
extends TextureRect
## Full-screen damage vignette. Shown on ANY damage at a health-proportional
## opacity: lower health means more visible and a slower fade.
##
## Rendering only. The HUD decides when to call flash(); a null health ratio is
## never passed because the stats owner always provides one.

@export_category("Flash")
## Peak alpha at full health and at zero health.
@export var min_peak_opacity: float = 0.12
@export var max_peak_opacity: float = 0.45
## Fade durations from the peak alpha back to zero, at full and zero health.
@export var min_fade_duration: float = 0.6
@export var max_fade_duration: float = 2.0

var _tween: Tween


func _ready() -> void:
	# Full-screen overlay: never intercept mouse input, and start invisible.
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	modulate.a = 0.0


func flash(health_ratio: float) -> void:
	var severity := 1.0 - clampf(health_ratio, 0.0, 1.0)
	modulate.a = lerpf(min_peak_opacity, max_peak_opacity, severity)
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(
		self, "modulate:a", 0.0, lerpf(min_fade_duration, max_fade_duration, severity)
	)
