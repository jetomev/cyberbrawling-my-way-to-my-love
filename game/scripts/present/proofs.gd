extends RefCounted
## The testers' start-to-result proofs (their send-backs, 2026-11-04: "one unbroken sequence, start frame through the
## outcome, numbers on screen"): each a scripted run on a real level where one trick happens once, from its first
## frame to its result. The log marks the two ends ("frame N: START ...", "frame M: END ..."), and scripts/trials.sh
## lays out every frame between them, in order, pages of 60. main.gd plays one with --level <file> --scene proof_<name>.
##
## proof_headbutt  the Wrench Mechanic ducks the side kick (K K K's end) and comes up with a headbutt
## proof_doorman   a jab off the riot shield, then a low kick into his bash knocks the shield away, broken, and lands
## proof_dancer    a pipe swing she slips on her skates; K K K knocks her off them; the same swing then lands
## proof_enforcer  the jab caught on his blade, and his cut straight back
## proof_lookout   the lookout whistles, and the two goons he calls walk in to the hero
## proof_grabber   the bear hug through the hero's guard, three quick punches, free, the Grabber off balance
## proof_swap      Twin Loans' whole combo: it starts, they swap places halfway, it ends (each blow numbered on screen)
## proof_start     a level's first frames: three lives and full health at its start (Sam's check; one run per level)
## proof_save      level 3: the game's own save code writes a new game won through levels 1 and 2 (a test file, not
##                 the real save): saved at level 3's start; three lives lost on level 3, and the game's own "out of
##                 lives" and restart run: the same level from its start, the save unchanged (Sam's check)
## proof_carry     level 3: a goon's low kicks break the hero's leg on the street; fast-forwarded to Twin Loans' shop,
##                 the leg is still broken in the boss fight (the robot fighting); the twins put down, and the game's
##                 own next-level start brings level 4: the leg fresh, the walk back to full speed (Sam's check)
## proof_arm       level 3's street, the wrench in hand: P swings it at a Wrench Mechanic; then he blocks the
##                 Mechanic's own wrench swings until his lead arm breaks; the same P now: a jab, not a swing (Sam's check)
## proof_wield     level 3's street, the wrench in hand: P P P, the linked weapon strikes (swing, backswing, overhead
##                 smash), its hits left after each; then the Mechanic's own swing catches his wind-up (a counter),
##                 the wrench flies loose, and he walks over it and has it again (Sam's check; the throw has no key yet)
## proof_food      level 5's door: a goon's punches take the hero's health down, he walks over the mints: health back up
## proof_leg       level 3's street: the hero walks a second on sound legs, a goon's low kicks break his lead leg, he walks
##                 a second again on the same press: both speeds measured on screen (Sam's check: the limp, compared)
## proof_shove     a push kick on the stairs: the enemy tumbles to the foot and lies there
## proof_climb     a Twin Loans brother shoved down the stairs, climbing all the way back up (slowly)
## proof_escape    the hero walks down the flight and off its foot, back onto the street
## proof_coach     Coach Crusher's tackle stepped aside, into the ropes, then the hero finishes him (kicks only)
## proof_chrome    three kicks into Madame Chrome's cane wind-ups: the cane breaks, and she's done
## proof_crane     the crane's third switch, the cab door opening, into the cab, the fight, the push kick out
## proof_static    a kick into Mr. Static's wind-up knocks the baton loose; P P K by the tank shorts him out; finished
## proof_rook      both door switches smashed (Checkmate calls nobody); three perfect blocks on his last cut: the sword
##                 breaks
## proof_ropes     Coach Crusher's tackle stepped aside: he hits the ropes, they give, he bounces back off them, dazed
## proof_cab       in the crane's cab with a pipe: no room to swing (a punch comes out) while he fights back; P P K
##                 shoves him out of the cab, over the side
## proof_gap       level 4's balcony: the hero walks into the railing gap and the edge holds him; then P P K on a Wrench
##                 Mechanic standing in the gap: over the low bar he goes, down to the ring hall, out of the fight
## proof_bag       level 4's punching bag: a jab swings it into the Mechanic standing behind it, knocked down
## proof_above     level 4's ring hall under the balcony: a wrench thrown down lands on the hero standing still; he
##                 steps out of the next one's shadow and it clangs on the floor
## proof_salon     level 5's salon: Madame Chrome rides her glass lift up and throws her cards down (shadow first), rides
##                 down; the hero climbs the spiral stair and drops the chandelier on her: stunned
## proof_ring      a hard Bruiser (darker) slams: a shock ring runs along the floor; standing, it catches the hero; the
##                 next one he jumps
## proof_signs     a level's signs on its ground floor, one after another (the hero set under each, a second each)
## proof_run_F<f>s<s>   the robot's own run (the seed from --seed, as in the balance numbers), fast-forwarded unseen to
##                 floor f's screen s, then every frame of it there: from walking in till he leaves it or the level is
##                 lost, every enemy's health and the hero's lives on screen (the testers on ea9e996: "each whole
##                 encounter, start to finish", and where the robot's failed finishes go wrong)
## (The boss proofs start their boss part-worn where a whole fight would run to many pages: said so on screen.)

const NAMES := ["proof_headbutt", "proof_doorman", "proof_dancer", "proof_enforcer", "proof_lookout", "proof_grabber",
	"proof_swap", "proof_leg", "proof_start", "proof_food", "proof_save", "proof_carry", "proof_arm", "proof_wield", "proof_shove", "proof_climb", "proof_escape", "proof_coach", "proof_chrome", "proof_crane", "proof_static",
	"proof_rook", "proof_ropes", "proof_cab", "proof_gap", "proof_bag", "proof_above", "proof_signs", "proof_salon", "proof_ring"]
const HeroBot := preload("res://scripts/sim/hero_bot.gd")
const StreetWorld := preload("res://scripts/sim/street_world.gd")
const Fighter := preload("res://scripts/sim/fighter.gd")

var name: String
var tick := 0
var length := 900
var note := ""
var note_left := 0
var history := []
var next_level := ""  # (main.gd asks; proofs stay on their level)
var zoom := 1.6
var foe: Dictionary = {}  # the enemy entry the proof is about
var other: Dictionary = {}
var started := -1
var ended := -1
var seen_tick := -1
var data := {}
var lets_restart := false  # (proof_save: main.gd lets the game's own restart run instead of ending the scene there)
const Progress := preload("res://scripts/sim/progress.gd")
const PROOF_SAVE := "user://proof-save-test.json"  # (never the real save, user://save.json)
var bot = null


func _init(proof: String) -> void:
	name = proof


