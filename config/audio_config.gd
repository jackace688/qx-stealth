extends RefCounted
## 0.5 音频配置：音效事件表、背景音乐、音量档位与持久化设置。
## 音效为 tools/generate_audio.py 程序合成的原创素材（CC0）；
## 背景音乐为用户提供的曲目：从开局起按顺序各播放一次，
## 不循环、不提前切换，阵亡/胜利/返回菜单都继续播放。
## 以后新增音乐：把 mp3 放进 assets/audio/music/，再往数组末尾追加路径即可。

const SETTINGS_PATH := "user://settings.cfg"
const SETTINGS_SECTION := "audio"
const DEFAULT_VOLUME := 0.75
const VOLUME_STEPS: Array[float] = [0.0, 0.25, 0.5, 0.75, 1.0]

const SFX: Dictionary = {
	"footstep_walk": {"path": "res://assets/audio/sfx/footstep_walk.wav", "volume_db": -12.0, "pitch_jitter": 0.07},
	"footstep_sprint": {"path": "res://assets/audio/sfx/footstep_sprint.wav", "volume_db": -9.0, "pitch_jitter": 0.09},
	"footstep_crouch": {"path": "res://assets/audio/sfx/footstep_crouch.wav", "volume_db": -17.0, "pitch_jitter": 0.05},
	"suspicious": {"path": "res://assets/audio/sfx/suspicious.wav", "volume_db": -10.0, "pitch_jitter": 0.03},
	"discovered": {"path": "res://assets/audio/sfx/discovered.wav", "volume_db": -6.0, "pitch_jitter": 0.02},
	"chase": {"path": "res://assets/audio/sfx/chase.wav", "volume_db": -7.0, "pitch_jitter": 0.02},
	"search": {"path": "res://assets/audio/sfx/search.wav", "volume_db": -10.0, "pitch_jitter": 0.03},
	"wanted_up": {"path": "res://assets/audio/sfx/wanted_up.wav", "volume_db": -7.0, "pitch_jitter": 0.0},
	"wanted_clear": {"path": "res://assets/audio/sfx/wanted_clear.wav", "volume_db": -9.0, "pitch_jitter": 0.0},
	"taser": {"path": "res://assets/audio/sfx/taser.wav", "volume_db": -5.0, "pitch_jitter": 0.04},
	"pistol": {"path": "res://assets/audio/sfx/pistol.wav", "volume_db": -4.0, "pitch_jitter": 0.03},
	"explosion": {"path": "res://assets/audio/sfx/explosion.wav", "volume_db": -4.0, "pitch_jitter": 0.04},
	"stone_throw": {"path": "res://assets/audio/sfx/stone_throw.wav", "volume_db": -13.0, "pitch_jitter": 0.05},
	"stone_land": {"path": "res://assets/audio/sfx/stone_land.wav", "volume_db": -8.0, "pitch_jitter": 0.08},
	"pickup": {"path": "res://assets/audio/sfx/pickup.wav", "volume_db": -9.0, "pitch_jitter": 0.0},
	"pickup_equipment": {"path": "res://assets/audio/sfx/pickup_equipment.wav", "volume_db": -8.0, "pitch_jitter": 0.0},
	"hide": {"path": "res://assets/audio/sfx/hide.wav", "volume_db": -9.0, "pitch_jitter": 0.04},
	"unhide": {"path": "res://assets/audio/sfx/unhide.wav", "volume_db": -10.0, "pitch_jitter": 0.04},
	"stun": {"path": "res://assets/audio/sfx/stun.wav", "volume_db": -8.0, "pitch_jitter": 0.0},
	"target_collected": {"path": "res://assets/audio/sfx/target_collected.wav", "volume_db": -5.0, "pitch_jitter": 0.0},
	"victory": {"path": "res://assets/audio/sfx/victory.wav", "volume_db": -5.0, "pitch_jitter": 0.0},
	"defeat": {"path": "res://assets/audio/sfx/defeat.wav", "volume_db": -5.0, "pitch_jitter": 0.0},
	"ui_click": {"path": "res://assets/audio/sfx/ui_click.wav", "volume_db": -15.0, "pitch_jitter": 0.0},
}

const MUSIC_PLAYLIST: Array[String] = [
	"res://assets/audio/music/mission_theme.mp3",
	"res://assets/audio/music/track_01.mp3",
	"res://assets/audio/music/track_02.mp3",
]
const MUSIC_VOLUME_DB := -12.0


static func load_volume() -> float:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) != OK:
		return DEFAULT_VOLUME
	var value: float = float(config.get_value(SETTINGS_SECTION, "volume", DEFAULT_VOLUME))
	return _snap_volume(value)


static func save_volume(volume: float) -> void:
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	config.set_value(SETTINGS_SECTION, "volume", clampf(volume, 0.0, 1.0))
	config.save(SETTINGS_PATH)


static func get_next_volume(current: float) -> float:
	var snapped := _snap_volume(current)
	for step in VOLUME_STEPS:
		if step > snapped + 0.001:
			return step
	return VOLUME_STEPS[0]


static func get_volume_label(volume: float) -> String:
	if volume <= 0.001:
		return "音量：静音"
	return "音量：%d%%" % int(round(volume * 100.0))


static func _snap_volume(value: float) -> float:
	var clamped := clampf(value, 0.0, 1.0)
	var best: float = VOLUME_STEPS[0]
	var best_delta := absf(clamped - best)
	for step in VOLUME_STEPS:
		var delta: float = absf(clamped - step)
		if delta < best_delta:
			best = step
			best_delta = delta
	return best
