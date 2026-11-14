extends "res://tests/test_case.gd"
## Level 10, the Tower Top, to its agreed page (the team's, 11-11): 6 placed; no first-aid kit on the roof (Boromir's
## step, 11-13; the kit-by-the-last-to-fall rule stays in the game); the Godfather's coat takes whatever the hero holds after round 1 (fists and feet
## from there, nothing to pick up); a lost round 1 hands the Lovelight back; the Lovelight never wears out.

const Level := preload("res://scripts/sim/level.gd")
const Weapons := preload("res://scripts/sim/weapons.gd")
const Fighter := preload("res://scripts/sim/fighter.gd")


func top():
	var l = Level.new(Level.load_data("res://levels/tower_top.json"), {}, 1)
	l._go_to(1, 300.0)
	l.step({})
	return l


func boss(l) -> Dictionary:
	return l.enemies.filter(func(e): return e["kind"] == "godfather")[0]


func test_level_ten_is_laid_out_as_its_page() -> void:
	var d: Dictionary = Level.load_data("res://levels/level10.json")
	var kinds := {}
	for f in d["floors"]:
		for w in f.get("waves", []):
			for e in w["enemies"]:
				kinds[e["kind"]] = kinds.get(e["kind"], 0) + 1
	eq(kinds, {"lookout": 1, "enforcer": 3, "grabber": 2}, "6 placed: the Whistler, 3 Enforcers, 2 Maulers")
	check(not d["floors"][0]["waves"][2].has("kit_when_down"), "no kit on the roof (Boromir's step, 11-13: the robot ate it every run)")
	eq(d["hints"]["gf_kick"], "Fists now. Punch into his kicks!", "round 2's hint, word for word")
	eq(d["boss"]["kind"], "godfather", "the Godfather's end")


func test_the_coat_comes_off_with_whatever_he_holds() -> void:
	var l = top()
	var e = boss(l)
	l.hero.take_weapon("lovelight")
	l.world.drop("pipe", l.hero.x + 300.0, l.hero.z)
	e["f"].health = 0.0
	e["f"]._enter("ko")
	l.step({})
	eq(e["round"], 2, "round 1 won")
	eq(l.hero.weapon, "", "the Lovelight went with the coat: fists and feet")
	eq(l.world.items.filter(func(i): return Weapons.is_weapon(i["kind"])).size(), 0, "nothing on the floor to pick up")


func test_a_lost_round_one_hands_the_lovelight_back() -> void:
	var l = top()
	var e = boss(l)
	l.step({})
	l.hero.drop_weapon()
	e["f"].take_weapon("lovelight")  # he caught it
	l.lives -= 1
	l.step({})
	eq(l.hero.weapon, "lovelight", "the restart puts it back in the hero's hands")
	eq(e["f"].weapon, "", "and out of his")


func test_the_lovelight_never_wears_out() -> void:
	check(Weapons.TABLE["lovelight"]["hits"] > 100000, "it never wears out (every other weapon does)")
	check(Weapons.TABLE["sword"]["hits"] < 100, "(a sword does)")


## Steps the level with the hero held at x, everyone of the waves before `upto` put down as they come.
func clear_through(l, x: float, upto: int, ticks := 60) -> void:
	for i in ticks:
		l.hero.x = x
		for e in l.enemies:
			if e["wave"] < upto and not e["f"].defeated():
				e["f"].health = 0.0
				e["f"]._enter("ko")
		l.step({})


func test_the_kit_drops_by_the_last_to_fall_once_both_are_down() -> void:
	# the roof lost its kit (Boromir, 11-13); the rule itself stays in the game, so it's checked here on a copy that has it
	var d: Dictionary = Level.load_data("res://levels/level10.json")
	d["floors"][0]["waves"][2]["kit_when_down"] = "first_aid"
	var l = Level.new(d, {}, 1)
	clear_through(l, 900.0, 1)  # screen 1's wave, down
	clear_through(l, 2700.0, 2)  # screen 2's lone Mauler, down; the last pair comes in
	var pair: Array = l.enemies.filter(func(e): return e["wave"] == 2)
	eq(pair.size(), 2, "the last pair came in")
	pair[0]["f"].health = 0.0
	pair[0]["f"]._enter("ko")
	for i in 5:
		l.step({})
	eq(l.world.items.filter(func(it): return it["kind"] == "first_aid").size(), 0, "one still up: no kit, never mid-fight")
	pair[1]["f"].health = 0.0
	pair[1]["f"]._enter("ko")
	for i in 5:
		l.step({})
	var kits: Array = l.world.items.filter(func(it): return it["kind"] == "first_aid")
	eq(kits.size(), 1, "both down: the kit drops")
	if kits.size() == 1:
		check(absf(kits[0]["x"] - pair[1]["f"].x) < 1.0, "by the one who fell last")


