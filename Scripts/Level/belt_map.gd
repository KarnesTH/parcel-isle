extends GridMap
class_name BeltMap

const DIRECTIONS: Array[Vector3i] = [Vector3i.FORWARD, Vector3i.RIGHT, Vector3i.BACK, Vector3i.LEFT]

@export var belt: PartType
@export var belt_height := 0.26
## Height of the hop that lets parcels pass each other on a crossing.
@export var hop_height := 0.45
@export var marker: Node3D
@export var no_parts_message := "Davon ist nichts mehr übrig."

## Shared by all belts, assigned by the level together with the tiles.
var belt_material: StandardMaterial3D

var _level: LevelData
var _parts: Dictionary[int, PartType] = {}
## Parcels each splitter has already passed on.
var _split_counts: Dictionary[Vector3i, int] = {}
## Last cell of the line that is being drawn and the direction that led there.
var _head: Vector3i
var _heading: Vector3i
var _is_drawing := false
## True until the pointer leaves the cell it was pressed on.
var _is_tap := false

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
	_parts = {_left: belt, _right: belt}
	for part in level.parts:
		_parts[mesh_library.find_item_by_name(part.tile)] = part
		if part.kind == PartType.Kind.SORTER:
			_parts[mesh_library.find_item_by_name(part.mirrored_tile)] = part
	for dock in level.docks:
		set_cell_item(to_cell(dock), _dock, _get_orientation(Vector3i.RIGHT))
	for point in level.obstacles:
		set_cell_item(to_cell(point), mesh_library.find_item_by_name(level.obstacles[point]))


func to_cell(point: Vector2i) -> Vector3i:
	return Vector3i(point.x, 0, point.y)


## Returns the parcel type of the truck that is loaded at the cell, or null.
func get_truck(cell: Vector3i) -> ParcelType:
	return _level.trucks.get(Vector2i(cell.x, cell.z))


## Checks whether a parcel moving in the given direction can enter the cell.
func accepts(cell: Vector3i, direction: Vector3i) -> bool:
	var part := _get_part(cell)
	if part == null:
		return get_truck(cell) != null and direction == Vector3i.RIGHT
	return part.kind == PartType.Kind.CROSSING or _get_forward(cell) == direction


## Lets all splitters start on the left again.
func reset_splitters() -> void:
	_split_counts.clear()


## Returns the direction in which a parcel leaves the cell. Splitters switch sides on every call.
func route(cell: Vector3i, heading: Vector3i, type: ParcelType) -> Vector3i:
	var exits := _get_exits(cell, heading)
	var part := _get_part(cell)
	if part != null and part.kind == PartType.Kind.SPLITTER:
		var count: int = _split_counts.get(cell, 0)
		_split_counts[cell] = count + 1
		return exits[count % 2]
	if part != null and part.kind == PartType.Kind.SORTER:
		return exits[1] if type == part.parcel_type else exits[0]
	return exits[0]


## Returns the pose of a parcel after a share of its way (0 to 1) across the cell.
func get_parcel_pose(
	cell: Vector3i, heading: Vector3i, exit: Vector3i, progress: float
) -> Transform3D:
	var tile := Transform3D(Basis.looking_at(heading), map_to_local(cell))
	var item := get_cell_item(cell)
	var height := belt_height
	if item == INVALID_CELL_ITEM:
		progress *= 0.5
	elif item == _dock:
		progress = 0.5 + progress * 0.5
	elif _get_part(cell).kind == PartType.Kind.CROSSING and heading.z != 0:
		height += sin(progress * PI) * hop_height
	var turn := heading.x * exit.z - heading.z * exit.x
	if turn == 0:
		return tile * Transform3D(Basis.IDENTITY, Vector3(0.0, height, 0.5 - progress))
	var angle := progress * PI * 0.5
	var offset := Vector3(turn * (0.5 - 0.5 * cos(angle)), height, 0.5 - 0.5 * sin(angle))
	return tile * Transform3D(Basis(Vector3.UP, -turn * angle), offset)


## Shifts the arrows on all belts, they share one material.
func scroll_to(tiles: float) -> void:
	belt_material.uv1_offset.y = fposmod(tiles, 1.0)


func _get_part(cell: Vector3i) -> PartType:
	return _parts.get(get_cell_item(cell))


func _is_belt(cell: Vector3i) -> bool:
	return _get_part(cell) == belt


func _is_crossing(cell: Vector3i) -> bool:
	var part := _get_part(cell)
	return part != null and part.kind == PartType.Kind.CROSSING


