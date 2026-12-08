class_name ImpactData
extends Resource
## Impact presentation for one `impact_surface` value.
##
## The projectile resolves the metadata of the body it hit (walking up its
## parents, exactly like `footstep_surface`) into one of these entries. Every
## part is optional: a missing scene or sound is simply not played.

## The `impact_surface` metadata value this entry serves, e.g. &"concrete".
@export var surface: StringName
## Transient scene spawned at the impact point (dust, splinters, sparks).
@export var effect_scene: PackedScene
## Impact sample; an AudioStreamRandomizer pool gives variety.
@export var sound: AudioStream
@export var volume_db: float = 0.0
