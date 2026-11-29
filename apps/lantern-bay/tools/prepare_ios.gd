extends SceneTree

func _initialize() -> void:
	var team: String = OS.get_environment("TEAM_ID")
	var build: String = OS.get_environment("IOS_BUILD_NUMBER")
	if team.length() != 10 or not build.is_valid_int():
		push_error("Invalid iOS team or build configuration")
		quit(1)
		return
	var config := ConfigFile.new()
	if config.load("res://export_presets.cfg") != OK:
		quit(1)
		return
	config.set_value("preset.2.options", "application/app_store_team_id", team)
	config.set_value("preset.2.options", "application/version", build)
	if config.save("res://export_presets.cfg") != OK:
		quit(1)
		return
	quit(0)
