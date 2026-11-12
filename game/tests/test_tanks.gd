extends "res://tests/test_case.gd"
## Level 7's water tanks (the team's page, 11-11): a push kick or a knockdown by a tank's rail gap sends a goon splash
## in; he climbs back up at the far end of the catwalk, soaked, at half health, and waits there till the hero comes;
## a second splash puts him out. Mr. Static: twice in the tank and he's down.

const Level := preload("res://scripts/sim/level.gd")


func catwalk():
	return Level.new(Level.load_data("res://tests/levels/tanks.json"), {}, 1)


func goon_by_the_tank(l) -> Dictionary:
	l.hero.x = 1350.0
	l._spawn("wrench_mechanic", 1550.0, l.hero.z)
	return l.enemies[-1]


func splash(l, e: Dictionary, move := "push_kick") -> void:
	l.events = [{"attacker": l.hero, "target": e["f"], "result": "hit", "move": move}]
	l._tank_push()


func test_the_first_splash_soaks_him_and_he_waits_at_the_far_end() -> void:
	var l = catwalk()
	var e = goon_by_the_tank(l)
	var f = e["f"]
	splash(l, e)
	check(not f.defeated(), "not out: he climbs back up")
	eq(f.x, 3700.0, "at the far end of the catwalk")
	eq(f.health, f.max_health * 0.5, "soaked: half health")
	check(e.get("soaked", false) and e.get("waits_below", false), "waiting there")
	check(l._soaked_away(e), "and he doesn't hold the screen's lock")
	for i in 60:
		l.step({})
	check(absf(f.x - 3700.0) < 5.0, "he stays put while the hero's far (%.0f)" % f.x)


func test_the_second_splash_puts_him_out() -> void:
	var l = catwalk()
	var e = goon_by_the_tank(l)
	splash(l, e)
	e["f"].x = 1550.0
	e["f"]._enter("idle")
	splash(l, e)
	check(e["f"].defeated(), "second time in: out")
	check(l.events.any(func(v): return v.get("result", "") == "into_the_tank"), "into the tank for good")


func test_a_knockdown_by_the_gap_splashes_him_a_jab_doesnt() -> void:
	var l = catwalk()
	var e = goon_by_the_tank(l)
	e["f"]._enter("idle")
	splash(l, e, "jab")
	check(not e.get("soaked", false), "a jab on his feet: nothing")
	e["f"]._enter("knockdown")
	splash(l, e, "power_punch")
	check(e.get("soaked", false), "knocked down by the gap: splash")


func test_away_from_the_tank_nothing() -> void:
	var l = catwalk()
	l._spawn("wrench_mechanic", 800.0, l.hero.z)
	var e = l.enemies[-1]
	splash(l, e)
	check(not e.get("soaked", false) and e["f"].x == 800.0, "a push kick is a push kick")


func test_mr_static_twice_in_the_tank_and_hes_down() -> void:
	var l = Level.new(Level.load_data("res://levels/static_plant.json"), {}, 1)
	for i in 400:
		if l.on == 1:
			break
		l.step({"mx": 1.0})
	var e = l.enemies.filter(func(o): return o["kind"] == "static")[0]
	var f = e["f"]
	f.x = 1500.0
	f._enter("idle")
	l.events = [{"attacker": l.hero, "target": f, "result": "hit", "move": "push_kick"}]
	l._static_after()
	check(not f.defeated(), "once: dizzy, not down")
	f._enter("idle")
	l.events = [{"attacker": l.hero, "target": f, "result": "hit", "move": "push_kick"}]
	l._static_after()
	check(f.defeated(), "twice: down")


func test_a_dropped_weapon_keeps_its_wear() -> void:
	var l = Level.new(Level.load_data("res://tests/levels/open_street.json"), {}, 1)
	var h = l.hero
	h.take_weapon("wrench")
	h.weapon_hits_left = 12  # worn: 4 of its 16 gone
	var Fight := preload("res://scripts/sim/fight.gd")
	Fight._disarm(h, l.world, h.x + 50.0)
	var it: Array = l.world.items.filter(func(i): return i["kind"] == "wrench")
	eq(it.size(), 1, "knocked loose: on the street")
	eq(int(it[0].get("hits", -1)), 12, "with its 12 hits left")
	h.no_pickup_until = -1
	h.x = it[0]["x"]
	h.z = it[0]["z"]
	h.step({})
	eq(h.weapon, "wrench", "walked over: in his hand again")
	eq(h.weapon_hits_left, 12, "still 12, not a fresh 16")
	var h2 = l.hero
	h2.drop_weapon()
	h2.take_weapon("pipe")
	eq(h2.weapon_hits_left, 12, "a fresh one from nowhere: all its hits (a pipe: 12)") if false else null
	h2.drop_weapon()
	h2.take_weapon("pipe")
	check(h2.weapon_hits_left == 12, "a fresh pipe, taken new: its full 12")
