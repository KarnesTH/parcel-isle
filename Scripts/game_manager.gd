extends Node

signal style_changed(style: WorldStyle)
signal level_loaded(level: LevelData)
signal state_changed(state: State)
signal paused_changed(is_paused: bool)
signal part_selected(part: PartType)
signal part_placed(part: PartType, left: int)
signal part_returned(part: PartType, left: int)
signal parcel_delivered(type: ParcelType, delivered: int)
signal message_sent(text: String)

enum State { MENU, BUILDING, RUNNING, FAILED, WON, FINISHED }

const PROGRESS_PATH := "user://progress.cfg"

@export var levels: Array[LevelData] = []
@export var day: WorldStyle
@export var night: WorldStyle

@export_group("Nodes")
@export var fail_timer: Timer

var state := State.MENU
var style: WorldStyle
var level_index := 0
var level: LevelData
var selected_part: PartType

var _parts_left: Dictionary[PartType, int] = {}
var _delivered: Dictionary[ParcelType, int] = {}
var _parcels_left := 0


func _ready() -> void:
	_open_world.call_deferred()


## Switches between the normal world and the hidden one.
func toggle_night() -> void:
	_set_style(day if style == night else night)


func play() -> void:
	build()
	message_sent.emit(level.hint)


## Pauses during a level, menus and the won screen have nothing to pause.
func pause() -> void:
	if state in [State.BUILDING, State.RUNNING, State.FAILED]:
		_set_paused(true)


func resume() -> void:
	_set_paused(false)


## Returns to the menu and keeps the placed parts of the level.
func open_menu() -> void:
	fail_timer.stop()
	_set_paused(false)
	_set_state(State.MENU)


func restart() -> void:
	_save_progress(0)
	_load_level(0)
	play()


func load_next_level() -> void:
	if is_last_level():
		_save_progress(0)
		_set_state(State.FINISHED)
		return
	_load_level(level_index + 1)
	play()


func is_last_level() -> bool:
	return level_index == levels.size() - 1


## Returns to building and resets the deliveries, the parts stay.
func build() -> void:
	fail_timer.stop()
	_reset_deliveries()
	_set_state(State.BUILDING)


func start() -> void:
	message_sent.emit("")
	_set_state(State.RUNNING)


func select_part(part: PartType) -> void:
	selected_part = part
	part_selected.emit(part)


func get_parts_left(part: PartType) -> int:
	return _parts_left[part]


func place_part(part: PartType) -> void:
	_parts_left[part] -= 1
	message_sent.emit("")
	part_placed.emit(part, _parts_left[part])


func return_part(part: PartType) -> void:
	_parts_left[part] += 1
	message_sent.emit("")
	part_returned.emit(part, _parts_left[part])


## Counts a parcel and wins the level once all of them have arrived.
func deliver(type: ParcelType) -> void:
	_delivered[type] += 1
	parcel_delivered.emit(type, _delivered[type])
	_parcels_left -= 1
	if _parcels_left > 0:
		return
	if not is_last_level():
		_save_progress(level_index + 1)
	_set_state(State.WON)


## Shows the reason and returns to building after a short pause.
func fail(reason: String) -> void:
	message_sent.emit(reason)
	_set_state(State.FAILED)
	fail_timer.start()


func _open_world() -> void:
	_set_style(day)
	_load_level(_load_progress())


func _set_style(new_style: WorldStyle) -> void:
	style = new_style
	style_changed.emit(style)


func _load_level(index: int) -> void:
	level_index = index
	level = levels[index]
	_parts_left = level.parts.duplicate()
	level_loaded.emit(level)
	select_part(level.parts.keys()[0])
	_reset_deliveries()


func _reset_deliveries() -> void:
	_delivered.clear()
	_parcels_left = level.parcels.size()
	for type in level.parcels:
		if type not in _delivered:
			_delivered[type] = 0
			parcel_delivered.emit(type, 0)


func _set_paused(is_paused: bool) -> void:
	get_tree().paused = is_paused
	paused_changed.emit(is_paused)


func _set_state(new_state: State) -> void:
	state = new_state
	state_changed.emit(state)


## Returns the saved level, or the first one if the file is missing or invalid.
func _load_progress() -> int:
	var file := ConfigFile.new()
	if file.load(PROGRESS_PATH) != OK:
		return 0
	var index: Variant = file.get_value("progress", "level", 0)
	return index if index is int and index >= 0 and index < levels.size() else 0


func _save_progress(index: int) -> void:
	var file := ConfigFile.new()
	file.set_value("progress", "level", index)
	file.save(PROGRESS_PATH)


func _on_fail_timer_timeout() -> void:
	build()
