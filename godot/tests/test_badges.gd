extends RefCounted

# Phase 20.9 (owner's pick A): zoomed out, one country's overlapping army or
# fleet badges merge into one; different countries' badges are nudged apart.

var runner: Object

func _badge(id: int, key: String, p: Vector2, men: int, sel: bool = false) -> Dictionary:
	return {"ids": [id], "lead": id, "p": p, "map": p, "men": men, "label": BadgeDeclutter.men_text(men),
		"key": key, "marker": "", "sel": sel, "player": false, "enemy": false, "rebel": false, "col": Color.WHITE}

func _overlaps(groups: Array) -> bool:
	for i in range(groups.size()):
		for j in range(i + 1, groups.size()):
			var a := BadgeDeclutter.rect_of(groups[i], 11, 16.0, 1.0)
			var b := BadgeDeclutter.rect_of(groups[j], 11, 16.0, 1.0)
			if a.intersects(b):
				return true
	return false

func test_same_country_overlapping_badges_merge() -> void:
	var g: Array = BadgeDeclutter.merge_and_spread([
		_badge(1, "SIA", Vector2(100, 100), 8000),
		_badge(2, "SIA", Vector2(110, 104), 5000),
		_badge(3, "SIA", Vector2(400, 100), 3000),
	], 11, 16.0, 1.0)
	runner.check(g.size() == 2, "two Siamese armies touching merge, the far one stays apart")
	var big: Dictionary = g[0]
	runner.check(int(big["men"]) == 13000 and (big["ids"] as Array).size() == 2, "merged badge sums the men")
	runner.check(BadgeDeclutter.label_of(big) == "13k", "merged badge reads 13k")
	runner.check(int(big["lead"]) == 1, "clicking selects the biggest army")

func test_different_countries_are_nudged_apart_not_merged() -> void:
	var g: Array = BadgeDeclutter.merge_and_spread([
		_badge(1, "SIA", Vector2(100, 100), 8000),
		_badge(2, "AYU", Vector2(104, 102), 6000),
		_badge(3, "LXA", Vector2(98, 99), 4000),
	], 11, 16.0, 1.0)
	runner.check(g.size() == 3, "different countries never merge")
	runner.check(not _overlaps(g), "and none overlap after nudging")

func test_selected_army_keeps_its_own_badge() -> void:
	var g: Array = BadgeDeclutter.merge_and_spread([
		_badge(1, "SIA", Vector2(100, 100), 8000, true),
		_badge(2, "SIA", Vector2(104, 100), 5000),
	], 11, 16.0, 1.0)
	runner.check(g.size() == 2, "the selected army is never hidden in a merged badge")

func test_fleets_merge_with_their_tag() -> void:
	var a := _badge(7, "VEN", Vector2(50, 50), 16)
	a["fleet"] = true
	a["tag"] = "VEN"
	var b := a.duplicate()
	b["ids"] = [8]
	b["lead"] = 8
	b["men"] = 9
	b["p"] = Vector2(55, 52)
	var g: Array = BadgeDeclutter.merge_and_spread([a, b], 10, 15.0, 1.0)
	runner.check(g.size() == 1 and BadgeDeclutter.label_of(g[0]) == "VEN 25", "two Venetian fleets read VEN 25")
