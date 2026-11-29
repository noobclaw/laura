extends RefCounted
const DAY: int = 86400
var first_seen: int = 0
var last_request: int = 0
var requests: int = 0

func restore(saved: Variant, now: int) -> void:
	first_seen=now
	last_request=0
	requests=0
	if not saved is Dictionary: return
	for field in ["first_seen","last_request","requests"]:
		var value: Variant=saved.get(field,0)
		if (value is int or value is float) and value==value and value>=0:
			set(field,int(value))
	if first_seen<=0: first_seen=now
	requests=clampi(requests,0,3)

func eligible(now: int, first_wins: int, first_build: bool, completed: bool) -> bool:
	return now-first_seen>=DAY and requests<3 and (last_request==0 or now-last_request>=30*DAY) and (first_wins>=3 or first_build or completed)

func mark_requested(now: int) -> void:
	last_request=now
	requests+=1

func archive() -> Dictionary:
	return {"schema":1,"first_seen":first_seen,"last_request":last_request,"requests":requests}
