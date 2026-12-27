extends Resource
class_name PartType

enum Kind { BELT, CROSSING, SPLITTER, SORTER }

@export var kind := Kind.BELT
@export var title := ""
@export var icon: Texture2D
## Tile in the MeshLibrary. Belts use the straight tile here.
@export var tile: StringName
## Mirrored tile a sorter switches to when it is tapped.
@export var mirrored_tile: StringName
## Parcel type a sorter pushes aside.
@export var parcel_type: ParcelType
