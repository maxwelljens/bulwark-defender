@icon("res://addons/at-icons/node3d/arrow_projectile.svg")
class_name Projectile
extends RigidBody3D
## Physical bullet: travels, then damages the first body it touches and frees itself.
##
## Damage goes to the nearest ancestor of the touched body that answers
## take_damage(amount, critical). Head hurtboxes are not collidable here; a
## critical hit is authorised at impact by the firing code through
## critical_check, based on the cursor being over the head, and the projectile
## must still physically reach the zombie for any damage at all.

@export_category("Tuning")
## Seconds before an unspent projectile frees itself.
@export var max_lifetime: float = 4.0
## Optional scene spawned at the impact point.
@export var impact_effect_scene: PackedScene

## Values copied from the firing WeaponData by launch().
var damage: float = 20.0
var critical_multiplier: float = 3.0
## Set by the firing code; authorises a critical hit for the touched body at
## impact. Unset or false means a normal hit. Callable(N) -> bool.
var critical_check := Callable()

var _spent := false
var _life := 0.0


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	_life += delta
	if _life >= max_lifetime:
		queue_free()


## Sets flight direction and the damage values for this shot, and points the
## nose along the flight path.
##
## The projectile visual is authored nose-along root +X (the streak and trail
## run toward -X), so this aims +X at the direction; without it the rigid body
## would keep the scene's authored rotation for every shot.
func launch(direction: Vector3, speed: float, hit_damage: float, crit_multiplier: float) -> void:
	damage = hit_damage
	critical_multiplier = crit_multiplier
	var dir := direction.normalized()
	linear_velocity = dir * speed
	if dir.is_zero_approx():
		return
	# Orthonormal basis with +X along the flight direction and +Y as close to
	# world up as the direction allows (a shot parallel to UP uses FORWARD).
	var up := Vector3.FORWARD if absf(dir.dot(Vector3.UP)) > 0.999 else Vector3.UP
	var z_axis := dir.cross(up).normalized()
	global_transform = Transform3D(Basis(dir, z_axis.cross(dir), z_axis), global_position)


func _on_body_entered(body: Node) -> void:
	if _spent:
		return
	_spent = true
	var critical: bool = critical_check.is_valid() and bool(critical_check.call(body))
	var target := CombatContract.find_damage_target(body)
	if target != null:
		target.call(
			CombatContract.TAKE_DAMAGE,
			damage * (critical_multiplier if critical else 1.0),
			critical,
		)
	if impact_effect_scene != null:
		var effect := impact_effect_scene.instantiate() as Node3D
		if effect != null:
			get_tree().current_scene.add_child(effect)
			effect.global_position = global_position
	queue_free()
