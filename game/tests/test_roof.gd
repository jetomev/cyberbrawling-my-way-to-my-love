extends "res://tests/test_case.gd"
## Level 10, the Tower Top, to its agreed page (the team's, 11-11): 6 placed; the first-aid kit dropped by whichever of
## screen 2's last pair falls last; the Godfather's coat takes whatever the hero holds after round 1 (fists and feet
## from there, nothing to pick up); a lost round 1 hands the Lovelight back; the Lovelight never wears out.

const Level := preload("res://scripts/sim/level.gd")
const Weapons := preload("res://scripts/sim/weapons.gd")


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
	eq(d["floors"][0]["waves"][2].get("kit_when_down", ""), "first_aid", "the kit after the last pair")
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
	var l = Level.new(Level.load_data("res://levels/level10.json"), {}, 1)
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