func setup(level) -> void:
	var h = level.hero
	if name.begins_with("proof_run_"):
		_run_setup(level)
		return
	match name:
		"proof_headbutt":
			foe = _bring(level, "wrench_mechanic", h.x + 120.0)
		"proof_doorman":
			foe = _bring(level, "doorman", h.x + 110.0)
		"proof_dancer":
			h.take_weapon("pipe")
			foe = _bring(level, "neon_dancer", h.x + 110.0)
		"proof_enforcer":
			foe = _bring(level, "enforcer", h.x + 120.0)
		"proof_kit_taken", "proof_kit_left":
			# the testers on 86edcef (11-13), a staged check of level 7's screen 6 (Pippin's call): the second Enforcer
			# holds back till the first-aid kit is taken (proof_kit_taken) or about 5 seconds have passed (proof_kit_left)
			level._go_to(3, 1000.0)
			level.step({})
			h.health = 12.0  # (hurt: the kit is worth taking)
			zoom = 0.75
			length = 900
		"proof_tower_start":
			# the testers on 86edcef (11-13), a staged check of level 9's start (Pippin's call 5): the soda where he walks
			# in, a plain Doorman alone on screen 1, the hard Doorman first met alone on screen 2; the robot plays
			bot = HeroBot.new(h, 1)
			zoom = 0.8
			length = 2400
		"proof_kept":
			# the testers on 86edcef (11-13), a staged check of Pippin's call 4, every level: a goon who walks in from
			# beyond the floor's end is kept on the floor from then on, knocked back toward that end or not
			level.floors[level.on]["wave"] = level.floors[level.on]["waves"].size()  # (only the proof's goon)
			data["len"] = float(level.floors[level.on]["length"])
			h.x = data["len"] - 420.0
			h.facing = 1
			data["walled"] = level.world.objects.any(func(o): return o["kind"] == "wall" and o["x1"] >= data["len"] - 60.0 \
					and o["z0"] <= 2.0 and o["z1"] >= level.tune["street_depth"] - 2.0)
			level._spawn("glow_punk", data["len"] - 160.0 if data["walled"] else data["len"] + 260.0, h.z)
			foe = level.enemies[-1]
			foe["f"].facing = -1
			zoom = 0.9
			length = 520
		"proof_drops":
			# the testers on 86edcef (11-13), a staged check: one of each of the roof's goons knocked out by the hero, and
			# what each leaves on the floor (level 10: no food; on level 9 the same goons still drop their takeaway)
			level.floors[level.on]["wave"] = level.floors[level.on]["waves"].size()  # (only the goons the proof brings)
			data["goons"] = []
			var k := 0
			for kind in ["lookout", "glow_punk", "grabber", "enforcer"]:
				var e: Dictionary = _bring(level, kind, h.x + 160.0 + 150.0 * k, 60.0 + 20.0 * (k % 2))
				data["goons"].append(e)
				k += 1
			zoom = 0.9
			length = 400
		"proof_hold":
			# the testers on 86edcef (11-13), a staged check of Legolas's fault: a hard Enforcer's three cuts under way
			# when a hard Mauler grabs the hero; nobody may hit a held hero, not even the combo's next cut
			foe = _bring(level, "enforcer", h.x + 110.0)
			foe["hard"] = true
			other = _bring(level, "grabber", h.x - 66.0)
			other["hard"] = true
			h.facing = 1
			zoom = 1.3
			length = 420
		"proof_lookout":
			foe = _bring(level, "lookout", h.x + 500.0)
			zoom = 1.0
		"proof_grabber":
			foe = _bring(level, "grabber", h.x + 220.0)
		"proof_start":
			zoom = 1.0
		"proof_wield":
			zoom = 1.3
			foe = _bring(level, "wrench_mechanic", h.x + 110.0)
			foe["f"].max_health = 60.0  # (set by the proof: he lasts the whole proof)
			foe["f"].health = 60.0
			h.facing = 1
		"proof_arm":
			zoom = 1.3
			foe = _bring(level, "wrench_mechanic", h.x + 110.0)
			foe["f"].max_health = 60.0  # (set by the proof: he lasts the whole proof)
			foe["f"].health = 60.0
			h.facing = 1
		"proof_carry":
			zoom = 1.0
			if data.get("phase", "") == "":
				data["phase"] = "street"
				foe = _bring(level, "glow_punk", h.x + 95.0)
			else:  # main.gd started the next level (its own start, as between journeys): a new body
				data["phase"] = "next"
				data["next_from"] = tick
				foe = {}
		"proof_save":
			lets_restart = true
			zoom = 1.0
			var p = Progress.new(PROOF_SAVE)
			p.new_game("man")
			p.level_won()  # level 1 won: saved at level 2's start
			p.level_won()  # level 2 won: saved at level 3's start
			data["save_at_start"] = FileAccess.get_file_as_string(PROOF_SAVE)
			data["level_name"] = level.data.get("name", "")
			data["lives"] = level.lives
			foe = _bring(level, "glow_punk", h.x + 95.0)
		"proof_food":
			h.x = 450.0
			foe = _bring(level, "glow_punk", h.x + 95.0)
			h.facing = 1
		"proof_leg":
			foe = _bring(level, "glow_punk", h.x + 700.0)
			zoom = 1.3
		"proof_swap":
			# level 3's own Twin Loans shop, the hero in at the door, the bot playing him and rushing in (the testers: a
			# real fight); the brothers open with their swap (the team's third ruling)
			level._go_to(3, 150.0)
			level.step({})
			foe = level.enemies.filter(func(e): return e["kind"] == "twin_short")[0]
			other = level.enemies.filter(func(e): return e["kind"] == "twin_tall")[0]
			zoom = 1.0
			length = 900
			bot = HeroBot.new(h, 2)
		"proof_shove":
			_on_flight(level, h, 1600.0)
			h.facing = -1
			foe = _bring(level, "thug", 1490.0, 15.0)
			zoom = 1.0
		"proof_climb":
			level._go_to(1, 300.0)
			level.step({})
			var short: Dictionary = level.enemies.filter(func(e): return e["kind"] == "twin_short")[0]
			short["f"].health = 0.0
			short["f"]._enter("ko")  # just the one brother here
			foe = level.enemies.filter(func(e): return e["kind"] == "twin_tall")[0]
			_on_flight(level, h, 1450.0)
			h.facing = -1
			foe["f"].x = 1340.0
			foe["f"].y = StreetWorld.step_height(_flight(level), 1340.0)
			foe["f"].z = 15.0
			foe["f"].facing = 1
			foe["brain"].wait = 9999
			foe["brain"].dormant_until_within = 1.0  # still till the shove lands (no guard up)
			zoom = 0.8
			length = 1100
		"proof_escape":
			# Twin Loans' shop: the hero halfway up its stairs, both brothers on the landing above, rushing down at him
			level._go_to(1, 300.0)
			level.step({})
			foe = level.enemies.filter(func(e): return e["kind"] == "twin_tall")[0]
			other = level.enemies.filter(func(e): return e["kind"] == "twin_short")[0]
			_on_flight(level, h, 1150.0)
			h.facing = -1
			for e in [foe, other]:
				e["f"].x = 1440.0 if e == foe else 1490.0
				e["f"].z = 15.0
				e["f"].y = 400.0
				e["brain"].wait = 0
			level.compound = true  # both at him at once (Compound), rushing down the flight
			zoom = 1.0
		"proof_coach", "proof_chrome", "proof_static", "proof_rook":
			var floor_of := {"proof_coach": 1, "proof_chrome": 2, "proof_static": 1, "proof_rook": 1}
			level._go_to(floor_of[name], 300.0)
			level.step({})
			var kind: String = {"proof_coach": "coach", "proof_chrome": "chrome", "proof_static": "static", "proof_rook": "rook"}[name]
			foe = level.enemies.filter(func(e): return e["kind"] == kind)[0]
			foe["brain"].wait = 9999
			foe["brain"].dormant_until_within = 0.0001  # (still, even with the hero walking past him)
			zoom = 1.2
			length = 2400
			if name in ["proof_coach", "proof_static"]:
				foe["f"].health = 10.0  # part-worn, so the finish comes in one sequence (said on screen)
			if name == "proof_coach":
				foe["f"].x = h.x + 420.0
				foe["f"].z = h.z
			if name == "proof_rook":
				foe["f"].x = 1800.0  # beyond the second door switch: the hero never walks across his spot
			if name == "proof_static":
				foe["f"].x = 1450.0  # by the water tank
				h.x = 1330.0
				foe["f"].z = h.z
		"proof_ropes":
			level._go_to(1, 300.0)
			level.step({})
			foe = level.enemies.filter(func(e): return e["kind"] == "coach")[0]
			foe["brain"].wait = 9999
			foe["brain"].dormant_until_within = 0.0001
			foe["f"].x = h.x + 420.0
			foe["f"].z = h.z
			zoom = 1.0
			length = 600
		"proof_cab":
			for i in 3:
				level.flipped[i] = true  # all three crane switches thrown, the cab open (said on screen)
			level._go_to(3, 150.0)
			level.step({})
			foe = level.enemies.filter(func(e): return e["kind"] == "crane_operator")[0]
			h.take_weapon("pipe")
			zoom = 1.2
			length = 2400
		"proof_ring":
			level._arrive({"kind": "bruiser", "dx": 250.0, "z": h.z, "hard": true}, h.x, -1)
			foe = level.enemies[-1]
			foe["brain"].wait = 9999
			foe["brain"].dormant_until_within = 1.0
			zoom = 1.3
			length = 300
		"proof_salon":
			level._go_to(4, 1300.0, 0.0, 110.0)
			level.step({})
			foe = level.enemies.filter(func(e): return e["kind"] == "chrome")[0]
			zoom = 1.0
			length = 3000
		"proof_signs":
			level.floors[0]["wave"] = level.floors[0]["waves"].size()  # (no fights: just the walls)
			data["signs"] = level.plan["floors"][0].get("signs", [])
			zoom = 1.0
			length = 30 + 70 * maxi(1, (data["signs"] as Array).size())
		"proof_above":
			level.floors[0]["wave"] = level.floors[0]["waves"].size()  # the ring hall's goon set aside
			h.x = 4300.0
			h.z = 80.0
			zoom = 1.2
			length = 500
		"proof_bag":
			level.floors[0]["wave"] = level.floors[0]["waves"].size()  # the weights room's goons set aside
			var bag: Dictionary = level.world.objects.filter(func(o): return o["kind"] == "bag")[0]
			h.drop_weapon()  # (empty-handed: a plain jab)
			h.x = bag["x0"] - 60.0
			h.z = 40.0
			h.facing = 1
			foe = _bring(level, "wrench_mechanic", bag["x1"] + 50.0, 40.0)
			zoom = 1.4
			length = 400
		"proof_gap":
			level._go_to(1, 2700.0, 0.0, 120.0)
			level.floors[1]["wave"] = level.floors[1]["waves"].size()  # the balcony's goons set aside: just the one in the gap
			level.step({})
			h.drop_weapon()  # (empty-handed, so P P K ends in the push kick: the stick he walks in with would swing)
			foe = _bring(level, "wrench_mechanic", 2900.0, level.tune["street_depth"])
			var k: Dictionary = foe["brain"].kind.duplicate()
			k["block_chance"] = 0.0  # (for this picture he doesn't block: said on screen)
			foe["brain"].kind = k
			zoom = 1.2
			length = 900
		"proof_crane":
			level.flipped[0] = true  # the quay's and the stack's switches already thrown (said on screen)
			level.flipped[1] = true
			level._go_to(2, 950.0)
			level.step({})
			zoom = 1.0
			length = 2400
			bot = HeroBot.new(h, 1)


## An enemy placed (on a flight if it's there), facing the hero, standing still till the script lets him go.
func _bring(level, kind: String, x: float, z := -1.0) -> Dictionary:
	level._spawn(kind, x, level.hero.z if z < 0.0 else z)
	var e: Dictionary = level.enemies[-1]
	e["brain"].wait = 9999
	e["brain"].dormant_until_within = 1.0
	e["f"].facing = -1 if e["f"].x > level.hero.x else 1
	return e


func _flight(level) -> Dictionary:
	return level.world.objects.filter(func(o): return o["kind"] == "stairs")[0]


func _on_flight(level, f, x: float) -> void:
	f.x = x
	f.z = 15.0
	f.y = StreetWorld.step_height(_flight(level), x)


func _start(t: String) -> void:
	if started < 0:
		started = tick
		_say("START: " + t)


func _end(t: String) -> void:
	if started >= 0 and ended < 0:
		ended = tick
		_say("END: " + t)
		length = tick + 60


func _say(t: String) -> void:
	note = t
	note_left = 120
	history.append("frame %d: %s" % [tick, t])


## A frame of the game's own "out of lives" screen (proof_save lets it run): counted, and the moment named once.
func while_ended(level) -> void:
	tick += 1
	if not data.has("out"):
		data["out"] = tick
		_say("a life lost: lives %d: OUT OF LIVES, the game's own screen (nothing scripted from here)" % level.lives)


