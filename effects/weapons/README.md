# Weapon effects

Authoring notes for the muzzle, ejection, and fire-sound effects used by
weapons. Everything is data-driven: a `WeaponData` resource points at two
transient scenes and an audio stream, and `WeaponVisual.play_fire_effects()`
spawns them at the equipped weapon's sockets. The public
`PlayerModel.play_fire_effects()` hook simply delegates to the mounted wrapper.

| File | Purpose |
| --- | --- |
| `effects/weapons/xm_90_muzzle_effect.tscn` | Flash mesh, particles, and light; `lifetime = 0.45` |
| `effects/weapons/xm_90_ejection_effect.tscn` | Casing particles; `lifetime = 1.2` |
| `models/weapons/xm_90_visual.tscn` | `WeaponVisual` wrapper: model, sockets, and the mounted weapon's data |
| `audio/shots/xm_90_fire.tres` | `AudioStreamRandomizer` pool for the shot |

A shot spawns both effect scenes and a transient audio voice under the current
scene at the weapon's `Muzzle` and `EjectionPort` world transforms, so dropping
or switching the weapon cannot cut a shot short.

## Copying a scene

1. Duplicate the `.tscn` in the FileSystem dock and keep it in
   `effects/weapons/`.
2. On the new root, confirm the `OneShotEffect3D` script is attached and that
   `particle_nodes` still points at the emitters you kept. Renaming tracked
   nodes can leave a dead path; reassign it in the Inspector.
3. Rebuild the look with particles, meshes, and lights. Give every tracked
   emitter `one_shot = true`; save `emitting = true` so the Editor previews it,
   though `OneShotEffect3D` restarts one-shot emitters at runtime regardless.
   Set `lifetime` to cover anything that cannot report completion. Keep an
   enlarged `visibility_aabb` on particles, as both XM-90 scenes do, or
   emitters can be culled near the screen edge.
4. Assign the scene to `WeaponData.muzzle_effect_scene` or
   `WeaponData.ejection_effect_scene`.

## What `OneShotEffect3D` expects

`OneShotEffect3D` (`scripts/one_shot_effect_3d.gd`) is the root of every effect
scene. It frees itself; do not add another `queue_free()`.

- `particle_nodes` is the only tracked component array. A one-shot emitter is
  tracked and restarted in `_ready()`, so a burst runs even if the saved
  `emitting` flag is false (`emitting = true` is still recommended for Editor
  preview). A non-one-shot emitter is set emitting but not waited on. Anything
  untracked is cut off when `lifetime` expires.
- `lifetime` is a minimum, not a timeout. It starts at `_ready`; the root
  frees only once the timer has elapsed **and** every tracked node has
  finished. Use it to cover static visuals such as the muzzle flash mesh and
  light.
- `cleanup_delay` adds an extra wait after both conditions are met.
- There is no fade. The XM-90 muzzle's `Flash` mesh and `FlashLight` simply
  disappear when the root frees at `lifetime`.
- Empty entries are ignored; an effect with nothing tracked is freed after
  `lifetime`.
- When hand-editing scene text, keep `node_paths=PackedStringArray(...)` on the
  root. Without it the arrays silently resolve to `null`.

## Sockets and markers

`models/weapons/xm_90_visual.tscn` wraps `models/blaster-d.glb` in a
`WeaponVisual` root. `Muzzle` and `EjectionPort` are siblings of `Model`, so
marker transforms use the wrapper's space — the same origin as the gun, since
`Model` has no offset. The wrapper stores the equipped `WeaponData`, so there
is no audio node to assign.

- `Muzzle`: barrel tip. The XM-90 value is `(0, 0.02, -0.42)`. The muzzle
  particles travel along `(0, 0, -1)`, so keep the marker's -Z pointing down
  the barrel; rotating the marker rotates the effect. Shot audio uses this
  marker's position.
- `EjectionPort`: right side of the receiver. The XM-90 value is
  `(0.08, 0.05, 0.05)`. Casing direction is authored in the effect scene
  (`Vector3(1, 1.2, 0)`) and rotated by the marker, so rotate this marker to
  change the throw.
- Select a marker in the 3D viewport and move it while looking at `Model`.
  Keep marker scale at `1`.
- An unassigned marker falls back to the wrapper origin
  (`get_muzzle_transform()` / `get_ejection_transform()`).

## Fire sound

`audio/shots/xm_90_fire.tres` is an `AudioStreamRandomizer` over `rifle1.mp3`,
`rifle2.mp3`, and `rifle3.ogg`, using random playback, `random_pitch = 1.04`
and `random_volume_offset_db = 1.0`.

- Edit the pool in the Inspector with `Streams Count` and `Stream N/Stream`.
- Replace the shot entirely by pointing `WeaponData.fire_sound` at another
  `AudioStream`, randomizer or single sample.
- Per-weapon settings live on `WeaponData`: `fire_volume_db` and
  `fire_max_distance`.
- Each accepted shot creates a transient world-parented `AudioStreamPlayer3D`
  at the muzzle with `max_polyphony = 1`. It frees itself on `finished`, so a
  shot's sound lives and dies with its visuals and survives weapon switching.
- Settings are read from the data resource per shot, so edits apply without
  restarting the scene.

## Pointing `WeaponData` at the effects

Open `data/items/xm_90.tres` and use the **Effects** group:

- `muzzle_effect_scene`
- `ejection_effect_scene`
- `fire_sound`
- `fire_volume_db`, `fire_max_distance`

Drag scenes from the FileSystem dock onto the scene fields. A new weapon needs
its own `.tres` and a `model_scene` rooted at `WeaponVisual`. A model scene that
is not a `WeaponVisual` produces no effects and warns once when equipped.

## Temporary fire trigger

The `fire` action is bound to left mouse button in `project.godot` → Input Map.
The Player's `WeaponEffects` node (`entities/player/player_weapon_effects.gd`)
listens in `_unhandled_input` and calls:

```gdscript
model.play_fire_effects()
```

- Effects only: no ammo use, cooldown, hitscan, damage, recoil, or reload. An
  empty magazine still flashes.
- Requires an equipped weapon whose `model_scene` is a `WeaponVisual`. With
  nothing equipped, nothing happens.
- Clicks over UI controls are consumed by the UI; clicks elsewhere still
  trigger, including while the inventory is open.
- When real firing exists, call `PlayerModel.play_fire_effects()` (or
  `WeaponVisual.play_fire_effects()` directly) and replace this node. Keep the
  effect scenes and data fields.

To try it, open `levels/test_level.tscn`, pick up the item with **E** (a weapon
with a free slot is auto-equipped and becomes active), then left-click.
