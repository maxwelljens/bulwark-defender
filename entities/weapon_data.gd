class_name WeaponData
extends ItemData
## ItemData for firearms. The attachment transform places the model in the hand socket.

@export var caliber: String
@export var magazine_size: int

@export_group("Attachment")
@export var attachment_position: Vector3
@export var attachment_rotation_degrees: Vector3
@export var attachment_scale: Vector3 = Vector3.ONE


func type_label() -> String:
	return caliber
