class_name HudSFX
extends AudioStreamPlayer
## One-shot HUD event sounds for inventory interaction.
##
## Streams are inspector-assigned (an `AudioStreamRandomizer` is valid); an
## unassigned stream makes that event a silent no-op.


@export_category("Sounds")
@export var open_sound: AudioStream
@export var close_sound: AudioStream
@export var equip_sound: AudioStream
@export var unequip_sound: AudioStream
@export var hold_sound: AudioStream
@export var place_sound: AudioStream
@export var drop_sound: AudioStream


func play_open() -> void:
	_play(open_sound)


func play_close() -> void:
	_play(close_sound)


func play_equip() -> void:
	_play(equip_sound)


func play_unequip() -> void:
	_play(unequip_sound)


func play_hold() -> void:
	_play(hold_sound)


func play_place() -> void:
	_play(place_sound)


func play_drop() -> void:
	_play(drop_sound)


func _play(sound: AudioStream) -> void:
	if sound == null:
		return
	stream = sound
	play()
