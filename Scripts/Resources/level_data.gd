extends Resource
class_name LevelData

@export var title := ""
@export var hint := ""
@export var size := Vector2i(6, 5)
@export_range(0, 60) var belt_count := 5
## Seconds a parcel needs for one tile.
@export_range(0.1, 2.0, 0.05) var tile_time := 0.55

@export_group("Deliveries")
## Cells of the docks. Parcels leave to the right.
@export var docks: Array[Vector2i] = []
## Rear cell of each truck and the parcel type it takes. A truck also covers the cell to its right.
@export var trucks: Dictionary[Vector2i, ParcelType] = {}
## Parcels in the order they leave, dealt out to the docks in turn.
@export var parcels: Array[ParcelType] = []
## Tiles between two parcels of the same dock.
@export_range(1, 10) var spacing := 2

@export_group("Decoration")
@export var decoration_seed := 1
