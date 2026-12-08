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

@export_group("Combat")
## Damage per body hit.
@export var damage: float = 20.0
## Damage multiplier applied to a critical (head) hitbox hit.
@export var critical_multiplier: float = 3.0
## Seconds between shots.
@export var fire_interval: float = 0.1
## Projectile body spawned per shot.
@export var projectile_scene: PackedScene
## Projectile launch speed in metres per second.
@export var projectile_speed: float = 90.0
## Extra radius in metres that zombies hear this weapon from.
@export var noise_radius: float = 10.0


## Weapon strings use the W_ prefix, e.g. W_DESC_XM90.
func key_prefix() -> String:
	return "W"


func type_label() -> String:
	return caliber_text()


## Calibre shown in the tooltip and equipment rows; W_CALIBER_65MM for "6.5mm".
func caliber_text() -> String:
	return _keyed_text("CALIBER", caliber, caliber)