## This frame's input for the hero, and what the proof's enemy is let do.
func inputs(level) -> Dictionary:
	tick += 1
	var inp := {}
	var h = level.hero
	var fresh: bool = level.tick != seen_tick
	seen_tick = level.tick
	var evs: Array = level.events if fresh else []
	var f = foe.get("f")
	if name.begins_with("proof_run_"):
		return _run_inputs(level, evs)
	match name:
		"proof_kit_taken", "proof_kit_left":
			var take: bool = name == "proof_kit_taken"
			if tick == 9:
				_start("level 7, screen 6: wave A knocked out; the hero %s" % ("RUNS for the first-aid kit" if take else "STANDS STILL, the kit left lying"))
			for e in level.enemies:
				if e["wave"] == 0 and not e["f"].defeated():
					e["f"].health = 0.0
					e["f"]._enter("ko")
			var kit: Array = level.world.items.filter(func(it): return it["kind"] == "first_aid")
			if not kit.is_empty() and not data.has("kit_at"):
				data["kit_at"] = tick
				_say("wave A down: the locker opens, the first-aid kit at x %.0f" % kit[0]["x"])
			var enf: Array = level.enemies.filter(func(e): return e["kind"] == "enforcer" and not e["gone"])
			if not enf.is_empty() and not data.has("in_at"):
				data["in_at"] = tick
				_say("wave B: the Enforcer comes in and HOLDS BACK (waiting for: %s)" % enf[0].get("waits_for", "nothing"))
			if take and not kit.is_empty() and h.state in ["idle", "walk", "run"]:
				inp["mx"] = signf(kit[0]["x"] - h.x) if absf(kit[0]["x"] - h.x) > 10.0 else 0.0
				inp["run"] = absf(kit[0]["x"] - h.x) > 60.0
				inp["mz"] = clampf((kit[0]["z"] - h.z) / 16.0, -1.0, 1.0) if absf(kit[0]["z"] - h.z) > 6.0 else 0.0
			if data.has("kit_at") and kit.is_empty() and not data.has("taken_at"):
				data["taken_at"] = tick
				_say("the hero TAKES the kit (health %.0f)" % h.health)
			if data.has("in_at") and not enf.is_empty() and not enf[0].has("waits_for") and not data.has("go_at"):
				data["go_at"] = tick
				_say("the Enforcer STARTS at the hero: %.1f s after he came in%s" % [(tick - data["in_at"]) / 60.0,
					(", %d frame(s) after the kit was taken" % (tick - data["taken_at"])) if data.has("taken_at") else ", the kit still lying there"])
			if data.has("go_at") and tick >= data["go_at"] + 60:
				_end("the Enforcer waited %.1f s (%s)" % [(data["go_at"] - data["in_at"]) / 60.0, "till the kit was taken" if data.has("taken_at") else "the kit untaken: about 5 s"])
			if tick > 880 and ended < 0:
				_end("(the Enforcer never started: the proof ran out of time)")
		"proof_tower_start":
			if tick == 2:
				var food: Array = level.world.items.filter(func(it): return Fighter.HEALS.has(it["kind"]))
				_start("level 9's start, the robot playing: the hero walks in at x %.0f; food lying on the floor: %s" % [h.x,
					", ".join(food.map(func(it): return "%s at x %.0f (screen %d)" % [it["kind"], it["x"], int(it["x"] / 1920.0) + 1]))])
				data["seen"] = 0
			bot.me = h
			bot.goal = level.next_door()
			bot.goal_hit = level.goal_is_switch
			inp = bot.think(level.standing())
			while data.get("seen", 0) < level.enemies.size():
				var e: Dictionary = level.enemies[data["seen"]]
				data["seen"] += 1
				var others: Array = level.enemies.filter(func(o): return o != e and not o["gone"] and not o["f"].defeated())
				_say("IN: %s%s at x %.0f (screen %d); with him on the floor: %s" % [e["kind"], " (HARD)" if e.get("hard", false) else " (plain)",
					e["f"].x, int(e["f"].x / 1920.0) + 1, ", ".join(others.map(func(o): return o["kind"] + (" (hard)" if o.get("hard", false) else ""))) if not others.is_empty() else "nobody"])
			for ev in evs:
				if ev.get("result", "") in ["soda", "ate"] or (ev.get("kind", "") == "food"):
					_say("he eats: %s" % ev.get("kind", "?"))
			if level.on > 0 or h.x > 3800.0:
				_end("screens 1 and 2 done: up the stairs to floor 2")
			if level.lost or (tick > 2380 and ended < 0):
				_end("(the robot didn't get past floor 1's screens: %s)" % ("out of lives" if level.lost else "out of time"))
		"proof_kept":
			var L: float = data["len"]
			if tick == 2:
				if data["walled"]:
					_start("%s: the floor ends at x %.0f in a wall, so nobody walks in past it; a Glow Punk starts inside, at x %.0f" % [str(level.plan.get("name", "")), L, f.x])
				else:
					_start("%s: the floor ends at x %.0f; a Glow Punk walks in from x %.0f, beyond it" % [str(level.plan.get("name", "")), L, f.x])
			if not data.has("in") and f.x <= L - 40.0:
				data["in"] = tick
				data["max"] = f.x
				_say("he's IN, at x %.0f" % f.x)
			if data.has("in"):
				data["max"] = maxf(data["max"], f.x)
				var k: int = (tick - data["in"] - 30) / 70
				if tick - data["in"] >= 30 and (tick - data["in"] - 30) % 70 == 0 and k < 3 and not f.defeated():
					f.health = f.max_health
					f.take_hit({"damage": 0.5, "effect": "knockdown", "low": 0.0, "high": 300.0, "move": "push_kick"}, h)
					_say("knocked back toward the end (%d of 3), from x %.0f" % [k + 1, f.x])
				if tick - data["in"] >= 30 + 70 * 3 + 40:
					_end("furthest he got once in: x %.0f; the floor ends at %.0f: %s" % [data["max"], L, "KEPT ON THE FLOOR" if data["max"] <= L else "OFF THE END: FAULT"])
			if tick > 500 and ended < 0:
				_end("(he never walked in: the proof ran out of time)")
		"proof_drops":
			var goons: Array = data["goons"]
			if tick == 9:
				_start("%s: a Whistler, a Glow Punk, a Mauler and an Enforcer, knocked out one by one; what each leaves" % str(level.plan.get("name", "")))
				data["items_before"] = level.world.items.map(func(it): return it["kind"])
			var n: int = (tick - 20) / 45
			if tick >= 20 and (tick - 20) % 45 == 0 and n < goons.size():
				var e: Dictionary = goons[n]
				e["f"].health = 0.0
				e["f"]._enter("ko")
				data["was"] = level.world.items.size()
				data["who"] = e["kind"]
			if tick >= 20 and (tick - 20) % 45 == 10 and n < goons.size():
				var new_items: Array = level.world.items.slice(data["was"]).map(func(it): return it["kind"])
				var food: Array = new_items.filter(func(kd): return Fighter.HEALS.has(kd))
				data["food"] = data.get("food", 0) + food.size()
				_say("the %s is down: he leaves %s%s" % [data["who"], ", ".join(new_items) if not new_items.is_empty() else "nothing",
					"  (FOOD)" if not food.is_empty() else ""])
			if tick == 20 + 45 * goons.size() + 20:
				_end("food left by the four goons here: %d (%s)" % [data.get("food", 0), "level 10's page: none; its food is the soda, the tea and the kit" if level.plan.get("no_food_drops", false) else "a level that keeps the goons' drops"])
		"proof_hold":
			var g = other["f"]
			if tick == 9:
				_start("a hard Enforcer starts his three cuts at the hero; a hard Mauler is right behind the hero")
				f.facing = -1
				foe["brain"].dormant_until_within = 0.0  # (his own brain carries the combo on, as in a fight)
				foe["brain"].wait = 0
				foe["brain"].plan = ["punch", "punch"]
				f.attack_serial += 1
				f._enter("punch")
				data["held_hits"] = 0
			if tick == 9 + 16 and not data.has("held"):  # between the first cut and the second
				data["held"] = tick
				g.facing = 1
				h._enter("held")
				level.hug = {"by": other, "at": level.tick}
				_say("the Mauler GRABS him, the Enforcer mid-combo (%d cut(s) still to come in his plan)" % foe["brain"].plan.size())
			for ev in evs:
				if ev.get("attacker") == f and ev.get("target") == h and ev.get("result", "") in ["hit", "blocked", "perfect"]:
					if data.has("held") and not data.has("free"):
						data["held_hits"] += 1
						_say("a cut LANDED on the held hero (%s): FAULT" % ev["result"])
					else:
						_say("the Enforcer's cut lands (%s), %s the hold" % [ev["result"], "after" if data.has("free") else "before"])
				if ev.get("attacker") == g and ev.get("target") == h and ev.get("move", "") == "bear_hug_throw":
					_say("the Mauler's squeeze ends: he THROWS the hero down")
			if data.has("held") and not data.has("free") and h.state != "held":
				data["free"] = tick
				_say("the hold is over after %d frames; blows on him while held: %d; the Enforcer's combo %s" % [tick - data["held"],
					data["held_hits"], "called off" if foe["brain"].plan.is_empty() else "still waiting"])
			if data.has("free") and tick >= data["free"] + 60:
				_end("blows on the hero while the Mauler held him: %d (the rule: 0)" % data["held_hits"])
			if tick > 400 and ended < 0:
				_end("(the hold never ended: the proof ran out of time)")
		"proof_ropes":
			if tick == 9:
				_start("Coach Crusher's tackle: the hero steps out of his line")
				level._coach(foe, {"tackle": true})
			if (foe.has("tackle") or foe.get("tackle_next", false)) and h.state in ["idle", "walk", "block"]:
				inp["mz"] = 1.0 if h.z < 130.0 else 0.0
			for ev in evs:
				match ev.get("result", ""):
					"ropes":
						_say("he slams into the ROPES: they give")
					"rebound":
						data["rebound"] = tick
						_say("and BOUNCE him back into the ring: he stands dazed, open (K K K now)")
			if data.has("rebound") and tick >= data["rebound"] + 12:
				_end("dazed off the ropes, %.0f px back into the ring" % absf(f.x - (level.ropes().x if level.rope_hit.get("side", 1.0) < 0.0 else level.ropes().y)))
			if tick > 500 and ended < 0:
				_end("(no rebound came: the proof ran out of time)")
		"proof_cab":
			if tick == 9:
				_start("in the crane's cab, a pipe in his hand, the Crane Operator fighting back")
			for ev in evs:
				var r: String = ev.get("result", "")
				if r == "horn":
					data["resisted"] = data.get("resisted", 0) + 1
					_say("he RESISTS: his horn blasts the hero back")
				elif ev.get("target") == f and ev.get("attacker") == h and r in ["blocked", "perfect"]:
					data["resisted"] = data.get("resisted", 0) + 1
					_say("he RESISTS: blocks it")
				elif ev.get("attacker") == f and ev.get("target") == h and r == "hit":
					data["resisted"] = data.get("resisted", 0) + 1
					_say("he RESISTS: hits back")
				elif r == "shoved_out":
					_say("P P K: the push kick SHOVES him out of the cab")
				elif r == "out_of_cab":
					_end("OUT of the cab, over the side%s" % (": he'll climb back once for a second round (the next P P K ends it)" if ev.get("again", false) else " and gone: that's it"))
			if h.state in ["punch", "cross", "power_punch"] and h.weapon == "pipe" and h.attack_serial != data.get("swing_serial", -1):
				data["swing_serial"] = h.attack_serial
				data["refused"] = data.get("refused", 0) + 1
				_say("no room to swing: the PIPE stays in his hand, a %s comes out (refused %d)" % [h.state.replace("_", " ").to_upper(), data["refused"]])
			if tick > 9 and (data.get("refused", 0) < 2 or data.get("resisted", 0) < 1) and h.weapon != "":
				inp = _swing_at(level, f)  # a weapon press each time he's in reach
			elif tick > 9 and not foe.has("shoved"):
				if not data.has("ppk"):
					data["ppk"] = true
					var k: Dictionary = foe["brain"].kind.duplicate()
					k["block_chance"] = 0.0  # (for the shove he stops blocking: said on screen, as in the crane proof)
					foe["brain"].kind = k
					foe["brain"].block_left = 0
					data["thrown"] = 0
					data["serial"] = h.attack_serial
					_say("now P P K at him (for this shove he stops blocking)")
				if h.state in ["kick", "body_kick", "side_kick"]:
					data["thrown"] = 0  # (the chain came out as kicks: start the P P K over)
					data["serial"] = h.attack_serial
				_combo(level, inp, ["punch", "punch", "kick"], ["punch", "cross", "push_kick"])
				if data.get("thrown", 0) >= 3 and h.state in Fighter.GROUND_STATES:
					data["thrown"] = 0
			if tick > 2300 and ended < 0:
				_end("(he wasn't shoved out: the proof ran out of time)")
		"proof_ring":
			if tick == 9 or tick == 120:
				if tick == 9:
					_start("a HARD Bruiser (darker, a bit more health, a shorter glint): his slam sends a shock ring")
				f.facing = -1
				f._enter("power_punch")
				f.attack_serial += 1
			var r: Array = level.rings
			if tick > 100 and not r.is_empty() and absf(absf(h.x - r[0]["x"]) - (level.tick - r[0]["at"]) * level.RING_SPEED) < 110.0 and h.y < 1.0:
				inp["jump"] = true  # the second time: he jumps it
			for ev in evs:
				if ev.get("kind", "") == "shock_ring" and ev.get("result", "") == "hit":
					_say("standing: the ring CATCHES him (health %.0f)" % h.health)
				if ev.get("result", "") == "shock_ring":
					_say("the slam lands: a SHOCK RING along the floor")
			if tick == 200:
				_end("the second ring: he JUMPS it, it passes under him (health %.0f)" % h.health)
		"proof_salon":
			if tick == 9:
				_start("Madame Chrome's salon: her glass lift, the balcony, the spiral stair, the chandelier")
			for ev in evs:
				match ev.get("result", ""):
					"lift_up": _say("she rides her glass LIFT up to the balcony")
					"card_down": _say("a CARD thrown down at him: its shadow first")
					"card_clang": _say("out of its shadow: it misses")
					"lift_down":
						data["down"] = tick
						_say("she rides the lift DOWN: now up the spiral stair")
					"chandelier_drop":
						data["dropped"] = tick
						_say("from the balcony: the CHANDELIER drops")
				if ev.get("kind", "") == "card_from_above" and ev.get("result", "") == "hit":
					_say("a card LANDS on him (health %.0f)" % h.health)
			if data.has("dropped") and f.state == "dizzy" and not data.has("stunned"):
				data["stunned"] = tick
				_end("right on her: Madame Chrome STUNNED, open (the chandelier's never needed to win)")
			if not data.has("down"):  # below: out of her cards' shadows, but stays under her
				inp["mx"] = level.shadow_cue()
				inp["block"] = absf(f.x - h.x) < 200.0 and f.y < 1.0
			elif h.y < 1.0 and h.state != "climb":  # to the stair's foot, then up it
				var to := Vector2(1720.0, 90.0)
				if absf(h.x - to.x) > 8.0 or absf(h.z - to.y) > 8.0:
					inp["mx"] = clampf((to.x - h.x) / 20.0, -1.0, 1.0)
					inp["mz"] = clampf((to.y - h.z) / 16.0, -1.0, 1.0)
				else:
					inp["mz"] = -1.0
			elif h.y > 1.0 and h.state != "climb" and not data.has("dropped"):  # along the balcony to the chandelier
				var cx: float = 740.0
				if h.x > cx - 70.0 and not data.has("spot"):
					inp["mx"] = -1.0
				elif not data.has("spot"):
					data["spot"] = tick  # (there: he stays, and turns to the chain)
				elif h.facing != 1:
					inp["mx"] = 0.01
				elif absf(f.x - cx) < 85.0 and f.y < 1.0:  # she's under it (its fall reaches 90 px): punch the chain
					inp["punch"] = tick % 12 == 0
			if tick > 2900 and ended < 0:
				_end("(the proof ran out of time)")
		"proof_signs":
			var k: int = (tick - 10) / 70
			if tick == 9:
				_start("%d sign(s) on this level's street" % (data["signs"] as Array).size())
			if tick >= 10 and (tick - 10) % 70 == 0 and k < (data["signs"] as Array).size():
				h.x = float(data["signs"][k][0]) - 150.0
				_say("sign %d: %s" % [k + 1, (data["signs"][k][2] as String).replace("\n", " / ")])
			if tick == length - 25:
				_end("every sign shown")
		"proof_above":
			if tick == 9:
				_start("under the balcony: the two Mechanics up there throw wrenches down (shadow first)")
			if data.has("hit") and not level.from_above.is_empty() and absf(level.from_above[0]["x"] - h.x) < 70.0:
				inp["mx"] = 1.0  # the second one: out of its shadow
			for ev in evs:
				if ev.get("kind", "") == "wrench_from_above":
					if ev.get("result", "") == "hit" and not data.has("hit"):
						data["hit"] = tick
						_say("standing still: the wrench LANDS on him (health %.0f)" % h.health)
					elif ev.get("result", "") == "wrench_clang" and data.has("hit"):
						_end("out of its shadow: the next one CLANGS on the floor, missed")
			if tick > 480 and ended < 0:
				_end("(the proof ran out of time)")
		"proof_bag":
			if tick == 9:
				_start("the punching bag, a Mechanic standing behind it")
			if tick > 20 and not data.has("swung"):
				inp["punch"] = tick % 12 == 0
			for ev in evs:
				match ev.get("result", ""):
					"bag_swing":
						data["swung"] = tick
						_say("the jab SWINGS the bag, away from him")
					"hit":
						if ev.get("kind", "") == "bag" and ev.get("target") == f:
							_end("into the Mechanic behind it: KNOCKED DOWN (the bag doesn't break)")
			if tick > 350 and ended < 0:
				_end("(the bag never reached him: the proof ran out of time)")
		"proof_gap":
			if tick == 9:
				_start("the balcony's railing gap: the hero (empty-handed) walks into it")
			if tick > 9 and tick <= 70:
				inp["mz"] = 1.0  # straight at the front edge, in the gap
				inp["mx"] = 0.01 if tick < 20 else 0.0
				data["front"] = maxf(data.get("front", 0.0), h.z)
			elif tick == 71:
				_say("the edge HOLDS him: z %.0f of %.0f, still on the balcony (for him the gap's a wall)" % [data["front"], level.tune["street_depth"]])
			elif tick > 100 and not foe.has("over_rail"):
				if not data.has("ppk"):
					data["ppk"] = true
					data["thrown"] = 0
					data["serial"] = h.attack_serial
					_say("now P P K at the Mechanic standing in the gap (for this picture he doesn't block)")
				_combo(level, inp, ["punch", "punch", "kick"], ["punch", "cross", "push_kick"])
				if data.get("thrown", 0) >= 3 and h.state in Fighter.GROUND_STATES:
					data["thrown"] = 0
			for ev in evs:
				match ev.get("result", ""):
					"over_the_rail": _say("the push kick tips him OVER the low bar")
					"down_below": _end("down to the ring hall below: out of the fight, counted as beaten, nothing dropped")
			if tick > 850 and ended < 0:
				_end("(he never went over: the proof ran out of time)")
		"proof_coach":
			if tick == 9:
				_start("Coach Crusher's tackle: step out of his line, and he hits the ropes (he starts part-worn: 10 of 40)")
				level._coach(foe, {"tackle": true})
			if (foe.has("tackle") or foe.get("tackle_next", false)) and h.state in ["idle", "walk", "block"]:
				inp["mz"] = 1.0 if h.z < 130.0 else 0.0  # step out of his line, and stay out till he's past
			elif tick > 9 and not foe.has("tackle") and not foe.get("tackle_next", false):
				foe["brain"].dormant_until_within = 0.0
				inp = _kick_at(level, f)
			for ev in evs:
				match ev.get("result", ""):
					"ropes": _say("he slams into the ROPES: dazed, open (K K K now)")
					"gives_up": _say("dizzied twice: he GIVES UP")
			if f.defeated():
				_end("Coach Crusher's down")
		"proof_chrome":
			if tick == 9:
				_start("three kicks into Madame Chrome's cane wind-ups")
				foe["brain"].dormant_until_within = 0.0
				foe["brain"].wait = 0
			if tick > 9:
				if f.attack_phase() == "startup" and f.t <= 3 and absf(f.x - h.x) < 135.0 and h.state in Fighter.GROUND_STATES + ["block"]:
					inp = {"kick": true}  # into the wind-up, as it starts
				elif absf(f.x - h.x) > 110.0 or absf(f.z - h.z) > 8.0:
					inp = {"mx": signf(f.x - h.x) if absf(f.x - h.x) > 110.0 else 0.0, "mz": clampf((f.z - h.z) / 16.0, -1.0, 1.0)}
				else:
					inp = {"block": true}
			for ev in evs:
				if ev.get("attacker") == h and ev.get("target") == f and ev.get("counter", false) and ev.get("move", "") in level.KICKS:
					_say("a kick into her wind-up: %d of 3" % foe.get("cane_kicks", 0))
				if ev.get("result", "") == "cane_snaps":
					_end("the third: the CANE BREAKS, and she's done")
		"proof_static":
			if tick == 9:
				_start("Mr. Static by his water tank (part-worn: 10 of 40): a kick into his baton's wind-up")
				foe["brain"].dormant_until_within = 0.0
				foe["brain"].wait = 0
			if tick > 9:
				if f.weapon == "baton":
					if f.attack_phase() == "startup" and absf(f.x - h.x) < 190.0 and h.state in Fighter.GROUND_STATES + ["block"]:
						inp = {"kick": true}
					elif absf(f.x - h.x) > 150.0:
						inp = {"mx": signf(f.x - h.x)}
					else:
						inp = {"block": true}
				elif not data.has("shorted"):
					_combo(level, inp, ["punch", "punch", "kick"], ["punch", "cross", "push_kick"])  # P P K, into the tank behind him
					if data.get("thrown", 0) >= 3 and h.state in Fighter.GROUND_STATES:
						data["thrown"] = 0  # (not by the tank yet: again)
				else:
					inp = _kick_at(level, f)
			for ev in evs:
				if ev.get("attacker") == h and ev.get("target") == f and ev.get("drop", "") == "baton":
					_say("the kick into his wind-up: the BATON flies out of his hand")
				if ev.get("result", "") == "shorts_out":
					data["shorted"] = true
					_say("P P K into the WATER TANK: he SHORTS OUT, dizzy")
			if f.defeated():
				_end("Mr. Static's down")
		"proof_rook":
			var doors: Array = level.world.objects.filter(func(o): return o["kind"] == "door_switch")
			var up: Array = doors.filter(func(o): return not o["broken"])
			if tick == 9:
				_start("first both door switches smashed, then three perfect blocks on Velvet Rook's last cut")
			if tick > 9 and not up.is_empty():
				var o: Dictionary = up[0]
				var ox: float = o["x0"] - 50.0 if h.x < o["x0"] else o["x1"] + 50.0
				if absf(h.x - ox) > 8.0 or absf(h.z - 12.0) > 6.0:
					inp = {"mx": signf(ox - h.x) if absf(h.x - ox) > 8.0 else 0.0, "mz": clampf((12.0 - h.z) / 16.0, -1.0, 1.0)}
				else:
					h.facing = 1 if o["x0"] > h.x else -1
					inp = {"kick": tick % 18 == 0}
			elif tick > 9:
				if not data.has("doors_down"):
					data["doors_down"] = tick
					_say("both door switches SMASHED: his Enforcers can't come in")
				if tick == data["doors_down"] + 45:
					foe["brain"].dormant_until_within = 0.0  # (released once the hero's guard is up)
					foe["brain"].wait = 0
				# guard up, but dropped as his overhead starts and raised again 5 frames before it lands: a perfect block
				var late: bool = f.state == "smash" and f.t >= 4 and f.t <= 5
				inp = {} if late else {"block": absf(f.x - h.x) < 260.0}
				if absf(f.x - h.x) > 200.0:
					inp["mx"] = signf(f.x - h.x)
			for ev in evs:
				match ev.get("result", ""):
					"checkmate": _say("CHECKMATE: %d Enforcers come (the door switches are down)" % ev.get("called", 0))
					"perfect":
						if ev.get("attacker") == f and ev.get("move", "") == "smash":
							_say("a PERFECT block on his last cut: %d of 3" % foe.get("sword_blocks", 0))
					"sword_breaks": _end("the third: his SWORD BREAKS")
		"proof_crane":
			if tick == 9:
				_start("the crane's third switch, up top (the first two already thrown): the cab opens, into the cab")
			bot.me = h
			bot.goal = level.next_door()
			bot.goal_hit = level.goal_is_switch
			bot.jump_cue = level.crane_jump_cue()
			bot.dodge_x = level.shadow_cue()
			bot.climb = level.climb_cue()
			inp = bot.think(level.standing())
			var cab_op: Array = level.enemies.filter(func(e): return e["kind"] == "crane_operator" and not e["f"].defeated())
			if level.plan["floors"][level.on].get("cab", false) and not cab_op.is_empty():
				if foe.is_empty() or foe.get("kind", "") != "crane_operator":
					foe = cab_op[0]  # in the cab: P P K at him, on purpose (the push kick shoves him out)
					var k: Dictionary = foe["brain"].kind.duplicate()
					k["block_chance"] = 0.0  # (for this proof he doesn't raise his guard: said on screen)
					foe["brain"].kind = k
					_say("in the cab, P P K at him (for this picture he doesn't block)")
				inp = {}
				_combo(level, inp, ["punch", "punch", "kick"], ["punch", "cross", "push_kick"])
				if data.get("thrown", 0) >= 3 and h.state in Fighter.GROUND_STATES:
					data["thrown"] = 0
			for ev in evs:
				match ev.get("result", ""):
					"cab_open": _say("the third switch: the CAB door opens")
					"horn": _say("in the cab: his HORN shoves the hero back")
					"shoved_out": _end("P P K: SHOVED OUT of his cab (the first time he climbs back for a second round)")
			var op: Array = level.enemies.filter(func(e): return e["kind"] == "crane_operator")
			if not op.is_empty() and op[0]["f"].defeated():
				_end("the Crane Operator's down (by blows in the cab, not the push kick)")
			if level.plan["floors"][level.on].get("cab", false) and not data.has("cab"):
				data["cab"] = true
				_say("into the cab: no room to swing a weapon")
		"proof_headbutt":
			if tick == 19:
				_start("K K K at the Wrench Mechanic; the side kick at the end goes to his face")
			if tick >= 20:
				_kkk(level, inp)  # (stepping back in between kicks: they drive him back)
			if data.get("kicks", 0) >= 3 and not data.has("on"):
				data["on"] = true
				foe["brain"].dormant_until_within = 0.0  # (his brain on: a duck lines up his headbutt)
			for ev in evs:
				if ev.get("target") == f and ev.get("attacker") == h:
					_say("the %s: %s" % [ev.get("move", ""), ev["result"].to_upper()])
				if ev.get("attacker") == f and ev.get("move", "") == "headbutt":
					_end("up out of the duck, his HEADBUTT: %s" % ev["result"].to_upper())
			if tick > 200 and ended < 0:
				_end("no headbutt came (the proof failed)")
		"proof_doorman":
			if tick == 9:
				_start("a jab straight at the Doorman's riot shield")
			if tick == 10:
				inp["punch"] = true
			if tick == 70:
				foe["brain"].dormant_until_within = 0.0
				foe["brain"].plan = ["punch"]  # his shield bash
			if tick == 71:
				inp["kick"] = true  # the low kick, into the bash as it winds up
			for ev in evs:
				if ev.get("target") == f and ev.get("attacker") == h:
					_say("the %s: %s%s" % [ev.get("move", ""), ev["result"].to_upper(), "  ·  the SHIELD clatters away and BREAKS" if ev.get("drop", "") == "shield" or f.weapon == "" else ""])
					if ev["move"] == "kick" and f.weapon == "":
						_end("the low kick into his bash: the shield clatters away and BREAKS (nothing left to pick up), the kick %s" % ev["result"].to_upper())
			if tick > 200 and ended < 0:
				_end("the shield held (the proof failed)")
		"proof_dancer":
			if tick == 9:
				_start("a pipe swing at the Neon Dancer on her skates")
			if tick == 10:
				inp["punch"] = true
			if tick >= 60 and not data.has("off"):
				_kkk(level, inp)  # K K K: the side kick knocks her off her feet
			if data.has("up_at") and tick == data["up_at"]:
				inp["punch"] = true  # the same pipe swing again
			if not data.has("off") and not f.too_quick:
				data["off"] = tick
				_say("knocked off her feet: the SKATES are off")
			if data.has("off") and not data.has("up_at") and f.state in Fighter.GROUND_STATES:
				data["up_at"] = tick + 4
				if absf(f.x - h.x) > 130.0:
					data["walk"] = true
			if data.get("walk", false) and absf(f.x - h.x) > 120.0 and not data.has("swung"):
				inp["mx"] = signf(f.x - h.x)
				data["up_at"] = tick + 1
			for ev in evs:
				if ev.get("target") == f and ev.get("attacker") == h:
					_say("the %s: %s" % [ev.get("move", ""), ev["result"].to_upper()])
					if ev["move"] == "swing" and data.has("off"):
						data["swung"] = true
						_end("off her skates, the same pipe swing: %s" % ev["result"].to_upper())
			if tick > 500 and ended < 0:
				_end("(the proof ran out of time)")
		"proof_enforcer":
			if tick == 9:
				_start("a jab at the Enforcer")
			if tick == 10:
				inp["punch"] = true
				foe["brain"].dormant_until_within = 0.0
			for ev in evs:
				if ev.get("target") == f and ev.get("attacker") == h:
					_say("the jab: %s on his blade" % ev["result"].to_upper())
				if ev.get("attacker") == f and ev.get("target") == h:
					_end("his cut straight back: %s" % ev["result"].to_upper())
			if tick > 200 and ended < 0:
				_end("no cut came back (the proof failed)")
		"proof_lookout":
			for ev in evs:
				if ev.get("result", "") == "whistle":
					_start("the lookout WHISTLES: two goons called")
			if started >= 0 and ended < 0:
				var called: Array = level.enemies.filter(func(e): return e["kind"] == "glow_punk")
				if called.size() >= 2 and called.all(func(e): return absf(e["f"].x - h.x) < 360.0):
					_end("both goons he called are at the hero (one in, one waiting his turn)")
			inp["block"] = true
			if tick > 800 and ended < 0:
				_end("(the goons didn't arrive in time)")
		"proof_grabber":
			if tick == 9:
				_start("the Grabber steps in on the hero's guard")
				foe["brain"].dormant_until_within = 0.0
				foe["brain"].wait = 0
			inp["block"] = h.state != "held" and not data.has("held")
			if h.state == "held" and not data.has("held"):
				data["held"] = tick
				_say("the BEAR HUG, right through the guard")
			if data.has("held") and tick in [data["held"] + 6, data["held"] + 12, data["held"] + 18]:
				inp["punch"] = true
			if data.has("held") and h.state != "held" and not data.has("free"):
				data["free"] = tick
				_say("three quick punches: FREE")
			if data.has("free") and f.state == "stagger":
				_end("the Grabber's off balance (stagger)")
			if tick > 300 and ended < 0:
				_end("(the proof ran out of time)")
		"proof_save":
			if tick == 5:
				_start("a new game: levels 1 and 2 won; the game saved at level 3's start: %s" % data["save_at_start"])
				data["lives"] = level.lives
			if not data.has("again"):
				if level.lives > data["lives"]:  # back to three: the game ran its "out of lives" and restarted the level
					data["again"] = tick
					data["save_after"] = FileAccess.get_file_as_string(PROOF_SAVE)
					DirAccess.remove_absolute(ProjectSettings.globalize_path(PROOF_SAVE))  # (the test file gone)
					_end("the same level again from its start: %s, lives %d, health %.0f, the hero at x %.0f; the save still: %s" % [
						level.data.get("name", ""), level.lives, h.health, h.x, data["save_after"]])
				elif level.lives < data["lives"]:
					data["lives"] = level.lives
					_say("a life lost: lives %d" % level.lives)
				if not data.has("again") and h.state in ["idle", "walk"] and data.get("set_for", -1) != level.lives:
					data["set_for"] = level.lives
					h.health = 1.0  # (set by the proof: one point left, so a single real punch ends this life)
					_say("lives %d: his health set to 1 by the proof; the goon's next punch ends this life" % level.lives)
				if not data.has("again") and not f.defeated() and f.state in ["idle", "walk"] and h.hittable() and (tick - 5) % 30 == 0:
					f.x = h.x + 95.0
					f.facing = -1
					f.attack_serial += 1
					f._enter("punch")  # the goon's own punch, through the game's fight code
			if tick > 3000 and ended < 0:
				_end("(no restart came: the proof failed)")
		"proof_carry":
			match data["phase"]:
				"street":
					if tick == 5:
						_start("level 3's street: a goon's low kicks at the hero's lead leg")
					if tick >= 10 and (tick - 10) % 30 == 0 and not h.limping() and f.state in ["idle", "walk"]:
						f.x = h.x + 95.0
						f.facing = -1
						f.attack_serial += 1
						f._enter("kick")  # the goon's own low kick, through the game's fight code
					for ev in evs:
						if ev.get("attacker") == f and ev.get("target") == h:
							_say("his low kick: %s; the lead leg %s (%.1f pain)" % [ev["result"].to_upper(),
								["fresh", "bruised", "swollen", "BROKEN"][h.pain_stage("leg_f")], h.pain["leg_f"]])
					if h.limping() and not data.has("broke"):
						data["broke"] = tick
					if data.has("broke") and tick == data["broke"] + 40:
						f.health = 0.0
						f._enter("ko")
						level._go_to(3, 150.0)  # (fast-forwarded by the proof: the rest of level 3 skipped) into the boss's shop
						data["phase"] = "boss"
						data["boss_from"] = tick
						bot = HeroBot.new(h, 2)
						_say("fast-forwarded to Twin Loans' shop, the boss fight: his lead leg is still %s (%.1f pain)" % [
							["fresh", "bruised", "swollen", "BROKEN"][h.pain_stage("leg_f")], h.pain["leg_f"]])
				"boss":
					bot.me = h
					bot.goal = level.next_door()
					inp = bot.think(level.standing())
					if tick == data["boss_from"] + 120:
						_say("in the boss fight, the robot playing him: still BROKEN, still limping (%s)" % str(h.limping()))
					if tick == data["boss_from"] + 240:
						for e in level.enemies:
							if e["boss"]:
								e["f"].health = 0.0
								e["f"]._enter("ko")
						_say("the twins put down (set by the proof: the end of the fight fast-forwarded); level 3 won")
					if level.won and next_level == "" and not data.has("asked"):
						data["asked"] = true
						next_level = "res://levels/level4.json"  # the game's own next-level start (main.gd), as after any win
				"next":
					if tick == data["next_from"] + 1:
						_say("level 4 starts (the game's own start of the next journey): his lead leg %s (%.1f pain)" % [
							["fresh", "bruised", "swollen", "BROKEN"][h.pain_stage("leg_f")], h.pain["leg_f"]])
						data["x0"] = h.x
					if tick > data["next_from"] + 1 and tick <= data["next_from"] + 61:
						inp["mx"] = 1.0
					if tick == data["next_from"] + 62:
						_end("healed between journeys: lead leg %s, %.1f pain; he walks %.0f px in a second, %.2f px a frame (full speed: 4.00)" % [
							["fresh", "bruised", "swollen", "BROKEN"][h.pain_stage("leg_f")], h.pain["leg_f"], h.x - data["x0"], (h.x - data["x0"]) / 60.0])
			if tick > 1500 and ended < 0:
				_end("(the proof ran out of time)")
		"proof_arm":
			if tick == 5:
				_start("level 3's street, the wrench in his hand, his lead arm sound: P")
			if tick == 6:
				inp["punch"] = true
			for ev in evs:
				if ev.get("attacker") == h and ev.get("target") == f:
					var hp_was: float = data.get("foe_hp", 60.0)
					_say("his P: a %s, %s (%.1f off the Mechanic)%s" % [ev.get("move", "").to_upper(), ev["result"].to_upper(),
						hp_was - f.health, " with the wrench still in his hand" if h.weapon != "" else ""])
					if data.has("broke") and not data.has("after"):
						data["after"] = tick
					elif not data.has("broke"):
						data["before_move"] = ev.get("move", "")
				if ev.get("attacker") == f and ev.get("target") == h and ev["result"] in ["blocked", "perfect"]:
					_say("the Mechanic's wrench on his guard: %s; his lead arm %s (%.1f pain)" % [ev["result"].to_upper(),
						["fresh", "bruised", "swollen", "BROKEN"][h.pain_stage("arm_f")], h.pain["arm_f"]])
			data["foe_hp"] = f.health
			if tick >= 60 and not h.broken("arm_f"):
				inp["block"] = true  # he holds his guard up (the Mechanic's own swings land on it)
				if (tick - 60) % 30 == 0 and f.state in ["idle", "walk"]:
					f.x = h.x + 110.0
					f.facing = -1
					f.attack_serial += 1
					f._enter("swing")  # the Mechanic's own wrench swing, through the game's fight code
			if h.broken("arm_f") and not data.has("broke"):
				data["broke"] = tick
				_say("his lead arm is BROKEN; he still holds the wrench (%s)" % h.weapon)
			if data.has("broke") and tick == data["broke"] + 40:
				f.x = h.x + 110.0
				_say("the same press, P, with the broken arm")
			if data.has("broke") and tick == data["broke"] + 41:
				inp["punch"] = true
			if data.has("after") and tick == data["after"] + 30:
				_end("before: P swung the wrench; with the arm broken: P throws a JAB, the wrench stays in his hand, unswung")
			if tick > 1500 and ended < 0:
				_end("(the proof ran out of time)")
		"proof_wield":
			if tick == 5:
				data["hits"] = h.weapon_hits_left
				_start("P P P with the wrench in his hand: %d hits left in it" % h.weapon_hits_left)
			if tick in [6, 14, 22]:
				inp["punch"] = true  # the three presses, inside the combo's window: the linked weapon strikes
			for ev in evs:
				if ev.get("attacker") == h and ev.get("target") == f and not data.has("down"):
					var was: int = data["hits"]
					data["hits"] = h.weapon_hits_left
					_say("%s: %s; the wrench wears %d (hits left %d -> %d)" % [ev.get("move", "").to_upper(), ev["result"].to_upper(),
						was - h.weapon_hits_left, was, h.weapon_hits_left])
					data["strikes"] = data.get("strikes", []) + ["%s -%d" % [ev.get("move", ""), was - h.weapon_hits_left]]
				if ev.get("attacker") == f and ev.get("target") == h and ev.get("drop", "") != "":
					data["down"] = tick
					var mine: Array = level.world.items.filter(func(i): return i["kind"] == ev["drop"] and not data.get("seen", []).has(i))
					data["mine"] = mine[0] if not mine.is_empty() else {}  # HIS wrench (the Mechanic's own lies there too)
					data["worn_to"] = data["hits"]
					_say("the Mechanic's swing catches him WINDING UP (a counter): HIS %s flies loose, onto the street at x %.0f (%d hits left in it)" % [
						ev["drop"], data["mine"].get("x", -1.0), data["hits"]])
				if ev.get("attacker") == h and ev.get("target") == f and ev.get("drop", "") != "" and not data.has("his_dropped"):
					data["his_dropped"] = tick
					_say("(the smash knocked the Mechanic down: his own wrench is on the street too)")
			if tick >= 100 and not data.has("down") and (tick - 100) % 40 == 0 and f.state in ["idle", "walk"] and h.state in ["idle", "walk"]:
				f.x = h.x + 110.0
				f.facing = -1
				f.attack_serial += 1
				f._enter("swing")  # the Mechanic's own wrench swing, through the fight code...
			if tick >= 100 and not data.has("down") and (tick - 100) % 40 == 4:
				inp["punch"] = true  # ...as the hero starts his: caught winding up (the counter), the wrench knocked loose
			if not data.has("down"):
				data["seen"] = level.world.items.duplicate()  # (what lay there before: to tell his wrench from the Mechanic's)
			if data.has("down") and h.weapon == "" and h.state in ["idle", "walk"] and tick > data["down"] + 30:
				var loose: Array = [data["mine"]] if level.world.items.has(data["mine"]) else []
				if not loose.is_empty():
					inp["mx"] = signf(loose[0]["x"] - h.x) if absf(loose[0]["x"] - h.x) > 4.0 else 0.0
					inp["mz"] = signf(loose[0]["z"] - h.z) if absf(loose[0]["z"] - h.z) > 4.0 else 0.0
					f.x = maxf(f.x, h.x + 260.0)  # (the Mechanic stands off while he goes for it)
			if data.has("down") and h.weapon == "wrench" and not data.has("again"):
				data["again"] = tick
				_end("he walks over HIS wrench: in his hand again, %s (%d hits left; it had %d when it flew)" % [
					"the same one" if not level.world.items.has(data["mine"]) else "BUT NOT HIS (the other one)",
					h.weapon_hits_left, data["worn_to"]])
			if tick > 1500 and ended < 0:
				_end("(the proof ran out of time)")
		"proof_start":
			if tick == 5:
				_start("%s starts: lives %d, health %.0f of %.0f" % [level.data.get("name", ""), level.lives, h.health, h.max_health])
			if tick == 60:
				_end("still the level's start: lives %d, health %.0f of %.0f" % [level.lives, h.health, h.max_health])
		"proof_food":
			if tick == 5:
				_start("the hero by the casino's door, health %.1f of %.0f" % [h.health, h.max_health])
			if tick >= 10 and (tick - 10) % 30 == 0 and not data.has("hurt") and f.state in ["idle", "walk"]:
				f.x = h.x + 95.0
				f.facing = -1
				f.attack_serial += 1  # (a new blow, as a press starts one)
				f._enter("punch")  # the goon's own punch, through the game's fight code
			for ev in evs:
				if ev.get("attacker") == f and ev.get("target") == h:
					_say("his punch: %s; the hero's health %.1f" % [ev["result"].to_upper(), h.health])
			if h.health <= h.max_health - 8.0 and not data.has("hurt"):
				data["hurt"] = tick
				f.x = h.x + 900.0  # the goon gone (set by the proof): nothing between him and the mints
			if data.has("hurt") and tick == data["hurt"] + 30:
				data["before"] = h.health
				_say("hurt: health %.1f of %.0f; he walks over the mints by the door" % [h.health, h.max_health])
			if data.has("before") and not data.has("after"):
				var mints: Array = level.world.items.filter(func(it): return it["kind"] == "mints")
				if mints.is_empty():
					data["after"] = h.health
					_end("the mints eaten: health %.1f -> %.1f (+%.1f, a quarter of his %.0f)" % [data["before"], h.health,
						h.health - data["before"], h.max_health])
				else:
					inp["mx"] = signf(mints[0]["x"] - h.x)
					inp["mz"] = signf(mints[0]["z"] - h.z) if absf(mints[0]["z"] - h.z) > 4.0 else 0.0
			if tick > 900 and ended < 0:
				_end("(the mints were never eaten: the proof failed)")
		"proof_leg":
			# the same press both times: right arrow held one second (60 frames), the distance measured
			if tick == 9:
				_start("the hero walks one second on sound legs (the right arrow held)")
				data["x0"] = h.x
			if tick >= 10 and tick < 70:
				inp["mx"] = 1.0
			if tick == 70:
				data["sound"] = (h.x - data["x0"]) / 60.0
				_say("sound legs: %.0f px in a second, %.2f px a frame" % [h.x - data["x0"], data["sound"]])
				f.x = h.x + 70.0
				f.facing = -1
			if tick >= 90 and (tick - 90) % 30 == 0 and not h.limping() and f.state in ["idle", "walk"]:
				f.x = h.x + 95.0  # (back in reach: each kick knocks the hero a step back)
				f.facing = -1
				f.attack_serial += 1  # (a new blow, as a press starts one)
				f._enter("kick")  # the goon's own low kick, landing through the game's fight code (no script on the blow)
			for ev in evs:
				if ev.get("attacker") == f and ev.get("target") == h:
					_say("his low kick: %s; the hero's lead leg now %s (%.1f pain)" % [ev["result"].to_upper(),
						["fresh", "bruised", "swollen", "BROKEN"][h.pain_stage("leg_f")], h.pain["leg_f"]])
			if h.limping() and not data.has("broke"):
				data["broke"] = tick
				_say("his lead leg is BROKEN")
			if data.has("broke") and tick == data["broke"] + 1:
				f.x = h.x + 700.0  # the goon walks off: the street ahead clear for the second walk
			if data.has("broke") and tick == data["broke"] + 40:
				data["x1"] = h.x
				_say("the same press again: right arrow held one second, on the broken leg")
			if data.has("x1") and tick > data["broke"] + 40 and tick <= data["broke"] + 100:
				inp["mx"] = 1.0
			if data.has("x1") and tick == data["broke"] + 101:
				data["limp"] = (h.x - data["x1"]) / 60.0
				_end("broken leg: %.0f px in a second, %.2f px a frame: %.0f%% of his sound-leg speed (the game's limp: %.0f%%)" % [
					h.x - data["x1"], data["limp"], 100.0 * data["limp"] / maxf(0.01, data["sound"]), h.tune["limp"] * 100.0])
			if tick > 900 and ended < 0:
				_end("(the leg never broke: the proof failed)")
		"proof_swap":
			# the opening: from the frame the hero walks in to the hero's first blow landing after their opening combo
			bot.me = h
			bot.goal = level.next_door()
			inp = bot.think(level.standing())
			if data.has("opener") and not data.has("over"):
				inp = {}  # he stands and takes their opening (no block: a perfect block stops a combo, and the robot's own
				# perfect block on the second blow had cut it short: Pippin's call, 11-12, the third blow is the finisher)
			if tick == 2:
				_start("the hero walks into Twin Loans' shop, the robot playing him and going straight for them")
			for ev in evs:
				var r: String = ev.get("result", "")
				if r == "opening":
					data["opener"] = foe if ev.get("target") == foe["f"] else other
					_say("they OPEN: the %s brother starts his combo (nothing rocks him till they've swapped); the hero stands and takes it" % [
						"short" if data["opener"]["kind"] == "twin_short" else "tall"])
				if r == "swap" and not data.has("crossing"):
					data["crossing"] = tick
					_say("his second blow starts: they CROSS, each walking to where the other stood")
				if r == "swapped" and not data.has("swapped"):
					data["swapped"] = tick
					_say("crossed: they've SWAPPED places (%d frames, %.1f s)" % [tick - data["crossing"], (tick - data["crossing"]) / 60.0])
			if data.has("blows") and not data["blows"][-1].has("result"):  # and whether each lands (Sam: "whether it lands there")
				var b: Dictionary = data["blows"][-1]
				var by = foe["f"] if b["who"] == ("short" if foe["kind"] == "twin_short" else "tall") else other["f"]
				for ev in evs:
					if ev.get("attacker") == by and ev.get("target") == h and not b.has("result"):
						b["result"] = ev.get("result", "")
						_say("BLOW %d (%s) LANDS: %s, on the hero at x %.0f" % [b["n"], ev.get("move", ""), b["result"].to_upper(), h.x])
				if not b.has("result") and tick > b["tick"] + 3 and by.attack_phase() == "":
					b["result"] = "missed"
					_say("BLOW %d (%s) MISSES: out of reach, %.0f px from the hero" % [b["n"], b["move"], absf(by.x - h.x)])
			if data.has("opener") and ended < 0:  # each blow of their opening numbered as it starts (Sam's check: which
				# brother throws the third, and from where, after the crossing)
				for b in [foe, other]:
					var ph: String = b["f"].attack_phase()
					var key: String = "phase_" + b["kind"]
					if ph == "startup" and data.get(key, "") != "startup" and data.get("blows", []).size() < 3:
						var mate: Dictionary = other if b == foe else foe
						var side: String = "left" if b["f"].x < mate["f"].x else "right"
						var blow := {"n": data.get("blows", []).size() + 1, "who": "short" if b["kind"] == "twin_short" else "tall",
							"x": b["f"].x, "side": side, "after_swap": data.has("swapped"), "tick": tick, "move": b["f"].state}
						data["blows"] = data.get("blows", []) + [blow]
						_say("BLOW %d (%s): the %s brother, from x %.0f, on the %s of his brother, %s the swap" % [blow["n"],
							blow["move"], blow["who"], blow["x"], side, "AFTER" if blow["after_swap"] else "before"])
					data[key] = ph
			if data.has("swapped") and ended < 0:
				var w: Dictionary = data["opener"]
				if w["brain"].plan.is_empty() and w["f"].attack_phase() == "" and not data.has("over"):
					data["over"] = tick
					_say("their opening combo's over")
				if data.has("over") and (evs.any(func(ev): return ev.get("attacker") == h and ev.get("result", "") == "hit") \
						or tick > data["over"] + 120):
					_end("the hero's blow lands on a brother: from here a quick player can cut their combos short")
			if tick > 800 and ended < 0:
				_end("(no opening came: the proof ran out of time)")
		"proof_shove":
			if tick == 9:
				_start("P P K at the enemy below him on the stairs")
			if tick in [10, 22, 34]:
				inp[["punch", "punch", "kick"][[10, 22, 34].find(tick)]] = true
			if level.tumbling.has(f) and not data.has("tumble"):
				data["tumble"] = tick
				_say("the push kick: he TUMBLES down the flight")
			if data.has("tumble") and not level.tumbling.has(f) and f.state in ["down", "ko"]:
				_end("at the foot of the stairs, down (%.0f px up: on the street)" % f.y)
			if tick > 300 and ended < 0:
				_end("(the proof ran out of time)")
		"proof_climb":
			if tick == 9:
				_start("P P K at the tall brother on the stairs")
			if tick in [10, 22, 34]:
				inp[["punch", "punch", "kick"][[10, 22, 34].find(tick)]] = true
			if level.tumbling.has(f) and not data.has("tumble"):
				data["tumble"] = tick
				_say("he TUMBLES to the foot")
				foe["brain"].wait = 0
				foe["brain"].dormant_until_within = 0.0
			if data.has("tumble") and f.state in Fighter.GROUND_STATES and not data.has("climb"):
				data["climb"] = tick
				_say("up again, he starts back up the stairs, slowly")
			if data.has("climb") and f.y >= 300.0:
				_end("he's back up (%.1f seconds after the tumble)" % ((tick - data["tumble"]) / 60.0))
			inp["block"] = tick > 40
			if tick > 1050 and ended < 0:
				_end("(the proof ran out of time)")
		"proof_escape":
			if tick == 9:
				_start("the hero, halfway up Twin Loans' stairs, both brothers rushing down at him: down and off he goes")
			if tick >= 10 and ended < 0:
				inp["mx"] = -1.0
				if h.y < 1.0 and h.x < _flight(level)["x0"] - 40.0:
					inp["mz"] = 1.0  # off the foot, back out into the street
					if h.z > 60.0:
						_end("off the stairs, on the street (%.0f px out into it)" % h.z)
			if tick > 400 and ended < 0:
				_end("(the proof ran out of time)")
	return inp


