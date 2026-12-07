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


## Sets flight direction and the damage values for this shot.
func launch(direction: Vector3, speed: float, hit_damage: float, crit_multiplier: float) -> void:
	damage = hit_damage
	critical_multiplier = crit_multiplier
	linear_velocity = direction.normalized() * speed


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
