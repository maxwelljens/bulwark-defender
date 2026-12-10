class_name LootTable
extends Resource
## Weighted loot definition: roll() picks one ItemData by relative weight.

@export var entries: Array[LootEntry] = []


## Weighted random pick; null when the table is empty or every weight is zero.
func roll() -> ItemData:
	var total := 0.0
	for entry in entries:
		total += maxf(entry.weight, 0.0) if entry != null else 0.0
	if total <= 0.0:
		return null
	var pick := randf() * total
	for entry in entries:
		if entry == null or entry.weight <= 0.0:
			continue
		if pick < entry.weight:
			return entry.item_data
		pick -= entry.weight
	return null
