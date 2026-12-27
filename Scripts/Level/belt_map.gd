extends GridMap
class_name BeltMap

const DIRECTIONS: Array[Vector3i] = [Vector3i.FORWARD, Vector3i.RIGHT, Vector3i.BACK, Vector3i.LEFT]

@export var belt_material: StandardMaterial3D
@export var belt_height := 0.26
@export var marker: Node3D
@export var no_belts_message := "Keine Bänder mehr übrig."

var _level: LevelData
## Last cell of the line that is being drawn.
var _head: Vector3i
var _is_drawing := false
## True until the pointer leaves a belt it was pressed on.
var _is_tap := false

@onready var _straight := mesh_library.find_item_by_name("belt_straight")
@onready var _left := mesh_library.find_item_by_name("belt_corner_left")
@onready var _right := mesh_library.find_item_by_name("belt_corner_right")
@onready var _dock := mesh_library.find_item_by_name("dock")


func _ready() -> void:
	set_process_unhandled_input(false)
	GameManager.state_changed.connect(_on_state_changed)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var cell := _get_cell_at(event.position)
		_show_marker(cell)
		_draw_to(cell)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			var cell := _get_cell_at(event.position)
			_show_marker(cell)
			_begin(cell)
		else:
			_finish()


func setup(level: LevelData) -> void:
	_level = level
	clear()
	for dock in level.docks:
		set_cell_item(to_cell(dock), _dock, _get_orientation(Vector3i.RIGHT))


func to_cell(point: Vector2i) -> Vector3i:
	return Vector3i(point.x, 0, point.y)


## Returns the parcel type of the truck that is loaded at the cell, or null.
func get_truck(cell: Vector3i) -> ParcelType:
	return _level.trucks.get(Vector2i(cell.x, cell.z))


## Returns the direction in which parcels leave the cell, or zero if they stay.
func get_exit(cell: Vector3i) -> Vector3i:
	var item := get_cell_item(cell)
	if item == INVALID_CELL_ITEM:
		return Vector3i.ZERO
	var forward := _get_forward(cell)
	if item == _left:
		return Vector3i(forward.z, 0, -forward.x)
	if item == _right:
		return Vector3i(-forward.z, 0, forward.x)
	return forward


## Checks whether a parcel moving in the given direction can enter the cell.
func accepts(cell: Vector3i, direction: Vector3i) -> bool:
	if _is_belt(cell):
		return _get_forward(cell) == direction
	return get_truck(cell) != null and direction == Vector3i.RIGHT


## Returns the pose of a parcel after a share of its way (0 to 1) across the cell.
func get_parcel_pose(cell: Vector3i, progress: float) -> Transform3D:
	var tile := Transform3D(Basis.looking_at(Vector3.RIGHT), map_to_local(cell))
	var item := get_cell_item(cell)
	var turn := int(item == _right) - int(item == _left)
	if item == INVALID_CELL_ITEM:
		progress *= 0.5
	else:
		tile.basis = get_cell_item_basis(cell)
		if item == _dock:
			progress = 0.5 + progress * 0.5
	if turn == 0:
		return tile * Transform3D(Basis.IDENTITY, Vector3(0.0, belt_height, 0.5 - progress))
	var angle := progress * PI * 0.5
	var offset := Vector3(turn * (0.5 - 0.5 * cos(angle)), belt_height, 0.5 - 0.5 * sin(angle))
	return tile * Transform3D(Basis(Vector3.UP, -turn * angle), offset)


## Shifts the arrows on all belts, they share one material.
func scroll_to(tiles: float) -> void:
	belt_material.uv1_offset.y = fposmod(tiles, 1.0)


func _is_belt(cell: Vector3i) -> bool:
	return get_cell_item(cell) in [_straight, _left, _right]


func _is_inside(cell: Vector3i) -> bool:
	return cell.y == 0 and Rect2i(Vector2i.ZERO, _level.size).has_point(Vector2i(cell.x, cell.z))


func _is_truck(cell: Vector3i) -> bool:
	return get_truck(cell) != null or get_truck(cell + Vector3i.LEFT) != null


func _get_forward(cell: Vector3i) -> Vector3i:
	return Vector3i((-get_cell_item_basis(cell).z).round())


func _get_orientation(direction: Vector3i) -> int:
	return get_orthogonal_index_from_basis(Basis.looking_at(direction))


func _has_previous(belt: Vector3i) -> bool:
	return get_exit(belt - _get_forward(belt)) == _get_forward(belt)


## Projects the pointer onto the ground.
func _get_cell_at(pointer: Vector2) -> Vector3i:
	var camera := get_viewport().get_camera_3d()
	var ground := Plane(Vector3.UP, global_position)
	var origin := camera.project_ray_origin(pointer)
	var hit: Variant = ground.intersects_ray(origin, camera.project_ray_normal(pointer))
	if hit == null:
		return Vector3i.DOWN
	var point := to_local(hit)
	return local_to_map(Vector3(point.x, 0.0, point.z))


