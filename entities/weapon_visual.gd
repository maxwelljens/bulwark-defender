class_name WeaponVisual
extends Node3D
## Owned weapon scene: model, muzzle/ejection sockets, and the presentation of
## one shot, a magazine eject and the reload voices. PlayerModel configures it
## on equip and delegates firing to it.
##
## The magazine-eject effect is fixed here rather than a WeaponData field: it is
## the same drop for every firearm.

## Spent-magazine body spawned at the ejection socket when a reload starts.
const MAGAZINE_EJECT_SCENE := preload("res://effects/weapons/magazine_eject.tscn")

@export_category("Nodes")
## World-space origin for the muzzle effect and the shot audio.
@export var muzzle: Marker3D
## World-space origin for ejected casings and dropped magazines.
@export var ejection_port: Marker3D

var _weapon_data: WeaponData


## Stores the data that drives this weapon's whole presentation. Called on equip.
func configure(data: WeaponData) -> void:
	_weapon_data = data


## Spawns the muzzle/ejection effects and a transient shot voice at the
## sockets. The single effect-composition point for future firing code.
func play_fire_effects() -> void:
	if _weapon_data == null:
		return
	var tree := get_tree()
	if tree == null:
		return
	# World-parented so switching or freeing the weapon cannot cut a shot short.
	var parent: Node = tree.current_scene
	if parent == null:
		parent = tree.root
	var muzzle_transform := get_muzzle_transform()
	_spawn_effect(_weapon_data.muzzle_effect_scene, muzzle_transform, parent)
	_spawn_effect(_weapon_data.ejection_effect_scene, get_ejection_transform(), parent)
	_play_fire_sound(muzzle_transform.origin)


func _spawn_effect(scene: PackedScene, origin: Transform3D, parent: Node) -> void:
	if scene == null:
		return
	var effect := scene.instantiate() as Node3D
	if effect == null:
		return
	parent.add_child(effect)
	effect.global_transform = origin


## Plays a one-shot reload sample (start or complete) at the muzzle, using the
## same transient world-parented voice as a shot so switching cannot cut it.
func play_reload_sound(sound: AudioStream) -> void:
	if sound == null:
		return
	var voice := _spawn_voice(sound, get_muzzle_transform().origin)
	if voice == null:
		return
	voice.volume_db = _weapon_data.fire_volume_db if _weapon_data != null else 0.0
	voice.max_distance = _weapon_data.fire_max_distance if _weapon_data != null else 80.0


## Drops a spent magazine out of the ejection socket. Parented to the current
## scene like a shot's effects so a weapon switch cannot free it mid-flight.
func play_magazine_eject() -> void:
	var tree := get_tree()
	if tree == null:
		return
	var parent: Node = tree.current_scene
	if parent == null:
		parent = tree.root
	var magazine := MAGAZINE_EJECT_SCENE.instantiate() as MagazineEject
	if magazine == null:
		return
	parent.add_child(magazine)
	# Positioned after entering the tree, so launch() reads the socket basis.
	magazine.global_transform = get_ejection_transform()
	magazine.launch()


func _play_fire_sound(position: Vector3) -> void:
	if _weapon_data == null or _weapon_data.fire_sound == null:
		return
	var voice := _spawn_voice(_weapon_data.fire_sound, position)
	if voice == null:
		return
	voice.volume_db = _weapon_data.fire_volume_db
	voice.max_distance = _weapon_data.fire_max_distance


## Transient world-parented 3D voice; one polyphony, freed when it finishes.
func _spawn_voice(sound: AudioStream, position: Vector3) -> AudioStreamPlayer3D:
	var tree := get_tree()
	if tree == null:
		return null
	var parent: Node = tree.current_scene
	if parent == null:
		parent = tree.root
	var voice := AudioStreamPlayer3D.new()
	voice.stream = sound
	voice.max_polyphony = 1
	parent.add_child(voice)
	voice.global_position = position
	voice.finished.connect(voice.queue_free)
	voice.play()
	return voice


## Falls back to this wrapper's transform when the socket is absent.
func get_muzzle_transform() -> Transform3D:
	return muzzle.global_transform if muzzle != null else global_transform


## Falls back to this wrapper's transform when the socket is absent.
func get_ejection_transform() -> Transform3D:
	return ejection_port.global_transform if ejection_port != null else global_transform
