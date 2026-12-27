extends Node3D
class_name Level

@export var tiles: MeshLibrary
@export var belt_ends_message := "Hier geht es nicht weiter. Bau das Band fertig."
@export var wrong_truck_message := "Das ist der falsche Wagen."
@export var bounce_height := 0.08
@export var fall_time := 0.35

@export_group("Island")
## Grass around the working area in tiles.
@export_range(1, 5) var border := 2
@export_range(0.0, 1.0) var patch_chance := 0.15
@export_range(0.0, 1.0) var decoration_chance := 0.6
## Free tiles on the left and right of the back row, for warehouse and wind turbine.
@export var reserved := Vector2i(4, 1)
@export var side_decoration: Array[StringName] = [&"tree_pine", &"tree_round", &"bush"]
@export var front_decoration: Array[StringName] = [&"fence", &"bush", &"rock"]

@export_group("Camera")
@export var view_direction := Vector3(3.6, 14.75, 19.3)
@export var view_target := Vector3(0.0, -0.9, 0.3)
## Share of the screen the island may fill, the rest is left for the HUD.
@export var safe_area := Vector2(0.94, 0.7)

@export_group("Nodes")
@export var grid: Node3D
@export var ground: GridMap
@export var decoration: GridMap
@export var belts: BeltMap
@export var trucks: Node3D
@export var parcels: Node3D
@export var rock: Node3D
@export var wind_turbine: Node3D
@export var clouds: Node3D
@export var camera: Camera3D
@export var sun: DirectionalLight3D

var _data: LevelData
var _step := 0
var _progress := 0.0
var _parcel_cells: Dictionary[Node3D, Vector3i] = {}
var _parcel_types: Dictionary[Node3D, ParcelType] = {}
var _truck_models: Dictionary[Vector3i, Node3D] = {}


func _ready() -> void:
	set_process(false)
	GameManager.level_loaded.connect(_on_level_loaded)
	GameManager.state_changed.connect(_on_state_changed)
	get_viewport().size_changed.connect(_fit_camera)


func _process(delta: float) -> void:
	_progress += minf(delta / _data.tile_time, 1.0)
	if _progress >= 1.0:
		_progress -= 1.0
		_advance()
	if is_processing():
		_move_parcels()


## Lays grass with rounded corners around the working area.
func _build_ground() -> void:
	ground.clear()
	var area := Rect2i(Vector2i.ZERO, _data.size)
	var island := area.grow(border)
	var last := island.end - Vector2i.ONE
	for x in range(island.position.x, island.end.x):
		for y in range(island.position.y, island.end.y):
			var outward := Vector3i(int(x == last.x) - int(x == island.position.x), 0, 0)
			outward.z = int(y == last.y) - int(y == island.position.y)
			var item := &"grass_patch" if randf() < patch_chance else &"grass"
			var facing := Vector3i.FORWARD
			if area.has_point(Vector2i(x, y)):
				item = &"ground" if (x + y) % 2 == 0 else &"ground_alt"
			elif outward.x != 0 and outward.z != 0:
				item = &"grass_corner"
				facing = (
					Vector3i(0, 0, outward.z)
					if outward.x == -outward.z
					else Vector3i(outward.x, 0, 0)
				)
			elif outward != Vector3i.ZERO:
				item = &"grass_edge"
				facing = outward
			_set_tile(ground, Vector3i(x, 0, y), item, facing)


## Scatters decoration on the outer grass tiles, only low items in front of the working area.
func _build_decoration() -> void:
	decoration.clear()
	var size := _data.size
	var far := border - 1
	for y in range(0, size.y):
		_decorate(Vector3i(-1 - far, 0, y), side_decoration)
		_decorate(Vector3i(size.x + far, 0, y), side_decoration)
	for x in range(reserved.x, size.x - reserved.y):
		_decorate(Vector3i(x, 0, -1 - far), side_decoration)
	for x in range(0, size.x):
		_decorate(Vector3i(x, 0, size.y + far), front_decoration)
	wind_turbine.position.x = size.x + 0.5


func _decorate(cell: Vector3i, items: Array[StringName]) -> void:
	if randf() < decoration_chance:
		_set_tile(decoration, cell, items.pick_random(), Vector3i.FORWARD)


func _set_tile(map: GridMap, cell: Vector3i, item: StringName, facing: Vector3i) -> void:
	var orientation := map.get_orthogonal_index_from_basis(Basis.looking_at(facing))
	map.set_cell_item(cell, tiles.find_item_by_name(item), orientation)


func _build_trucks() -> void:
	for truck in trucks.get_children():
		truck.queue_free()
	_truck_models.clear()
	for point in _data.trucks:
		var cell := belts.to_cell(point)
		var truck: Node3D = _data.trucks[point].truck_model.instantiate()
		trucks.add_child(truck)
		truck.transform = Transform3D(Basis.looking_at(Vector3.RIGHT), belts.map_to_local(cell))
		_truck_models[cell] = truck