## Kicks at a boss, stepping in to reach him and lining up with him (Coach Crusher's gloves take every punch).
## Steps into reach and presses punch now and then (with a weapon in hand that's a swing, where there's room).
func _swing_at(level, f) -> Dictionary:
	var h = level.hero
	var inp := {}
	if absf(f.x - h.x) > 110.0 or absf(f.z - h.z) > 8.0:
		inp["mx"] = signf(f.x - h.x) if absf(f.x - h.x) > 110.0 else 0.0
		inp["mz"] = clampf((f.z - h.z) / 16.0, -1.0, 1.0)
	elif h.facing != (1 if f.x >= h.x else -1):
		inp["mx"] = signf(f.x - h.x) * 0.01
	elif h.state in Fighter.GROUND_STATES and tick % 17 == 0:
		inp["punch"] = true
	return inp


func _kick_at(level, f) -> Dictionary:
	var h = level.hero
	var inp := {}
	if absf(f.x - h.x) > 110.0 or absf(f.z - h.z) > 8.0:
		inp["mx"] = signf(f.x - h.x) if absf(f.x - h.x) > 110.0 else 0.0
		inp["mz"] = clampf((f.z - h.z) / 16.0, -1.0, 1.0)
	elif h.facing != (1 if f.x >= h.x else -1):
		inp["mx"] = signf(f.x - h.x) * 0.01
	elif h.state in Fighter.GROUND_STATES and tick % 13 == 0:
		inp["kick"] = true
	return inp


