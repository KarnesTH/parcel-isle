extends Node3D
class_name Scenery

@export var rotor_time := 5.0
@export var cloud_drift := 0.6
@export var cloud_time := 7.0

@export_group("Lightning")
## Shortest and longest pause between two flashes in seconds, zero turns them off.
@export var lightning_pause := Vector2.ZERO
@export var lightning_energy := 2.5

@export_group("Nodes")
@export var sun: DirectionalLight3D
@export var rock: Node3D
## Holds everything that stands behind the working area.
@export var back: Node3D
@export var wind_turbine: Node3D
@export var clouds: Node3D

@onready var _sun_energy := sun.light_energy


func _ready() -> void:
	var rotor: Node3D = wind_turbine.get_node("Rotor")
	var spin := create_tween().set_loops()
	spin.tween_property(rotor, "rotation:z", -TAU, rotor_time).from(0.0)
	for cloud: Node3D in clouds.get_children():
		var x := cloud.position.x
		var drift := create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		drift.tween_property(cloud, "position:x", x + cloud_drift, cloud_time)
		drift.tween_property(cloud, "position:x", x, cloud_time)
	if lightning_pause.y > 0.0:
		_strike()


## Fits the scenery to a working area with grass around it.
func fit(size: Vector2i, border: int) -> void:
	rock.scale = Vector3(size.x + border * 2, 1.0, size.y + border * 2)
	back.position = Vector3(-size.x * 0.5, 0.0, -size.y * 0.5)
	wind_turbine.position.x = size.x + 0.5
	clouds.scale = Vector3.ONE * size.x / 6.0


## Lets the light flare up once and plans the next flash.
func _strike() -> void:
	var tween := create_tween()
	tween.tween_property(sun, "light_energy", _sun_energy, 0.6).from(lightning_energy)
	tween.tween_interval(randf_range(lightning_pause.x, lightning_pause.y))
	tween.tween_callback(_strike)
