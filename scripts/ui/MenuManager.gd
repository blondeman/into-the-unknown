class_name MenuManager
extends Node

@export var menu_list: Array[Control]

func _ready():
	navigate_main()


func navigate_main():
	navigate(menu_list[0])


func navigate(container: Control):
	_hide_containers()
	container.visible = true


func _hide_containers():
	for container in menu_list:
		container.visible = false
