class_name ItemData
extends Resource
## Static definition of a lootable/equippable thing. Runtime state lives on Item.

enum Rarity { COMMON, AVERAGE, RARE, SPEC_OPS, LEGENDARY }
enum EquipmentSlot { NONE, PRIMARY, SECONDARY, VEST, BACKPACK }

const RARITY_LABELS := ["Common", "Average", "Rare", "Spec-Ops", "Legendary"]

@export var display_name: String
@export_multiline var description: String
@export var rarity: Rarity = Rarity.COMMON
@export var weight: float
@export var icon: Texture2D
@export var model_scene: PackedScene
@export var equipment_slot: EquipmentSlot = EquipmentSlot.NONE


func rarity_label() -> String:
	return RARITY_LABELS[rarity]


func type_label() -> String:
	return "Item"
