class_name ZombieSoundEffects3D
extends AudioStreamPlayer3D
## Zombie combat sound effects. Unassigned pools play nothing.

@export var attack: AudioStreamRandomizer
@export var hit: AudioStreamRandomizer
@export var death: AudioStreamRandomizer


func play_attack() -> void:
	_play(attack)


func play_hit() -> void:
	_play(hit)


func play_death() -> void:
	_play(death)


func _play(pool: AudioStreamRandomizer) -> void:
	if pool == null:
		return
	stream = pool
	play()
