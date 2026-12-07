# Godot 4.7 API findings — zombie navigation, projectile hits, attack range, headshots, 3D audio

Researched 2026-12-07 against the official 4.7 documentation
(`docs.godotengine.org/en/4.7/`) only. Scope was limited to the five
implementation questions in the brief; no third-party tutorials were used.

Assumed output location: no research folder existed in the repo, so this file was
created at `docs/research/`.

Legend: **Fact** = quoted from official docs. **Inference** = my reasoning over
those facts. **Opinion** = recommendation for this project.

---

## 1. `NavigationAgent3D` — chasing the player with pathing + avoidance

### 1.1 It is still flagged Experimental in 4.7 — Fact

From `https://docs.godotengine.org/en/4.7/classes/class_navigationagent3d.html`:

> "**Experimental:** This class may be changed or removed in future versions."

**Opinion:** Fine to build on, but do not expose its raw property layout to other
systems; wrap zombie steering behind one script so an API change is a local edit.
Zombie chase logic should read `get_next_path_position()` and nothing else from
outside that script.

### 1.2 Avoidance runs before physics — Fact

> "Dynamic obstacles are avoided using RVO collision avoidance. Avoidance is
> computed before physics, so the pathfinding information can be used safely in
> the physics step."

That is the load-bearing ordering guarantee: the agent's output is valid inside
`_physics_process`.

### 1.3 Path following contract — Fact

> "**Note:** After setting the target_position property, the get_next_path_position()
> method must be used once every physics frame to update the internal path logic
> of the navigation agent."

> "The get_next_path_position() function is responsible for updating many of the
> agent's internal states and properties. The function should be repeatedly called
> *once* every `physics_process` until `is_navigation_finished()` tells that the
> path is finished. The function should not be called after the target position or
> path end has been reached as it can make the agent jitter in place due to the
> repeated path updates. Always check very early in script with
> `is_navigation_finished()` if the path is already finished."

Consequence: early-return on `is_navigation_finished()` **before** calling
`get_next_path_position()`, or zombies visibly vibrate at the player.

### 1.4 Also a recursion hazard — Fact

> "**Note:** Several methods of this class, such as get_next_path_position(), can
> trigger a new path calculation. Calling these in your callback to an agent's
> signal, such as waypoint_reached, can cause infinite recursion. It is recommended
> to call these methods in the physics step or, alternatively, delay their call
> until the end of the frame."

### 1.5 Avoidance setup — Fact

From `https://docs.godotengine.org/en/4.7/tutorials/navigation/navigation_using_navigationagents.html`:

> "In order for NavigationAgents to use the avoidance feature the `avoidance_enabled`
> property must be set to `true`."

> "The `velocity_computed` signal of the NavigationAgent node must be connected to
> receive the safe velocity calculation result."

> "Set the `velocity` of the NavigationAgent node in `_physics_process()` to update
> the agent with the current velocity of the agent's parent node."

> "While avoidance is enabled on the agent the `safe_velocity` vector will be
> received with the velocity\_computed signal every physics frame. This velocity
> vector should be used to move the NavigationAgent's parent node…"

Trap flagged in the same page:

> "The NavigationAgent **must** be supplied with a `target_position` attribute,
> even if you are only using the agent for avoidance. Otherwise, the `safe_velocity`
> received from the `velocity_computed` signal will always be the zero vector."

So avoidance is not a free-standing separation behaviour you can run without a
chase target; a zombie with no target stops dead rather than jostling.

### 1.6 2D vs 3D avoidance — Fact

From the class reference, `use_3d_avoidance`:

> "If `false`, the agent calculates avoidance velocities in 2D along the x and z-axes,
> ignoring the y-axis. Agents using 2D avoidance only avoid other agents using
> 2D avoidance…"

**Opinion:** leave `use_3d_avoidance = false` for ground zombies. Enabling it
splits zombies into a separate avoidance simulation from any 2D-avoidance agent,
and makes them ignore vertex obstacles — both wrong for a floor-based shooter.

### 1.7 Important: avoidance radius is not pathing radius — Fact

> "The radius of the avoidance agent. This is the 'body' of the avoidance agent and
> not the avoidance maneuver starting radius (which is controlled by neighbor_distance).
> Does not affect normal pathfinding. To change an actor's pathfinding radius bake
> NavigationMesh resources with a different NavigationMesh.agent_radius property…"

