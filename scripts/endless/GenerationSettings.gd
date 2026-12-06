@tool
class_name GenerationSettings
extends Resource

@export var entries: Array[RoomSettings]
@export var fallback: RoomSettings
@export var loop_level_count: int = 25


func get_settings(level: int) -> RoomSettings:
	if loop_level_count > 0:
		level = posmod(level, loop_level_count)

	var best: RoomSettings = null
	for entry in entries:
		if entry == null or entry.start_level > level:
			continue
		if best == null or entry.start_level > best.start_level:
			best = entry

	if best:
		return best

	push_warning("No room settings for level %d, using fallback" % level)
	return fallback if fallback else RoomSettings.new()