func _is_empty(cell: Vector3i) -> bool:
	return get_cell_item(cell) == INVALID_CELL_ITEM


func _is_inside(cell: Vector3i) -> bool:
	return cell.y == 0 and Rect2i(Vector2i.ZERO, _level.size).has_point(Vector2i(cell.x, cell.z))


func _is_truck(cell: Vector3i) -> bool:
	return get_truck(cell) != null or get_truck(cell + Vector3i.LEFT) != null


func _get_forward(cell: Vector3i) -> Vector3i:
	return Vector3i((-get_cell_item_basis(cell).z).round())


func _get_orientation(direction: Vector3i) -> int:
	return get_orthogonal_index_from_basis(Basis.looking_at(direction))


func _turn_left(direction: Vector3i) -> Vector3i:
	return Vector3i(direction.z, 0, -direction.x)


## Returns all directions in which parcels can leave the cell.
func _get_exits(cell: Vector3i, heading: Vector3i) -> Array[Vector3i]:
	var item := get_cell_item(cell)
	var part := _get_part(cell)
	if part == null and item != _dock:
		return []
	var forward := _get_forward(cell)
	var left := _turn_left(forward)
	if item == _left:
		return [left]
	if item == _right:
		return [-left]
	if part == null or part.kind == PartType.Kind.BELT:
		return [forward]
	return _get_part_exits(cell, heading)


func _get_part_exits(cell: Vector3i, heading: Vector3i) -> Array[Vector3i]:
	var part := _get_part(cell)
	var forward := _get_forward(cell)
	var left := _turn_left(forward)
	match part.kind:
		PartType.Kind.CROSSING:
			return [heading]
		PartType.Kind.SPLITTER:
			return [left, -left]
	return [forward, left if _get_tile_name(cell) == part.mirrored_tile else -left]


## Checks whether something sends parcels from the cell in the given direction.
func _feeds(cell: Vector3i, direction: Vector3i) -> bool:
	while _is_crossing(cell):
		cell -= direction
	return direction in _get_exits(cell, direction)


func _has_previous(cell: Vector3i) -> bool:
	var forward := _get_forward(cell)
	return _feeds(cell - forward, forward)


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
	var can_replace := _is_belt(cell) and GameManager.selected_part != belt
	marker.visible = _is_inside(cell) and not _is_truck(cell) and (_is_empty(cell) or can_replace)
	marker.position = map_to_local(cell)


func _begin(cell: Vector3i) -> void:
	_is_drawing = _is_inside(cell) and not _is_truck(cell)
	_is_tap = _is_drawing
	_head = cell
	_heading = Vector3i.ZERO
	if _is_drawing and _is_empty(cell) and GameManager.selected_part == belt:
		_is_drawing = _place_belt(cell, _find_entry(cell))
		_is_tap = false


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
		_tap(_head)
	elif _is_drawing and _is_belt(_head):
		_turn_to_truck(_head)
	_is_drawing = false
	_is_tap = false


## Places the selected part, removes a belt or part, or mirrors a sorter.
func _tap(cell: Vector3i) -> void:
	var part := _get_part(cell)
	var selected := GameManager.selected_part
	if part == null and not _is_empty(cell):
		return
	if selected != belt and (part == null or part == belt):
		_place_part(cell, selected)
	elif part.kind == PartType.Kind.SORTER and _get_tile_name(cell) == part.tile:
		_set_tile(cell, part.mirrored_tile, _get_forward(cell))
	else:
		_remove(cell)


## Moves the end of the line one cell further. Returns false if the way is blocked.
func _extend(direction: Vector3i) -> bool:
	if direction == Vector3i.ZERO:
		return false
	if _is_empty(_head) and not _place_belt(_head, _find_entry(_head)):
		_is_drawing = false
		return false
	if _is_way_back(direction):
		_pull_back(-direction)
		return true
	var cell := _head + direction
	if not _can_leave(direction) or _is_blocked(cell, direction):
		return false

	_is_tap = false
	var is_loose := _is_belt(_head) and not _has_previous(_head)
	_cut_line(_head, _get_exits(_head, direction)[0] if _is_belt(_head) else direction)
	if not _connect(cell, direction):
		return false
	if _is_belt(_head):
		_set_belt(_head, direction if is_loose else _get_forward(_head), direction)
	_head = cell
	_heading = direction
	return true


