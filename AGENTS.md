# Bulwark Defender — Agent Guide

## Game vision

**Bulwark Defender** is a top-down/isometric shooter named after **Bulwark**, an
ArmA 3 map the project owner enjoyed. The connection is inspirational, not a
requirement to recreate ArmA or its military-simulation complexity.

The design distils the synergy the owner found most fun in that map:

1. **Wave defence** against enemies.
2. **Base-building** as part of preparing and surviving those waves.
3. **Battle Royale-like looting**, especially searching houses, being confined
   to a relatively small area of the map, and starting with nothing on the
   first wave.

Zombie characters will be part of the game. Being able to see and understand
threats inside buildings is important. Some form of **inventory system** is
also expected. The moment-to-moment design will likely blend **arcade and
tactical gameplay** rather than sitting entirely in either camp.

The exact feature set is intentionally unresolved. Treat the points above as
design pillars, not as a rigid roadmap or permission to invent a large feature
matrix. The goal is to extract the fun of Bulwark into a dramatically smaller,
focused game.

### Scope guidance for agents

- Prefer the smallest complete, playable implementation over broad frameworks.
- Prove first-pass mechanics with simple systems before adding sophistication.
- Do not add ArmA-like simulation depth merely because of the inspiration.
- Keep wave defence, building, looting, and inventory considerations compatible
  with one another; their synergy is the reason for the project.
- Reuse entity-independent systems for the player, zombies, loot, and future
  points of interest instead of building one-off equivalents.

## Technology and current state

- **Engine:** Godot **4.7.2**, available at `/usr/bin/godot`.
- **Language:** GDScript; scenes are `.tscn` resources.
- **Renderer:** Forward Plus.
- **Physics:** Jolt Physics.
- **Main test scene:** `levels/test_level.tscn`.
- The project currently has a working player controller, animated model,
  orthographic aerial camera, generated asset collision, occluded-entity
  outlines, terrain-aware player footsteps, a cursor-directed player vision
  cone with fog-of-war dimming, and a first-pass loot, inventory, HUD,
  shooting, weapon-effects and per-surface impact flow, with CSV-backed
  Polish/English localization.
- The asset pipeline was applied to **455 GLB assets** during initial setup.
  Revalidate after relevant changes rather than treating that count as a test.

## Project map

| Path | Purpose |
| --- | --- |
| `project.godot` | Renderer, Jolt, input actions, plugin enablement, physics layer names |
| `entities/player/player.tscn` | Player body, collision, camera, model, HUD, inventory, interaction, weapon, vision, and stats nodes |
| `entities/player/player_controller.gd` | Movement, stamina-gated sprint, mouse aim, damage entry, death reset, and locomotion clip selection |
| `entities/player/player_model.gd` | `PlayerModel` scene API: animation, facing, weapon mounting, and fire/reload/eject delegation |
| `entities/player/player_model.tscn` | Imported soldier wrapper, occluded-outline component, and right-arm weapon socket |
| `entities/player/player_footsteps.gd` | Non-positional player footsteps: audio stream, surface pools and playback |
| `entities/player/player_inventory.gd` | Compact grid, equipment slots, weight, retained-item pickup/drop/move, consume untracking, and calibre reserve draws |
| `entities/player/player_interaction.gd` | Hover raycast, pickup input, active weapon synchronization, and pickup sound |
| `entities/player/player_sfx.gd` | `PlayerSFX`: hurt, death, pickup and reload feedback sounds; unassigned streams stay silent |
| `entities/player/player_stats.gd` | `PlayerStats`: health/stamina owner, damage entry, death signal, encumbrance modifiers, minimal status hook |
| `entities/player/player_weapon.gd` | Hold-to-fire controller: magazine rounds, cooldown, physical projectiles, headshot lock, and the reload/active-reload state machine |
| `entities/player/player_vision.gd` | `PlayerVision`: cursor-aim heading, eye-height physics ray fan, `VisionMask` updates, and lit-region gating of `VisionGate` entities |
| `entities/combat/projectile.gd` / `projectile.tscn` | Physical bullet body: +X-nose flight orientation, impact damage, per-surface `impact_surface` presentation, nearest-ancestor `take_damage` resolution, impact-time `critical_check` authorisation, lifetime |
| `entities/hostile/zombie.gd` / `zombie.tscn` | Zombie AI: sensing, navigation, melee strike, damage handling, death and death dissolve |
| `entities/hostile/zombie_hitbox.gd` | Critical head hurtbox on the hostile_head layer, read by crosshair rays only |
| `entities/hostile/footsteps_3d.gd` | Positional zombie footsteps: audio stream, surface pools and playback |
| `entities/hostile/speech_3d.gd` / `sound_effects_3d.gd` | Chance/delay-gated zombie speech and combat sound effects |
| `entities/loot/item.gd` / `entities/loot/item.tscn` | World loot `RigidBody3D`; builds its model from `ItemData` (editor model preview), retains magazine state and gold rounds, and weights magazines by rounds left |
| `entities/loot/crate.gd` / `entities/loot/crate.tscn` | Interactable loot crate: variant model, lid animation, ballistic item deploy, `_roll_loot` extension point, editor preview (variant model + facing/arc marker) |
| `entities/loot/loot_spawner.gd` / `entities/loot/loot_spawner.tscn` | `LootSpawner`: weighted rolls at its position, startup spawn, XZ scatter, editor marker (radius/height) + icon, `spawned(item)` signal |
| `data/schema/item_data.gd` / `weapon_data.gd` | Data-driven item and firearm definitions, including consumable use and reload tuning |
| `data/schema/magazine_data.gd` | `MagazineData`: detachable magazine (calibre, `max_rounds`, full-weight authored) |
| `data/schema/loot_table.gd` / `loot_entry.gd` | `LootTable` / `LootEntry`: weighted item rolls |
| `data/schema/impact_data.gd` | `ImpactData`: per-surface projectile effect and sound definition |
| `entities/combat/weapon_visual.gd` | `WeaponVisual` wrapper API: muzzle/ejection sockets, weapon data, shot presentation, reload sound and magazine eject |
| `data/items/` | Item definition resources, currently `xm_90.tres` and `ammo_65mm.tres` |
| `data/loot/loot_table.tres` | Weighted loot table, currently one magazine entry |
| `effects/weapons/` | Muzzle and ejection effect scenes |
| `effects/weapons/magazine_eject.gd` / `.tscn` | `MagazineEject`: spent-magazine body launched from the ejection port, self-frees after `lifetime` |
| `effects/impacts/` | Placeholder per-surface impact effect scenes (`OneShotEffect3D` roots) |
| `effects/vision/vision_mask.gd` / `vision_mask.tscn` | `VisionMask` presenter: debug fan, top-down mask `SubViewport`, world-XZ dimming quad |
| `effects/vision/vision_dim.gdshader` | Depth-reconstructing world-XZ fog-of-war compositor |
| `ui/hud.gd` / `ui/hud.tscn` | Current-equipment delegation, health/stamina bars, hurt overlay, inventory window, loot tooltip, crosshair, and drop hint |
| `ui/current_equipment.gd` / `current_equipment.tscn` | `CurrentEquipment`: weapon readout, cartridge counter, reserve label and active-reload timer |
| `ui/hud_sfx.gd` | `HudSFX`: inventory event sounds (equip, unequip, hold, place, drop); unassigned streams stay silent |
| `ui/hurt_overlay.gd` | `HurtOverlay`: health-proportional damage vignette; peak alpha and fade scale with missing health |
| `ui/inventory_window.gd` | Inventory grid, equipment rows, native drag/drop, right-click use, and drop hint |
| `ui/loot_description.gd` / `ui/loot_description.tscn` | Cursor-following item tooltip with live magazine rounds and weight |
| `assets/ui/images/items/` | Item icon textures, currently `xm_90.png` |
| `locale/lang.csv` | Translation keys and `pl`/`en` text; imported as `lang.*.translation` |
| `scripts/occluded_outline.gd` | Reusable occluded-only outline component; per-type colour via its `outline_material` export |
| `scripts/glow_dissolve.gd` | `GlowDissolve`: death dissolve of a visual root via per-mesh `glow_dissolve.tres` overrides; emits `finished` |
| `scripts/hit_flash.gd` | `HitFlash`: red fresnel pulse on damage, inserted at the head of each mesh's `next_pass` chain |
| `scripts/gleam_overlay.gd` | `GleamOverlay`: persistent TIME-animated gleam for interactables, inserted the same way |
| `scripts/one_shot_effect_3d.gd` | `OneShotEffect3D` self-freeing root for transient effects |
| `scripts/combat_contract.gd` | `CombatContract`: shared damage-target and critical-hitbox conventions |
| `scripts/locale_text.gd` | `LocaleText`: locale-aware number text via the `DECIMAL_SEPARATOR` CSV row |
| `scripts/material_chain.gd` | `MaterialChain`: head-inserts per-surface overlays into duplicated `next_pass` chains, leaving outlines at the tail; owns teardown cleanup (`clear_installed`) |
| `scripts/player_aim.gd` | `PlayerAim`: cursor-ray, aim-plane and aim-target geometry for player code |
| `scripts/surface_footstep_tracker.gd` | `SurfaceFootstepTracker`: stride cadence and floor-surface lookup shared by the footstep adapters |
| `scripts/ui_control_utils.gd` | `UIControlUtils`: mouse-transparent Control subtrees and neutral empty-slot textures |
| `scripts/visibility_polygon.gd` | `VisibilityPolygon`: ordered XZ ray-fan endpoints and `is_inside_fan`; physics timing and rendering left to callers |
| `scripts/vision_gate.gd` | `VisionGate`: toggles an entity's visual root from the `vision_gated` group; rendering only |
| `shaders/outline.gdshader` | Stencil/depth-tested inverted-hull outline |
| `shaders/outline.tres` | Default red outline material and size; `outline_green.tres` and `outline_orange.tres` are colour variants |
| `shaders/fresnel_overlay.gdshader` / `fresnel_overlay.tres` | Red fresnel hit-flash overlay; the `level` uniform is the pulse dial |
| `shaders/highlight.gdshader` / `highlight.tres` | TIME-animated gleam overlay for interactables |
| `audio/footsteps/` | Footstep sample pools per surface |
| `audio/shots/` | Weapon fire sample pools, currently `xm_90_fire.tres` |
| `audio/hits/` | Impact sound pools; currently `flesh_impact.tres` |
| `assets/ui/` | Referenced UI icons, panel textures and images |
| `assets/fonts/` | Referenced fonts and their licences |
| `assets/reference/` | Previews and archived vendor packs; `.gdignore`d from Godot imports |
| `models/` | Imported GLB assets and their `.import` settings |
| `models/weapons/` | Imported weapon and magazine GLBs; runtime wrappers live in `entities/combat/` |
| `levels/test_level.tscn` | Current integration/test level |
| `collision_profiles.json` | Ordered asset-to-collision profile rules |
| `addons/collision_generator/` | Project-owned import pipeline and validation tooling |
| `CREDITS.md` | Asset attribution and credits |

