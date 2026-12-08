@icon("res://addons/at-icons/node3d/boolean_exclude.svg")
class_name VisionGate
extends Node3D
## Shows or hides an entity's visual subtree while the player's vision sector
## moves over it.
##
## The observer owns the decision: PlayerVision drives every member of the
## `vision_gated` group (a shared convention like the `footstep_surface`
## metadata name) and this component only applies the result. Hiding touches
## rendering alone — physics, AI and audio keep running.
##
## Hiding the target cannot reveal anything an ancestor already hides (such as
## a carried item's root), so callers combine visibility through the scene
## hierarchy instead of juggling state here.

@export_category("References")
## Visual root containing the entity's model and outlines — the same root an
## OccludedOutline targets.
@export var target: Node3D


func _ready() -> void:
	add_to_group(&"vision_gated")
	if target == null:
		push_error("VisionGate: assign the target visual root.")
		set_physics_process(false)


func set_vision_visible(value: bool) -> void:
	if target != null:
		target.visible = value
