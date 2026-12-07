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

@export_group("Generation")
@export var max_rooms: int = 10
@export var max_depth: int = 10

@export_group("Environment")
@export var theme: RoomTheme = RoomTheme.Desert
@export var song: MusicManager.Song = MusicManager.Song.None
@export var wall: PackedScene
@export var floor_material: Material
@export var background_color: Color = Color("1d1d1d")
@export var ambient_light_color: Color = Color("652400")

@export_subgroup("Volumetric Fog", "volumetric_fog_")
@export_custom(PROPERTY_HINT_GROUP_ENABLE, "") var volumetric_fog: bool = false
@export var volumetric_fog_density: float = 0.05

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