## Legolas, 11-12: level 10's page lists every bite (the soda, the tea, the kit); goons dropped takeaway (14 in 3 runs).
func roof_food_after_all_down(no_food: bool) -> Array:
	var l = Level.new(Level.load_data("res://levels/level10.json"), {}, 1)
	l.plan["no_food_drops"] = no_food
	clear_through(l, 900.0, 1, 240)  # screen 1: the Whistler (and whoever he whistles in), the Enforcers
	clear_through(l, 2700.0, 2)  # screen 2's lone Mauler
	clear_through(l, 2700.0, 3)  # the last pair
	return l.world.items.filter(func(it): return Fighter.HEALS.has(it["kind"])).map(func(it): return it["kind"])


func test_level_ten_goons_drop_no_food() -> void:
	var food: Array = roof_food_after_all_down(true)
	eq(food.count("takeaway"), 0, "no takeaway from the Whistler, the Glow Punks or the Maulers")
	eq(food.count("soda"), 1, "the vending machine's soda still lies there")
	eq(food.count("first_aid"), 0, "no kit on the roof any more (Boromir's step, 11-13)")


func test_the_same_goons_drop_food_where_a_level_allows_it() -> void:
	# the failing direction: the same knock-downs without the level's switch do leave takeaway
	check(roof_food_after_all_down(false).count("takeaway") > 0, "takeaway drops where the switch is off")


## Legolas, 11-12: a hard Enforcer's next cut, pressed as the last one recovered, landed on a held hero (4 times on F0 s2).
func blows_from_a_cutting_enforcer(held: bool) -> int:
	var l = Level.new(Level.load_data("res://levels/level10.json"), {}, 1)
	l.step({})
	var x: float = l.hero.x
	l._spawn("enforcer", x + 110.0, l.hero.z)
	var en: Dictionary = l.enemies[-1]
	l._spawn("grabber", x - 60.0, l.hero.z)
	var g: Dictionary = l.enemies[-1]
	g["brain"].wait = 9999
	en["f"].facing = -1
	if held:
		l.hero._enter("held")
		l.hug = {"by": g, "at": l.tick}
	en["f"]._enter("punch")  # his first cut already winding up
	en["brain"].plan = ["punch", "punch"]
	var landed := 0
	for i in 35:  # inside the hard Mauler's 40-tick squeeze
		if not held:
			l.hero.x = x
		l.step({})
		for ev in l.events:
			if ev.get("attacker") == en["f"] and ev.get("target") == l.hero and ev.get("result", "") in ["hit", "blocked"]:
				landed += 1
	return landed


func test_nobody_hits_a_held_hero_not_even_a_combo_under_way() -> void:
	eq(blows_from_a_cutting_enforcer(true), 0, "the Enforcer's combo ends when the Mauler has him")


func test_the_same_enforcer_lands_on_a_free_hero() -> void:
	check(blows_from_a_cutting_enforcer(false) > 0, "the failing direction: free, the same cuts land")


## The clock strikes midnight as the finisher lands (the team's level 10 page; scenery): twelve strokes, none before.
func saved_on_the_roof():
	var l = Level.new(Level.load_data("res://levels/level10.json"), {}, 1)
	l._go_to(1, 300.0)
	l.step({})
	var e = boss(l)
	for r in 2:
		e["f"].health = 0.0
		e["f"]._enter("ko")
		l.step({})
	var f = e["f"]
	eq(e["round"], 3, "round three, rage")
	f.health = 5.0
	f.dizzy_left = 100
	f._enter("dizzy")
	l.step({})
	l.events = [{"attacker": l.hero, "target": f, "result": "hit", "move": "power_punch"}]
	l._godfather()
	return l


