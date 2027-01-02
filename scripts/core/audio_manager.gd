extends Node
## 0.5 统一音频管理器（autoload: AudioManager）：
## - 管理 12 路音效播放池，以及开局即开始、跨场景不重放的多曲音乐播放列表；
## - 订阅 SoundEvents 噪音事件，自动把玩家脚步/石子落地映射为音效；
## - 提供主音量档位与静音设置（写入 user://settings.cfg 的 audio 段，M 键可切换静音）。
## 具体事件名、音量与资源路径见 config/audio_config.gd。

const AudioCfg = preload("res://config/audio_config.gd")
const SFX_POOL_SIZE := 12

var _volume := AudioCfg.DEFAULT_VOLUME
var _last_nonzero_volume := AudioCfg.DEFAULT_VOLUME
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_streams: Dictionary = {}
var _music_streams: Array[AudioStream] = []
var _music_player: AudioStreamPlayer
var _music_index := -1
var _music_playlist_started := false
var _sfx_cursor := 0
var _warmup_player: AudioStreamPlayer
var _sfx_warmed := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_volume = AudioCfg.load_volume()
	if _volume > 0.001:
		_last_nonzero_volume = _volume
	_apply_volume()

	_music_player = AudioStreamPlayer.new()
	_music_player.name = "MusicPlayer"
	_music_player.bus = "Master"
	add_child(_music_player)
	_music_player.finished.connect(_on_music_finished)

	_warmup_player = AudioStreamPlayer.new()
	_warmup_player.name = "SfxWarmupPlayer"
	_warmup_player.bus = "Master"
	add_child(_warmup_player)

	for i in range(SFX_POOL_SIZE):
		var player := AudioStreamPlayer.new()
		player.name = "SfxPlayer%d" % i
		player.bus = "Master"
		add_child(player)
		_sfx_players.append(player)

	if SoundEvents.has_signal("noise_emitted"):
		if not SoundEvents.noise_emitted.is_connected(_on_noise_emitted):
			SoundEvents.noise_emitted.connect(_on_noise_emitted)

	# 预加载全部音效与两首音乐，避免第一次播放时从磁盘读取造成卡顿。
	for event_key in AudioCfg.SFX:
		var sfx_entry: Dictionary = AudioCfg.SFX[event_key]
		_get_sfx_stream(String(event_key), String(sfx_entry.get("path", "")))
	for path in AudioCfg.MUSIC_PLAYLIST:
		_music_streams.append(_load_music_stream(path))


func _unhandled_input(event: InputEvent) -> void:
	if not InputMap.has_action("mute_audio"):
		return
	if event.is_action_pressed("mute_audio"):
		toggle_mute()
		get_viewport().set_input_as_handled()


func _exit_tree() -> void:
	if _music_player != null:
		_music_player.stop()
	for player in _sfx_players:
		player.stop()
	_sfx_streams.clear()
	_music_streams.clear()


## 首次播放前把这 23 个短音效的播放流各初始化一次（极低音量、立即停止），
## 避免浏览器/工作线程在第一次电击、开枪、爆炸时才创建音频播放实例造成顿卡。
func warmup_sfx() -> void:
	if _sfx_warmed or _warmup_player == null:
		return
	_sfx_warmed = true
	for event_key in AudioCfg.SFX:
		var entry: Dictionary = AudioCfg.SFX[event_key]
		var stream: AudioStream = _get_sfx_stream(String(event_key), String(entry.get("path", "")))
		if stream == null:
			continue
		_warmup_player.stream = stream
		_warmup_player.volume_db = -80.0
		_warmup_player.play()
		_warmup_player.stop()
	_warmup_player.stream = null


## 播放一个短音效；volume_offset_db 为相对配置音量的偏移（dB）。
func play_sfx(event_name: String, volume_offset_db: float = 0.0) -> void:
	if not AudioCfg.SFX.has(event_name) or _sfx_players.is_empty():
		return
	var entry: Dictionary = AudioCfg.SFX[event_name]
	var stream: AudioStream = _get_sfx_stream(event_name, String(entry.get("path", "")))
	if stream == null:
		return
	var player := _pick_sfx_player()
	player.stream = stream
	player.volume_db = float(entry.get("volume_db", 0.0)) + volume_offset_db
	var jitter := float(entry.get("pitch_jitter", 0.0))
	player.pitch_scale = 1.0 + randf_range(-jitter, jitter) if jitter > 0.0 else 1.0
	player.play()


