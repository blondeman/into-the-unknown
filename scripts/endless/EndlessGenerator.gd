@tool
class_name EndlessGenerator
extends Node3D

@export_group("Settings")
@export var generation_settings: GenerationSettings
@export var global_scale: float = 3.0
@export var max_push_distance: float = 40.0

@export var seed: String
var rng: RandomNumberGenerator
var current_settings: RoomSettings

@export_group("Refs")
@export var room_scene: PackedScene
var rooms: Array[Room]
@export var world_mesh: WorldMesh
@export var environment: EnvironmentSettings

@export_group("Enemies")
@export var enemies: Array[PackedScene]
@export var enemy_count_min: int = 20
@export var enemy_count_max: int = 25

@export_group("Structures")
@export var structures: Array[PackedScene]
@export var structure_count_min: int = 10
@export var structure_count_max: int = 15

@export_group("Items")
@export var items: Array[PackedScene]

@export_group("Debug")
@export var draw_room_bounds: bool = false
@export var preview_level: int = 0
@export var override_preview_settings: RoomSettings
@export_tool_button("Preview Seed", "ToolAddNode") var preview: Callable = preview_seed
@export_tool_button("Random Seed", "ToolAddNode") var preview_random: Callable = preview_random_seed
@export_tool_button("Clear", "Clear") var clear: Callable = clear_preview

signal maze_generated(rooms: Array[Room])
signal on_seed_changed(seed: String)

func _ready():
	if Engine.is_editor_hint():
		return
	
	generate_maze()
	
	generate_enemies()
	generate_structures()
	
	await get_tree().physics_frame
	await get_tree().physics_frame
	
	GameManager.on_rebake.emit()
	maze_generated.emit(rooms)


func random_seed():
	rng = RandomNumberGenerator.new()
	rng.randomize()
	seed = str(rng.seed)
	rng.seed = hash(seed)


func generate_enemies():
	generate_objects(enemy_count_min, enemy_count_max, enemies)


func generate_structures():
	var generated_structures: Array = generate_objects(structure_count_min, structure_count_max, structures)
	for structure in generated_structures:
		if structure is Destructible:
			structure.dropped_item = items[randi_range(0, len(items)-1)]


func generate_objects(count_min: int, count_max: int, object_list: Array) -> Array[Node3D]:
	var count = randi_range(count_min, count_max)
	var objects: Array = []
	for i in count:
		var id = randi_range(0,len(object_list) - 1)
		var room_id = randi_range(1,len(rooms) - 1)
		var scene = object_list[id]
		objects.append(rooms[room_id].spawn_scene(scene))
	return objects

## Generates the whole maze up front. No meshes are built here - GenerationTracker loads and
## unloads them later based on where the target is.
func generate_maze():
	clear_rooms()
	
	if Engine.is_editor_hint():
		if override_preview_settings != null:
			current_settings = override_preview_settings
		else:
			current_settings = generation_settings.get_settings(preview_level)
	else:
		current_settings = generation_settings.get_settings(GameManager.endless_score)

	world_mesh.set_settings(current_settings)
	if environment:
		environment.set_theme(current_settings)

	if seed == "":
		random_seed()
	else:
		rng = RandomNumberGenerator.new()
		rng.seed = hash(seed)
	on_seed_changed.emit(seed)

	# breadth-first, so sibling branches get space before any one branch runs deep
	var queue: Array[Room] = [generate_room()]
	while not queue.is_empty():
		queue.append_array(branch_room(queue.pop_front()))
	
	rooms.get(len(rooms) - 1).generate_hole()


func generate_room(entrance: Doorway = null, depth: int = 0, previous_room: Room = null) -> Room:
	if len(rooms) >= current_settings.max_rooms:
		return null
	
	var new_room: Room = room_scene.instantiate()
	new_room.debug_room_bound = draw_room_bounds
	new_room.set_rng(rng)
	new_room.set_scale_factor(global_scale)
	new_room.set_max_depth(current_settings.max_depth)
	add_child(new_room)
	if Engine.is_editor_hint():
		new_room.owner = get_tree().edited_scene_root
	new_room.generate(entrance, depth, previous_room, current_settings)

	if not new_room.resolve_overlaps(rooms, max_push_distance * global_scale):
		new_room.queue_free()
		return null

	rooms.append(new_room)
	world_mesh.add_room(new_room)
	return new_room


func clear_rooms():
	world_mesh.clear_rooms()
	for room in rooms:
		if is_instance_valid(room):
			room.queue_free()
	rooms.clear()


func get_room_index_at(new_entrance: Doorway) -> int:
	return rooms.find_custom(func(r): return r.entrance and r.get_doorway_local_to_global(r.entrance.position) == new_entrance.position)


## Generates a room behind each of room's exits and returns the newly created rooms.
## Exits that can't fit a room are removed from room.
func branch_room(room: Room) -> Array[Room]:
	var new_rooms: Array[Room] = []
	var failed_exits: Array[Doorway] = []

	for exit in room.exits:
		var new_entrance: Doorway = Doorway.new(room.get_doorway_local_to_global(exit.position), exit.direction * -1)
		if get_room_index_at(new_entrance) != -1:
			continue # a room already exists at this doorway

		var new_room: Room = generate_room(new_entrance, room.depth + 1, room)
		if new_room:
			new_rooms.append(new_room)
		else:
			failed_exits.append(exit)

	for exit in failed_exits:
		room.remove_exit(exit)

	return new_rooms


func preview_seed():
	if not Engine.is_editor_hint():
		return
	generate_maze()


func preview_random_seed():
	random_seed()
	preview_seed()


func clear_preview():
	if not Engine.is_editor_hint():
		return
	clear_rooms()
