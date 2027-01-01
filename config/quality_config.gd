extends RefCounted
## 画质档位配置与本地持久化。
## 高/低画质只影响画面表现（太阳阴影、泛光），不改变玩法数值。

const SETTINGS_PATH := "user://settings.cfg"
const SECTION := "video"
const QUALITY_KEY := "quality"

const QUALITY_HIGH := "high"
const QUALITY_LOW := "low"
const DEFAULT_QUALITY := QUALITY_HIGH


static func normalize_quality(value: String) -> String:
	return QUALITY_LOW if value == QUALITY_LOW else QUALITY_HIGH


static func load_quality() -> String:
	var config_file := ConfigFile.new()
	if config_file.load(SETTINGS_PATH) != OK:
		return DEFAULT_QUALITY
	return normalize_quality(String(config_file.get_value(SECTION, QUALITY_KEY, DEFAULT_QUALITY)))


static func save_quality(quality: String) -> void:
	var normalized := normalize_quality(quality)
	var config_file := ConfigFile.new()
	config_file.load(SETTINGS_PATH)
	config_file.set_value(SECTION, QUALITY_KEY, normalized)
	if config_file.save(SETTINGS_PATH) != OK:
		push_warning("保存画质设置失败：" + SETTINGS_PATH)


static func toggle_quality(quality: String) -> String:
	return QUALITY_LOW if normalize_quality(quality) == QUALITY_HIGH else QUALITY_HIGH


static func get_quality_label(quality: String) -> String:
	return "画质：高" if normalize_quality(quality) == QUALITY_HIGH else "画质：低"
