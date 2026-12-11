extends Menu

func _on_level_button_pressed(level: int):
	GameManager.load_level(level)
