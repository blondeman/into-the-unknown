extends Menu

@export var level_select: Control
@export var settings: Control
@export var controls: Control
@export var credits: Control

func _on_start_pressed() -> void:
	GameManager.load_intro()


func _on_endless_pressed() -> void:
	GameManager.load_endless()


func _on_levels_pressed() -> void:
	navigate(level_select)


func _on_settings_pressed() -> void:
	navigate(settings)


func _on_controls_pressed() -> void:
	navigate(controls)


func _on_credits_pressed() -> void:
	navigate(credits)


func _on_quit_pressed() -> void:
	get_tree().quit()
