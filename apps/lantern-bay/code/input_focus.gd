extends RefCounted

# Keep focus/navigation intact; only the visual cue follows the input source.
static var navigation: bool = false

static func observe(event: InputEvent, tree: SceneTree) -> void:
	var next: bool = navigation
	if event is InputEventKey and event.pressed:
		next = true
	elif event is InputEventJoypadButton and event.pressed:
		next = true
	elif event is InputEventJoypadMotion and absf(event.axis_value) > .5:
		next = true
	elif event is InputEventScreenTouch or event is InputEventScreenDrag:
		next = false
	elif event is InputEventMouseButton and event.pressed:
		next = false
	if next != navigation:
		navigation = next
		tree.call_group("input_focus_cues", "queue_redraw")

static func visible_for(control: Control) -> bool:
	return navigation and control.has_focus()
