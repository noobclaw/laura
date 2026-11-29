extends SceneTree

const Rules = preload("res://code/round_rules.gd")
var results: Array = []
var failures: int = 0

func check(name: String, condition: bool, detail: Dictionary = {}) -> void:
	results.append({"name":name,"status":"passed" if condition else "failed","detail":detail})
	if not condition: failures += 1

func read(path: String):
	return JSON.parse_string(FileAccess.get_file_as_string(path))

func _initialize() -> void:
	var shapes: Array = read("res://data/shapes.json")
	var root: String = ProjectSettings.globalize_path("res://qa/fixtures/original-results/")
	var rules = Rules.new()
	for shape in 4:
		for mode in ["random","solvable"]:
			var label: String = "layout-%d-%s" % [shape,mode]
			var old: Dictionary = read(root+label+".json")
			var spec: Dictionary = {"shape":shape,"field":[],"reserve":[],"head":[],"empty":false}
			for item in old.board: spec.field.append(int(item.card.suit)*13+int(item.card.rank))
			for item in old.stock: spec.reserve.push_front(int(item.card.suit)*13+int(item.card.rank))
			for item in old.discard: spec.head.append(int(item.card.suit)*13+int(item.card.rank))
			rules.begin(spec,shapes[shape])
			var sequence: Array = read(root+label+"-solution.json").sequence
			var legal: bool = true
			var undo_roundtrip: bool = true
			for action in sequence:
				var before: Dictionary = rules.snapshot()
				var ok: bool = rules.deal() if action is String else rules.play(int(action))
				legal = legal and ok
				if rules.outcome != 1:
					var after: Dictionary = rules.snapshot()
					undo_roundtrip = undo_roundtrip and rules.step_back() and rules.snapshot()==before
					if action is String: rules.deal()
					else: rules.play(int(action))
					undo_roundtrip = undo_roundtrip and rules.snapshot()==after
			var expected: Dictionary = read(root+label+"-after-replay.json")
			check(label+"-original-apk-result",legal and rules.outcome==1 and rules.remaining()==0 and rules.bank==int(expected.score),{"score":rules.bank,"apk_score":expected.score,"actions":sequence.size()})
			check(label+"-undo-each-step",undo_roundtrip)
			var stored: Dictionary = JSON.parse_string(JSON.stringify(rules.archive()))
			var loaded = Rules.new()
			check(label+"-won-save-roundtrip",loaded.load_archive(stored,shapes) and loaded.snapshot()==rules.snapshot())
			rules.retry()
			check(label+"-retry",rules.remaining()==spec.field.size() and rules.bank==0 and rules.run==0 and rules.reserve==spec.reserve and rules.surface==spec.head)
	var journey: Array = read("res://data/journey.json")
	var proof: Array = read("res://qa/fixtures/journey-solutions.json")
	for i in journey.size():
		rules.begin(journey[i],shapes[int(journey[i].shape)])
		var ok: bool = true
		for action in proof[i].actions:
			ok = (rules.deal() if int(action)<0 else rules.play(int(action))) and ok
		check("new-journey-%02d"%(i+1),ok and rules.outcome==1 and rules.bank==int(proof[i].reference_route_score),{"score":rules.bank})
	check("rank-cycle-K-A-2",Rules.neighboring(11,12) and Rules.neighboring(12,0) and not Rules.neighboring(11,0))
	rules.begin(journey[0],shapes[0])
	check("empty-history-undo",not rules.step_back())
	var covered: int = -1
	for i in rules.origin.field.size():
		if not rules.exposed(i): covered=i;break
	check("covered-pick-rejected",not rules.play(covered) and rules.remaining()==28)
	var invalid: Dictionary = rules.archive().duplicate(true)
	invalid.origin.field[0] = invalid.origin.field[1]
	check("reject-duplicate-card-save",not Rules.new().load_archive(invalid,shapes))
	for i in 4:
		var empty: Dictionary = read(root+"empty-start-%d.json"%i)
		var spec: Dictionary = {"shape":i,"field":[],"reserve":[],"head":[],"empty":true}
		for item in empty.board: spec.field.append(int(item.card.suit)*13+int(item.card.rank))
		for item in empty.stock: spec.reserve.push_front(int(item.card.suit)*13+int(item.card.rank))
		rules.begin(spec,shapes[i])
		var before: Dictionary = rules.snapshot()
		var options: Array = rules.available()
		check("empty-start-any-open-%d"%i,not options.is_empty() and rules.play(int(options[0])) and rules.run==1 and rules.step_back() and rules.snapshot()==before)
	rules.begin(journey[0],shapes[0])
	for kind in ["string-score","negative-mask","bad-history"]:
		var broken: Dictionary = rules.archive().duplicate(true)
		if kind=="string-score": broken.current.bank="invalid"
		elif kind=="negative-mask": broken.current.vanished=-1
		else: broken.rewind.append(null)
		check("reject-"+kind,not Rules.new().load_archive(broken,shapes))
	var report: Dictionary = {"engine":Engine.get_version_info().string,"checks":results,"failures":failures,"count":results.size(),"native_ui_test":false,"scope":"8 original APK final outcomes plus new independent undo/save checks; 40 fresh journey routes. Not full per-step original APK state traces or blind player testing."}
	var output := FileAccess.open("res://qa/results/rules-report.json",FileAccess.WRITE)
	output.store_string(JSON.stringify(report,"  "))
	print(JSON.stringify({"count":results.size(),"failures":failures}))
	quit(1 if failures else 0)