`addons/asset_placer/`, `addons/at-icons/`, and `addons/csg_blockout/` are
third-party/editor tooling. Avoid changing them for project-code conventions.
`addons/collision_generator/` is project-owned tooling, but remains under the
user's `addons/` exemption for style migrations such as replacing `$` lookups.

Shared code in `scripts/` is either a `RefCounted` helper (`CombatContract`,
`LocaleText`, `MaterialChain`, `PlayerAim`, `SurfaceFootstepTracker`,
`UIControlUtils`, `VisibilityPolygon`) or a reusable node component
(`occluded_outline.gd`, `GlowDissolve`, `HitFlash`, `GleamOverlay`,
`OneShotEffect3D`, `VisionGate`). Each opens with a file-level doc comment
stating its responsibility and what it deliberately leaves to the caller; the
footstep adapters, for example, keep their audio player and name
`SurfaceFootstepTracker` as the owner of cadence. Entity and UI scripts call
these helpers rather than reimplementing the same geometry or bookkeeping.

## GDScript and scene conventions

### Node references

- Use `@export` node references for fixed relationships in **project code**,
  not `$...` lookups. This makes relationships visible in the Inspector.
- The user explicitly exempts `addons/` from that rule.
- Keep packed scenes encapsulated. A parent should reference an instance root
  and use its script API rather than reaching into its internal node hierarchy.
- Internal references belong to the scene that owns those internals. For
  example, `PlayerModel` owns its `AnimationPlayer`; the player controller only
  references `PlayerModel` and calls `play_clip()` and `face_toward()`.
- Runtime discovery can still be appropriate for genuinely dynamic work, such
  as enumerating imported meshes in `occluded_outline.gd`. Do not use that as a
  substitute for ordinary fixed scene references.

### Inspector organization

- Use `@export_category` for common or frequently adjusted variables so they
  remain immediately visible.
- Use `@export_group` for niche settings or discrete subsystems. Groups are
  furled by default and therefore require an extra click.
- Follow the official GDScript style guide: tabs, snake_case members, typed
  APIs and variables where practical, and focused documentation comments.

### Hand-editing `.tscn` files: critical serialization detail

In this Godot build, serialized node exports require the `node_paths` marker on
the node declaration. For example:

```text
[node name="Example" type="Node3D" node_paths=PackedStringArray("target")]
script = ExtResource("1_script")
target = NodePath("TargetRoot")
```

Without `node_paths=PackedStringArray(...)`, a hand-written `NodePath` property
can parse successfully yet silently resolve to `null`. The editor writes this
marker automatically. Prefer editor assignment when practical, and preserve
these markers during textual edits.

After adding a new `class_name`, trigger a project scan before relying on the
type in another script:

```bash
godot --headless --path . --import
```

Headless scripts do not reliably discover a new global class without that scan.

## Player controller invariants

- Movement is **WASD**, camera/screen-relative, with **Shift** to sprint.
- The camera is orthographic and uses a fixed aerial CRPG/twin-stick view,
  currently approximately 45° yaw and pitch with orthographic size 9.
- Mouse aim is the cursor ray intersected mathematically with the **XZ plane at
  the Player root's Y level** (`PlayerAim.plane_point`). It deliberately does
  **not** raycast against walls, props, or other visual geometry.
- Shots do not reuse that body-height point. `PlayerAim.aim_target` intersects
  the cursor ray with the plane at `body_y + aim_height_offset`, so the hit
  already sits on the raised plane; raising a body-height hit afterwards would
  shift its XZ under the angled orthographic camera.
- Do not yaw the Player root to face the cursor: the camera is its child and
  must retain a fixed view. Only the model rotates.
- `PlayerModel.forward_yaw_offset = PI` accounts for the soldier's native +Z
  facing and baked 180° yaw. Recheck this if replacing the character asset.
- The controller chooses idle/walk/sprint; `PlayerModel` owns the
  `AnimationPlayer`, looping, crossfades, playback speed, and smooth facing.
- The Player uses `collision_layer = 4` (numeric; physical layer 3, `player`)
  and `collision_mask = 19` (world, vehicles, and hostiles) so movement detects
  world geometry and hostiles. Check the actual scene before changing this;
  layer/mask mismatches previously made vehicles non-colliding.

## Health, stamina and death

`PlayerStats` (`entities/player/player_stats.gd`, the `Stats` node on the
Player root) is the single owner of vitals. Health and stamina cap at 100, and
there is **no passive health regeneration** — `heal()` is the hook future
medical items will call. It emits `health_changed`, `stamina_changed`,
`damaged(amount, critical, source)`, `died`, and `status_added`.

- `take_damage(amount, critical, source)` is THE damage entry: it clamps,
  emits `damaged` then `health_changed`, and emits `died` once at 0. Zombie
  melee routes through the controller's duck-typed `CombatContract`
  `take_damage`, which adds hit flash and hurt sound before forwarding to
  stats.
- Bleeding is wired but not implemented: `inflict_status(status, potency)`
  emits `status_added`, and a future bleed will live there and tick damage
  through `take_damage(..., &"bleed")`. There is no status list yet.
- Stamina drains while sprinting (22/s base) and recovers after
  `stamina_recovery_delay` (1.2 s) without sprinting (18/s base). Encumbrance
  — `total weight / max_weight` — scales the drain 1.0→2.0 and the recovery
  1.0→0.4. `can_sprint()` is false at 0 stamina, and holding sprint at 0 blocks
  recovery until released, so walk/sprint state cannot flicker.
- `speed_multiplier()` returns the lower of `exhausted_speed_multiplier`
  (0.65, stamina ratio < 0.10) and `low_health_speed_multiplier` (0.5, health
  ratio < 0.15). The controller applies it to the walk or sprint speed, gates
  sprint through `can_sprint()`, and calls `update_stamina()` every physics
  frame. All rates, thresholds and multipliers are exports.
- `HurtOverlay` (`ui/hurt_overlay.gd`, a HUD `TextureRect`) is rendering only:
  on `damaged` it snaps to a health-proportional peak alpha (0.12 at full
  health, 0.45 at 0) and tweens back to 0 over a health-proportional fade
  (0.6 s to 2.0 s), so lower health is both more visible and slower to clear.
  It rests at alpha 0 and ignores the mouse.
