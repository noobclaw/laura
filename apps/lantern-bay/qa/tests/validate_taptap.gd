extends SceneTree
## TapTap H5 build (2026-12): rewarded "put cards back" rule and the shop-free harbor.

const Rules = preload("res://code/round_rules.gd")
const HarborScreen = preload("res://code/harbor_screen.gd")
const HarborProgress = preload("res://code/harbor_progress.gd")
const TapBridge = preload("res://code/taptap_bridge.gd")
var failures: int = 0
var checks: Array = []

func check(name: String, ok: bool) -> void:
	checks.append({"name":name, "status":"passed" if ok else "failed"})
	if not ok: failures += 1

func read(path: String):
	return JSON.parse_string(FileAccess.get_file_as_string(path))

## Plays greedily (first legal card, else draw) until the round ends.
func play_out(rules) -> void:
	for guard in 200:
		if rules.outcome != 0: return
		var options: Array = rules.available()
		if not options.is_empty(): rules.play(int(options[0]))
		elif not rules.deal(): return

func _initialize() -> void:
	var shapes: Array = read("res://data/shapes.json")
	var journey: Array = read("res://data/journey.json")
	var losses: int = 0
	for spec in journey:
		var rules = Rules.new()
		rules.begin(spec, shapes[int(spec.shape)])
		play_out(rules)
		if rules.outcome != -1: continue
		losses += 1
		var top: int = int(rules.surface.back())
		var before: int = rules.surface.size()
		var count: int = rules.recycle(TapBridge.RECYCLE_CARDS)
		var archived: Dictionary = rules.archive()
		var reloaded = Rules.new()
		check("recycle-%d-count" % losses, count == mini(5, before - 1) and rules.reserve.size() == count)
		check("recycle-%d-top-kept" % losses, int(rules.surface.back()) == top)
		check("recycle-%d-state-valid" % losses, Rules.valid_state(rules.snapshot(), rules.origin))
		check("recycle-%d-save-reloads" % losses, reloaded.load_archive(archived, shapes) and reloaded.snapshot() == rules.snapshot())
		check("recycle-%d-continues" % losses, rules.outcome == 0 and rules.rewind.is_empty() and rules.deal())
		check("recycle-%d-not-twice-while-playing" % losses, rules.recycle(5) == 0)
	check("some-greedy-losses-to-test", losses >= 3)
	var won = Rules.new()
	won.begin(journey[0], shapes[int(journey[0].shape)])
	check("no-recycle-before-loss", won.recycle(5) == 0)

	var words: Dictionary = read("res://data/strings.json")
	for code in words:
		for key in ["ad_more", "ad_granted", "ad_closed", "ad_unavailable"]:
			check("%s-%s" % [code, key], str(words[code].get(key, "")) != "")
	for shop_on in [true, false]:
		var screen = HarborScreen.new()
		screen.text = words.zh
		screen.state = HarborProgress.new()
		screen.state.restore({}, {})
		screen.mode = "home"
		screen.shop_enabled = shop_on
		root.add_child(screen)
		await process_frame
		check("harbor-shop-button-%s" % ("shown" if shop_on else "hidden"), screen.controls.has("shop") == shop_on)
		screen.free()
	check("bridge-inactive-outside-taptap", not TapBridge.new().active())
	print(JSON.stringify({"count":checks.size(), "failures":failures}))
	if failures: print(JSON.stringify(checks.filter(func(c): return c.status == "failed")))
	quit(1 if failures else 0)
