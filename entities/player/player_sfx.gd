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

@export_group("Active Reload")
## One-shot sting for an active reload landed inside the notch.
@export var active_reload_success_sound: AudioStream
## One-shot sting for an active reload attempt that missed the notch.
@export var active_reload_fail_sound: AudioStream
## Bed played through the extended tail of a failed reload; set the stream to
## loop. It shares this player with the stings, so when assigned it takes over
## from the fail sting immediately.
@export var reload_fail_loop_sound: AudioStream


func play_hurt() -> void:
	_play(hurt_sound)


func play_pickup() -> void:
	_play(pickup_sound)


func play_death() -> void:
	_play(death_sound)


func play_active_reload_success() -> void:
	_play(active_reload_success_sound)


func play_active_reload_fail() -> void:
	_play(active_reload_fail_sound)


## Starts the failed-reload tail bed. No-op without an assigned loop stream.
func start_reload_fail_loop() -> void:
	if reload_fail_loop_sound == null:
		return
	stream = reload_fail_loop_sound
	play()


## Stops the tail bed if it is the stream currently playing.
func stop_reload_fail_loop() -> void:
	if playing and stream == reload_fail_loop_sound:
		stop()


func _play(sound: AudioStream) -> void:
	if sound == null:
		return
	stream = sound
	play()
