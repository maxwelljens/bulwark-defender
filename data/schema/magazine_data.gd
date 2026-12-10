class_name MagazineData
extends ItemData
## ItemData for a detachable magazine. Runtime rounds live on the Item; the
## authored weight is the FULL-magazine weight and Item.get_weight() scales it.

## Must match WeaponData.caliber for the round to feed that weapon.
@export var caliber: String
@export var max_rounds: int = 30


## Magazine strings use the M_ prefix, e.g. M_DESC_65MMMAGAZINE.
func key_prefix() -> String:
	return "M"