**Opinion:** a fat zombie will still hug corners regardless of `radius`; only a
different baked `NavigationMesh.agent_radius` (and separate maps) changes that.

### 1.8 Relevant defaults — Fact

`avoidance_enabled = false`, `radius = 0.5`, `max_speed = 10.0`,
`neighbor_distance = 50.0`, `max_neighbors = 10`, `path_desired_distance = 1.0`,
`target_desired_distance = 1.0`, `time_horizon_agents = 1.0`,
`use_3d_avoidance = false`, `avoidance_layers = 1`, `avoidance_mask = 1`.
Source: the property table in `class_navigationagent3d.html`.

`max_speed` matters:

> "The property `max_speed` controls the maximum velocity allowed for the agents
> avoidance calculation. If the agents parents moves faster than this value the
> avoidance `safe_velocity` might not be accurate enough to avoid collision."

**Opinion:** set `max_speed` to the zombie's real sprint speed; the 10.0 default
silently over-estimates a slow shambler, which makes avoidance sluggish.

`path_desired_distance` caveat — Fact:

> "If this value is set too high, the NavigationAgent will skip points on the path,
> which can lead to it leaving the navigation mesh. If this value is set too low,
> the NavigationAgent will be stuck in a repath loop…"

### 1.9 Performance — Fact

> "Avoidance processing with many registered agents has a significant performance
> cost and should only be enabled on agents that currently require it."

**Opinion:** for a wave shooter with dozens of zombies, enable avoidance only on
the subset near the player, or on a capped count; distant zombies can path with
`avoidance_enabled = false` and no `velocity_computed` connection.

### 1.10 First-frame sync — Fact

From `https://docs.godotengine.org/en/4.7/tutorials/navigation/navigation_introduction_3d.html`:

> "On the first frame the NavigationServer map has not synchronized region data and
> any path query will return empty. Wait for the NavigationServer synchronization by
> awaiting one frame in the script."

The official `CharacterBody3D` template in the same page defers setup out of
`_ready()`:

```gdscript
func _ready():
    navigation_agent.path_desired_distance = 0.5
    navigation_agent.target_desired_distance = 0.5
    # Make sure to not await during _ready.
    actor_setup.call_deferred()

func actor_setup():
    # Wait for the first physics frame so the NavigationServer can sync.
    await get_tree().physics_frame
    set_movement_target(movement_target_position)
```

The templates also guard every frame:

```gdscript
# Do not query when the map has never synchronized and is empty.
if NavigationServer3D.map_get_iteration_id(navigation_agent.get_navigation_map()) == 0:
    return
```

**Opinion:** both guards belong in the zombie script. Zombies spawned in later
waves hit the same empty-map condition as the level start.

### 1.11 The canonical `CharacterBody3D` chase loop — Fact

From `navigation_using_navigationagents.html`:

```gdscript
extends CharacterBody3D

@export var movement_speed: float = 4.0
@onready var navigation_agent: NavigationAgent3D = get_node("NavigationAgent3D")

func _ready() -> void:
    navigation_agent.velocity_computed.connect(Callable(_on_velocity_computed))

func set_movement_target(movement_target: Vector3):
    navigation_agent.set_target_position(movement_target)

func _physics_process(delta):
    if NavigationServer3D.map_get_iteration_id(navigation_agent.get_navigation_map()) == 0:
        return
    if navigation_agent.is_navigation_finished():
        return

    var next_path_position: Vector3 = navigation_agent.get_next_path_position()
    var new_velocity: Vector3 = global_position.direction_to(next_path_position) * movement_speed
    if navigation_agent.avoidance_enabled:
        navigation_agent.set_velocity(new_velocity)
    else:
        _on_velocity_computed(new_velocity)

func _on_velocity_computed(safe_velocity: Vector3):
    velocity = safe_velocity
    move_and_slide()
```

Note the units: this passes metres-per-second into `velocity`, which is correct
because `CharacterBody3D.velocity` is

> "Current velocity vector (typically meters per second), used and modified during
> calls to move_and_slide(). **Note:** A common mistake is setting this property to
> the desired velocity multiplied by `delta`…"
> (`https://docs.godotengine.org/en/4.7/classes/class_characterbody3d.html`)

