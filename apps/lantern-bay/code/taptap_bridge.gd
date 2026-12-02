extends RefCounted
## TapTap H5 mini-game bridge (2026-12). Active only inside the TapTap package, whose
## index.html defines window.lanternTap (storage + rewarded video). Elsewhere every call is a no-op.

const DAILY_ADS: int = 6
const ROUND_ADS: int = 2
const RECYCLE_CARDS: int = 5

var api = null
var busy: bool = false
var _callback = null

func _init() -> void:
	# eval() of a JS boolean does not come back as a GDScript true here; compare the typeof string instead.
	if OS.has_feature("web") and str(JavaScriptBridge.eval("typeof window.lanternTap", true)) == "object":
		api = JavaScriptBridge.get_interface("lanternTap")

func active() -> bool:
	return api != null

func ads_ready() -> bool:
	return api != null and str(api.hasAds()) in ["true", "1"]

func load_save() -> String:
	if api == null: return ""
	var text = api.load()
	return text if text is String else ""

func store_save(text: String) -> void:
	if api != null: api.save(text)

func ready() -> void:
	if api != null: api.ready()

## Starts a rewarded video. done receives "rewarded", "closed", "unavailable" or "busy".
func watch(done: Callable) -> bool:
	if api == null or busy: return false
	busy = true
	_callback = JavaScriptBridge.create_callback(func(args: Array) -> void:
		busy = false
		done.call(str(args[0]) if args.size() > 0 else "unavailable"))
	api.watch(_callback)
	return true