## A three-press combo at the proof's enemy (presses, and the moves they throw), stepping in when he's out of reach.
func _combo(level, inp: Dictionary, presses: Array, moves: Array) -> void:
	var h = level.hero
	var f = foe["f"]
	if h.state in moves and h.attack_serial != data.get("serial", -1):
		data["serial"] = h.attack_serial  # a blow thrown (a press too soon after the last one is dropped: not counted)
		data["thrown"] = data.get("thrown", 0) + 1
	if data.get("thrown", 0) >= 3 or not h.state in Fighter.GROUND_STATES:
		return
	if absf(f.x - h.x) > 115.0 or absf(f.z - h.z) > 8.0:
		inp["mx"] = signf(f.x - h.x) if absf(f.x - h.x) > 115.0 else 0.0
		inp["mz"] = clampf((f.z - h.z) / 16.0, -1.0, 1.0)
		return
	if h.facing != (1 if f.x >= h.x else -1):
		inp["mx"] = signf(f.x - h.x) * 0.01
		return
	inp[presses[data.get("thrown", 0)]] = true


## K K K at the proof's enemy, one press as each kick ends, stepping back in when the last drove him out of reach (the
## chain allows the step: a press inside the combo window still continues it).
func _kkk(level, inp: Dictionary) -> void:
	var h = level.hero
	var f = foe["f"]
	if h.state in ["kick", "body_kick", "side_kick"] and h.attack_serial != data.get("serial", -1):
		data["serial"] = h.attack_serial  # a kick thrown (a press too soon after the last one is dropped: not counted)
		data["kicks"] = data.get("kicks", 0) + 1
	if data.get("kicks", 0) >= 3 or not h.state in Fighter.GROUND_STATES:
		return
	if absf(f.x - h.x) > 115.0:
		inp["mx"] = signf(f.x - h.x)
		return
	if h.facing != (1 if f.x >= h.x else -1):
		inp["mx"] = signf(f.x - h.x) * 0.01
		return
	inp["kick"] = true