(Avoid copying the `Node3D` variant of the template, which multiplies by `delta`
and uses `move_toward`; that pattern is for non-physics parents.)

`velocity_computed` fires from the physics step, so `move_and_slide()` there is
legal. **Opinion:** if attack/animation logic also needs the zombie's velocity,
read `velocity` after `move_and_slide()` rather than recomputing it.

---

## 2. Fast projectiles: `Area3D` vs `RayCast3D`

### 2.1 `Area3D` overlaps are one physics step stale — Fact

From `https://docs.godotengine.org/en/4.7/classes/class_area3d.html`, on
`get_overlapping_bodies()`:

> "For performance reasons (collisions are all processed at the same time) this list
> is modified once during the physics step, not immediately after objects are moved.
> Consider using signals instead."

**Inference:** an `Area3D` therefore cannot answer "what did this projectile pass
through since the last frame" — it only answers "what is inside me as of the last
physics step". At bullet speeds that gap is exactly the tunnelling window.

### 2.2 `ShapeCast3D` is documented as the fix for that limitation — Fact

From `https://docs.godotengine.org/en/4.7/classes/class_shapecast3d.html`:

> "Immediate collision overlaps can be done with the target_position set to
> `Vector3(0, 0, 0)` and by calling force_shapecast_update() within the same physics
> frame. This helps to overcome some limitations of Area3D when used as an
> instantaneous detection area, as collision information isn't immediately available
> to it."

> "Shape casting allows to detect collision objects by sweeping its shape along the
> cast direction determined by target_position. This is similar to RayCast3D, but it
> allows for sweeping a region of space, rather than just a straight line.
> **ShapeCast3D** can detect multiple collision objects."

And the cost note:

> "**Note:** Shape casting is more computationally expensive than ray casting."

### 2.3 `RayCast3D` timing rules — Fact

From `https://docs.godotengine.org/en/4.7/classes/class_raycast3d.html`:

> "**RayCast3D** calculates intersection every physics frame, and it holds the result
> until the next physics frame. For an immediate raycast, or if you want to configure
> a **RayCast3D** multiple times within the same physics frame, use
> force_raycast_update()."

> "To sweep over a region of 3D space, you can approximate the region with multiple
> **RayCast3D**s or use ShapeCast3D."

### 2.4 RigidBody3D projectile fallback — Fact

From `https://docs.godotengine.org/en/4.7/classes/class_rigidbody3d.html`,
`continuous_cd`:

> "Continuous collision detection tries to predict where a moving body will collide,
> instead of moving it and correcting its movement if it collided. Continuous
> collision detection is more precise, and misses fewer impacts by small, fast-moving
> objects. Not using continuous collision detection is faster to compute, but can
> miss small, fast-moving objects."

The engine's own troubleshooting page confirms the diagnosis and the alternates
(`https://docs.godotengine.org/en/4.7/tutorials/physics/troubleshooting_physics_issues.html`):

> "Objects are passing through each other at high speeds — This is known as
> *tunneling*. Enabling **Continuous CD** (Continuous Collision Detection) in the
> RigidBody properties can sometimes resolve this issue."
> Remedies listed: thicker static shapes, speed-scaled collision shapes, and
> "Increase Physics Ticks per Second".

### 2.5 Instantaneous queries must run in `_physics_process` — Fact

From `https://docs.godotengine.org/en/4.7/tutorials/physics/ray-casting.html`:

> "Godot physics runs by default in the same thread as game logic, but may be set to
> run on a separate thread… Due to this, the only time accessing space is safe is
> during the Node._physics_process() callback. Accessing it from outside this function
> may result in an error due to space being *locked*."

**Opinion / recommendation for Bulwark Defender:** do not use `Area3D` as the bullet
hit detector. Use a hitscan:

1. `intersect_ray()` from `get_world_3d().direct_space_state` inside
   `_physics_process` (cheapest, exact, no node per bullet), or
2. a `RayCast3D` with `force_raycast_update()` when several shots land in one frame,
   or
3. `ShapeCast3D` with `force_shapecast_update()` if the projectile needs width
   (rockets, shotgun cones).

Reserve `Area3D` for slow, persistent volumes (attack bubbles, trigger rooms) where
one physics step of latency is harmless. If a visible travelling projectile is
required, that is `RigidBody3D` + `continuous_cd`, and the damage decision should
still come from the ray so the result is not frame-rate dependent.

