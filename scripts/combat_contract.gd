class_name CombatContract
extends RefCounted
## Duck-typed combat conventions shared by the firing code and its projectiles.
##
## Projectile receives the impact body and walks up to the nearest ancestor that
## answers take_damage(amount, critical). PlayerWeapon authorises criticals from
## live crosshair state through the projectile's critical_check hook, so both
## sides must agree on which node is the damage target: a head hitbox and the
## body under it belong to the same zombie only if their damage targets match.

## Group whose members answer notify_noise(position, radius).
const ZOMBIE_GROUP := &"zombies"
const NOTIFY_NOISE := &"notify_noise"
const TAKE_DAMAGE := &"take_damage"
const IS_CRITICAL_HITBOX := &"is_critical_hitbox"


## Nearest ancestor of node that owns damage (the Zombie), or null.
static func find_damage_target(node: Node) -> Node:
	while node != null and not node.has_method(TAKE_DAMAGE):
		node = node.get_parent()
	return node


## Whether node opts into the critical-hitbox protocol and marks itself critical.
static func is_critical_hitbox(node: Object) -> bool:
	return node != null and node.has_method(IS_CRITICAL_HITBOX) \
		and bool(node.call(IS_CRITICAL_HITBOX))
