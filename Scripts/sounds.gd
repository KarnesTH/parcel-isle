extends Node
class_name Sounds

@export_group("Nodes")
@export var music: AudioStreamPlayer
@export var place: AudioStreamPlayer
@export var remove: AudioStreamPlayer
@export var start: AudioStreamPlayer
@export var deliver: AudioStreamPlayer
@export var fail: AudioStreamPlayer
@export var win: AudioStreamPlayer


func _ready() -> void:
	GameManager.style_changed.connect(_on_style_changed)
	GameManager.part_placed.connect(func(_part: PartType, _left: int) -> void: place.play())
	GameManager.part_returned.connect(func(_part: PartType, _left: int) -> void: remove.play())
	GameManager.parcel_delivered.connect(_on_parcel_delivered)
	GameManager.state_changed.connect(_on_state_changed)


## Night music starts right away, day music goes on only if it was playing.
func _on_style_changed(style: WorldStyle) -> void:
	var was_playing := music.playing
	music.stream = style.music
	music.volume_db = style.music_volume
	fail.stream = style.fail_sound
	if was_playing or style.is_dark:
		music.play()


## Raises the pitch with every parcel of a type.
func _on_parcel_delivered(_type: ParcelType, delivered: int) -> void:
	if delivered > 0:
		deliver.pitch_scale = 1.0 + delivered * 0.08
		deliver.play()


func _on_state_changed(state: GameManager.State) -> void:
	match state:
		GameManager.State.BUILDING:
			if not music.playing:
				music.play()
		GameManager.State.RUNNING:
			start.play()
		GameManager.State.FAILED:
			fail.play()
		GameManager.State.WON:
			win.play()