---

## 3. `CharacterBody3D` attack-range checks

### 3.1 `CharacterBody3D` has no built-in overlap query — Fact

Its documented surface is movement and slide results; the collision API is
`move_and_slide()` plus:

> "**get_last_slide_collision**() — Returns a KinematicCollision3D if a collision
> occurred. The returned value contains information about the latest collision that
> occurred during the last call to move_and_slide(). Returns `null` if no collision
> occurred."

> "**get_slide_collision**(slide_idx: int) — Returns a KinematicCollision3D, which
> contains information about a collision that occurred during the last call to
> move_and_slide()…"
> (`https://docs.godotengine.org/en/4.7/classes/class_characterbody3d.html`)

**Inference:** `get_last_slide_collision().get_collider()` is only usable after the
zombie has physically bumped something — it cannot express "the player is within
2 m in front of me" without the zombie first colliding.

### 3.2 `Area3D` range bubble — Fact

From `class_area3d.html`:

> "**body_entered**(body: Node3D) — Emitted when the received `body` enters this area.
> `body` can be a PhysicsBody3D, SoftBody3D or GridMap… Requires monitoring to be set
> to `true`."

`monitoring` defaults to `true`; `get_overlapping_bodies()` also requires that the
body's `collision_layer` be inside the area's `collision_mask`.

Warning worth heeding for a hand-made hitbox:

> "**Warning:** Using a ConcavePolygonShape3D inside a CollisionShape3D child of this
> node… may give unexpected results, since this collision shape is hollow. If this is
> not desired, it has to be split into multiple ConvexPolygonShape3Ds or primitive
> shapes like BoxShape3D…"

**Opinion / recommendation:** give each zombie an `Area3D` "AttackRange" child with
a `SphereShape3D` (or `CapsuleShape3D`), `collision_mask` = player layer only, and
drive cooldowns from `body_entered` / `body_exited` plus an explicit re-check on
attack. Do not poll `get_overlapping_bodies()` for the trigger condition — the class
docs themselves say "Consider using signals instead", and the list lags the physics
step. `global_position.distance_to(player.global_position)` is fine as a cheap
pre-filter before the actual attack, but a distance check ignores walls, so pair it
with the existing player-to-zombie ray pattern if attacking through geometry must be
blocked.

---

## 4. Crosshair / headshot from a camera ray

### 4.1 The documented pick-ray pattern — Fact

From `https://docs.godotengine.org/en/4.7/tutorials/physics/ray-casting.html`:

```gdscript
const RAY_LENGTH = 1000

func _physics_process(delta):
    var space_state = get_world_3d().direct_space_state
    var cam = $Camera3D
    var mousepos = get_viewport().get_mouse_position()

    var origin = cam.project_ray_origin(mousepos)
    var end = origin + cam.project_ray_normal(mousepos) * RAY_LENGTH
    var query = PhysicsRayQueryParameters3D.create(origin, end)
    query.collide_with_areas = true

    var result = space_state.intersect_ray(query)
```

> "Note that to enable collisions with Area3D, the boolean parameter
> `collide_with_areas` must be set to `true`."

`PhysicsRayQueryParameters3D.create()` defaults are not stated in the tutorial, but
`RayCast3D`'s equivalents default to `collide_with_areas = false` /
`collide_with_bodies = true`, so an `Area3D` head hitbox is invisible to the ray
until `collide_with_areas` is set explicitly.

Result dictionary keys, quoted (2D form; "The data is similar in 3D space"):

> "position: Vector2 # point in world space for collision
> normal: Vector2 # normal in world space for collision
> collider: Object # Object collided or null (if unassociated)
> collider_id: ObjectID # Object it collided against
> rid: RID # RID it collided against
> shape: int # shape index of collider
> metadata: Variant() # metadata of collider"

### 4.2 Self-hit avoidance — Fact

> "To avoid self-intersection, the `intersect_ray()` parameters object can take an
> array of exceptions via its `exclude` property."

```gdscript
query.exclude = [self]
```

### 4.3 `Camera3D` method semantics — Fact

From `https://docs.godotengine.org/en/4.7/classes/class_camera3d.html`:

