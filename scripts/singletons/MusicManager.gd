extends Node

enum Song {
	None,
	Coal_Slither,
	Early_Worm,
	Mild_Highs,
	Ourobotomy,
	Snake_Eyes,
	Snakeboots,
	Spurs_On_Wyrms,
}

var audio_stream_player: AudioStreamPlayer
var active_song: Song = Song.None
var queued_song: Song = Song.None

var fade_out_speed = 1
var fade_in_speed = 0

var _tween: Tween = null

func _ready() -> void:
	audio_stream_player = AudioStreamPlayer.new()
	add_child(audio_stream_player)
	
	audio_stream_player.volume_linear = 0
	queue_track(Song.Snakeboots)
	transition_next_track()


func queue_track(song: Song):
	queued_song = song


func transition_next_track():
	if active_song == Song.None:
		play_queued_track()
		return
	
	if active_song == queued_song or queued_song == Song.None:
		return
	
	stop_player()


func stop_player():
	if _tween:
		_tween.kill()
	_tween = create_tween()
	
	_tween.tween_property(audio_stream_player, "volume_linear", 0.0, fade_out_speed)
	_tween.finished.connect(
		_on_stop_player.bind(), CONNECT_ONE_SHOT
	)


func _on_stop_player():
	audio_stream_player.stop()
	active_song = Song.None
	play_queued_track()


func play_queued_track():
	if queued_song == Song.None:
		audio_stream_player.stop()
		return
	
	var track = _song_to_audio(queued_song)
	audio_stream_player.stream = track
	audio_stream_player.play()
	active_song = queued_song
	queued_song = Song.None
	
	if fade_in_speed > 0:
		if _tween:
			_tween.kill()
		_tween = create_tween()
		
		_tween.tween_property(audio_stream_player, "volume_linear", 1.0, fade_in_speed)
	else:
		audio_stream_player.volume_linear = 1.0


func _song_to_audio(song: Song) -> AudioStream:
	if song == Song.None:
		return null
	return load(_song_to_track(song)) as AudioStream


func _song_to_track(song: Song) -> String:
	match song:
		Song.Coal_Slither: 
			return "res://audio/music/Coal Slither.wav"
		Song.Early_Worm: 
			return "res://audio/music/Early Worm Gets The Bird.wav"
		Song.Mild_Highs: 
			return "res://audio/music/Mild Highs.wav"
		Song.Ourobotomy: 
			return "res://audio/music/Ourobotomy.wav"
		Song.Snake_Eyes: 
			return "res://audio/music/Snake Eyes.wav"
		Song.Snakeboots: 
			return "res://audio/music/Snakeboots.wav"
		Song.Spurs_On_Wyrms: 
			return "res://audio/music/Spurs On Wyrms.wav"
	return ""
