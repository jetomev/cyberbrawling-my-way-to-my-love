extends "res://tests/test_case.gd"
## Level 7's live floor strips (the team's page, 11-11): live one second about every four, always crackling half a
## second first; the hero shocked for 2 and hopped back, never knocked down, never down to his last point; a goon
## hopped back and stunned a moment; goons don't step on while it crackles; never live under a climbing hero's ladder.

const Level := preload("res://scripts/sim/level.gd")


func strip_street():
	return Level.new(Level.load_data("res://tests/levels/live_strip.json"), {}, 1)


## The hero set on the strip at tick t, his guard down.
func on_strip(l, t: int) -> void:
	l.hero.x = 1200.0
	l.hero.safe_until = 0
	l.tick = t


func test_quiet_then_a_half_second_crackle_then_one_second_live() -> void:
	var l = strip_street()
	var seen := {}
	for t in 240:
		l.tick = t
		var p: String = l.strip_phase(0)
		if not seen.has(p):
			seen[p] = t
	eq(seen.get("quiet", -1), 0, "each beat starts quiet")
	eq(seen.get("crackle", -1), 150, "crackling half a second before (the warning)")
	eq(seen.get("live", -1), 180, "then live for the last second of the four")
	l.tick = 240
	eq(l.strip_phase(0), "quiet", "and quiet again as the next beat starts")


func test_the_hero_takes_two_and_hops_back_never_knocked_down() -> void:
	var l = strip_street()
	on_strip(l, 179)
	var hp: float = l.hero.health
	l._live_strips()
	eq(l.hero.health, hp, "crackling: nothing yet")
	l.tick = 180
	l._live_strips()
	eq(hp - l.hero.health, 2.0, "live: 2 health")
	eq(l.hero.state, "push", "a hop back, not a knockdown")
	l.hero._enter("idle")
	l.tick = 200
	l._live_strips()
	eq(hp - l.hero.health, 2.0, "one shock a beat")


func test_a_shock_never_takes_his_last_point() -> void:
	var l = strip_street()
	on_strip(l, 180)
	l.hero.health = 1.5
	l._live_strips()
	eq(l.hero.health, 1.0, "he hops off with one point left")
	l.hero._enter("idle")
	l.shocked_beat = {}
	l._live_strips()
	eq(l.hero.health, 1.0, "at one point, a shock takes nothing")
	check(not l.hero.defeated(), "never down from a strip")


func test_a_goon_on_it_is_hopped_back_then_stunned() -> void:
	var l = strip_street()
	l.hero.x = 3000.0
	l._spawn("glow_punk", 1200.0, l.hero.z)
	var g = l.enemies[-1]["f"]
	g.safe_until = 0
	l.tick = 180
	var hp: float = g.health
	l._live_strips()
	eq(hp - g.health, 2.0, "shocked like the hero")
	eq(g.state, "push", "hopped back")
	var stunned := false
	for i in 40:
		g.step({})
		if g.state == "dizzy":
			stunned = true
			break
	check(stunned, "then stunned a moment, open for a combo")


func test_goons_wait_at_the_edge_while_it_crackles() -> void:
	var l = strip_street()
	l.hero.x = 1700.0
	l._spawn("glow_punk", 960.0, l.hero.z)
	var g = l.enemies[-1]["f"]
	eq(l._strip_wary(l.enemies[-1], {"mx": 1.0}).get("mx"), 1.0, "quiet: he walks on")  # (the failing direction)
	l.tick = 150
	eq(l._strip_wary(l.enemies[-1], {"mx": 1.0}).get("mx"), 0.0, "crackling: he waits at the edge")
	l.tick = 190
	eq(l._strip_wary(l.enemies[-1], {"mx": 1.0}).get("mx"), 0.0, "live: still waiting")
	eq(l._strip_wary(l.enemies[-1], {"mx": -1.0}).get("mx"), -1.0, "stepping away from it is fine")
	g.x = 1200.0
	eq(l._strip_wary(l.enemies[-1], {"mx": 1.0}).get("mx"), 1.0, "already on it (knocked on): he gets off as he likes")