> "**project_ray_origin**(screen_point: Vector2) — Returns a 3D position in world space,
> that is the result of projecting a point on the Viewport rectangle by the inverse
> camera projection. This is useful for casting rays in the form of (origin, normal)
> for object intersection or picking."

> "**project_ray_normal**(screen_point: Vector2) — Returns a normal vector in world
> space, that is the result of projecting a point on the Viewport rectangle by the
> inverse camera projection."

### 4.4 `hit_from_inside` trap — Fact

From `class_raycast3d.html`:

> "If `true`, the ray will detect a hit when starting inside shapes. In this case the
> collision normal will be `Vector3(0, 0, 0)`. Does not affect shapes with no volume
> like concave polygon or heightmap."

**Inference:** with `hit_from_inside = false` (the default), a crosshair ray that
starts inside a zombie's head volume reports nothing — the closer the camera gets to
a target, the more likely a headshot silently fails. Default false is usually the
right choice for a player-owned camera; the relevant case here is a muzzle that has
already clipped into geometry.

### 4.5 Orthographic camera caveat — Inference (not documented)

The project camera is orthographic (`orthographic size 9`, fixed ~45° aerial view).
`project_ray_origin` returns "a 3D position in world space" derived from the inverse
projection, which for an orthographic camera varies across the screen plane, while
`project_ray_normal` stays constant for every pixel. Neither the `Camera3D` class
page nor the ray-casting tutorial states this explicitly. **Opinion:** the tutorial
snippet works unchanged for ortho, but it should be verified with a rendered probe
(a marker at `origin` and `end`) because the "rays from a point light" intuition
does not apply. This is the single detail I could not confirm from docs.

**Opinion / recommendation for headshots:** keep the head as an `Area3D` on the
`head` collision layer, cast from `project_ray_origin(viewport.get_visible_rect().size / 2)`
(the crosshair is fixed at screen centre in this project; the aim ray for movement
is separate and already uses the XZ-plane intersection), set `collide_with_areas = true`
and `query.exclude = [player]`, then compare `result.collider` against the head
hitbox. Do not rely on `result.position.y` to decide "headshot" — that breaks as soon
as a zombie crouches or lies down.

---

## 5. Audio: `AudioStreamRandomizer` for zombie speech, and the 3D pattern

### 5.1 What it actually does — Fact

From `https://docs.godotengine.org/en/4.7/classes/class_audiostreamrandomizer.html`:

> "Picks a random AudioStream from the pool, depending on the playback mode, and
> applies random pitch shifting and volume shifting during playback."

> "**PLAYBACK_RANDOM_NO_REPEATS** = `0` — Pick a stream at random according to the
> probability weights chosen for each stream, but avoid playing the same stream twice
> in a row whenever possible. If only 1 sound is present in the pool, the same sound
> will always play, effectively allowing repeats to occur."

`random_pitch`:

> "The largest possible frequency multiplier of the random pitch variation. Pitch will
> be randomly chosen within a range of `1.0 / random_pitch` and `random_pitch`… A value
> of `2.0` means pitch will be randomized between double and half."

`random_pitch_semitones`:

> "The largest possible distance, in semitones, of the random pitch variation."
> "**Note:** Setting this property also sets random_pitch." (and vice versa)

`random_volume_offset_db`:

> "The intensity of random volume variation. Volume will be increased or decreased by
> a random value up to `random_volume_offset_db`… A value of `3.0` means volume will
> be randomized between `-3.0 dB` and `+3.0 dB`."

It is a **stream** (`Inherits: AudioStream`), not a player — it is assigned to an
`AudioStreamPlayer3D.stream`, and it exposes `add_stream(index, stream, weight)`
plus per-stream `weight` for probability.

### 5.2 The full property list is the evidence on "random delay" — Inference

The class's complete property table is:

```
playback_mode, random_pitch, random_pitch_semitones, random_volume_offset_db,
stream_{index}/stream, stream_{index}/weight, streams_count
```

There is no delay, interval, cooldown, or repetition field. **Conclusion:**
`AudioStreamRandomizer` gives you *variation* (which clip, pitch, volume) but not
*timing*. Randomised zombie vocal timing must be scheduled outside the stream —
`Timer`, `await get_tree().create_timer(randf_range(a, b)).timeout`, or a
`SceneTreeTimer` — and then call `play()`. Likewise there is no per-clip
minimum-gap enforcement, so `PLAYBACK_RANDOM_NO_REPEATS` only prevents immediate
duplicates; a single-line zombie can still repeat itself after 20 ms.

