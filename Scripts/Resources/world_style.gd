extends Resource
class_name WorldStyle

@export var scenery: PackedScene
## Libraries of all styles share the same item names and ids.
@export var tiles: MeshLibrary
@export var belt_material: StandardMaterial3D
## Uses the dark models of the parcel types.
@export var is_dark := false
## Speeds up the parcels.
@export_range(0.5, 3.0, 0.05) var speed := 1.0

@export_group("Sound")
@export var music: AudioStream
@export var music_volume := -14.0
@export var fail_sound: AudioStream

@export_group("Texts")
@export var title := "Paketinsel"
@export var title_font: Font
@export_multiline var description := ""
@export var won_title := "Alles geliefert!"
