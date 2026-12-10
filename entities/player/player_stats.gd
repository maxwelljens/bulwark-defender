@icon("res://addons/at-icons/node/heart.svg")
class_name PlayerStats
extends Node
## Single owner of the player's vitals: health, stamina and the encumbrance
## penalties that feed them.
##
## Deliberately has no passive health regeneration and no status-effect system
## yet. `inflict_status` is the wiring point for future effects (bleeding
## first); a future status list will store them and tick damage through
## `take_damage`. Movement-speed application is the controller's job (it reads
## `speed_multiplier()`), and rendering is the HUD's job (it follows the
## signals).

signal health_changed(current: float, max_value: float)
signal stamina_changed(current: float, max_value: float)
## Emitted for every non-zero damage application, before health_changed.
signal damaged(amount: float, critical: bool, source: StringName)
signal died
## Minimal status wiring; bleeding is the first planned consumer.
signal status_added(status: StringName, potency: float)

@export_category("Health")
@export var max_health: float = 100.0
## Health ratio below which the low-health speed penalty applies.
@export var low_health_threshold: float = 0.15
@export var low_health_speed_multiplier: float = 0.5

@export_category("Stamina")
@export var max_stamina: float = 100.0
@export var stamina_drain_per_second: float = 22.0
@export var stamina_recovery_per_second: float = 18.0
## Seconds without sprinting before recovery starts.
@export var stamina_recovery_delay: float = 1.2
## Stamina ratio below which the exhausted speed penalty applies.
@export var exhausted_threshold: float = 0.10
@export var exhausted_speed_multiplier: float = 0.65

@export_category("Encumbrance")
## Carried weight source; null means no encumbrance penalty.
@export var inventory: PlayerInventory
## Sprint drain multiplier at full carrying capacity.
@export var max_encumbrance_drain_multiplier: float = 2.0
## Stamina recovery multiplier at full carrying capacity.
@export var min_encumbrance_recovery_multiplier: float = 0.4

var health: float
var stamina: float
var is_dead: bool = false

var _recovery_delay_left := 0.0


func _ready() -> void:
	health = max_health
	stamina = max_stamina
	health_changed.emit(health, max_health)
	stamina_changed.emit(stamina, max_stamina)


## THE damage entry point: player melee, future bleed ticks and medical items
## that harm all resolve here. source is free-form (&"melee", &"bleed", ...).
func take_damage(amount: float, critical := false, source: StringName = &"") -> void:
	if is_dead or amount <= 0.0:
		return
	health = maxf(health - amount, 0.0)
	damaged.emit(amount, critical, source)
	health_changed.emit(health, max_health)
	if health <= 0.0:
		is_dead = true
		died.emit()


## Future medical-item hook. Nothing calls this passively: there is no regen.
func heal(amount: float) -> void:
	if is_dead or amount <= 0.0:
		return
	health = minf(health + amount, max_health)
	health_changed.emit(health, max_health)


## Minimal status wiring: currently only announces the status. Bleeding is the
## first planned consumer; its ticks will call take_damage(&"bleed").
func inflict_status(status: StringName, potency := 1.0) -> void:
	status_added.emit(status, potency)


func can_sprint() -> bool:
	return not is_dead and stamina > 0.0


## Drains while sprinting and recovers after the delay otherwise. Call once per
## physics frame with the player's sprint intent: holding sprint with no stamina
## left blocks recovery, so the walk/sprint state does not flicker at zero.
func update_stamina(delta: float, sprinting: bool) -> void:
	if is_dead:
		return
	var previous := stamina
	if sprinting:
		if can_sprint():
			stamina = maxf(stamina - stamina_drain_per_second * drain_multiplier() * delta, 0.0)
			_recovery_delay_left = stamina_recovery_delay
	elif _recovery_delay_left > 0.0:
		_recovery_delay_left -= delta
	elif stamina < max_stamina:
		stamina = minf(stamina + stamina_recovery_per_second * recovery_multiplier() * delta, max_stamina)
	if stamina != previous:
		stamina_changed.emit(stamina, max_stamina)


## Lowest active movement penalty, 1.0 when none applies.
func speed_multiplier() -> float:
	var multiplier := 1.0
	if health_ratio() < low_health_threshold:
		multiplier = minf(multiplier, low_health_speed_multiplier)
	if stamina_ratio() < exhausted_threshold:
		multiplier = minf(multiplier, exhausted_speed_multiplier)
	return multiplier


func health_ratio() -> float:
	return clampf(health / maxf(max_health, 1.0), 0.0, 1.0)


func stamina_ratio() -> float:
	return clampf(stamina / maxf(max_stamina, 1.0), 0.0, 1.0)


## 0..1 carried weight ratio; 0 when no inventory is bound.
func encumbrance_ratio() -> float:
	if inventory == null or inventory.max_weight <= 0.0:
		return 0.0
	return clampf(inventory.get_total_weight() / inventory.max_weight, 0.0, 1.0)


func drain_multiplier() -> float:
	return lerpf(1.0, max_encumbrance_drain_multiplier, encumbrance_ratio())


func recovery_multiplier() -> float:
	return lerpf(1.0, min_encumbrance_recovery_multiplier, encumbrance_ratio())
