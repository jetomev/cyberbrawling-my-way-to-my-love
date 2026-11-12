extends "res://tests/test_case.gd"
## Level 9, the Tower, to its agreed page (the team's, 11-11): every goon his hard version; the hard Snick never throws
## at a hero on a ladder or stairs, nor while waiting her turn; the Lovelight room's shutter only the Lovelight cuts,
## and the level is won once he's through it.

const Level := preload("res://scripts/sim/level.gd")


func tower():
	return Level.new(Level.load_data("res://levels/level9.json"), {}, 1)


func test_level_nine_is_laid_out_as_its_page() -> void:
	var d: Dictionary = Level.load_data("res://levels/level9.json")
	var kinds := {}
	var all_hard := true
	for f in d["floors"]:
		for w in f.get("waves", []):
			for e in w["enemies"]:
				kinds[e["kind"]] = kinds.get(e["kind"], 0) + 1
				all_hard = all_hard and e.get("hard", false)
	eq(kinds, {"doorman": 3, "bruiser": 2, "lookout": 1, "snick": 3, "neon_dancer": 5, "wrench_mechanic": 1, "grabber": 2,
		"enforcer": 3}, "20 placed: the page's 22 less both trip-wires' cuts (screen 6's Bruiser, screen 3's Snick)")
	check(not all_hard, "all but one his hard version: screen 1's Doorman is plain (Pippin's call, 11-12)")
	var first: Dictionary = d["floors"][0]["waves"][0]["enemies"][0]
	check(first["kind"] == "doorman" and not first.get("hard", false), "the first Doorman met is a plain one")
	check(d["floors"][0]["items"].any(func(it): return it[0] == "soda" and it[1] < 900.0), "the soda before him, where he walks in")
	eq(d["hints"]["shutter"], "Try the new blade!", "the shutter's hint, word for word")


func test_the_shutter_clangs_till_the_lovelight_cuts_it() -> void:
	var l = tower()
	l._go_to(3, 1600.0)
	var sh: Dictionary = l.world.objects.filter(func(o): return o["kind"] == "shutter")[0]
	sh["hits"] = 1
	sh["hit_team"] = l.hero.team
	sh["hit_weapon"] = "pipe"
	l._shutter()
	check(not sh["broken"], "a pipe: it clangs, it holds")
	sh["hits"] = 2
	sh["hit_weapon"] = ""
	l._shutter()
	check(not sh["broken"], "fists: the same")
	sh["hits"] = 3
	sh["hit_weapon"] = "lovelight"
	l._shutter()
	check(sh["broken"], "the Lovelight cuts it open")


func test_won_only_through_the_shutter_with_the_lovelight() -> void:
	var l = tower()
	l._go_to(3, 1500.0)
	l.hero.take_weapon("lovelight")
	l.step({})
	check(not l.won, "the blade in hand, the shutter shut: not yet")  # (the failing direction)
	for o in l.world.objects:
		if o["kind"] == "shutter":
			o["broken"] = true
	l.hero.x = 1800.0
	l.step({})
	check(l.won, "through the cut shutter with the Lovelight: up to the roof")


func test_the_hard_snick_never_throws_at_a_hero_on_a_ladder() -> void:
	var l = Level.new(Level.load_data("res://tests/levels/open_street.json"), {}, 1)
	l._spawn("snick", l.hero.x + 600.0, l.hero.z)
	var e = l.enemies[-1]
	e["hard"] = true
	l.hero.state = "climb"
	var threw := false
	for i in 200:
		threw = threw or l._hard_think(e, {}).get("hurl", false)
	check(not threw, "he's climbing: no knife")
	l.hero.state = "idle"
	l.hero.y = 0.0
	for i in 200:
		threw = threw or l._hard_think(e, {}).get("hurl", false)
	check(threw, "on the street, out of her reach: she throws")  # (the failing direction)