Also note `random_pitch` and `random_pitch_semitones` are two views of one value:
set one, and the other is overwritten.

### 5.3 One-shot bark pattern — Fact + Opinion

`AudioStreamPlayer3D` (`https://docs.godotengine.org/en/4.7/classes/class_audiostreamplayer3d.html`):

> "Plays audio with positional sound effects, based on the relative position of the
> audio listener. Positional effects include distance attenuation, directionality, and
> the Doppler effect. For greater realism, a low-pass filter is applied to distant
> sounds."

> "By default, audio is heard from the camera position. This can be changed by adding
> an AudioListener3D node to the scene and enabling it by calling
> AudioListener3D.make_current() on it."

> "**max_polyphony** = `1` … The maximum number of sounds this node can play at the same
> time. Playing additional sounds after this value is reached will cut off the oldest
> sounds."

> "**max_distance** = `0.0` … The distance past which the sound can no longer be heard
> at all. Only has an effect if set to a value greater than `0.0`… This can be used to
> prevent the **AudioStreamPlayer3D** from requiring audio mixing when the listener is
> far away, which saves CPU resources."

> "**unit_size** = `10.0` — The factor for the attenuation effect. Higher values make
> the sound audible over a larger distance."

> "**Note:** Hiding an **AudioStreamPlayer3D** node does not disable its audio output.
> To temporarily disable an **AudioStreamPlayer3D**'s audio output, set volume_db to a
> very low value like `-100`…"

**Opinion / recommendation:**

- **Footsteps (player):** stay with the current non-positional `AudioStreamPlayer` —
  that is a deliberate existing invariant in this project and the docs do not push
  positional audio for a sound the listener "is".
- **Zombie speech and world effects:** `AudioStreamPlayer3D` parented at the source
  (mouth marker / impact point), `max_polyphony` raised above 1 only where
  overlapping barks are wanted, and a finite `max_distance` so off-screen hordes do
  not consume mixing CPU.
- **One-shot effects:** the current pattern — a transient `AudioStreamPlayer3D`
  freed on `finished` — matches the documented API (`finished()` signal exists) and
  avoids the "hiding does not disable audio" trap.
- **Indoor/outdoor speech character:** `Area3D` can route 3D audio to dedicated
  buses — `Area3D.audio_bus_override`, `audio_bus_name`, `reverb_bus_enabled`,
  `reverb_bus_amount`, and `priority` ("Higher priority areas are processed first")
  — which is the documented way to give houses a different reverb from the street.
  This is directly relevant to "understand threats inside buildings".
- **Doppler:** only enable `doppler_tracking` if the `Camera3D`/`AudioListener3D` has
  it enabled too — the docs warn that otherwise "the Doppler effect will be heard but
  will not take the movement of the current listener into account".

---

## 6. Uncertainty flags for 4.7 specifically

| Item | Status | Detail |
| --- | --- | --- |
| `NavigationAgent3D` | **Flagged Experimental by the docs** | "This class may be changed or removed in future versions." |
| `Audio streams` tutorial page | **Stale** | Page banner: "The content of this page was not yet updated for Godot `4.7` and may be **outdated**." The `AudioStreamRandomizer` description there is corroborated by the class reference, so the claim holds. |
| `AudioStreamPlayer3D.playback_type` | **Experimental, per stale page** | "Playback Type is an experimental setting, and could change in future versions of Godot." Applies to Web sample-vs-stream behaviour; irrelevant to desktop 4.7 usage. |
| Orthographic + `project_ray_origin` | **Not documented** | Inference only; needs a rendered probe in this project's fixed 45° ortho camera. |
| "Use raycast for bullets" | **Not stated as a rule** | No official page says this outright. It is an inference from `Area3D` overlap latency, the `ShapeCast3D` "instantaneous detection area" note, and the tunneling page. |
| `PhysicsRayQueryParameters3D` defaults | **Not quoted** | Tutorial sets `collide_with_areas = true` explicitly; default values for mask/exclude come from `RayCast3D`-analogous behaviour, not a quoted line. Set them explicitly. |