## 从主菜单首次进入时启动音乐列表；之后无论切换关卡、返回菜单、胜利或阵亡，
## 都只由当前曲目自然播完来推进下一首，不重头播放、不循环。
func ensure_music_playlist_started() -> void:
	if _music_playlist_started or _music_player == null:
		return
	_music_playlist_started = true
	_music_index = 0 if not _music_streams.is_empty() else _music_streams.size()
	_play_music_index(_music_index)


func is_music_playlist_started() -> bool:
	return _music_playlist_started


func get_current_music_index() -> int:
	return _music_index


func get_music_playlist_size() -> int:
	return _music_streams.size()


func get_volume() -> float:
	return _volume


func get_volume_label() -> String:
	return AudioCfg.get_volume_label(_volume)


func is_muted() -> bool:
	return _volume <= 0.001


func set_volume(volume: float) -> void:
	_volume = clampf(volume, 0.0, 1.0)
	if _volume > 0.001:
		_last_nonzero_volume = _volume
	_apply_volume()
	AudioCfg.save_volume(_volume)


## 菜单“音量”按钮：按 0% → 25% → 50% → 75% → 100% → 0% 循环。
func cycle_volume() -> float:
	set_volume(AudioCfg.get_next_volume(_volume))
	return _volume


## 静音/取消静音：恢复上一次非零音量。
func toggle_mute() -> float:
	if _volume > 0.001:
		set_volume(0.0)
	else:
		set_volume(maxf(_last_nonzero_volume, AudioCfg.DEFAULT_VOLUME))
	return _volume


func _apply_volume() -> void:
	AudioServer.set_bus_mute(0, _volume <= 0.001)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(_volume, 0.001)))


func _pick_sfx_player() -> AudioStreamPlayer:
	for player in _sfx_players:
		if not player.playing:
			return player
	_sfx_cursor = (_sfx_cursor + 1) % _sfx_players.size()
	return _sfx_players[_sfx_cursor]


func _get_sfx_stream(event_name: String, path: String) -> AudioStream:
	if _sfx_streams.has(event_name):
		return _sfx_streams[event_name] as AudioStream
	if not ResourceLoader.exists(path):
		push_warning("AudioManager: 缺少音效资源 %s" % path)
		_sfx_streams[event_name] = null
		return null
	var stream := load(path) as AudioStream
	_sfx_streams[event_name] = stream
	return stream


func _load_music_stream(path: String) -> AudioStream:
	if not ResourceLoader.exists(path):
		push_warning("AudioManager: 缺少音乐资源 %s" % path)
		return null
	var stream := load(path) as AudioStream
	if stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = false
	return stream


func _play_music_index(index: int) -> void:
	if _music_player == null or index < 0 or index >= _music_streams.size():
		return
	var stream := _music_streams[index]
	if stream == null:
		return
	_music_player.stream = stream
	_music_player.volume_db = AudioCfg.MUSIC_VOLUME_DB
	_music_player.play()


func _on_music_finished() -> void:
	if not _music_playlist_started or _music_player == null:
		return
	var next_index := _music_index + 1
	if next_index >= _music_streams.size():
		# 两首播完即结束，不回头重放。
		_music_index = _music_streams.size()
		return
	_music_index = next_index
	_play_music_index(_music_index)


## SoundEvents 噪音总线 → 脚步/石子落地音效。
func _on_noise_emitted(_position: Vector3, radius: float, source: Node) -> void:
	if source == null or not is_instance_valid(source):
		return
	if source.is_in_group("stone_projectile"):
		play_sfx("stone_land")
		return
	if source.has_method("get_move_mode_name") and radius <= 6.0:
		var mode_name := String(source.call("get_move_mode_name"))
		if mode_name == "奔跑":
			play_sfx("footstep_sprint")
		elif mode_name == "蹲下":
			play_sfx("footstep_crouch")
		else:
			play_sfx("footstep_walk")
