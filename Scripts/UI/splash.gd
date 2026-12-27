extends CanvasLayer
class_name Splash

@export var player: AnimationPlayer
## Position in the animation where the last fade starts, a tap or key jumps there.
@export var skip_to := 4.6


func _input(event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
	if not event.is_pressed() or event.is_echo():
		return
	if player.current_animation_position < skip_to:
		player.seek(skip_to, true)


func _on_animation_player_animation_finished(_animation: StringName) -> void:
	queue_free()
