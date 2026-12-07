@icon("res://addons/at-icons/node3d/speech_bubble_exclamation.svg")
class_name ZombieSpeech3D
extends AudioStreamPlayer3D
## Chance- and delay-gated zombie vocalisations.
##
## Delays keep a group of zombies from speaking in lockstep; the
## AudioStreamRandomizer pools handle pitch and volume variation.

enum Event { SPOTTED, ATTACK, DAMAGE, DEATH }

@export_category("Streams")
@export var spotted: AudioStreamRandomizer
@export var attack: AudioStreamRandomizer
@export var damage: AudioStreamRandomizer
@export var death: AudioStreamRandomizer

@export_category("Behaviour")
## Probability that an event produces speech, per event.
@export var chances: Dictionary[Event, float] = {
	Event.SPOTTED: 0.7,
	Event.ATTACK: 0.25,
	Event.DAMAGE: 0.6,
	Event.DEATH: 1.0,
}
## Random delay range in seconds, per event.
@export var delays: Dictionary[Event, Vector2] = {
	Event.SPOTTED: Vector2(0.0, 0.35),
	Event.ATTACK: Vector2(0.0, 0.2),
	Event.DAMAGE: Vector2(0.0, 0.25),
	Event.DEATH: Vector2(0.0, 0.3),
}


func play_event(event: Event) -> void:
	var pool := _stream_for(event)
	if pool == null or randf() > float(chances.get(event, 1.0)):
		return
	var window: Vector2 = delays.get(event, Vector2.ZERO)
	var delay := randf_range(window.x, window.y)
	if delay <= 0.0:
		_play(pool)
	else:
		get_tree().create_timer(delay).timeout.connect(_play.bind(pool))


func _stream_for(event: Event) -> AudioStreamRandomizer:
	match event:
		Event.SPOTTED:
			return spotted
		Event.ATTACK:
			return attack
		Event.DAMAGE:
			return damage
		Event.DEATH:
			return death
	return null


func _play(pool: AudioStreamRandomizer) -> void:
	if not is_inside_tree():
		return
	stream = pool
	play()
