@tool
class_name GenerationSettings
extends Resource

@export var entries: Array[RoomSettings]
@export var fallback: RoomSettings


func get_settings(level: int) -> RoomSettings:
	for entry in entries:
		if entry and entry.settings and entry.contains_level(level):
			return entry.settings

	push_warning("No room settings for level %d, using fallback" % level)
	return fallback if fallback else RoomSettings.new()
