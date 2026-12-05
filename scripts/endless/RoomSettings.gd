@tool
class_name RoomSettings
extends Resource

enum RoomTheme {
	Desert,
	Jungle,
	Castle,
	Snow,
	Cave
}

@export var start_level: int = 0
@export var end_level: int = 10

@export_group("Generation")
@export var theme: RoomTheme = RoomTheme.Desert
@export var max_rooms: int = 10
@export var max_depth: int = 10

@export_group("Room")
@export var min_room_size: int = 5
@export var max_room_size: int = 20
@export var max_room_height: int = 10
@export var chamber_placement_attempts: int = 10

@export_group("Chambers")
@export var min_chamber_count: int = 2
@export var max_chamber_count: int = 4
@export var min_chamber_size: int = 3
@export var max_chamber_size: int = 7

@export_group("Exits")
@export var min_exit_count: int = 1
@export var max_exit_count: int = 3