## The numbers on screen.
## The robot's run: the seed (main.gd's --seed), the room it's headed for ("F1s2": floor 1, screen 2).
const RUN_MAX := 45000  # (as the balance numbers: twelve minutes, then it's given up)
const RUN_SCREEN := 1920.0


func _run_where(level) -> String:
	return "F%ds%d" % [level.on, int(level.hero.x / RUN_SCREEN) + 1]


func _run_cues(level) -> void:
	bot.me = level.hero
	bot.goal = level.next_door()
	bot.goal_hit = level.goal_is_switch
	bot.jump_cue = level.crane_jump_cue()
	bot.dodge_x = level.shadow_cue()
	bot.climb = level.climb_cue()


func _run_setup(level) -> void:
	var args := OS.get_cmdline_user_args()
	var si := args.find("--seed")
	data["seed"] = int(args[si + 1]) if si >= 0 and si + 1 < args.size() else 1
	data["room"] = name.trim_prefix("proof_run_")
	bot = HeroBot.new(level.hero, data["seed"])
	zoom = 1.0
	for i in RUN_MAX:  # unseen, exactly the balance numbers' loop, till he walks into the room
		if level.won or level.lost or _run_where(level) == data["room"]:
			break
		_run_cues(level)
		level.step(bot.think(level.standing()))
	data["found"] = _run_where(level) == data["room"] and not level.lost
	data["lives"] = level.lives
	data["health"] = level.hero.health
	length = RUN_MAX if data["found"] else 120


