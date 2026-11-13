extends "res://tests/test_case.gd"
## The story's words (the assistant team's, story/story.json) have every part the game shows: choosing the hero, the
## opening, a moment before level 1 and level 10, after each of levels 1 to 9, the ending, the out-of-lives lines.

func test_the_story_has_every_part() -> void:
	var s = JSON.parse_string(FileAccess.get_file_as_string("res://story/story.json"))
	check(s is Dictionary, "story.json reads")
	check(s["choose"]["lines"].size() >= 1 and s["choose"]["him"] != "" and s["choose"]["her"] != "", "choosing the hero")
	check(s["opening"].size() >= 5, "the opening (%d lines)" % s["opening"].size())
	check(s["before"].has("1") and s["before"].has("10"), "before level 1 and the last")
	for n in range(1, 10):
		check(s["after"].has(str(n)) and s["after"][str(n)].size() >= 1, "after level %d" % n)
	check(s["ending"].size() >= 3, "the ending")
	check(s["out_of_lives"].size() >= 1, "the out-of-lives lines")
	for part in [s["opening"], s["ending"]]:
		for line in part:
			check(not line.contains("Frodo") and not line.contains("Auren") and not line.contains("Balih"), "no names from another project in the game")


## The street cat fed in level 1 turns up on the bus stop bench as the bus pulls away (the team's level 10 page).
func test_the_fed_cat_waits_on_the_bench_in_the_ending() -> void:
	const Progress := preload("res://scripts/sim/progress.gd")
	var s: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://story/story.json"))
	var plain: Array = Progress.ending_lines(s, false)
	var with_cat: Array = Progress.ending_lines(s, true)
	eq(plain, s["ending"], "no cat fed: the ending word for word")
	eq(with_cat.size(), plain.size() + 1, "the cat fed: one line more")
	var drive: int = with_cat.find(s["ending_cat"]["after"])
	check(drive >= 0, "the line it follows is in the ending")
	eq(with_cat[drive + 1], s["ending_cat"]["line"], "the bus rolls past the stop: the cat on the bench, right after")
	check(not s["ending_cat"].get("draft", false), "Frodo's words, not a draft")
	eq(with_cat.slice(-2), plain.slice(-2), "THE END and the title still last")
