class_name ItemData
extends Resource
## Static definition of a lootable/equippable thing. Runtime state lives on Item.

enum Rarity { COMMON, AVERAGE, RARE, SPEC_OPS, LEGENDARY }
enum EquipmentSlot { NONE, PRIMARY, SECONDARY, VEST, BACKPACK }

const RARITY_KEYS := ["RARITY_COMMON", "RARITY_AVERAGE", "RARITY_RARE", "RARITY_SPEC_OPS", "RARITY_LEGENDARY"]

@export var display_name: String
@export_multiline var description: String
@export var rarity: Rarity = Rarity.COMMON
## Authored weight in kilograms; MagazineData's is the full-magazine weight and
## Item.get_weight() scales it by the live rounds.
@export var weight: float
@export var icon: Texture2D
@export var model_scene: PackedScene
@export var equipment_slot: EquipmentSlot = EquipmentSlot.NONE
## Right-clicking the item in the inventory consumes it.
@export var consumable: bool = false


## Future use-effect hook (e.g. a medkit's heal), called before the item is
## removed and freed.
func consume(_item: Item) -> void:
	pass


func rarity_label() -> String:
	return tr(RARITY_KEYS[rarity])


func type_label() -> String:
	return tr("TYPE_ITEM")


## Translation key prefix for authored item text: <PREFIX>_NAME_<ID> and
## <PREFIX>_DESC_<ID>, where <ID> is the display name without spaces or hyphens.
func key_prefix() -> String:
	return "I"


func name_text() -> String:
	return _keyed_text("NAME", display_name, display_name)


func description_text() -> String:
	return _keyed_text("DESC", description, display_name)


## A missing CSV row falls back to the authored text, so new items stay readable
## until they are translated.
func _keyed_text(field: String, authored: String, id_source: String) -> String:
	var key := "%s_%s_%s" % [key_prefix(), field, _key_id(id_source)]
	var translated_text := tr(key)
	return translated_text if translated_text != key else tr(authored)


## Key id: the authored value uppercased without spaces, hyphens or dots, so
## "XM-90" reads W_DESC_XM90 and "6.5mm" reads W_CALIBER_65MM.
static func _key_id(text: String) -> String:
	return text.to_upper().replace(" ", "").replace("-", "").replace(".", "")
