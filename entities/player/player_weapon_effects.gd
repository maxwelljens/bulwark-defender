class_name PlayerWeaponEffects
extends Node
## Temporary effects-only preview trigger: pressing the fire action plays the
## mounted weapon's muzzle flash, shell ejection and fire sound.
##
## This is deliberately not gameplay firing: no ammo, cooldown, hitscan or
## reload. Replace it once a real firing system exists.

@export_category("Nodes")
## Visual wrapper that owns the mounted weapon and its shot presentation.
@export var model: PlayerModel

@export_category("Input")
## Input action that previews the fire effects.
@export var trigger_action: StringName = &"fire"


func _ready() -> void:
	if model == null:
		push_error("PlayerWeaponEffects: assign the model export.")


func _unhandled_input(event: InputEvent) -> void:
	if model == null:
		return
	if event.is_action_pressed(trigger_action):
		model.play_fire_effects()