func _run_inputs(level, evs: Array) -> Dictionary:
	var h = level.hero
	if tick == 1:
		if data["found"]:
			_start("the robot (seed %d) walks into %s: health %.0f, lives %d (it got here unseen, as in the balance numbers)" % [
				data["seed"], data["room"], data["health"], data["lives"]])
		else:
			_start("(the robot, seed %d, never reached %s: %s)" % [data["seed"], data["room"], "the level was lost first" if level.lost else "the level was won first"])
			_end("nothing to show")
	if level.lives < data["lives"]:
		data["lives"] = level.lives
		_say("a LIFE LOST in %s (%d left)" % [data["room"], level.lives])
	if ended < 0 and started >= 0 and tick > 1:
		if level.lost:
			_end("the level is LOST here (no lives left)")
		elif level.won:
			_end("the level is WON")
		elif _run_where(level) != data["room"]:
			_end("he walks out of %s into %s: health %.0f, lives %d" % [data["room"], _run_where(level), h.health, level.lives])
	_run_cues(level)
	return bot.think(level.standing())


func overlay(level) -> String:
	if note_left > 0:
		note_left -= 1
	var h = level.hero
	if name.begins_with("proof_run_"):
		var up: Array = level.enemies.filter(func(e): return not e["gone"] and not e["f"].defeated())
		var line := "hero: %s, health %.0f of %.0f, lives %d, weapon %s  ·  %s, x %.0f" % [h.state, h.health, h.max_health,
			level.lives, h.weapon if h.weapon != "" else "none", _run_where(level), h.x]
		var who := up.map(func(e): return "%s %s %.0f%s" % [e["kind"], e["f"].state, e["f"].health,
			" (whistled in)" if e.get("whistled", false) else ""])
		line += "\nup: %s" % (", ".join(who) if not who.is_empty() else "nobody")
		return ("PROOF: robot run %s, seed %d   ·   frame %d%s\n" % [data.get("room", ""), data.get("seed", 1), tick,
			"   ·   sequence frame %d" % (tick - started) if started >= 0 and ended < 0 else ""]) + line + ("\n" + note if note_left > 0 else "")
	var f = foe.get("f")
	var line := "hero: %s, health %.1f, %.0f px up" % [h.state, h.health, h.y]
	if f != null:
		line += "  ·  %s: %s, health %.1f, %.0f px up%s" % [foe.get("kind", ""), f.state, f.health, f.y,
			", weapon %s" % f.weapon if f.weapon != "" else ""]
	if name == "proof_dancer" and f != null:
		line += "  ·  skates: %s" % ("ON (too quick for slow weapons)" if f.too_quick else "OFF")
	if name == "proof_save":
		line += "\n%s  ·  lives: %d  ·  health %.1f of %.0f\nthe save file (written at level 3's start): %s" % [
			level.data.get("name", ""), level.lives, h.health, h.max_health, data.get("save_at_start", "")]
	if name in ["proof_start", "proof_food"]:
		line += "\nlives: %d  ·  health %.1f of %.0f%s" % [level.lives, h.health, h.max_health,
			"  ·  before the mints %.1f, after %.1f" % [data["before"], data["after"]] if data.has("after") else ""]
	if name == "proof_wield":
		line += "\nin his hand: %s, %d hits left  ·  linked strikes so far: %s" % [h.weapon if h.weapon != "" else "nothing",
			h.weapon_hits_left, ", ".join(data.get("strikes", [])) if data.has("strikes") else "-"]
	if name == "proof_arm":
		line += "\nhero's lead arm: %s (%.1f pain; broken at %.0f)  ·  in his hand: %s" % [
			["fresh", "bruised", "swollen", "BROKEN"][h.pain_stage("arm_f")], h.pain["arm_f"], h.tune["pain_broken"],
			h.weapon if h.weapon != "" else "nothing"]
	if name == "proof_carry":
		line += "\n%s  ·  hero's lead leg: %s (%.1f pain)  ·  limping: %s  ·  health %.1f" % [level.data.get("name", ""),
			["fresh", "bruised", "swollen", "BROKEN"][h.pain_stage("leg_f")], h.pain["leg_f"], "YES" if h.limping() else "no", h.health]
	if name == "proof_leg":
		line += "\nhero's lead leg: %s (%.1f pain; broken at %.0f)  ·  walking: sound %s  ·  broken %s" % [
			["fresh", "bruised", "swollen", "BROKEN"][h.pain_stage("leg_f")], h.pain["leg_f"], h.tune["pain_broken"],
			"%.2f px/frame" % data["sound"] if data.has("sound") else "-", "%.2f px/frame" % data["limp"] if data.has("limp") else "-"]
	if name == "proof_swap" and not other.is_empty():
		line += "\n%s: x %.0f  ·  %s: x %.0f  ·  the hero at x %.0f" % [foe["kind"], foe["f"].x, other["kind"], other["f"].x, h.x]
		for b in data.get("blows", []):  # the opening's blows, numbered, kept on screen once thrown
			line += "\nBLOW %d: %s, the %s brother from x %.0f (%s of his brother), %s the swap, frame %d%s" % [b["n"], b["move"],
				b["who"], b["x"], b["side"], "AFTER" if b["after_swap"] else "before", b["tick"],
				": %s" % b["result"].to_upper() if b.has("result") else ""]
	if name == "proof_lookout":
		var called: Array = level.enemies.filter(func(e): return e["kind"] == "glow_punk")
		line += "  ·  called: %d, nearest %s px off" % [called.size(), str(int(called.map(func(e): return absf(e["f"].x - h.x)).min())) if not called.is_empty() else "-"]
	if name in ["proof_coach", "proof_static"]:
		line += "  ·  (he starts part-worn, 10 of 40: the whole fight would run to many pages)"
	if name == "proof_cab":
		line += "  ·  in hand: %s  ·  swings refused %d  ·  he resisted %d" % [h.weapon if h.weapon != "" else "nothing", data.get("refused", 0), data.get("resisted", 0)]
	if name == "proof_crane":
		line += "  ·  %s  ·  switches thrown %d of 3" % [level.where, level.flipped.size()]
	if name == "proof_rook" and f != null:
		line += "  ·  door switches standing %d  ·  perfect blocks on his last cut %d of 3" % [
			level.world.objects.filter(func(o): return o["kind"] == "door_switch" and not o["broken"]).size(), foe.get("sword_blocks", 0)]
	if name == "proof_chrome" and f != null:
		line += "  ·  kicks into the cane's wind-up %d of 3" % foe.get("cane_kicks", 0)
	return ("PROOF: %s   ·   frame %d%s\n" % [name.trim_prefix("proof_"), tick,
		"   ·   sequence frame %d" % (tick - started) if started >= 0 and ended < 0 else ""]) + line + ("\n" + note if note_left > 0 else "")
