extends Node
class_name Sounds

@export_group("Nodes")
@export var place: AudioStreamPlayer
@export var remove: AudioStreamPlayer
@export var start: AudioStreamPlayer
@export var deliver: AudioStreamPlayer
@export var fail: AudioStreamPlayer
@export var win: AudioStreamPlayer


func _ready() -> void:
	GameManager.part_placed.connect(func(_part: PartType, _left: int) -> void: place.play())
	GameManager.part_returned.connect(func(_part: PartType, _left: int) -> void: remove.play())
	GameManager.parcel_delivered.connect(_on_parcel_delivered)
	GameManager.state_changed.connect(_on_state_changed)


## Raises the pitch with every parcel of a type.
func _on_parcel_delivered(_type: ParcelType, delivered: int) -> void:
	if delivered > 0:
		deliver.pitch_scale = 1.0 + delivered * 0.08
		deliver.play()


func _on_state_changed(state: GameManager.State) -> void:
	match state:
		GameManager.State.RUNNING:
			start.play()
		GameManager.State.FAILED:
			fail.play()
		GameManager.State.WON:
			win.play()
