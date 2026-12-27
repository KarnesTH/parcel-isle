extends Node

signal level_loaded(level: LevelData)
signal state_changed(state: State)
signal belts_left_changed(left: int)
signal parcel_delivered(type: ParcelType, delivered: int)
signal message_sent(text: String)

enum State { BUILDING, RUNNING, FAILED, WON }

@export var levels: Array[LevelData] = []

@export_group("Nodes")
@export var fail_timer: Timer

var state := State.BUILDING
var level_index := 0
var level: LevelData
var belts_left := 0:
	set(value):
		belts_left = value
		belts_left_changed.emit(value)

var _delivered: Dictionary[ParcelType, int] = {}
var _parcels_left := 0


func _ready() -> void:
	load_level.call_deferred(0)


func load_level(index: int) -> void:
	level_index = index
	level = levels[index]
	level_loaded.emit(level)
	belts_left = level.belt_count
	build()
	message_sent.emit(level.hint)


func load_next_level() -> void:
	load_level((level_index + 1) % levels.size())


func is_last_level() -> bool:
	return level_index == levels.size() - 1


## Returns to building and resets the deliveries, the belts stay.
func build() -> void:
	fail_timer.stop()
	_delivered.clear()
	_parcels_left = level.parcels.size()
	for type in level.parcels:
		_delivered[type] = 0
		parcel_delivered.emit(type, 0)
	_set_state(State.BUILDING)


func start() -> void:
	message_sent.emit("")
	_set_state(State.RUNNING)


## Counts a parcel and wins the level once all of them have arrived.
func deliver(type: ParcelType) -> void:
	_delivered[type] += 1
	parcel_delivered.emit(type, _delivered[type])
	_parcels_left -= 1
	if _parcels_left == 0:
		_set_state(State.WON)


## Shows the reason and returns to building after a short pause.
func fail(reason: String) -> void:
	message_sent.emit(reason)
	_set_state(State.FAILED)
	fail_timer.start()


func _set_state(new_state: State) -> void:
	state = new_state
	state_changed.emit(state)


func _on_fail_timer_timeout() -> void:
	build()