func test_the_clock_strikes_midnight_as_the_finisher_lands() -> void:
	var l = Level.new(Level.load_data("res://levels/level10.json"), {}, 1)
	var top: Dictionary = l.plan["floors"][1]
	check(top.has("clock") and top.has("love"), "the boss's end has the clock face and your love's chair")
	l._go_to(1, 300.0)
	l.step({})
	eq(l.midnight_strokes(500), 0, "the Godfather still up: the clock hasn't struck")
	l = saved_on_the_roof()
	check(l.midnight_at >= 0, "the finisher lands: midnight")
	eq(l.midnight_strokes(0), 1, "the first stroke straight away")
	eq(l.midnight_strokes(Level.STROKE_TICKS * 6), 7, "one stroke every %d ticks" % Level.STROKE_TICKS)
	eq(l.midnight_strokes(10000), 12, "never more than twelve")
	check(Level.STROKE_TICKS * 11 < 240, "all twelve ring inside the 'cleared' pause")
	l.restart()
	eq(l.midnight_strokes(10), 0, "the level started again: not struck")


## On the roof he can't put the Lovelight down (the team's answer, 11-13): nothing knocks it loose there, so the
## Enforcer's sword lying about stays on the floor (pick-ups take an empty hand).
func test_on_the_roof_the_lovelight_stays_in_his_hand() -> void:
	var l = Level.new(Level.load_data("res://levels/level10.json"), {}, 1)
	check(l.plan.get("keeps_lovelight", false), "level 10 keeps the Lovelight in his hand")
	l.step({})
	l.hero.take_weapon("lovelight")
	l.step({})
	check(l.hero.keeps_weapon and l.hero.grip, "holding it: nothing knocks it loose")
	l.hero.drop_weapon()
	l.hero.take_weapon("pipe")
	l.step({})
	check(not l.hero.keeps_weapon and not l.hero.grip, "any other weapon: the usual rules")


func test_kicked_down_holding_it_on_the_roof_he_keeps_it() -> void:
	var w = preload("res://scripts/sim/street_world.gd").new()
	var Fight := preload("res://scripts/sim/fight.gd")
	for keeps in [true, false]:  # (false: the failing direction, the usual rule knocks it loose)
		var hero = Fighter.new(preload("res://scripts/sim/tuning.gd").fresh(), 400.0, 80.0, w)
		var r = Fighter.new(preload("res://scripts/sim/tuning.gd").fresh(), 500.0, 80.0, w)
		r.team = 1
		r.facing = -1
		hero.take_weapon("lovelight")
		hero.keeps_weapon = keeps
		hero.grip = keeps
		var downed := false
		var fight := Fight.new()
		r._enter("side_kick")
		for i in 20:
			r.step({})
			fight.step([hero, r], w)
			downed = downed or hero.state in ["knockdown", "launch", "down"]
		check(downed, "the side kick knocked him down (keeps %s)" % keeps)
		if keeps:
			eq(hero.weapon, "lovelight", "on the roof: still in his hand")
		else:
			eq(hero.weapon, "", "anywhere else: knocked loose")


## The hero unties your love (the team's answer, 11-13): one press at the chair, no timer; till then not won.
func test_one_press_at_the_chair_unties_your_love() -> void:
	var l = saved_on_the_roof()
	l.step({})
	check(not l.won, "the Godfather down: not won yet, your love still tied")
	for i in 300:
		l.step({})
	check(not l.won and not l.untied, "no timer: five seconds on, still waiting")
	l.hero.x = 600.0
	l.step({"punch": true})
	l.step({})
	check(not l.untied, "a press away from the chair does nothing")
	eq(l.next_door(), float(l.plan["floors"][1]["love"]), "the robot's goal: the chair")
	check(l.goal_is_switch, "one press there")
	l.hero.x = float(l.plan["floors"][1]["love"]) - 60.0
	l.step({})
	l.step({"punch": true})
	check(l.untied, "one press at the chair: untied")
	check(l.won, "and the level is won")
