extends "res://code/harbor_progress.gd"
# Independent ledger for each later chapter; first-chapter migration remains in HarborProgress.
var chapter: int = 1

func _init(index: int = 1) -> void:
	chapter=clampi(index,1,3)
	settings=JSON.parse_string(FileAccess.get_file_as_string("res://data/harbor.json"))
	settings.chapter_route=range(chapter*10,chapter*10+10)
	for i in 3:
		settings.jobs[i].title="chapter_job_%d_%d" % [chapter,i]
		settings.jobs[i].description="chapter_job_desc_%d_%d" % [chapter,i]

func restore(saved: Variant, best: Dictionary) -> void:
	claimed.clear()
	built=0
	if saved is Dictionary:
		var entries: Variant=saved.get("claimed",[])
		if entries is Array:
			for value in entries:
				if (value is int or value is float) and value==int(value) and value>=chapter*10 and value<(chapter+1)*10 and int(value) not in claimed: claimed.append(int(value))
		var count: Variant=saved.get("built",0)
		if (count is int or count is float) and count==int(count): built=clampi(int(count),0,3)
	for stage in range(chapter*10,(chapter+1)*10):
		if best.has(str(stage)) and (best[str(stage)] is int or best[str(stage)] is float) and best[str(stage)]>0 and stage not in claimed: claimed.append(stage)
	claimed.sort()
	while built>0 and spent()>earned(): built-=1

func grant(stage: int) -> bool:
	if stage<chapter*10 or stage>=(chapter+1)*10 or stage in claimed: return false
	claimed.append(stage)
	claimed.sort()
	return true

func next_stage(best: Dictionary) -> int:
	for stage in settings.chapter_route:
		if not best.has(str(stage)): return stage
	return (chapter+1)*10

func ordinal(stage: int) -> int: return stage+1
func following(stage: int) -> int: return stage+1