- `PlayerHUD.bind_stats(stats)` mirrors `bind_inventory`: it tracks
  `health_changed`/`stamina_changed` into the `HealthBar`/`StaminaBar`
  `ProgressBar`s and fires the hurt overlay from `damaged`. The Player root
  calls it in `_ready`; the HUD deliberately has no `stats` export.
- Death: at 0 health `_on_died` freezes movement and physics, calls
  `PlayerModel.play_death()` (the exported `death_clip`, played once; `_dead`
  makes `play_clip` and the fire overlay no-ops), plays
  `PlayerSFX.death_sound` (unassigned in the scene), and reloads the whole
  scene after `death_reset_delay` (3 s). The full reload is deliberate: level,
  zombies, crates, inventory and stats all reset.

## Items, inventory and HUD

Loot is data-driven. `ItemData` (`Resource`) holds the display name,
description, rarity, weight, icon, model scene, and equipment slot;
`WeaponData` extends it with caliber, magazine size, the attachment transform,
weapon effects, reload tuning, and combat tuning (damage, critical multiplier,
fire interval, projectile scene and speed, noise radius). Definitions live in
`data/items/` — currently `xm_90.tres` (XM-90, `blaster-d` wrapped by
`xm_90_visual.tscn`, Common, 4 kg, PRIMARY, 6.5mm, 25 rounds).

- `Item` (`entities/loot/item.tscn`) is a `RigidBody3D` in the `items` group. It
  instantiates `ItemData.model_scene` under its `Model` node and owns runtime
  state such as `rounds_in_magazine`.
- Item nodes are retained, never copied or recreated. Pickup reparents the
  existing `Item` into `PlayerInventory`; moving between grid and equipment only
  changes tracking; drop returns the same node to the world, thrown from
  `DropOrigin` rather than placed there. Magazine state therefore survives
  pickup, storage, equipping, and dropping.
- `PlayerInventory._release_to_world` treats `DropOrigin` as the release
  point: it restores physics, positions the item there, then sets
  `linear_velocity = facing * throw_speed + UP * throw_up_speed` plus a random
  spin scaled by `throw_spin`. The exports `throw_speed` (5.0),
  `throw_up_speed` (2.0) and `throw_spin` (6.0) sit under a "Throw" group for
  feel tuning. Facing comes from `PlayerModel.facing_direction()` — world XZ
  forward with `forward_yaw_offset` removed from the model yaw — wired through
  the inventory's `model` export. There is no placement raycast, so a release
  hugging geometry can still start inside a wall; the velocity usually frees
  it.
- `PlayerInventory.grid_capacity` (default **16**, i.e. 4x4) is authoritative:
  it bounds storage, valid drop tiles and the inventory window's tile count.
  `max_weight` defaults to **25 kg**. One item occupies one tile: there is no
  multi-tile footprint and no gear stat bonus.
- `can_move_to_grid` / `move_to_grid` and `can_move_to_equipment` /
  `move_to_equipment` are the typed drag/drop API. They validate ownership,
  tile bounds and slot fit, and the `move_*` calls report whether anything
  actually moved; the UI asks the inventory to validate and perform each move
  instead of deciding it from internal state.
- **Tab** toggles the inventory without pausing. **E** picks up the hovered
  item or opens a hovered crate. A second **E** within 0.3 s picks up the
  nearest item within 2.5 m when the sequence began with nothing hovered; a
  hovered target still takes priority. **1** and **2** switch between primary
  and secondary weapons.
- The inventory window uses Godot's native drag-and-drop. `item_template` is a
  `Panel` theme backdrop (`InventoryGrid/Item`); every tile gets an inset
  `Icon` `TextureRect` layer through `_icon_layer()` — reusing an authored
  child when present — with `ICON_MARGIN` (4.0) as the inset, so items draw
  over the panel and the backdrop stays visible around them. Empty slots put a
  `neutral_texture()` placeholder on the icon layer, using the cached
  `_empty_tile` for grid tiles. Tiles are rebuilt
  from `grid_capacity` in `_ready` and on rebind, with the authored template
  always first, so the grid follows the data and binding before `_ready` no
  longer doubles tiles. Dropping on a valid grid tile or equipment slot moves
  the item. Releasing outside the window drops it into the world; a rejected
  drop inside the panel keeps it.
- `DropInfo` (a `Panel` under the HUD root) is hidden by default and shown at
  drag start, with its Label using the `UI_DROP_INFO` key; it hides again on
  drag end. `InventoryWindow.drop_info` is the export.
- Equipment slots (primary and secondary weapons, vest, backpack) follow the
  same `Panel` backdrop plus inset `Icon` layer and are authored at a 64×64
  minimum — a `Panel` needs an explicit size where the old `TextureRect`s
  derived height from their texture. Their `Icon` children are authored
  **static slot labels** (what the slot is for) that the runtime never
  overwrites; fitted items render their icon in a code-attached `ItemIcon`
  layer above the label (hidden when the slot is empty), and
  `InventoryWindow.slot_label_modulate` writes one shared `self_modulate` to
  all four labels — applied live at runtime, inert in the editor so tuning
  never dirties the scene. Drop-target hit-testing and drag/drop behaviour are
  unchanged.
- Right-click in `InventoryWindow._gui_input` uses the item: a consumable is
  consumed, a grid item whose `equipment_slot` fits is equipped, and an
  equipped item moves to the first free grid slot. Consuming is the one
  documented exception to the retained-node rule: `ItemData.consumable` plus
  the virtual `ItemData.consume(item)` hook, `PlayerInventory.remove_item()`
  untracks and emits `changed`, and the caller frees the item.
- The loot tooltip follows the cursor (damped and clamped to the viewport) and
  shows icon, rarity, type, description, and weight for the hovered world or
  inventory item. The camera's hover ray — items and anything with `interact()`
  — can see through geometry, but item hover feedback, pickup and crate
  opening all require a clear player-to-target ray against world and vehicle
  obstacles. Occluded outlines remain visible independently; blocked items show
  no tooltip or yellow crosshair. A hovered crate tints the crosshair yellow
  but shows no tooltip. Double-tap chooses the nearest reachable item. Range
  checks apply to hover, pickup and crates.
- `InventoryWindow` and `LootDescription` share `UIControlUtils`:
  `ignore_mouse()` makes a panel's Control descendants mouse-transparent so the
  panel is the only drag source and drop target, and `neutral_texture()` builds
  the translucent empty-slot placeholder sized from the authored icon-layer
  texture, falling back to `EMPTY_TILE_SIZE` (48×48) when none exists.