## Links the next cell to the line, with a new belt if it is empty.
func _connect(cell: Vector3i, direction: Vector3i) -> bool:
	if _is_empty(cell) and not _is_truck(cell):
		return _place_belt(cell, direction)
	if _is_truck(cell):
		_is_drawing = false
	elif not _is_crossing(cell) and _get_forward(cell) != direction or _is_belt(cell):
		if _has_previous(cell) or -direction in _get_exits(cell, direction):
			return false
		if _is_belt(cell):
			_set_belt(cell, direction, _get_exits(cell, direction)[0])
			_is_drawing = false
		else:
			_set_tile(cell, _get_tile_name(cell), direction)
	return true


## Checks whether the direction leads back to where the line came from.
func _is_way_back(direction: Vector3i) -> bool:
	if _is_belt(_head):
		return direction == -_get_forward(_head) and _has_previous(_head)
	return _heading != Vector3i.ZERO and direction == -_heading


func _can_leave(direction: Vector3i) -> bool:
	if _is_belt(_head):
		return true
	if _is_crossing(_head):
		return _heading in [Vector3i.ZERO, direction]
	return direction in _get_exits(_head, direction)


## Belts never block here because a line may replace or join them.
func _is_blocked(cell: Vector3i, direction: Vector3i) -> bool:
	if not _is_inside(cell):
		return true
	if _is_truck(cell):
		return not accepts(cell, direction)
	return not _is_empty(cell) and _get_part(cell) == null


## Takes back the last belt of the line, other parts stay.
func _pull_back(heading: Vector3i) -> void:
	_is_tap = false
	_head -= heading
	_cut_line(_head, heading)
	_heading = heading if _is_crossing(_head) else _get_forward(_head)


## Removes the belts that follow the cell in the given direction, up to the next part.
func _cut_line(cell: Vector3i, direction: Vector3i) -> void:
	var line: Array[Vector3i] = []
	var next := cell + direction
	while _is_belt(next) and accepts(next, direction) and next != cell and next not in line:
		line.append(next)
		direction = _get_exits(next, direction)[0]
		next += direction
	for cut in line:
		_remove(cut)


## Points the end of a line at a truck next to it.
func _turn_to_truck(cell: Vector3i) -> void:
	if get_truck(cell + Vector3i.RIGHT) == null:
		return
	if not _has_previous(cell):
		_set_belt(cell, Vector3i.RIGHT, Vector3i.RIGHT)
	elif _get_forward(cell) != Vector3i.LEFT:
		_set_belt(cell, _get_forward(cell), Vector3i.RIGHT)


func _get_tile_name(cell: Vector3i) -> StringName:
	return mesh_library.get_item_name(get_cell_item(cell))


func _set_tile(cell: Vector3i, tile: StringName, direction: Vector3i) -> void:
	set_cell_item(cell, mesh_library.find_item_by_name(tile), _get_orientation(direction))


func _set_belt(cell: Vector3i, entry: Vector3i, exit: Vector3i) -> void:
	if exit == entry:
		_set_tile(cell, belt.tile, entry)
	else:
		var item := _left if exit == _turn_left(entry) else _right
		set_cell_item(cell, item, _get_orientation(entry))


func _place_belt(cell: Vector3i, direction: Vector3i) -> bool:
	if not _has_left(belt):
		return false
	_set_belt(cell, direction, direction)
	GameManager.place_part(belt)
	return true


## Puts the part on the cell and replaces a belt that lies there.
func _place_part(cell: Vector3i, part: PartType) -> void:
	if not _has_left(part):
		return
	var direction := _find_entry(cell)
	if _is_belt(cell):
		direction = _get_forward(cell)
		GameManager.return_part(belt)
	_set_tile(cell, part.tile, direction)
	GameManager.place_part(part)
	if GameManager.get_parts_left(part) == 0:
		GameManager.select_part(belt)


func _has_left(part: PartType) -> bool:
	if GameManager.get_parts_left(part) > 0:
		return true
	GameManager.message_sent.emit(no_parts_message)
	return false


func _remove(cell: Vector3i) -> void:
	var part := _get_part(cell)
	set_cell_item(cell, INVALID_CELL_ITEM)
	GameManager.return_part(part)


## Returns the direction from which a neighbour feeds the cell, or right if there is none.
func _find_entry(cell: Vector3i) -> Vector3i:
	for direction in DIRECTIONS:
		if _feeds(cell - direction, direction):
			return direction
	return Vector3i.RIGHT


func _on_state_changed(state: GameManager.State) -> void:
	set_process_unhandled_input(state == GameManager.State.BUILDING)
	marker.hide()
	_is_drawing = false
	_is_tap = false
