class_name Menu
extends Control

var menu_manager: MenuManager

func _ready():
	menu_manager = find_parent("MenuManager")


func back():
	menu_manager.navigate_main()


func navigate(container: Control):
	menu_manager.navigate(container)