- `HudSFX` (`ui/hud_sfx.gd`, on the HUD's `SFX` player) plays one sound per
  inventory action: `open_sound` / `close_sound` on the Tab inventory toggle
  (`hud.gd`), `hold_sound` on drag start, `place_sound` for grid-to-grid,
  `equip_sound` into equipment, `unequip_sound` back to the grid, and
  `drop_sound` for a world drop. Right-click equip/unequip use the same sounds;
  consume is silent. Streams are inspector-assigned, and null means silence.
- The weapon readout is `CurrentEquipment` (`ui/current_equipment.gd` /
  `current_equipment.tscn`): name, icon, cartridge counter, reserve label and
  reload timer. `hud.gd` keeps only the `current_equipment` and `weapon`
  exports for the readout and delegates; `player.tscn` wires `weapon` to
  `../Weapon`. It polls the live `Item` for rounds because firing and reloading
  write item state without always emitting `inventory.changed`.
- Cartridge counter: the authored `AmmoTick` is duplicated to `magazine_size`
  ticks, painted left→right `[normal | gold | grey-spent]`. Grey grows from the
  right because the rightmost round fires first, and gold sits adjacent to grey
  and is spent first; `normal_modulate`, `gold_modulate` and `spent_modulate`
  are the knobs. The reserve label shows `reserve_rounds` for the weapon's
  calibre.
- Reload timer: `ReloadTimer` is hidden when idle inside `ReloadSlot`, whose
  fixed size stops the HUD reflowing as the bar hides — a load-bearing layout
  hack. `ActiveReloadNotch` anchors by its LEFT edge at
  `window_start / reload_time × bar width`, with width
  `window_length / reload_time × bar`; the centred `Pointer` rides the
  monotonic `reload_progress`. `reload_failed` loops through the slowed tail,
  `reload_succeeded` lingers `linger_time` (0.4 s) for visual confirmation, and
  `RESET` plays on every reload exit path, including start, restoring the
  default look.
- The crosshair follows the cursor. It turns yellow while an item is hovered
  and becomes translucent when no weapon is active or its magazine is empty.

`Item.set_carried` hides and freezes carried items, sets `PROCESS_MODE_DISABLED`
so they leave physics, zeroes their velocities and moves them to collision
layer 0 so they cannot intercept weapon or crosshair rays; dropping restores
visibility, physics processing, input picking, and the saved world collision
layer. Only `PlayerInventory` pickup and drop call it.

`PlayerModel` mounts the active weapon under a `BoneAttachment3D` bound to the
`arm-right` bone (`WeaponAttachment/WeaponSocket`). While a weapon is shown, a
fixed one-handed aim rotation is applied to that bone each frame; locomotion
clips keep playing. The imported `holding-right-shoot` clip is full-body, so
`PlayerModel` builds a runtime upper-body-only overlay `AnimationPlayer`
(no `root`/leg tracks) that processes after locomotion (`LOCOMOTION_PRIORITY`
< `AIM_PRIORITY` < `FIRE_OVERLAY_PRIORITY`) and restarts on every shot; it
ends the aim-pose suppression on `animation_finished`, so the aim pose returns
the frame the clip completes. Firing,
projectile damage, and the headshot crosshair lock are handled by
`PlayerWeapon`, which also owns reloading (see Reloading and active reload).

### Weapon effects

Weapon effects are data-driven. Firing spends ammunition, applies a fire
interval, and damages through physical projectiles rather than hitscan;
reloads draw rounds from carried magazines (see Reloading and active reload).

- `WeaponData` adds `muzzle_effect_scene`, `ejection_effect_scene`,
  `fire_sound`, `fire_volume_db`, and `fire_max_distance`.
- A weapon's `model_scene` should be a scene rooted at `WeaponVisual`
  (`entities/combat/weapon_visual.gd`). The wrapper owns the `Muzzle` and
  `EjectionPort` `Marker3D` sockets and stores the mounted `WeaponData` on
  equip; `WeaponVisual.configure()` stores it for the whole presentation
  (effects and audio). Socket getters fall back to the wrapper transform when a
  marker is unassigned.
- `WeaponVisual.play_fire_effects()` is the only effect-composition code. It
  spawns both effect scenes under the current scene at the socket transforms,
  plus a transient world-parented `AudioStreamPlayer3D` at the muzzle
  (`max_polyphony = 1`, freed on `finished`), so a shot's audio and visuals
  share one world lifetime and survive weapon switching.
- `PlayerModel.play_fire_effects()` takes no arguments and delegates to the
  mounted wrapper. Equipping a model scene that is not a `WeaponVisual` warns
  once and produces no effects.
- `OneShotEffect3D` (`scripts/one_shot_effect_3d.gd`) is the self-freeing root
  used by `effects/weapons/`. It frees once `lifetime` has elapsed and every
  tracked one-shot emitter has finished, plus an optional `cleanup_delay`.
  `particle_nodes` is the only tracked array; one-shot emitters are restarted
  in `_ready()`, so saved `emitting = true` is only for Editor preview. A
  non-one-shot emitter is started but not waited on.
- The `Weapon` node (`entities/player/player_weapon.gd`, class
  `PlayerWeapon`) holds the `fire` action to fire. It spends one
  `rounds_in_magazine` — a gold `bonus_rounds` round first when any remain —
  paces shots with `WeaponData.fire_interval`, plays the
  fire clip and effects, spawns `projectile_scene` at an offset above the body
  centre aimed at `PlayerAim.aim_target()` — the cursor's XZ point on the plane
  `aim_height_offset` above the body — and calls `notify_noise` on the `zombies`
  group. The plane is raised before intersecting rather than the hit being
  raised afterwards, which would shift its XZ under the angled camera.
  `aim_height_offset` (default 0.5) keeps centre-of-mass cursor hits from
  sending shots sideways in the orthographic view. The projectile resolves its
  target with `CombatContract.find_damage_target`, the same nearest
  `take_damage(amount, critical)` ancestor the crit check compares against.
  Critical hits are authorised when the crosshair is over that zombie's head
  hitbox at impact time (`PlayerWeapon.is_critical_hit_allowed` through the
  projectile's `critical_check`), using the head-only cursor ray. Walls,
  vehicles or other bodies between the camera and the head do not invalidate
  the lock or the critical rule; the physical projectile must still reach the
  zombie, so a shot stopped by an obstacle deals no damage. Reloading is
  handled by the same node; see Reloading and active reload.

## Ammo, magazines and loot

Magazines are items, not abstract ammo counts. `MagazineData`
(`data/schema/magazine_data.gd`) extends `ItemData` with `caliber` (must match
`WeaponData.caliber`), `max_rounds`, and the `M_` key prefix
(`M_NAME_*`/`M_DESC_*`). `data/items/ammo_65mm.tres` is the 6.5mm magazine:
25 rounds, 0.7 kg when full, `magazine-large.glb`.

- Runtime rounds live on the `Item`; the authored weight is the full-magazine
  weight, and `Item.get_weight()` scales it by
  `rounds_in_magazine / max_rounds`. `Item.bonus_rounds` are gold rounds shown
  at the right edge of the live cartridges and fired before normal rounds.
  `Item` fits its collision box to the built model's mesh AABB when it enters
  the tree, from a fresh `BoxShape3D` so the authored shared one is never
  resized; a model without meshes keeps the authored rifle-sized box.
- `PlayerInventory.reserve_rounds(caliber)` sums live rounds in carried
  magazines (grid and equipment). `draw_reserve_rounds(caliber, amount)` draws
  most-depleted-first and untracks and frees any magazine emptied by the draw
  — the second documented exception to the retained-node rule, alongside
  consume — emitting `changed` once per draw.
- The tooltip (`LootDescription.show_item(data, item)`) shows the live
  proportional weight and a localized `UI_MAGAZINE_ROUNDS` line
  (`Rounds: {current}/{max}`) for magazines; `hud.gd` passes the `Item` so the
  numbers stay live.
- `LootTable` / `LootEntry` (`data/loot/loot_table.tres`) roll one `ItemData`
  by relative weight. `LootSpawner` (`entities/loot/loot_spawner.gd`, instanced in
  `levels/test_level.tscn`) rolls `spawn_count` items at startup from its
  position with an XZ `spawn_radius` scatter, releases them `spawn_height`
  above itself with a random full-range Euler orientation, and emits
  `spawned(item)`.
  `_ready` defers the startup `spawn()` one idle frame: the level root blocks
  `add_child()` while it is still setting up children, so a synchronous spawn
  fails to place anything. Runtime callers use `spawn()` directly.
  `spawn()` is the future wave-trigger API; the weighted table is the intended
  home of per-wave loot probability.
- `Item` and `LootSpawner` are `@tool` for editor previews: `Item` shows
  `data.model_scene` and hides the authored placeholder (kept as the data-less
  fallback), `LootSpawner` draws its scatter radius and release height. Preview
  nodes are `owner = null` and never saved, and `spawn()` no-ops in the editor.

## Reloading and active reload

`PlayerWeapon` owns a timed reload with one Gears-style active-reload attempt.
`reload` starts it only when the active weapon is below `magazine_size` and the
reserve has rounds for its calibre; reloading blocks fire.

- A reload runs for `WeaponData.reload_time` (2.2 s). A second `reload` press
  spends the reload's ONE attempt: inside the window
  (`active_reload_window_start` 1.2 s, length 0.35 s) the reload finishes
  instantly and only the rounds drawn by it become gold; outside the window
  the remaining time is multiplied by `failed_reload_penalty` (1.5). The bar
  is monotonic — it freezes at the failure and runs the extended tail, so it
  slows but never jumps back. No press completes normally.
- Gold rounds fire first at `damage + active_reload_damage_bonus` (3.0). A
  weapon switch cancels the reload without moving ammo.
- The signals seam is `reload_started(reload_time, window_start,
  window_length)`, `reload_completed`, `reload_cancelled`,
  `active_reload_succeeded` and `active_reload_failed`, with `is_reloading`
  and `reload_progress` as state; `CurrentEquipment` consumes them.
- Reload start plays `reload_start_sound` and ejects a `MagazineEject` body
  from the ejection socket; completion plays `reload_complete_sound`. Success
  and failure stings live on `PlayerSFX`, and the failed tail uses
  `reload_fail_loop_sound`, which takes over the same player from the sting.
  All streams are unassigned in the scenes.
- `PlayerWeapon` reaches the weapon only through `PlayerModel` delegators
  (`play_reload_sound`, `play_magazine_eject`); do not reach into the weapon
  socket.

### Impact effects

Projectile hit presentation is data-driven per surface.

- `Projectile` (`entities/combat/projectile.tscn`) holds
  `impacts: Array[ImpactData]`; there is no generic `impact_effect_scene`.
  `ImpactData` (`data/schema/impact_data.gd`) pairs a `surface` `StringName`
  with an `effect_scene`, a `sound` (`AudioStreamRandomizer` pools are valid)
  and `volume_db`.
- The touched collider, or any parent of it, supplies the surface through
  `impact_surface` metadata — the same parent walk as `footstep_surface` — and
  an untagged body resolves to `default`. The entry matching that name wins,
  otherwise the `default` entry, otherwise nothing plays.
- The effect scene spawns at the impact point and the sound plays through a
  transient world-parented `AudioStreamPlayer3D` (`max_polyphony = 1`, freed on
  `finished`), so both outlive the freed projectile. A null scene or sound
  simply skips that part.
- `entities/hostile/zombie.tscn` sets `impact_surface = "flesh"` on its root;
  `levels/test_level.tscn` sets `"concrete"` on `NavigationRegion3D/Geometry`,
  which covers every imported wall and prop beneath it through the parent walk.
  The projectile authors entries for `default`, `concrete`, `flesh`, `wood` and
  `metal`.
- `effects/impacts/` holds placeholder scenes — dust puff, concrete shatter,
  blood splat, wood splinter, metal sparks — all `OneShotEffect3D` roots and
  meant to be replaced. Only `audio/hits/flesh_impact.tres` exists, reusing
  `kick1`/`kick2`; the `default`, `concrete`, `wood` and `metal` sound slots are
  unassigned and silent until assets are provided.
- Adding `impact_surface` metadata needs no collision profiles, generated nodes
  or physics layers.

## Loot crates

`entities/loot/crate.gd` / `entities/loot/crate.tscn` is a `StaticBody3D` loot container that
opens once through the duck-typed `interact()`: it plays the GLB's `open` lid
clip and `OpenSound`, then delivers the loot **sequentially** — every
`deploy_delay` (0.6 s) it restarts `SmokeEffect`, plays `DeploySound` and
launches one item, until the variant count is reached. States run CLOSED →
OPENING → EMPTY, and a second `interact()` is a no-op.

- `crate_type` (`CrateType` SMALL/MEDIUM/LARGE) appends the matching variant
  model under `CrateModel`: `crate-small.glb`, `crate-medium.glb` and
  `crate-wide.glb` (the largest available). It deploys 1, 2 or 3 XM-90 items
  from a point above the model's AABB, launched across a 220° horizontal arc
  centred on the crate's front (-Z) at 1.5–3.5 m/s with 3–4 m/s upward and
  slight spin; rotate the crate instance to aim the arc, and set
  `deploy_arc_degrees = 360` for a full circle.
- `@tool`: the editor previews the `crate_type` variant under `CrateModel` and
  draws a facing marker on the crate root — a bold arrow along the front (-Z)
  plus the `deploy_arc_degrees` fan, so the loot heading reads at a glance even
  though the variant GLB is itself yawed 180° inside `CrateModel`. The preview
  and marker are `owner = null`, rebuilt by `_refresh_preview()` from the
  `crate_type` / `deploy_arc_degrees` setters, and never saved; `_ready` returns
  early in the editor so the model append and collision fit stay runtime-only.
- `_roll_loot(count)` is the single extension point for future weighted loot
  tables; today it always returns `data/items/xm_90.tres`.
- The crate's `StaticBody3D` collides on layer **9** (world + item) so the item
  hover ray finds it while it still blocks movement and shots. Generated
  collision for the crate GLBs is suppressed by the `crate-*` profile (see
  Collision generation).
- Hover uses `_raycast_interactable`: the ray accepts items or anything with
  `interact()`. **E** picks up an `items`-group node, otherwise calls
  `interact()`. Range and a clear player-to-target ray apply to crates too;
  `_has_line_of_sight` excludes the target's own RID because crates share the
  world layer. Line of sight targets the accepted cursor hit point, not the
  crate root: a root resting on the floor makes the player-to-target ray end
  on the floor and report a block, a pitfall for any interactable whose origin
  sits on a surface. Tooltips remain item-only, but a hovered crate tints the
  crosshair yellow like a hovered item.
- Crates carry a `GleamOverlay` (target `CrateModel`, last child per the
  teardown-order rule) that `interact()` turns off, and are deliberately **not**
  `VisionGate`d: like other world geometry they stay visible outside the cone.

## Zombies

- `entities/hostile/zombie.tscn` is a `CharacterBody3D` in the `zombies` group
  with `NavigationAgent3D`, authored `VisionArea`/`HearingArea`, audio players,
  and the `Zombie` root script.
- STRAGGLERs start unaware. Sight is a periodic `VisionArea` overlap plus an
  unobstructed world/vehicle ray from head height. `notify_noise(position,
  radius)` through the `zombies` group alerts by distance using the larger of
  the weapon radius and the radius of the exported `hearing_shape` inside
  `HearingArea`, as does damage.
  HUNTERs start aware.
- Aware zombies navigate to the player, stop inside `attack_range`, and play
  `attack-melee-right`. The strike calls the player's
  `take_damage(attack_damage)` (`attack_damage` default 12.0), so it deals real
  damage through `PlayerStats` while hit flash and hurt sound play from the
  same entry point. Future bleeding will be inflicted from this strike through
  `PlayerStats.inflict_status`.
- Death disables collision, sensors and the head hitbox, zeroes velocity, plays
  `die` with the death vocal and effects, and calls
  `ZombieFootsteps3D.deactivate()` to stop stepping for good. The gate matters:
  after death `move_and_slide()` never runs again, so
  `CharacterBody3D.get_real_velocity()` freezes at its last walking value and
  the stride tracker would keep emitting phantom steps. Speech and sound
  effects need no gate; their call sites are already `dead`-gated and the death
  vocal/sfx finish naturally.
- The corpse lingers for `DEATH_CLEANUP_DELAY` (3 s), then `GlowDissolve`
  dissolves the `ZombieModel` visual root and the zombie frees itself on
  `finished`; without that export it frees when the delay expires.
- `GlowDissolve` (`scripts/glow_dissolve.gd`) is reusable: `start()` gives every
  mesh under `target` a duplicate of `shaders/glow_dissolve.tres` as
  `material_override`, preserves the source material's albedo texture and
  colour plus roughness/metallic (the vendored shader's optional
  `albedo_texture` channel defaults to white; without it textured bodies
  dissolved to flat grey), sizes `front_extent` to about half each mesh's local
  AABB extent along the shader's `direction` (times 1.2), randomises `seed`,
  then animates `dissolve_amount` 0→1 over `dissolve_duration` (default 1 s) and
  emits `finished`. The override replaces `next_pass`, so no occluded outline
  contour lingers on a dissolving body; the shared user-provided MIT shader
  resource is never mutated.
- `HeadAttachment` binds the external `head` bone and holds `HeadHitbox`, a
  `ZombieHitbox` with `critical = true` on layer 32 (hostile_head). It is
  collidable only by crosshair rays; projectiles do not touch it. Damage goes
  to the zombie body's `Zombie.take_damage(amount, critical)`.
- `HitIndicator` (`entities/hostile/hit_indicator.gd`) pops the floating
  damage number from `Zombie.take_damage`. It duplicates its `TextMesh` and
  `StandardMaterial3D` per zombie and sets `BILLBOARD_ENABLED` on the copy so
  numbers face the aerial camera; the authored shared material is never
  mutated.
- The three audio components export `AudioStreamRandomizer` pools only. No
  zombie audio assets exist yet; each method no-ops until a pool is assigned.

## Footsteps and terrain metadata

The player's `Footsteps` node uses `entities/player/player_footsteps.gd` and
extends `AudioStreamPlayer`. It is **non-positional**: sound does not attenuate
with camera distance or fall off behind walls.

Both footstep nodes are thin adapters. `PlayerFootsteps` and
`ZombieFootsteps3D` (positional `AudioStreamPlayer3D`) keep only their audio
stream, their surface pools and the play call; `SurfaceFootstepTracker`
(`scripts/surface_footstep_tracker.gd`) owns the travelled-distance accumulator
and the downward floor ray for both. Zombie pools are empty until assets are
assigned, so zombie steps are silent.

- `audio/footsteps/` holds `AudioStreamRandomizer` pools for `default`, `grass`,
  `tile`, `water`, and `wood`.
- Step cadence follows actual horizontal travel, with separate walk and sprint
  strides. It is not driven by animation events.
- The surface is resolved only when a step is due: a downward floor query finds
  the collider, then reads its `footstep_surface` metadata.
- Set `footstep_surface` to one of those five pool names on the floor collider
  **or any parent of it**. Walking the parents matters for imported instance
  roots, where the query hits the generated child `StaticBody3D` but the
  authored metadata sits on the root.
- A missing or unknown surface falls back to `default`.
- `impact_surface` follows the same collider-or-parent lookup for projectile
  presentation (see Impact effects). It is independent of `footstep_surface`,
  so one collider can carry both; values in use are `default`, `concrete`,
  `flesh`, `wood` and `metal`.
- `levels/test_level.tscn` currently sets `metadata/footstep_surface =
  "default"` on `Geometry/Block`; floors without metadata use the fallback.
- Adding surface metadata needs no new collision profiles, generated nodes, or
  physics layers.

```text
# On a floor node, in the editor or in text:
metadata/footstep_surface = "grass"
```

```gdscript
floor_node.set_meta(&"footstep_surface", &"grass")
```

## Collision generation

Collision uses an **import-time `EditorScenePostImport` pipeline**, not ad hoc
runtime creation:

1. `collision_profiles.json` supplies ordered, case-insensitive glob rules;
   **first match wins**.
2. `addons/collision_generator/collision_import.gd` processes the source GLB.
3. `addons/collision_generator/collision_lib.gd` creates and audits the shapes.
4. The plugin's Tools menu can assign import scripts, reimport assets, and run
   validation.

Profiles:

- `box`: AABB collision for straight walls, floors, and flat track pieces.
- `trimesh`: concave collision for corners, ramps, stairs, and openings;
  static geometry only under Jolt.
- `convex`: vehicles and the default prop fallback.
- `none`: characters, weapons, magazines, bullets, interactables, and VFX.

Generated structure is normally a `CollisionBody` (`StaticBody3D`) with a
`CollisionShape` below each applicable `MeshInstance3D`. Nodes marked
`(_ignore)` are skipped. Generated nodes must have their `owner` set to the
scene root or they disappear when the imported scene is saved.

Physics layers currently in use (names match `project.godot`):

- **1 — `world`:** ordinary architecture and props.
- **2 — `vehicle`:** vehicles use convex collision; numeric layer 2, mask 3.
- **3 — `player`:** the Player uses numeric layer **4**, mask **19** (world,
  vehicles, and hostiles).
- **4 — `item`:** world Items use numeric layer **8**, mask **1** (world only).
- **5 — `hostile`:** zombies use numeric layer **16**, mask **23** (world,
  vehicles, player, hostiles). The critical head hitbox is layer **32**
  (`hostile_head`), mask 0.

Player and zombie collision must stay mutual. The Player's mask carries
`hostile`, so the zombie's mask has to carry `player` (bit 4, hence 23 rather
than 19). With that bit missing, zombies walk into the player capsule and the
player's own `move_and_slide` resolves the overlap by shoving the player aside,
which reads as the horde pushing you around.

Changing `collision_profiles.json` does not update already-imported assets by
itself; reimport the affected assets and rerun validation.

The `crate-*` rule was added for the loot crates: their generated layer-1
collision blocked the crate's own line-of-sight ray, so only the scene's
`StaticBody3D` collides. The three crate GLBs were reimported after that
profile edit. The `magazine-*` entries join the same `none` rule for the
magazine models, and the magazine GLB was reimported.

## Occluded-entity outlines

The current first-pass solution for seeing entities behind walls is an
**occluded-only outline**, not wall fading or a character-visibility simulation.
It works for partially obstructed entities without per-frame raycasts.

- Attach `scripts/occluded_outline.gd` to a child node of an entity.
- Assign its exported **Target** to the entity's visual/model root.
- `shaders/outline.tres` supplies the default red appearance; the exported
  `outline_material` selects a variant. `player_model.tscn` assigns
  `shaders/outline_green.tres` (0.2, 1.0, 0.25), `item.tscn` assigns
  `shaders/outline_orange.tres` (1.0, 0.55, 0.1), and zombies keep the red
  default. The variants differ only in `shader_parameter/color`, so per-type
  colour is a scene assignment rather than code.
- The component finds descendant `MeshInstance3D` nodes, duplicates their
  materials, configures stencil writes, and appends the outline to their
  `next_pass` chains without mutating shared GLB materials. The first scan is
  deferred one idle frame, and a mesh added under the target later triggers one
  more coalesced rescan (`SceneTree.node_added` plus a dirty flag, filtered by
  `MaterialChain.is_mesh_under`); each mesh is prepared once, so rescans never
  stack a second outline link.
- Base materials write the stencil on both depth pass and depth failure. This
  masks the entity interior; the expanded hull's inverted depth test leaves
  only the obstructed contour.
- Do not replace this casually with `depth_test_disabled`: that commonly draws
  an always-visible outline or a filled x-ray silhouette instead.

Automatic setup currently supports `BaseMaterial3D` materials. Custom base
`ShaderMaterial`s are skipped with a warning. Godot 4.7 labels stencil support
experimental, and shader changes require real rendered verification—headless
resource checks alone cannot establish the visual result.

## Hit feedback and interactable gleam

Two composable overlays share one chain-insertion helper. `HitFlash` pulses red
when an entity takes damage; `GleamOverlay` gives interactables a permanent,
TIME-animated shine.

- `MaterialChain.insert_overlay(root, overlay)` (`scripts/material_chain.gd`)
  duplicates each mesh material under `root` — the same walk
  `occluded_outline.gd` uses — and inserts a per-surface `overlay.duplicate()`
  at the **head** of its `next_pass` chain, recording each installation for
  teardown. Shared imported GLB materials are never mutated. A non-empty `tag`
  is stamped as `chain_tag` metadata on each copy, and that metadata survives
  `Material.duplicate()`.
- Chain identity is not stable: `OccludedOutline` duplicates every `next_pass`
  link it finds, so the objects `insert_overlay` returned can be orphaned while
  the rendered chain moves on. A caller animating a uniform must resolve the
  live links with `MaterialChain.live_tagged(entry, tag)` and write through
  those, never through the returned objects. A crate's gleam once kept
  rendering after `set_enabled(false)` for exactly this reason.
- Chain order is the invariant: overlays insert at the head and
  `OccludedOutline` appends the outline at the tail, so the outline draws last
  and survives any initialisation order. Composable effects must never use
  `material_override`, which replaces the whole chain and removes the outline.
  `GlowDissolve` is the deliberate exception: it is terminal, so it replaces
  the chain and lets no outline linger on a dissolving body.
- Teardown invariant: per-instance surface overrides must be detached before
  their owner is freed. The overlay components and `OccludedOutline` call
  `MaterialChain.clear_installed()` from `NOTIFICATION_PREDELETE`, which
  restores the replaced `material_override` or nulls the surface slot it
  installed; the helper checks each recorded mesh for validity before casting,
  so a mesh freed first raises no `Trying to cast a freed object` error. The
  components must therefore be deleted **before** their target
  meshes; Godot deletes children last-to-first, so they sit after the visual
  root in scene child order (verified in `zombie.tscn`, `item.tscn` and
  `player_model.tscn`).
- Breaking that order re-opens a per-free rendering-server error block
  (`Parameter "material" is null`): log spam, not a crash. The engine-side root
  is a Godot teardown-ordering issue — surface-override members die before the
  visual instance, and a set `material_override` stops the engine registering
  surface materials as renderer dependencies, so both layers are queried after
  destruction.
- `HitFlash` (`scripts/hit_flash.gd`) inserts `shaders/fresnel_overlay.tres`
  per surface and writes the current pulse level through the live tagged links
  (0 when idle). `pulse()` snaps the shader's `level` uniform to 1 and fades it
  back to 0 over `flash_duration` (0.25 s): instant on, fade out. Rendering
  only; triggering stays with callers.
- `Zombie.take_damage` pulses the zombie's flash. On the player,
  `PlayerModel.pulse_hit_flash()` is the scene API and the Player root script's
  `take_damage(amount, critical, source)` is the duck-typed `CombatContract`
  entry point: it adds hit flash and `PlayerSFX.hurt_sound` feedback, then
  forwards the damage to `PlayerStats.take_damage()`. A zombie's melee calls it
  with its `attack_damage`. `PlayerSFX` also plays `pickup_sound` on world
  pickup; unassigned streams are silent.
- `GleamOverlay` (`scripts/gleam_overlay.gd`) inserts
  `shaders/highlight.tres` the same way and lets the shader animate from
  `TIME`, so there is no per-frame code. It is wired on `item.tscn` targeting
  `../Model` and on `crate.tscn`; a crate calls `set_enabled(false)` when it
  opens, which zeroes the `shine_color` alpha on the live tagged gleam links
  and `set_enabled(true)` restores it. Nothing is unlinked, so the outline
  chain survives.
- Both components defer their first scan one idle frame after `_ready`, so a
  parent that builds its visual subtree in its own `_ready` (such as `Item`)
  is covered and `OccludedOutline` has already appended its outline. Meshes
  added under the target later trigger one more coalesced rescan through
  `SceneTree.node_added`; `MaterialChain.insert_overlay` skips meshes already
  installed, so rescans do not stack overlays. `HitFlash` rewrites the current
  pulse level on rescan, so a mid-pulse rescan does not blank existing meshes.
  A mesh whose `mesh` resource is swapped at runtime is not re-processed:
  tracking keys on the `MeshInstance3D`.

## Player vision

The player sees a cursor-directed cone; the world outside it, or behind a
sight blocker, is dimmed. The lit fan is the 2.5D line-of-sight area: entities
in dimmed areas are hidden with the scene while their gameplay keeps running.
This is a **2.5D visibility fan plus a world-XZ fog-of-war mask**, not a stealth
system.

- Three responsibilities are separate: `VisibilityPolygon`
  (`scripts/visibility_polygon.gd`) owns the ordered XZ ray fan and the
  lit-region test over it; `PlayerVision` (`entities/player/player_vision.gd`)
  supplies the eye, heading, margin and exclusions and runs the queries;
  `VisionMask` (`effects/vision/`) owns the debug fan, the top-down mask
  `SubViewport` and the dimming quad.
- The cone heading follows the **instantaneous cursor aim** (twin-stick),
  derived from `PlayerAim.plane_point` at the Player root's Y. The Player root
  and its child camera never rotate for it; only the model turns.
- `PlayerVision` queries in `_physics_process` and excludes the player RID. A
  cursor sitting on the body keeps the previous polygon and gate state rather
  than thrashing. Exports: `field_of_view_degrees` (110), `vision_range` (12),
  `eye_height` (1.5, above the Player root), `ray_count` (128), `sight_margin`
  (0.35), `blocker_mask`, and `hide_outside_sector` (default true; entity
  gating below). `sight_margin` is passed to `VisibilityPolygon.calculate`, so
  the same extended endpoints drive both the mask and the gates.
- The fan is horizontal at eye height: `ray_count + 1` rays sweep the field of
  view and stop at their first hit or the maximum-range point. It is a single
  height band, so low cover can be seen over and vertical sight through
  openings is approximate.
- Sight blockers are **world + vehicle only** (numeric mask **3**). Items,
  zombies and the critical head hitbox must never block sight; do not widen the
  mask to every physics layer as a shortcut.
- `VisionMask` renders the fan white-on-black through a fixed top-down
  orthographic camera into a square 512×512 `SubViewport`. Only the camera's X
  and Z follow the observer; its height belongs to `vision_mask.tscn`.
  `mask_world_size` (default 32) is a **minimum** coverage: each update expands
  it to the larger of that export and 2.2× the fan's furthest endpoint, so the
  cone can never clip at the mask edge. `update_visibility` consumes endpoints
  that `PlayerVision` already extended by `sight_margin`, which keeps obstacle
  footprints inside the lit region and stops the mask edge shimmering across
  obstacle pixels as the cone moves. The `SubViewport` must stay square — one
  size drives both UV axes, and `VisionMask` logs a one-time error otherwise.
  The mask texture is assigned at runtime in `_ready`, because a serialized
  `ViewportTexture` does not survive scene reloads.
- `VisionMask` also owns the world→UV mapping: in `_ready` it derives
  `mask_axis_u` and `mask_axis_v` from the mask camera basis and pushes them as
  shader uniforms. `vision_dim.gdshader` reconstructs each fragment's world XZ
  from the depth buffer and projects it onto those axes,
  `mask_uv = vec2(dot(rel, axis_u), dot(rel, axis_v)) / mask_world_size + 0.5`,
  so the shader holds no orientation of its own and a mask-camera edit cannot
  silently mirror the cone. `dim_strength` and `desaturation` are exported on
  `VisionMask`.
- Mask failure policy has one failure mode: degenerate or empty polygons keep
  the previous fan instead of clearing the screen. A misconfigured `VisionMask`
  (`fan_mesh` without an `ImmediateMesh`, `dim_quad` without a
  `ShaderMaterial`) logs one error in `_ready` and then never updates.
- `always_visible_radius` (2.5) is pushed as the `min_visible_radius` uniform:
  a soft-edged disc around the observer in XZ that is never dimmed, so the
  player is not darkened at the cone apex. It is evaluated only inside the
  shader's `depth > 0` branch, so the disc cannot brighten the sky. Entity
  gating reads the same export, keeping one radius for the disc and the gate
  rule.
- Draw ordering is a load-bearing invariant: the dim `ShaderMaterial` has
  `render_priority = -128` (authored in `vision_mask.tscn`) so the dim pass
  draws first in the transparent queue; occluded outline hulls and transparent
  VFX then draw on top and stay bright. Raising that priority silently erases
  the outlines.
- The shader treats sky/far-plane depth as unseen. Because materials reading
  `hint_screen_texture` are transparent-queue, transparent VFX (muzzle and
  ejection effects) are not captured by the dimming pass and stay undimmed.
- Entity gating is separate from dimming. `VisionGate`
  (`scripts/vision_gate.gd`) joins the `vision_gated` group and flips only its
  exported `target` visual subtree. `PlayerVision` drives every member from
  `_update_gates` right after `mask.update_visibility`, using the same
  endpoints, so gates and fan cannot disagree and are skipped together on a
  degenerate aim tick. An entity is visible when `hide_outside_sector` is off,
  when it is within `always_visible_radius` of the observer, or when
  `VisibilityPolygon.is_inside_fan` finds its XZ position in the lit polygon
  (one triangle per adjacent endpoint pair). That is the whole 2.5D
  line-of-sight rule: entities hide where the scene dims — outside the cone and
  in wall shadows inside it — and there are no separate rays. Hiding is
  rendering only: physics, AI, navigation and audio keep running, so a hidden
  zombie still advances and attacks. Carried loot stays hidden because the gate
  toggles the model node while pickup hides the item root.
- `zombie.tscn` targets `../ZombieModel` and `item.tscn` targets `../Model`,
  the same roots their `OccludedOutline` uses.
- Debug aids live on the `VisionMask` node: `show_debug_fan` draws the fan in
  the world, and `show_mask_preview` adds a 256 px `TextureRect` of the raw
  mask.
- In `player.tscn`, the `VisionMask` instance and the `Vision` node are
  appended after `Weapon`; `Vision` points at the Player body, the `Camera3D`
  and `VisionMask` through its node exports.
- The HUD is a `Control` drawn on the default 2D canvas, not in the 3D pass,
  so the dimming shader cannot affect it.

Known first-pass limits, kept as explicit non-goals:

- No explored-area memory: only currently visible geometry is bright.
- No corner-directed rays; the polygon cannot be sharper than uniform sampling
  and the generated collision shapes.
- No interaction, hover or pickup gating: loot outside the cone remains
  reachable.
- Entities whose position is in a dimmed area are fully hidden, models and
  outlines included: full occlusion hides an entity entirely. A partially
  visible entity whose position is lit still renders with its occluded outline.
  Hiding zombies behind walls is intentional; hidden still does not mean idle.
- Single height band only: no multi-storey, volumetric or per-floor visibility.

## Localization

All displayed text is translated at the display site: labels, rarity and type
names go through `tr()`, item names and descriptions use the keyed lookups
below, and numbers use `LocaleText`. `locale/lang.csv` (columns `keys,pl,en`)
is imported as `lang.pl.translation` and `lang.en.translation` and registered
under `[internationalization]` in `project.godot`, with
`locale/fallback="en"`. `locale/test="pl"` makes editor runs use Polish, so the
HUD and tooltip are Polish there by default, while an exported build follows
the OS locale.

- Key families: `RARITY_*` (one per `ItemData.Rarity` tier, via
  `RARITY_KEYS`), `TYPE_ITEM`, `WEIGHT`, `UI_WEIGHT_METER`, `UI_WEIGHT_LINE`,
  `UNIT_KG`, `DECIMAL_SEPARATOR`, and the per-value `W_CALIBER_*` rows.
- Item text resolves as `<PREFIX>_NAME_<ID>` and `<PREFIX>_DESC_<ID>`:
  `ItemData.key_prefix()` is `I`, `WeaponData.key_prefix()` is `W`, and `<ID>`
  is the display name uppercased with spaces, hyphens and dots removed —
  `XM-90` becomes `W_DESC_XM90`. A missing row falls back to the authored
  `.tres` text, so item definitions are never edited for display; each display
  site translates.
- Number text goes through `LocaleText.number(value, decimals)`
  (`scripts/locale_text.gd`): `String.num()` with the decimal point swapped for
  the `DECIMAL_SEPARATOR` CSV row (pl `,`, en `.`). `TextServer.format_number()`
  is a passthrough on this build (measured), so the CSV separator is the
  reliable mechanism; Polish shows `4,0` and `6,5`.
- Units and weight lines are translation keys with named placeholders —
  `UNIT_KG`; `UI_WEIGHT_LINE` with `{label}`, `{value}` and `{unit}`;
  `UI_WEIGHT_METER` with `{value}`, `{capacity}` and `{unit}` — so translators
  can reorder a line. Calibre is translated through
  `WeaponData.caliber_text()`, resolving `W_CALIBER_<ID>` (`6,5 mm` pl /
  `6.5mm` en) and falling back to the authored `.tres` value.
- Known gaps, deliberate for now: `LocaleText.number` does no thousands
  grouping (fine for weights), item `_NAME_` rows remain optional so names stay
  untranslated until added, and a new calibre needs a `W_CALIBER_` row or its
  `.tres` text shows through.

## Validation commands

Run focused checks from the project root. Use timeouts for ad hoc integration
scripts so a failed probe cannot hang indefinitely.

```bash
# Parse-check current project scripts.
godot --headless --path . --check-only --script res://entities/player/player_controller.gd
godot --headless --path . --check-only --script res://entities/player/player_model.gd
godot --headless --path . --check-only --script res://entities/player/player_sfx.gd
godot --headless --path . --check-only --script res://entities/player/player_stats.gd
godot --headless --path . --check-only --script res://entities/player/player_footsteps.gd
godot --headless --path . --check-only --script res://scripts/occluded_outline.gd
godot --headless --path . --check-only --script res://scripts/glow_dissolve.gd
godot --headless --path . --check-only --script res://scripts/material_chain.gd
godot --headless --path . --check-only --script res://scripts/hit_flash.gd
godot --headless --path . --check-only --script res://scripts/gleam_overlay.gd
godot --headless --path . --check-only --script res://scripts/combat_contract.gd
godot --headless --path . --check-only --script res://scripts/locale_text.gd
godot --headless --path . --check-only --script res://scripts/player_aim.gd
godot --headless --path . --check-only --script res://scripts/surface_footstep_tracker.gd
godot --headless --path . --check-only --script res://scripts/ui_control_utils.gd

# Parse-check item, inventory, HUD, and weapon-effect scripts.
godot --headless --path . --check-only --script res://data/schema/item_data.gd
godot --headless --path . --check-only --script res://data/schema/weapon_data.gd
godot --headless --path . --check-only --script res://data/schema/magazine_data.gd
godot --headless --path . --check-only --script res://data/schema/loot_table.gd
godot --headless --path . --check-only --script res://data/schema/loot_entry.gd
godot --headless --path . --check-only --script res://data/schema/impact_data.gd
godot --headless --path . --check-only --script res://entities/combat/weapon_visual.gd
godot --headless --path . --check-only --script res://effects/weapons/magazine_eject.gd
godot --headless --path . --check-only --script res://entities/loot/item.gd
godot --headless --path . --check-only --script res://entities/loot/crate.gd
godot --headless --path . --check-only --script res://entities/loot/loot_spawner.gd
godot --headless --path . --check-only --script res://entities/player/player_inventory.gd
godot --headless --path . --check-only --script res://entities/player/player_interaction.gd
godot --headless --path . --check-only --script res://entities/player/player_weapon.gd
godot --headless --path . --check-only --script res://entities/combat/projectile.gd
godot --headless --path . --check-only --script res://entities/hostile/zombie.gd
godot --headless --path . --check-only --script res://entities/hostile/zombie_hitbox.gd
godot --headless --path . --check-only --script res://entities/hostile/footsteps_3d.gd
godot --headless --path . --check-only --script res://entities/hostile/speech_3d.gd
godot --headless --path . --check-only --script res://entities/hostile/sound_effects_3d.gd
godot --headless --path . --check-only --script res://scripts/one_shot_effect_3d.gd
godot --headless --path . --check-only --script res://ui/hud.gd
godot --headless --path . --check-only --script res://ui/hud_sfx.gd
godot --headless --path . --check-only --script res://ui/current_equipment.gd
godot --headless --path . --check-only --script res://ui/hurt_overlay.gd
godot --headless --path . --check-only --script res://ui/inventory_window.gd
godot --headless --path . --check-only --script res://ui/loot_description.gd

# Parse-check player vision scripts.
godot --headless --path . --check-only --script res://scripts/visibility_polygon.gd
godot --headless --path . --check-only --script res://entities/player/player_vision.gd
godot --headless --path . --check-only --script res://scripts/vision_gate.gd
godot --headless --path . --check-only --script res://effects/vision/vision_mask.gd

# Validate generated collision; exits nonzero on failures.
godot --headless --path . --script res://addons/collision_generator/validate.gd
```

For shader work, also render an unobstructed, fully obstructed, and partially
obstructed entity and inspect the results. A useful outline regression check
is: no outline when visible, contour when hidden, and no filled silhouette.

The player vision cone is in the same category: parse checks cover its scripts,
but the fan registration, mask mapping, dimming and pass ordering only exist on
rendered frames. Confirm with a playtest that the cone follows the cursor
without rotating the Player root or camera, that walls dim the area behind
them, that the player is never dimmed at the apex, and that obstacle edges do
not shimmer as the cone moves. Check that outlines and transparent VFX draw
above the dimming, that entities hide wherever the scene dims — behind walls
inside the cone as well as outside it — and reappear as the cone sweeps. Nearby
entities inside the always-visible radius should stay visible, and hidden
zombies should still advance and attack. Damage numbers should face the camera,
and the HUD stays undimmed. Also check that zombies stop stepping the moment
they die, that corpses dissolve before freeing, and that occluded outlines read
green for the player, orange for items and red for zombies. Hit flashes should
tint zombies and the player red while the outline still draws behind obstacles,
and items should show the gleam alongside their orange outline. Thrown drops
should arc and spin toward the cursor facing, and crates should open with the
lid clip, smoke and ballistic gleaming items — 1, 2 or 3 by variant. The
crate's outline and gleam should appear on its runtime-appended model, a
hoverable crate should tint the crosshair yellow, and one **E** should open it;
after opening the gleam should stop (confirm by rendered pixel counts), and
`set_enabled(true)` should restore it. Items should then deploy one at a time,
each with its own smoke puff. Impacts
should read per surface — blood on zombies, dust on concrete, the default puff
on untagged geometry — and sound slots without an asset should stay silent.
With the Polish locale active (editor runs use `locale/test = "pl"`; exported
builds follow the OS locale), the HUD, tooltip and item text should render in
Polish. The drop hint should appear mid-drag and hide on release; right-click
should equip, unequip or consume as appropriate; once streams are assigned, HUD
and player event sounds should play on each mapped action. Hurt feedback should
scale with health (subtle at full, insistent when low), both bars should track,
sprint should drain faster and recover slower when encumbered, movement should
slow below 10% stamina and 15% health, and death should play the `die` clip and
death SFX before the level reloads about 3 s later. Cartridge counters should
grey from the right and spend gold before normal rounds, with the notch and
pointer moving together, the pointer slowing through a failed tail, and a brief
success flash before the bar hides. Reload starts should eject a magazine;
per-weapon reload sounds and active-reload stings stay silent until streams are
assigned. The loot spawner should drop a magazine at level start, its tooltip
should show live rounds and weight, and emptied magazines should disappear.

Parse-checking does not validate prose. Doc comments carry the behaviour
contracts for shared modules, so keep each file-level `##` block naming the
real owner of shared behaviour (for example `SurfaceFootstepTracker` for
cadence) instead of describing a copy that no longer exists.

Godot may print benign teardown noise such as `resources still in use at
exit`, `ObjectDB instances leaked`, or `Pages in use exist at exit` in headless
probe runs. Do not confuse those with parse errors or failed assertions, and
do not ignore actual `SCRIPT ERROR` output.

`Parameter "material" is null` is not in that benign set: freeing corpses or
items should print none, and a block of them means the overlay teardown
invariant was violated.

## Working with the user's live editor

The user often has the Godot editor open and may be adjusting scenes at the
same time as an agent. Editor saves have previously overwritten external edits.

- Read the current file immediately before editing; do not rely on an older
  snapshot or conversation summary.
- Make focused edits and preserve user changes to camera transforms, spawn
  positions, layers, scene organization, and resource locations.
- If a scene was open during external edits, tell the user to use **Scene →
  Reload Saved Scene** so the editor picks up the disk version.
- If file contents unexpectedly revert or paths move, inspect the current
  project instead of repeatedly applying the same stale edit.
