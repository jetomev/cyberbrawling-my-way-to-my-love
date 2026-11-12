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
