class_name ZombieHitbox
extends StaticBody3D
## Critical (head) hurtbox marker, hit by crosshair rays only.
##
## The projectile never touches this layer. PlayerWeapon checks the cursor ray
## against it at impact and authorises the critical hit on the zombie body.

@export var critical: bool = false


func is_critical_hitbox() -> bool:
	return critical