func _show_marker(cell: Vector3i) -> void:
	var is_free := get_cell_item(cell) == INVALID_CELL_ITEM and not _is_truck(cell)
	marker.visible = is_free and _is_inside(cell)
	marker.position = map_to_local(cell)


func _begin(cell: Vector3i) -> void:
	_is_tap = _is_belt(cell)
	_is_drawing = _is_inside(cell) and not _is_truck(cell)
	_head = cell
	if _is_drawing and get_cell_item(cell) == INVALID_CELL_ITEM:
		_is_drawing = _place(cell, _find_entry(cell))


## Extends the line cell by cell until it reaches the target or gets blocked.
func _draw_to(target: Vector3i) -> void:
	while _is_drawing and _head != target:
		var offset := target - _head
		var steps: Array[Vector3i] = [
			Vector3i(signi(offset.x), 0, 0), Vector3i(0, 0, signi(offset.z))
		]
		if absi(offset.z) > absi(offset.x):
			steps.reverse()
		if not _extend(steps[0]) and not _extend(steps[1]):
			return


func _finish() -> void:
	marker.hide()
	if _is_tap:
		_remove(_head)
	elif _is_drawing and _is_belt(_head):
		_turn_to_truck(_head)
	_is_drawing = false
	_is_tap = false


## Moves the end of the line one cell further. Returns false if the way is blocked.
func _extend(direction: Vector3i) -> bool:
	var is_belt := _is_belt(_head)
	if direction == Vector3i.ZERO or (not is_belt and direction != get_exit(_head)):
		return false
	var is_loose := is_belt and not _has_previous(_head)
	if is_belt and not is_loose and direction == -_get_forward(_head):
		_pull_back()
		return true

	var cell := _head + direction
	if _is_blocked(cell, direction):
		return false

	_is_tap = false
	_cut_after(_head)
	if _is_belt(cell):
		if _has_previous(cell) or get_exit(cell) == -direction:
			return false
		_set_belt(cell, direction, get_exit(cell))
		_is_drawing = false
	elif _is_truck(cell):
		_is_drawing = false
	elif not _place(cell, direction):
		return false
	if is_belt:
		_set_belt(_head, direction if is_loose else _get_forward(_head), direction)
	_head = cell
	return true


## Belts never block here because a line may replace or join them.
func _is_blocked(cell: Vector3i, direction: Vector3i) -> bool:
	if not _is_inside(cell) or get_cell_item(cell) == _dock:
		return true
	return _is_truck(cell) and not accepts(cell, direction)


## Takes back the last belt of the line.
func _pull_back() -> void:
	_is_tap = false
	_head -= _get_forward(_head)
	_cut_after(_head)


## Points the end of a line at a truck next to it.
func _turn_to_truck(cell: Vector3i) -> void:
	if get_truck(cell + Vector3i.RIGHT) == null:
		return
	if not _has_previous(cell):
		_set_belt(cell, Vector3i.RIGHT, Vector3i.RIGHT)
	elif _get_forward(cell) != Vector3i.LEFT:
		_set_belt(cell, _get_forward(cell), Vector3i.RIGHT)


func _set_belt(cell: Vector3i, entry: Vector3i, exit: Vector3i) -> void:
	var turn := entry.x * exit.z - entry.z * exit.x
	var item := _straight
	if turn != 0:
		item = _right if turn > 0 else _left
	set_cell_item(cell, item, _get_orientation(entry))


func _place(cell: Vector3i, direction: Vector3i) -> bool:
	if GameManager.belts_left == 0:
		GameManager.message_sent.emit(no_belts_message)
		return false
	_set_belt(cell, direction, direction)
	GameManager.message_sent.emit("")
	GameManager.belts_left -= 1
	return true


func _remove(cell: Vector3i) -> void:
	set_cell_item(cell, INVALID_CELL_ITEM)
	GameManager.message_sent.emit("")
	GameManager.belts_left += 1


## Removes all belts that follow the cell.
func _cut_after(cell: Vector3i) -> void:
	var line: Array[Vector3i] = [cell]
	var direction := get_exit(cell)
	var next := cell + direction
	while _is_belt(next) and accepts(next, direction) and next not in line:
		line.append(next)
		direction = get_exit(next)
		next += direction
	for belt: Vector3i in line.slice(1):
		_remove(belt)


## Returns the direction from which a neighbour feeds the cell, or right if there is none.
func _find_entry(cell: Vector3i) -> Vector3i:
	for direction in DIRECTIONS:
		if get_exit(cell - direction) == direction:
			return direction
	return Vector3i.RIGHT


func _on_state_changed(state: GameManager.State) -> void:
	set_process_unhandled_input(state == GameManager.State.BUILDING)
	marker.hide()
	_is_drawing = false
	_is_tap = false
