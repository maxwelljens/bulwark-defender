class_name PlayerSFX
extends AudioStreamPlayer
## Player event sounds.
##
## Streams are inspector-assigned (an `AudioStreamRandomizer` is valid); an
## unassigned stream makes that event a silent no-op.


@export_category("Sounds")
@export var hurt_sound: AudioStream
@export var pickup_sound: AudioStream
@export var death_sound: AudioStream


func play_hurt() -> void:
	_play(hurt_sound)


func play_pickup() -> void:
	_play(pickup_sound)


func play_death() -> void:
	_play(death_sound)


func _play(sound: AudioStream) -> void:
	if sound == null:
		return
	stream = sound
	play()
