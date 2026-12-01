extends SceneTree

# App Store screenshots rendered from the real game at device resolution (Claude 2026-11-30).
# Usage: godot --path . --resolution WxH --script qa/tests/store_shots.gd -- <tag> <language...>
# Prices come from a fake StoreKit that answers with the approved USD prices; nothing is charged.

var out: String = "res://qa/results/store/"
var path: String = "user://isolated-store-shots.json"
var view: Control
var tag: String = "iphone"

class FakeStore extends Object:
	signal response(name: String, data: Dictionary)
	func request(name: String, data: Dictionary) -> int:
		if name == "products":
			call_deferred("_answer", data.productIDs)
		return 0
	func _answer(ids: Array) -> void:
		var prices: Dictionary = {"com.laura.lanternbay.tip.small":"$0.99","com.laura.lanternbay.tip.medium":"$2.99","com.laura.lanternbay.tip.large":"$4.99"}
		response.emit("products", {"result":"success","products":ids.map(func(id): return {"id":id,"displayPrice":prices.get(id,"")})})

func _initialize() -> void:
	call_deferred("run")

func settle(frames: int = 8) -> void:
	for i in frames: await process_frame

func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)  # App Store rejects alpha
	image.save_png(out + tag + "-" + name + ".png")
	print("STORE_SHOT ", tag, "-", name, " ", image.get_width(), "x", image.get_height())

func fresh(language: String, played: int) -> void:
	if view: view.queue_free()
	await settle(3)
	if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	view = load("res://main.tscn").instantiate()
	view.auto_home = false
	view.save_path = path
	view.clock_override = int(Time.get_unix_time_from_datetime_string("2026-12-03T12:00:00"))
	view.profile.lesson_seen = true
	view.profile.help_seen = true
	view.profile.language = language
	view.profile.music = false
	view.profile.sound = false
	view.profile.motion = true
	var best: Dictionary = {}
	for i in played: best[str(i)] = 140 + i * 9
	view.profile.best = best
	view.commerce.attach_native(FakeStore.new())
	root.add_child(view)
	await settle(14)

func run() -> void:
	var args: Array = OS.get_cmdline_user_args()
	if not args.is_empty(): tag = str(args[0])
	var languages: Array = args.slice(1) if args.size() > 1 else ["en"]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var routes: Array = JSON.parse_string(FileAccess.get_file_as_string("res://qa/fixtures/journey-solutions.json"))
	for language in languages:
		var p: String = language + "-"
		# 1 home with progress, 2 mid-game streak, 3 wild card moment, 4 win, 5 route, 6 daily, 7 shop
		await fresh(language, 6)
		view._harbor()
		await settle(30)
		await shot(p + "1-home")
		var route: Dictionary = routes[0]
		await fresh(language, 0)
		view._begin(int(route.stage) - 1 if int(route.stage) > 0 else 0)
		await settle(20)
		var took_five: bool = false
		var took_wild: bool = false
		for action in route.actions:
			if int(action) < 0: view._draw_card()
			else: view._pick(int(action))
			await settle(2)
			if view.logic.outcome == 0 and not took_five and view.logic.run == 5:
				took_five = true
				await settle(8)
				await shot(p + "2-streak")
			if view.logic.outcome == 0 and not took_wild and view.logic.wilds > 0:
				took_wild = true
				await settle(8)
				await shot(p + "3-wild")
		await create_timer(3.5).timeout
		await settle(10)
		await shot(p + "4-win")
		await fresh(language, 6)
		view._map(0)
		await settle(24)
		await shot(p + "5-route")
		view._daily_calendar()
		await settle(20)
		await shot(p + "6-daily")
		view._shop()
		await settle(24)
		await shot(p + "7-shop")
	if view: view.queue_free()
	await settle(3)
	if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	quit(0)