## Moves the camera back until the whole island is inside the safe area.
func _fit_camera() -> void:
	if _data == null:
		return
	camera.look_at_from_position(view_target + view_direction, view_target)
	var slope := tan(deg_to_rad(camera.fov) * 0.5)
	var screen := get_viewport().get_visible_rect().size
	var limits := Vector2(slope * screen.aspect(), slope) * safe_area
	var island := _data.size + Vector2i.ONE * border * 2
	var box := AABB(
		Vector3(-island.x * 0.5, 0.0, -island.y * 0.5), Vector3(island.x, 1.0, island.y)
	)
	var distance := 0.0
	for index in 8:
		var corner := (box.get_endpoint(index) - view_target) * camera.global_basis
		distance = maxf(distance, absf(corner.x) / limits.x + corner.z)
		distance = maxf(distance, absf(corner.y) / limits.y + corner.z)
	camera.global_position = view_target + view_direction.normalized() * distance
	camera.far = distance + 40.0
	sun.directional_shadow_max_distance = distance + 15.0


func _start() -> void:
	_step = 0
	_progress = 0.0
	_release_parcels()
	_move_parcels()
	set_process(true)


func _clear_parcels() -> void:
	for parcel in parcels.get_children():
		parcel.queue_free()
	_parcel_cells.clear()
	_parcel_types.clear()
	belts.scroll_to(0.0)


func _move_parcels() -> void:
	for parcel in _parcel_cells:
		parcel.transform = belts.get_parcel_pose(_parcel_cells[parcel], _progress)
	belts.scroll_to(_step + _progress)


## Hands every parcel over to the next cell and releases new ones.
func _advance() -> void:
	_step += 1
	for parcel: Node3D in _parcel_cells.keys():
		if belts.get_truck(_parcel_cells[parcel]) != null:
			_deliver(parcel)
		else:
			_pass_on(parcel)
		if not is_processing():
			return
	_release_parcels()


func _pass_on(parcel: Node3D) -> void:
	var cell := _parcel_cells[parcel]
	var direction := belts.get_exit(cell)
	if belts.accepts(cell + direction, direction):
		_parcel_cells[parcel] = cell + direction
		return
	parcel.transform = belts.get_parcel_pose(cell, 1.0)
	_drop(parcel, direction)
	GameManager.fail(belt_ends_message)


func _deliver(parcel: Node3D) -> void:
	var cell := _parcel_cells[parcel]
	var type := _parcel_types[parcel]
	if belts.get_truck(cell) != type:
		GameManager.fail(wrong_truck_message)
		return
	_parcel_cells.erase(parcel)
	_parcel_types.erase(parcel)
	parcel.queue_free()
	_bounce(_truck_models[cell])
	GameManager.deliver(type)


## Every dock releases its next parcel once the previous one has made enough room.
func _release_parcels() -> void:
	if _step % _data.spacing != 0:
		return
	var first := floori(float(_step) / _data.spacing) * _data.docks.size()
	for index in _data.docks.size():
		if first + index >= _data.parcels.size():
			return
		var type := _data.parcels[first + index]
		var parcel: Node3D = type.parcel_model.instantiate()
		parcels.add_child(parcel)
		_parcel_cells[parcel] = belts.to_cell(_data.docks[index])
		_parcel_types[parcel] = type


func _bounce(truck: Node3D) -> void:
	var tween := truck.create_tween().set_trans(Tween.TRANS_SINE)
	tween.tween_property(truck, "position:y", bounce_height, 0.12).set_ease(Tween.EASE_OUT)
	tween.tween_property(truck, "position:y", 0.0, 0.12).set_ease(Tween.EASE_IN)


## Lets a parcel fall off the end of the belt.
func _drop(parcel: Node3D, direction: Vector3i) -> void:
	var landing := parcel.position + direction * 0.5
	landing.y = 0.0
	var tween := parcel.create_tween().set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tween.tween_property(parcel, "position", landing, fall_time)


func _on_level_loaded(data: LevelData) -> void:
	_data = data
	seed(data.decoration_seed)
	grid.position = Vector3(-data.size.x * 0.5, 0.0, -data.size.y * 0.5)
	rock.scale = Vector3(data.size.x + border * 2, 1.0, data.size.y + border * 2)
	clouds.scale = Vector3.ONE * data.size.x / 6.0
	belts.setup(data)
	_build_ground()
	_build_decoration()
	_build_trucks()
	_fit_camera()


func _on_state_changed(state: GameManager.State) -> void:
	set_process(false)
	match state:
		GameManager.State.BUILDING:
			_clear_parcels()
		GameManager.State.RUNNING:
			_start()
