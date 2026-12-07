class_name WeaponData
extends ItemData
## ItemData for firearms. The attachment transform places the model in the hand socket.

@export var caliber: String
@export var magazine_size: int

@export_group("Attachment")
@export var attachment_position: Vector3
@export var attachment_rotation_degrees: Vector3
@export var attachment_scale: Vector3 = Vector3.ONE

@export_group("Effects")
## Transient scene spawned at the muzzle: flash, smoke and light.
@export var muzzle_effect_scene: PackedScene
## Transient scene spawned at the ejection port: casing and smoke.
@export var ejection_effect_scene: PackedScene
## Randomised shot sample played at the weapon.
@export var fire_sound: AudioStream
@export var fire_volume_db: float = 0.0
## Distance beyond which the shot is inaudible.
@export var fire_max_distance: float = 80.0


func type_label() -> String:
	return caliber
