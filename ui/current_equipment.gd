@icon("res://addons/at-icons/control/info.svg")
class_name CurrentEquipment
extends PanelContainer
## Active-weapon readout: name, icon, cartridge counter and the active-reload
## timer.
##
## Rendering only. It renders the item `hud.gd` hands it and the reload timing
## `PlayerWeapon` reports, and decides nothing about gameplay: it owns no ammo
## bookkeeping, no reload rules and no win/lose state. Firing and reloading write
## `Item` state directly, so `_process` polls the live item for rounds instead of
## waiting for a signal.

@export_category("Nodes")
@export var name_label: RichTextLabel
@export var thumbnail: TextureRect
## Grid holding one AmmoTick per magazine round; columns stay as authored.
@export var ammo_count: GridContainer
## First cartridge, also the template for every other tick.
@export var ammo_tick: TextureRect
## Reserve rounds carried for the weapon's calibre.
@export var ammo_reserve: Label
@export var reload_timer: ProgressBar
## Marks the active-reload window; its LEFT edge sits at window_start of the bar.
@export var notch: Control
## Rides reload_progress, centred on the bar.
@export var pointer: Control
@export var animation_player: AnimationPlayer

@export_group("Ammunition")
## Live normal round: the authored white look.
@export var normal_modulate: Color = Color(1, 1, 1, 1)
## Gold round, fired before normal rounds, so it greys out first.
@export var gold_modulate: Color = Color(1.0, 0.84, 0.1)
## Spent round; greys in from the right end of the live block.
@export var spent_modulate: Color = Color(0.35, 0.35, 0.35, 0.75)

@export_group("Reload")
## Seconds the success flash lingers before the timer hides.
@export var linger_time: float = 0.4

var _weapon: PlayerWeapon
var _item: Item
var _ticks: Array[TextureRect] = []
var _placeholder: Texture2D
var _reload_time := 1.0
var _window_start := 0.0
var _window_length := 0.0
## Seconds left before a success flash hides the timer; 0 means not lingering.
var _linger_left := 0.0
var _pointer_half_width := 8.0
## Last painted ammo, so the per-frame poll is two integer comparisons.
var _rounds := -1
var _bonus := -1
var _reserve := -1


func _ready() -> void:
	if name_label == null or ammo_count == null or ammo_tick == null or reload_timer == null:
		push_error("CurrentEquipment: assign the label, ammo count, tick template and reload timer.")
		set_process(false)
		return
	_placeholder = thumbnail.texture if thumbnail != null else null
	if pointer != null:
		_pointer_half_width = (pointer.offset_right - pointer.offset_left) * 0.5
	reload_timer.hide()
	reload_timer.resized.connect(_place_notch)


func _process(delta: float) -> void:
	_poll_ammo()
	if _weapon != null and _weapon.is_reloading:
		_update_pointer()
	if _linger_left > 0.0:
		_linger_left = maxf(_linger_left - delta, 0.0)
		if is_zero_approx(_linger_left):
			_finish_reload()


## Rebuilds the readout for the active item. Called on bind, weapon switch and
## inventory changes; the tick grid is only rebuilt when the magazine size
## changes, so an inventory refresh on every shot stays cheap.
func setup(weapon_item: Item, data: ItemData, reserve: int) -> void:
	_item = weapon_item
	var magazine := data as WeaponData
	name_label.text = data.name_text() if data != null else "---"
	thumbnail.texture = data.icon if data != null and data.icon != null else _placeholder
	ammo_count.visible = magazine != null
	_rebuild_ticks(magazine.magazine_size if magazine != null else 0)
	_rounds = -1
	_bonus = -1
	update(
		weapon_item.rounds_in_magazine if weapon_item != null else 0,
		weapon_item.bonus_rounds if weapon_item != null else 0,
		reserve,
	)


## Cheap counter and reserve refresh; skipped when nothing changed.
func update(rounds: int, bonus_rounds: int, reserve: int) -> void:
	if rounds == _rounds and bonus_rounds == _bonus and reserve == _reserve:
		return
	_rounds = rounds
	_bonus = bonus_rounds
	_reserve = reserve
	_paint_ticks(rounds, bonus_rounds)
	if ammo_reserve != null:
		ammo_reserve.text = LocaleText.number(float(reserve), 0) if _item != null else ""


