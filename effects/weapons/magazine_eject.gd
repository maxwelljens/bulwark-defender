class_name MagazineEject
extends RigidBody3D
## Spent magazine thrown out of a weapon's ejection socket and freed after a
## short life. A fixed cosmetic body spawned by WeaponVisual.
##
## The throw runs from launch(), not _ready(): the spawner positions the body at
## the socket after it has entered the tree, so the basis is only correct then.

@export_category("Tuning")
## Speed along the weapon's local +X (out of the port), in m/s.
@export var side_speed: float = 2.5
## Upward speed added to the throw, in m/s.
@export var up_speed: float = 1.2
## Tumble speed around the weapon's local Y, in rad/s.
@export var spin_speed: float = 7.0
## Seconds before the body frees itself.
@export var lifetime: float = 3.0

var _life := 0.0


## Throws the magazine out the weapon's right side, relative to its facing.
func launch() -> void:
	linear_velocity = basis.x * side_speed + Vector3.UP * up_speed
	angular_velocity = basis.y * spin_speed


func _physics_process(delta: float) -> void:
	_life += delta
	if _life >= lifetime:
		queue_free()
