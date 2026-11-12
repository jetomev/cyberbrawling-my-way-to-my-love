extends "res://tests/test_case.gd"
## Level 8, the Penthouse, to its agreed page (the team's, 11-11): 16 enemies; the Doorman only once the Mauler's down;
## the lift cable only once the switch has opened the stair door; Velvet Rook's "Checkmate" at a third and two thirds
## of his health lost, one Enforcer per working door, one at a time, Rook stepping back meanwhile; his cane-sword prize.

const Level := preload("res://scripts/sim/level.gd")
const Weapons := preload("res://scripts/sim/weapons.gd")


func penthouse_level():
	return Level.new(Level.load_data("res://levels/level8.json"), {}, 1)


func rook_room():
	var l = Level.new(Level.load_data("res://levels/rook_penthouse.json"), {}, 1)
	for i in 400:
		if l.on == 1:
			break
		l.step({"mx": 1.0})
	return l


func rook(l) -> Dictionary:
	return l.enemies.filter(func(e): return e["kind"] == "rook")[0]


func test_level_eight_is_laid_out_as_its_page() -> void:
	var d: Dictionary = Level.load_data("res://levels/level8.json")
	var kinds := {}
	for f in d["floors"]:
		for w in f.get("waves", []):
			for e in w["enemies"]:
				kinds[e["kind"]] = kinds.get(e["kind"], 0) + 1
	eq(kinds, {"snick": 6, "doorman": 4, "grabber": 3, "enforcer": 3}, "16: 6 Snicks, 4 Doormen, 3 Maulers, 3 Enforcers")
	check(not d.get("draft", false), "settled")
	eq(d["hints"]["glow"], "Not much room! Jab into his reach!", "the shaft's hint, word for word")
	eq(d["boss"]["kind"], "rook", "Velvet Rook's study at the end")


func test_the_doorman_comes_only_once_the_mauler_is_down() -> void:
	var l = penthouse_level()
	l._go_to(2, 2600.0)
	for i in 10:
		l.step({})
	for e in l.enemies:  # the landing's Enforcer first (the floor's first wave), put down
		if e["kind"] == "enforcer":
			e["f"].health = 0.0
			e["f"]._enter("ko")
	for i in 5:
		l.step({})
	l.hero.x = 2600.0  # (the landing's lock held him back; it's open now: into the gallery)
	for i in 30:
		l.step({})
	var doormen = func(): return l.enemies.filter(func(e): return e["kind"] == "doorman" and e["wave"] == 1)
	check(l.enemies.any(func(e): return e["kind"] == "grabber"), "the gallery's Mauler is in")
	var snick: Array = l.enemies.filter(func(e): return e["kind"] == "snick" and not e["f"].defeated())
	for s in snick:
		s["f"].health = 0.0
		s["f"]._enter("ko")
	for i in 5:
		l.step({})
	eq(doormen.call().size(), 0, "the Snick down, the Mauler up: no Doorman yet")  # (the failing direction)
	for e in l.enemies:
		if e["kind"] == "grabber":
			e["f"].health = 0.0
			e["f"]._enter("ko")
	for i in 5:
		l.step({})
	eq(doormen.call().size(), 1, "the Mauler down: the Doorman steps in")


func test_the_cable_slides_down_only_once_the_stair_door_is_open() -> void:
	var l = penthouse_level()
	check(not l._door_open("stairdoor"), "the stair door starts locked")
	for fl in l.floors:
		for o in fl["world"].objects:
			if o.get("name", "") == "stairdoor":
				o["broken"] = true
	check(l._door_open("stairdoor"), "the switch thrown: open")
	check(l._door_open(""), "a link with no door to wait for is always open")


func test_checkmate_at_a_third_and_two_thirds_one_at_a_time() -> void:
	var l = rook_room()
	var e = rook(l)
	var f = e["f"]
	l._rook(e, {})
	eq(l.enemies.filter(func(x): return x["kind"] == "enforcer").size(), 0, "full health: nobody called")
	f.health = f.max_health * 0.66
	l._rook(e, {})
	var called: Array = l.enemies.filter(func(x): return x["kind"] == "enforcer")
	eq(called.size(), 2, "a third gone: one Enforcer per working door")
	eq(called.filter(func(x): return x.has("waits_till_down")).size(), 1, "the second waits in his doorway")
	f.x = 1600.0
	var t: Dictionary = l._rook(e, {"punch": true})
	check(not t.get("punch", false) and t.get("mx", 0.0) != 0.0, "while one's in, Rook steps back to his desk")
	l._rook(e, {})
	eq(l.enemies.filter(func(x): return x["kind"] == "enforcer").size(), 2, "no second call till two thirds are gone")
	f.health = f.max_health * 0.33
	for x in l.enemies:
		if x["kind"] == "enforcer":
			x["f"].health = 0.0
			x["f"]._enter("ko")
	l._rook(e, {})
	eq(l.enemies.filter(func(x): return x["kind"] == "enforcer").size(), 4, "two thirds gone: the second call, at most four in all")
	f.health = 1.0
	l._rook(e, {})
	eq(l.enemies.filter(func(x): return x["kind"] == "enforcer").size(), 4, "and never a third call")


func test_his_prize_is_the_cane_sword_thirty_hits() -> void:
	eq(Level.KINDS["rook"]["drops"], "cane_sword", "he drops his cane-sword")
	eq(Weapons.TABLE["cane_sword"]["hits"], 30, "it lasts 30 hits, an Enforcer's sword 20")
	eq(Weapons.TABLE["sword"]["hits"], 20, "(an Enforcer's)")


func test_a_prop_that_opens_with_its_wave_cant_be_smashed_open_before() -> void:
	var l = penthouse_level()
	var bar: Dictionary = l.floors[4]["world"].objects.filter(func(o): return o.get("name", "") == "bar")[0]
	check(not bar["breakable"], "level 8's bar (the kit behind it): shut till wave A's down")
	var vase: Dictionary = l.floors[0]["world"].objects.filter(func(o): return o["kind"] == "vase")[0]
	check(vase["breakable"], "the vase, which opens with no wave, still smashes")  # (the failing direction)
	var l7 = Level.new(Level.load_data("res://levels/level7.json"), {}, 1)
	var locker: Dictionary = l7.floors[3]["world"].objects.filter(func(o): return o.get("name", "") == "first-aid locker")[0]
	check(not locker["breakable"], "level 7's first-aid locker too")