func test_never_live_under_a_climbing_heros_ladder() -> void:
	var l = strip_street()
	on_strip(l, 100)
	l.hero.on_ladder = true
	l.hero.state = "climb"
	l._live_strips()  # he's on a ladder over it this beat
	l.hero.on_ladder = false
	l.hero.state = "idle"
	l.tick = 190
	eq(l.strip_phase(0), "quiet", "the beat he climbed in stays quiet")
	l.tick = 430
	eq(l.strip_phase(0), "live", "the next beat is a normal one")


func test_level_seven_is_laid_out_as_its_page() -> void:
	var d: Dictionary = Level.load_data("res://levels/level7.json")
	var count := 0
	var kinds := {}
	for f in d["floors"]:
		for w in f.get("waves", []):
			for e in w["enemies"]:
				count += 1
				kinds[e["kind"]] = kinds.get(e["kind"], 0) + 1
	eq(count, 12, "12 enemies (the page's 3 + 2 + 1 + 3 + 0 + 5, less wave B's Dancer: the checkers' trip-wire tripped; less screen 6's wrench lad from behind: Pippin and Boromir, 11-12)")
	eq(kinds, {"wrench_mechanic": 7, "neon_dancer": 2, "enforcer": 2, "bruiser": 1}, "7 Mechanics, 2 Dancers, 2 Enforcers, 1 Bruiser")
	var wave_b: Array = d["floors"][3]["waves"][1]["enemies"]
	check(wave_b.size() == 1 and wave_b[0]["kind"] == "enforcer", "screen 6's wave B: the Enforcer comes alone")
	var food := []
	for f in d["floors"]:
		for it in f.get("items", []):
			if it[0] in ["coffee", "apple", "sandwich"]:
				food.append(it[0])
	eq(food, ["coffee", "apple", "sandwich"], "food laid down: the coffee, the apple, the sandwich (the bar comes from the machine)")
	var op: Array = d["floors"][3].get("opens", [[-1, ""]])[0]
	check(int(op[0]) == 0 and op[1] == "first-aid locker", "the first-aid locker opens once wave A is down")
	eq(d["hints"]["crackle"], "Crackle means live. Cross when it's quiet.", "the strip's hint, word for word")


func test_the_snack_machine_gives_one_chocolate_bar_for_a_punch() -> void:
	var l = Level.new(Level.load_data("res://levels/level7.json"), {}, 1)
	var m = l.world.objects.filter(func(o): return o.get("name", "") == "snack machine")[0]
	var before: int = l.world.items.filter(func(it): return it["kind"] == "chocolates").size()
	m["hits"] = 1
	m["hit_team"] = l.hero.team
	m["hit_move"] = "punch"
	l._vending()
	eq(l.world.items.filter(func(it): return it["kind"] == "chocolates").size(), before + 1, "a punch: a chocolate bar")
	m["hits"] = 2
	l._vending()
	eq(l.world.items.filter(func(it): return it["kind"] == "chocolates").size(), before + 1, "only the one")
	check(not m["broken"], "and it never tips over (that's level 5's)")


func test_screen_six_enforcer_waits_for_the_first_aid_kit_or_five_seconds() -> void:
	var l = Level.new(Level.load_data("res://levels/level7.json"), {}, 1)
	l._spawn("enforcer", l.hero.x + 300.0, l.hero.z)
	var e = l.enemies[-1]
	e["waits_for"] = "first_aid"
	e["waits_until"] = l.tick + 300
	l.world.drop("first_aid", l.hero.x + 600.0, l.hero.z)
	for i in 10:
		l.step({})
	check(e.has("waits_for") and e["brain"].dormant_until_within > 0.0, "the kit lying there: he holds back")  # (the failing direction)
	for it in l.world.items.filter(func(x): return x["kind"] == "first_aid"):
		l.world.items.erase(it)
	l.step({})
	check(not e.has("waits_for"), "the kit taken: on he comes")
	var l2 = Level.new(Level.load_data("res://levels/level7.json"), {}, 1)
	l2._spawn("enforcer", l2.hero.x + 300.0, l2.hero.z)
	var e2 = l2.enemies[-1]
	e2["waits_for"] = "first_aid"
	e2["waits_until"] = l2.tick + 300
	l2.world.drop("first_aid", l2.hero.x + 600.0, l2.hero.z)
	for i in 305:
		l2.step({})
	check(not e2.has("waits_for"), "or after about 5 seconds anyway")
