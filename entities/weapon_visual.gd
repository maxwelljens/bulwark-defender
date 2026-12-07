class_name WeaponVisual
extends Node3D
## Owned weapon scene: model, muzzle/ejection sockets, and the presentation of
## one shot. PlayerModel configures it on equip and delegates firing to it.

@export_category("Nodes")
## World-space origin for the muzzle effect and the shot audio.
@export var muzzle: Marker3D
## World-space origin for ejected casings.
@export var ejection_port: Marker3D

var _weapon_data: WeaponData


## Stores the data that drives this weapon's whole presentation. Called on equip.
func configure_fire_audio(data: WeaponData) -> void:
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
	_play_fire_sound(muzzle_transform.origin, parent)


func _spawn_effect(scene: PackedScene, origin: Transform3D, parent: Node) -> void:
	if scene == null:
		return
	var effect := scene.instantiate() as Node3D
	if effect == null:
		return
	parent.add_child(effect)
	effect.global_transform = origin


func _play_fire_sound(position: Vector3, parent: Node) -> void:
	if _weapon_data.fire_sound == null:
		return
	var voice := AudioStreamPlayer3D.new()
	voice.stream = _weapon_data.fire_sound
	voice.volume_db = _weapon_data.fire_volume_db
	voice.max_distance = _weapon_data.fire_max_distance
	voice.max_polyphony = 1
	parent.add_child(voice)
	voice.global_position = position
	voice.finished.connect(voice.queue_free)
	voice.play()


## Falls back to this wrapper's transform when the socket is absent.
func get_muzzle_transform() -> Transform3D:
	return muzzle.global_transform if muzzle != null else global_transform


## Falls back to this wrapper's transform when the socket is absent.
func get_ejection_transform() -> Transform3D:
	return ejection_port.global_transform if ejection_port != null else global_transform