## Connects the weapon's reload signals; re-binding disconnects the previous one.
func bind_weapon(weapon: PlayerWeapon) -> void:
	if _weapon != null:
		if _weapon.reload_started.is_connected(_on_reload_started):
			_weapon.reload_started.disconnect(_on_reload_started)
		if _weapon.reload_completed.is_connected(_on_reload_completed):
			_weapon.reload_completed.disconnect(_on_reload_completed)
		if _weapon.reload_cancelled.is_connected(_on_reload_cancelled):
			_weapon.reload_cancelled.disconnect(_on_reload_cancelled)
		if _weapon.active_reload_succeeded.is_connected(_on_active_reload_succeeded):
			_weapon.active_reload_succeeded.disconnect(_on_active_reload_succeeded)
		if _weapon.active_reload_failed.is_connected(_on_active_reload_failed):
			_weapon.active_reload_failed.disconnect(_on_active_reload_failed)
	_weapon = weapon
	_finish_reload()
	if _weapon == null:
		return
	_weapon.reload_started.connect(_on_reload_started)
	_weapon.reload_completed.connect(_on_reload_completed)
	_weapon.reload_cancelled.connect(_on_reload_cancelled)
	_weapon.active_reload_succeeded.connect(_on_active_reload_succeeded)
	_weapon.active_reload_failed.connect(_on_active_reload_failed)


func _on_reload_started(reload_time: float, window_start: float, window_length: float) -> void:
	# Guard a zero-length timeline so the notch ratios cannot divide by zero.
	_reload_time = maxf(reload_time, 0.001)
	_window_start = window_start
	_window_length = window_length
	_linger_left = 0.0
	_play(&"RESET")
	reload_timer.max_value = 1.0
	reload_timer.value = 0.0
	_place_notch()
	_update_pointer()
	reload_timer.show()


func _on_active_reload_succeeded() -> void:
	# Linger so the success flash reads before the timer disappears; the weapon
	# also emits reload_completed, which must not cut it short.
	if linger_time <= 0.0:
		_finish_reload()
		return
	_linger_left = linger_time
	_play(&"reload_succeeded")


func _on_active_reload_failed() -> void:
	# Loops until reload_completed arrives, covering the slower failed tail.
	_play(&"reload_failed")


func _on_reload_completed() -> void:
	if _linger_left > 0.0:
		return
	_finish_reload()


func _on_reload_cancelled() -> void:
	_finish_reload()


## Every exit path ends here: hide the bar and play RESET, so the timer keeps
## its authored appearance for the next reload.
func _finish_reload() -> void:
	_linger_left = 0.0
	if reload_timer != null:
		reload_timer.hide()
	_play(&"RESET")


## Firing and reloading write Item state directly, often without an
## inventory.changed, so the counter polls the live item.
func _poll_ammo() -> void:
	if _item == null:
		return
	update(_item.rounds_in_magazine, _item.bonus_rounds, _reserve)


## The notch's LEFT edge is the anchor: window_start of the bar, its width the
## window length. Re-placed on resize; static for the whole reload.
func _place_notch() -> void:
	if notch == null or reload_timer == null:
		return
	var bar_width := reload_timer.size.x
	var start := _window_start / _reload_time
	var length := _window_length / _reload_time
	notch.offset_left = start * bar_width
	notch.offset_right = (start + length) * bar_width


func _update_pointer() -> void:
	if pointer == null or reload_timer == null or _weapon == null:
		return
	var progress := clampf(_weapon.reload_progress, 0.0, 1.0)
	reload_timer.value = progress
	pointer.offset_left = progress * reload_timer.size.x - _pointer_half_width
	pointer.offset_right = pointer.offset_left + _pointer_half_width * 2.0


## [normal live][gold live][grey spent], left to right. Grey grows from the
## right end of the live block because the rightmost round is fired first.
func _paint_ticks(rounds: int, bonus_rounds: int) -> void:
	var live := clampi(rounds, 0, _ticks.size())
	var gold := clampi(bonus_rounds, 0, live)
	var normal := live - gold
	for i in _ticks.size():
		var tick := _ticks[i]
		if i < normal:
			tick.self_modulate = normal_modulate
		elif i < live:
			tick.self_modulate = gold_modulate
		else:
			tick.self_modulate = spent_modulate


## One tick per magazine round. The authored AmmoTick stays tick #1 and seeds
## the duplicates, like InventoryWindow.item_template.
func _rebuild_ticks(magazine_size: int) -> void:
	var count := maxi(magazine_size, 1)
	if _ticks.size() == count:
		return
	for i in range(1, _ticks.size()):
		ammo_count.remove_child(_ticks[i])
		_ticks[i].queue_free()
	_ticks.clear()
	_ticks.append(ammo_tick)
	for i in range(1, count):
		var tick := ammo_tick.duplicate() as TextureRect
		ammo_count.add_child(tick)
		_ticks.append(tick)


func _play(animation: StringName) -> void:
	if animation_player != null and animation_player.has_animation(animation):
		animation_player.play(animation)
