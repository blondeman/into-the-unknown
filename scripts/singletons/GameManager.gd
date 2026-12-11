extends Node
const LEVEL_ID_MENU: int = -1
const LEVEL_ID_INTRO: int = -2
const LEVEL_ID_OUTRO: int = -3
const LEVEL_ID_ENDLESS: int = -4

const LEVEL_PATHS: Dictionary = {
	LEVEL_ID_MENU: "res://scenes/levels/main_menu.tscn",
	LEVEL_ID_INTRO: "res://scenes/levels/intro.tscn",
	LEVEL_ID_OUTRO: "res://scenes/levels/outro.tscn",
	LEVEL_ID_ENDLESS: "res://scenes/levels/endless.tscn",
	0: "res://scenes/levels/level_1.tscn",
	1: "res://scenes/levels/level_2.tscn",
	2: "res://scenes/levels/level_3.tscn",
}

var global_scene_paths: Array[String] = [
	"res://scenes/performance_monitor.tscn",
]
var transition_path: String = "res://scenes/levels/transition.tscn"

@warning_ignore("unused_signal")
signal on_rebake()
signal on_score_changed(amount: int, score: int, total: int)
signal on_max_score()
signal on_endless_score_changed(score: int)
signal on_level_loaded(level_id: int)

var current_scene: Node = null
var current_level_id: int = LEVEL_ID_MENU
var _transition_instance: Node = null
var is_loading: bool = false
var enemy_count: int = 0
var building_count: int = 0
var score: int = 0
var endless_score: int = 0

var endless_generation_settings: GenerationSettings = preload("res://resources/endless_settings/generation_settings.tres")

func _ready() -> void:
	for path in global_scene_paths:
		var new_scene = (load(path) as PackedScene).instantiate()
		get_tree().root.add_child.call_deferred(new_scene)

	current_scene = get_tree().current_scene
	if current_scene:
		var id = LEVEL_PATHS.find_key(current_scene.scene_file_path)
		if id != null:
			current_level_id = id

	_level_loaded()

func load_intro():
	load_level(LEVEL_ID_INTRO)

func load_outro():
	load_level(LEVEL_ID_OUTRO)

func load_menu():
	MusicManager.queue_track(MusicManager.Song.Snakeboots)
	load_level(LEVEL_ID_MENU)

func load_endless():
	MusicManager.queue_track(endless_generation_settings.get_settings(endless_score+1).song)
	load_level(LEVEL_ID_ENDLESS)


func load_next_level():
	if LEVEL_PATHS.has(current_level_id + 1):
		load_level(current_level_id + 1)
	else:
		load_outro()

func load_level(level: int) -> void:
	if is_loading:
		return
	if not LEVEL_PATHS.has(level):
		push_warning("No level registered for id %d" % level)
		return

	MusicManager.transition_next_track()

	if current_level_id == LEVEL_ID_ENDLESS and level == LEVEL_ID_ENDLESS:
		add_endless_score()

	is_loading = true
	current_level_id = level
	var level_path: String = LEVEL_PATHS[level]
	print("Loading " + level_path)

	_abort_transition()
	_transition_instance = (load(transition_path) as PackedScene).instantiate()
	get_tree().root.add_child.call_deferred(_transition_instance)
	_transition_instance.on_fade_in_finished.connect(
		_on_fade_in_finished.bind(level_path), CONNECT_ONE_SHOT
	)
	_transition_instance.fade_in()


func reload_level():
	load_level(current_level_id)


func _abort_transition() -> void:
	if not _transition_instance:
		return
	if _transition_instance.on_fade_in_finished.is_connected(_on_fade_in_finished):
		_transition_instance.on_fade_in_finished.disconnect(_on_fade_in_finished)
	if _transition_instance.on_fade_out_finished.is_connected(_on_fade_out_finished):
		_transition_instance.on_fade_out_finished.disconnect(_on_fade_out_finished)
	_transition_instance.queue_free()
	_transition_instance = null


func _on_fade_in_finished(level_path: String) -> void:
	if current_scene:
		current_scene.queue_free()
		await current_scene.tree_exited
	current_scene = (load(level_path) as PackedScene).instantiate()
	get_tree().root.add_child(current_scene)
	_transition_instance.on_fade_out_finished.connect(
		_on_fade_out_finished, CONNECT_ONE_SHOT
	)
	_transition_instance.fade_out()
	_level_loaded()


func _on_fade_out_finished() -> void:
	_transition_instance.queue_free()
	_transition_instance = null


func _level_loaded():
	if current_level_id != LEVEL_ID_ENDLESS:
		endless_score = 0
	score = 0
	building_count = 0
	enemy_count = 0
	
	is_loading = false
	await get_tree().process_frame
	on_level_loaded.emit(current_level_id)
	_set_score_total()

func _set_score_total():
	if current_level_id == LEVEL_ID_ENDLESS:
		on_endless_score_changed.emit(endless_score)
		return
	
	enemy_count = get_tree().get_nodes_in_group("enemy").size()
	building_count = get_tree().get_nodes_in_group("destructible").size()
	on_score_changed.emit(0, score, _max_score())


func add_score():
	if current_level_id == LEVEL_ID_ENDLESS:
		return
	if is_loading or _max_score() == 0:
		return
	score += 1
	on_score_changed.emit(1, score, _max_score())
	if score >= _max_score():
		on_max_score.emit()
		load_next_level()


func _max_score() -> int:
	return building_count + enemy_count


func add_endless_score():
	endless_score += 1
	on_endless_score_changed.emit(endless_score)


func find_player() -> PlayerController:
	return get_tree().get_first_node_in_group("player") as PlayerController


func get_endless_settings() -> RoomSettings:
	return get_endless_settings_for_level(endless_score)


func get_endless_settings_for_level(level: int) -> RoomSettings:
	return endless_generation_settings.get_settings(level)


## MEANT FOR DEBUGGING
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("debug"):
		load_endless()
