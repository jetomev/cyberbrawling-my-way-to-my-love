extends RefCounted
## A level as runs of fights on one or more floors (DESIGN, The levels: one floor in levels 1-2, two in 3-5, up to
## three in 6-8 where switches upstairs open doors below; the boss at the end). The layout is data (levels/levelN.json),
## so the team's layouts drop straight in. Plain logic like fighter.gd: it spawns the fighters, holds the hero at a wave
## until it's beaten (the floor "locks" there), moves him between floors by the stairs (walk into the doorway at the back
## of the street), lets a blow flip a switch that opens a door on another floor, and the level is won when the boss is
## down for good. Three lives per level; losing them all restarts the level from its start (D-15). Seeded, so a run
## replays the same (the bot plays every level on several seeds: L-8).
##
## The data, full form: {name, floors: [{name, length, obstacles, items, waves}...], links: [{from, x, to, to_x}...],
##   switches: [{floor, x, opens}...], boss: {floor, x, kind, health, weapon}}
## Obstacles: [kind, x0, x1, z0, z1, top, climbable, strength, name?] (a "door" with a name opens from a switch);
## items: [kind, x, z]; waves: [{at, enemies: [{kind, dx, z, weapon}]}...].
## The short form (level 1): one street ({length, obstacles, items, waves}), "stairs" at the end up to the boss's room
## ("upstairs_length", "boss").

const Fighter := preload("res://scripts/sim/fighter.gd")
const Fight := preload("res://scripts/sim/fight.gd")
const Moves := preload("res://scripts/sim/moves.gd")
const Score := preload("res://scripts/sim/score.gd")
const Brain := preload("res://scripts/sim/brain.gd")
const StreetWorld := preload("res://scripts/sim/street_world.gd")
const Tuning := preload("res://scripts/sim/tuning.gd")
const Projectiles := preload("res://scripts/sim/projectiles.gd")
const Tutor := preload("res://scripts/sim/tutor.gd")
const Weapons := preload("res://scripts/sim/weapons.gd")

## Enemy types by name: health, how they fight (brain.gd tables), what they drop when put down for good, and blows
## that don't make them flinch. From the team's enemy table (art-in 2026-11-03): the Glow Punk, the warm-up (slap,
## slap, shove; drops food) and the Bruiser, the big lad (shrugs off a jab, "Iron Gut"; drops a bat).
const KINDS := {
	"thug": {"health": 12.0, "brain": "THUG"},
	"glow_punk": {"health": 8.0, "brain": "GLOW_PUNK", "drops": "takeaway"},
	"bruiser": {"health": 20.0, "brain": "BRUISER", "drops": "bat", "shrugs": ["punch"], "no_stairs": true},
	"boss": {"health": 40.0, "brain": "BOSS"},
	"dj_volt": {"health": 40.0, "brain": "DJ_VOLT", "drops": "bat"},
	"snick": {"health": 10.0, "brain": "SNICK", "weapon": "knife"},  # her knife falls when she's put down
	"bruiser_pipe": {"health": 20.0, "brain": "BRUISER", "weapon": "pipe", "shrugs": ["punch"], "snaps": true, "no_stairs": true},
	"big_mama": {"health": 50.0, "brain": "BIG_MAMA", "weapon": "wok", "drops": "wrench"},
	# level 3's boss, Twin Loans (the team's roster): two brothers, slow to climb back up a flight; the tall one has the
	# prize, the stick
	"twin_tall": {"health": 25.0, "brain": "TWIN", "drops": "stick", "twin": true},
	"twin_short": {"health": 25.0, "brain": "TWIN", "twin": true},
	# level 4's boss, Coach Crusher (the team's roster): gloves that block every punch, so kicks only; his prize waits on
	# the team's call (the "Last Call" combo, or a first-aid kit and his whistle): a first-aid kit for now
	# level 5's boss, Madame Chrome (the team's roster): her chrome cane snaps after three kicks into its wind-up, and
	# then she's done; the pipe is her prize (and the casino key, with level 5)
	"chrome": {"health": 40.0, "brain": "CHROME", "weapon": "cane", "drops": "pipe", "reads": true, "keeps_weapon": true, "grip": true},
	# level 7's boss, Mr. Static (the team's roster): any block on his baton shocks the HERO; rubber gloves his prize
	"static": {"health": 40.0, "brain": "STATIC", "weapon": "baton", "drops": "rubber_gloves", "grip": true},
	# level 8's boss, Velvet Rook (the team's roster): the sword from his cane, held through perfect blocks till the
	# third on his last cut breaks it; parries the plain combos' finishers (P P P, K K K; the armed smash too)
	# level 6's boss, the Crane Operator (the team's roster): out of reach in his cab till the three switches are thrown;
	# P P K shoves him out of it, and that's it; the better knife his prize (it spins further once throwing comes)
	"crane_operator": {"health": 30.0, "brain": "CRANE", "drops": "knife"},
	# level 10's boss, the Godfather of Glow (the team's roster): three rounds (armour, speed, rage); he catches any
	# weapon thrown at him; his prize is the ending
	"godfather": {"health": 30.0, "brain": "GODFATHER_1", "catches": true},
	"rook": {"health": 45.0, "brain": "ROOK", "weapon": "sword", "drops": "cane_sword", "grip": true, "keeps_weapon": true,
		"parries": ["power_punch", "side_kick", "smash"]},
	"coach": {"health": 40.0, "brain": "COACH", "drops": "first_aid",
		"gloves": ["punch", "cross", "power_punch", "hook", "uppercut", "elbow", "hammer_fist", "air_punch",
			"swing", "backswing", "smash", "rising_swing", "handle_jab", "chop"]},  # (and weapon swings: the team's level 4)
	# the rest of the team's roster (enemy roster v2)
	"wrench_mechanic": {"health": 14.0, "brain": "WRENCH_MECHANIC", "weapon": "wrench", "dodges": ["side_kick", "roundhouse"],
		"hit_scale": 0.6},  # (the team's balance ruling, 11-04: softer up close; his thrown wrench as it was)
	"doorman": {"health": 18.0, "brain": "DOORMAN", "weapon": "shield", "no_stairs": true},  # (off the stairs: his only weak side
	# is his back, and nobody walks round anyone on a flight; the team's level 5)
	"neon_dancer": {"health": 12.0, "brain": "NEON_DANCER", "too_quick": true, "speed": 1.8, "drops": "stick", "no_stairs": true},  # (skates on flat floor only)
	"enforcer": {"health": 20.0, "brain": "ENFORCER", "weapon": "sword", "parries": ["power_punch"]},  # (P P P only: P P K
	# and P K P get through; the testers' level 7 check, 11-11)
	"lookout": {"health": 1.0, "brain": "LOOKOUT", "drops": "takeaway"},
	"grabber": {"health": 22.0, "brain": "GRABBER", "drops": "takeaway"},
}
## DJ Volt's records (the team: "three records thrown like frisbees, low, middle, high"): their height bands above the
## street, how fast they fly, how far apart in time, what they do
const RECORDS := [[0.0, 60.0], [110.0, 180.0], [210.0, 280.0]]
const RECORD_SPEED := 9.0
const RECORD_GAP := 14
const RECORD_DAMAGE := 1.5
## "Bass Drop": a guard held this long while his speakers stand, and the music's wave pushes the hero back
const BASS_HOLD := 120
## Big Mama Noodle's kitchen (the team's level 2): her hot soup comes on the hero's third block in a row; running onto
## the wet patch by the sink she slips and is dazed at once; at half health she mops it dry; a blow on the tap floods it.
const SOUP_AFTER_BLOCKS := 3
const SOUP_DAMAGE := 2.0
const SLIP_DAZE := 150
const HINT_TICKS := 240  # a wave's hint stays up this long
const WHISTLE_EVERY := 360  # the lookout whistles in two more goons this often while he's up and the hero's near
# (a level can say otherwise, "whistle_every_s": level 9's page, about 8 seconds: the team's answer, 11-13)
# (about six seconds: the team's level 3 page, feel lab)
const WHISTLE_RANGE := 1000.0
const HUG_TICKS := 70  # the bear hug: this long without wriggling free, and he throws the hero down
## The hard versions (Pippin's roster, level 9: "darker and harder: a shorter glint, a bit more health, and one extra
## trick each"), switched on by "hard": true on an enemy in a layout.
const HARD_HEALTH := 1.25
const HARD_GLINT := 2  # ticks off every blow's wind-up
const HARDER_BOSS := 1.25  # the harder mode's bosses: this much more health
const HARD_HUG_TICKS := 40  # the hard Mauler: "only a heartbeat to jab free"
const HARD_FAR := 90  # the hard Snick: this long out of her reach (or him up out of it), and she throws her knife
const HARD_FEINT := 24  # the hard Dancer: her first skate-in each time pulls up and backs off this long, then the real one
const RING_SPEED := 9.0  # the hard Bruiser's slam: a shock ring along the floor, this many px a frame...
const RING_MAX := 260.0  # ...out to here (jump it)
const RING_DAMAGE := 2.0
const HARD_TWICE := {"glow_punk": "push_kick", "enforcer": "smash"}  # the hard Glow Punk shoves twice, the hard Enforcer
# lunges twice: his combo's last blow again, straight after the first
const HURL_DAMAGE := 3.0
const GENTLE_THROW := 1.5  # the first bear hug's throw where a level says so: a plain knockdown's damage (feel lab)
## The stairs (the team's level 3 page): a push kick or any knockdown on the slope rolls him to the foot, bowling over
## anyone below him; a bit more damage than a plain knockdown and about two seconds before he's up (feel lab)
const TUMBLE_SPEED := 10.0  # px a tick down the flight
const TUMBLE_DAMAGE := 1.5
const TUMBLE_DOWN_EXTRA := 46  # on top of down_ticks and get_up_ticks: about 2 s on the street in all
## A Neon Dancer on a smooth floor (a floor's "smooth" stretches: level 5's slot floor, "the Dancers' stage", the team's
## page) skates the floor's "smooth_skate" times quicker: 1.0 (the look only) until the team says how much (1.25 cost
## level 5 its two robot wins, 2026-11-05)
const ONE_AT_A_TIME := ["enforcer", "neon_dancer"]  # of these kinds only one swings (or skates in) at a time (rulings two and three)
const TWIN_OPEN_RANGE := 600.0  # how near he is when the brothers open with their swap
const SWINGING_MAX := 2  # enemies throwing a blow at once (the team's balance ruling, 2026-11-04)
const ON_STAIRS_MAX := 2  # enemies on the slope at once; the rest wait at the top or the foot
const BALL_SPEED := 10.0  # Coach Crusher's medicine ball, at the chest
const BALL_DAMAGE := 2.0
const TACKLE_DAMAGE := 3.0
const TACKLE_REACH := 70.0  # he runs into the hero when this close along the street (and on his line of the street)
const ROPES_DAZE := 70  # the tackle missed: he slams into the ropes and is open this long
const VENDING_REACH := 30.0  # the machine falls across its own width and this much either side...
const VENDING_FALL := 150.0  # ...onto the street in front of it, this deep
const VENDING_DAMAGE := 2.0
const CAB_CLIMB_BACK := 180  # the Crane Operator, shoved out the first time, is back in his cab this much later
const SHOVE_TICKS := 50  # the Crane Operator flying out of his cab: this long
const SHOVE_DISTANCE := 1150.0  # out through the cab's open door and off the screen
const SHOVE_HEIGHT := 140.0  # up in an arc...
const SHOVE_DROP := 260.0  # ...and down past the cab's floor as he goes over the side
## Level 4's balcony gap (the team's page, Javier's yes 2026-11-04): a goon standing at the gap in the low railing, at the
## balcony's front edge, push-kicked or knocked down, tips over the bar and drops to the ring hall below: out of the
## fight, counted as beaten, nothing dropped. The hero never goes over (the street's edge holds him: for him it's a wall).
## Level 4's punching bag (the team's page, screen 2): hit it and it swings away from the blow, into whoever stands behind
## it, a knockdown; it never breaks.
const BAG_SWING := 40  # a swing out and back, this long; a new blow only swings it again once it's back
const BAG_HIT_AT := 9  # frames into the swing when it reaches whoever's behind it (about its widest)
const BAG_REACH := 110.0  # how far behind it the swing reaches, past its edge
const BAG_DAMAGE := 2.0
const GAP_REACH := 45.0  # how near the front edge he must stand to be "at the gap"
const GAP_TICKS := 40  # tipping over the bar and dropping out of sight
const GAP_FORWARD := 60.0  # out past the railing...
const GAP_DROP := 520.0  # ...and down to the floor below
const RING_IN := 150.0  # a ring's ropes stand this far inside the room's walls (so the camera shows them give)
const SWAP_LANE := 45.0  # crossing, the attacker passes this far in front of where they stood, his brother behind
const SWAP_TICKS_MAX := 150  # a crossing that hasn't arrived by then (a prop in the way) ends where they stand
const REBOUND_TICKS := 16  # off the ropes he bounces back this long (the team's level 4: "he bounces off the ropes")
const ROPE_BOUNCE_STATES := ["hurt", "block_hit", "stagger", "push", "knockdown", "launch"]  # knocked into the ropes
const REBOUND_SPEED := 11.0  # px a frame at the start of the bounce, easing to nothing (about 90 px in all)
const TACKLE_WINDUP := 30  # first he backs off a few steps, head down, then charges: time to step aside (feel lab)
const CARD_SPEED := 12.0  # Madame Chrome's cards, three in a row at the chest and the head
const CARD_DAMAGE := 1.0
const CARDS := [[110.0, 180.0], [200.0, 270.0], [110.0, 180.0]]
const CHROME_OPEN := 50  # after her cards she's open this long: no guard, no parry
const LIFT_TICKS := 60  # her glass lift between the salon's floor and its balcony (level 5): a ride this long
const ROUNDS_UP := 2  # up there with him below, she throws this many rounds of three before riding down (about 8 s:
# time to walk to the spiral stair and climb it)
const CARD_DROP_GAP := 10  # from the balcony, her three cards down at him: the next one's shadow this soon after one lands
const CANE_KICKS := 3  # kicks into the cane's wind-up that snap it
const KICKS := ["kick", "body_kick", "side_kick", "push_kick", "front_kick", "roundhouse", "spin_kick", "air_kick", "sweep"]
const SLAM_WINDUP := 24  # Mr. Static raises the baton over his head, crackling, then slams the floor
const LIVE_TICKS := 30  # and it's live this long: jump as it comes down (a jump stays up 40 frames; the team's page
# says "for a second", feel lab: half a second is what a jump can clear)
const SHOCK_DAMAGE := 1.5
# Live floor strips (the team's level 7 page, 11-11): live one second about every four (a strip's own [on, off] in the
# level file: 60 and 180), always crackling half a second first; 2 health and a hop back for the hero, never a
# knockdown and never his last point; a goon is stunned a moment, open for a combo.
const STRIP_CRACKLE := 30
const STRIP_SHOCK := 2.0
const STRIP_STUN := 45
const TANK_REACH := 140.0  # P P K'd in this close to the water tank, he shorts out
const TANK_DAMAGE := 3.0
const STATIC_SHORTS := 2  # twice in the tank and Mr. Static is down (both checkers, for now; the feel lab tunes it)
const CRANE_EVERY := 300  # the crane swings a container along the floor this often (while it runs)
const CRANE_WARN := 60  # its warning: the horn and the container showing at the edge of the floor
const CONTAINER_SPEED := 16.0
const CONTAINER_WIDTH := 200.0
const CONTAINER_TOP := 100.0  # it swings this low: jump it (a jump peaks at 150)
const CONTAINER_DAMAGE := 3.0
const CRATE_WARN := 40  # a crate's shadow shows this long before it lands
const CRATE_DAMAGE := 2.0
const HORN_REACH := 320.0
const ROOK_BREAKS := 3  # perfect blocks on his last cut that break his sword
const CHECKMATE_EVERY := 600  # his Enforcers come at most this often (one a door switch still standing)
const TWIN_CLIMB := 0.3  # how fast a Twin Loans brother goes up a flight, of his walk: knocked down it, about ten
# seconds before he's back up (the team's roster, feel lab)
const MAX_ON_SCREEN := 5  # never more than five enemies at once; the rest wait off screen (the team's fairness rules)
const OFF_SCREEN := 1150.0  # "from the left/right": they walk in from this far beyond the wave's spot
const AMBUSH := 260.0  # a hidden enemy jumps out when the hero comes this close
const LIVES := 3
const SCREEN_W := 1920.0  # a screen, as the team's pages and the robot's numbers count them
const LOCK_MARGIN := 700.0  # a floor "locks" this far either side of a wave until it's beaten
const ATTACKERS := 2  # at most this many enemies attack at once; the rest wait their turn (a fair fight in a crowd)
const DOWN_TICKS := 150  # a fighter put down for good lies this long before he's gone (an enemy) or respawns (the hero)
const DOORWAY := 50.0  # standing this close to a stairs' x at the back of the street (z under DOORWAY_Z) takes them
const DOORWAY_Z := 12.0
const SWITCH_REACH := 30.0  # a blow whose reach covers a switch's x (± this) flips it

var data: Dictionary
var plan: Dictionary  # the level in its full form (short layouts are unfolded into it)
var tune: Dictionary
var floors := []  # each {name, length, world, waves, wave, active_wave, enemies}
var on := 0  # the floor he's on
var visited := {0: true}  # the floors he's been on (the bot doesn't go back up a ladder it came down)
var hero
var fight
var flipped := {}  # switch index -> true once flipped
var boss_spawned := false
var arrived_x := -1.0e9  # where he came up or down the stairs: that doorway doesn't take him straight back
var lives := LIVES
var won := false
var lost := false  # out of lives: the level restarts (restart())
var tick := 0
var hero_down_for := 0
var dice_seed := 1
var dice := RandomNumberGenerator.new()  # the level's own chances (where the crane's crates land)
var events := []  # this tick's fight events (for sounds and the view)
var collected := []  # what the hero has found (a matchbook, the torn photo)
var score := 0  # this level's score so far (the team's points: sim/score.gd; counted, shown only with Javier's yes)
var score_parts := {}  # the same, in parts: goons, bosses, finishers, blocks, finds, health, no_hit
var hits_taken := 0  # blows that landed on the hero this level
var health_lost := 0.0  # health he lost to anything this level (none: the no-hit bonus)
var helper := false  # the helper (a switch in the pause menu, off at the start): another life on the last one, for score
var bank := 0  # the run's score from the levels before this one (the helper's price comes off the total)
var helper_used := false  # a life bought this level (best scores made with the helper carry a mark)
var life_offer := false  # the last life gone with the helper on: the level waits on "Another life?"
var harder := false  # the harder mode: every enemy its hard version, bosses tougher, the score ×1.5
var blocks_scored := {}  # fighter -> perfect blocks scored on him (at most PERFECT_BLOCKS_MAX)
var was_dizzy := {}  # fighters dizzy as this tick's blows came (a finisher on one scores more)
var hero_was := 0.0  # his health last tick
var score_closed := false  # the level's end bonus added
var projectiles  # what's flying (records)
var held_guard := 0  # how long the hero has held his guard, for DJ Volt's Bass Drop
var bass_at := -1  # the tick the last bass wave went out (for the view and the sound)
var wet := true  # Big Mama's kitchen floor by the sink
var mopped := false  # she's mopped it once (at half health)
var blocks_in_row := 0  # the hero's blocks in a row against her (her hot soup)
var hug := {}  # the bear hug under way: {by (the grabber's entry), at (tick)}
var tumbling := {}  # fighter -> the flight he's rolling down
var compound := false  # Twin Loans at half their health: both rush the hero together
var climbing_back := {}  # fighters tumbled down a flight, on their way back up (a Twin Loans brother: slowly)
var live_until := -1  # Mr. Static's floor, live till this tick
var shocked_beat := {}  # who a live strip has shocked this beat
var hero_was_blocking := false  # his guard was up as this frame began (level 8's hint: a grab goes through it)
var strip_held := {}  # strip index -> the beat a ladder held it quiet (never live under a climbing hero's ladder)
var crane := {}  # the docks' crane (the plan's "crane"): {next, container {x, dir, hit}, crates [{x, z, at}]}
var hint_text := ""  # a wave's small hint, the first time (shown till hint_until)
var hint_until := -1
var hints_shown := {}
var hugs_thrown := false
var untied := false  # level 10: your love untied by the hero, one press at the chair once the Godfather is down
var last_inp := {}  # this tick's presses (the untie reads them)
var midnight_at := -1  # level 10: the tick the finisher landed on the Godfather and the clock began to strike (-1: not yet)
var used_moves := {}  # the hero's moves used this level (a wave's hint about one he already knows is skipped)  # a bear hug has thrown him this level (the first is gentle where the level says)
var from_above := []  # wrenches falling from a balcony at the hero below: [{x, z, at}] (level 4's screen 3)
var from_above_next := -1
var cats_moved := {}  # switch index -> true: its sleeping cat has strolled off (level 6)
var cat_near := 0  # how long the hero has stood beside a sleeping cat
var at_door := 0  # how long he's stood at a locked door (level 6's hint)
var rings := []  # shock rings along the floor from a hard Bruiser's slam: [{x, z, at, hit}]
var hero_rope := {}  # the hero thrown back off the ropes: {dir, t} (the team's level 4, Boromir: a safe moment)
var rope_hit := {}  # the ropes he last slammed into (the view bends them a moment): side, z, tick
var crossing := {}  # Twin Loans walking past each other mid-combo ("Interest"): who, from where, to where
var twins_opened := false  # Twin Loans have opened with their swap (the team's third ruling)
var early := []  # events from before this tick's blows are settled (the twins' swap): joined to events after
var cat_fed := false  # level 1's stray cat, fed (it follows him, and turns up in level 2)
var cat := Vector2(-1.0e9, 0.0)  # where the cat is (x, z): by its bins, or at his heels once fed
var cat_with := 0  # how long he's stood by it
const CAT_FEED_TICKS := 60
var friend = null  # the sparring friend (level 1's first screen), a fighter on his own side
var tutor = null  # his lessons (sim/tutor.gd)
var hero_tune: Dictionary

## The floor he's on, as the game and the tests read it
var world:
	get: return floors[on]["world"]
var enemies: Array:
	get: return floors[on]["enemies"]
var wave: int:
	get: return floors[on]["wave"]
var active_wave: int:
	get: return floors[on]["active_wave"]
var where: String:
	get: return floors[on]["name"]


func _init(level_data: Dictionary, tuning: Dictionary = {}, seed_value := 1) -> void:
	data = level_data
	plan = unfold(level_data)
	hero_tune = tuning if not tuning.is_empty() else Tuning.fresh()
	dice_seed = seed_value
	restart()


## Reads a level's layout (levels/levelN.json).
static func load_data(path: String) -> Dictionary:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


## The short form (one street, stairs at the end, the boss's room upstairs) as the full form.
static func unfold(d: Dictionary) -> Dictionary:
	if d.has("floors"):
		return d
	return {
		"name": d.get("name", ""),
		"floors": [
			{"name": "street", "length": d["length"], "obstacles": d.get("obstacles", []), "items": d.get("items", []),
				"waves": d.get("waves", [])},
			{"name": "upstairs", "length": d.get("upstairs_length", 1920.0), "obstacles": [], "items": [], "waves": []},
		],
		"links": [{"from": 0, "x": d["stairs"], "to": 1, "to_x": 200.0, "auto": true}],
		"switches": [],
		"boss": d.get("boss", {}).merged({"floor": 1, "x": 1200.0}),
	}


## The level from its start: what a save at the level's start restores (D-15).
func restart() -> void:
	tune = hero_tune  # the hero's own table, so the feel lab still reaches him
	floors = []
	for f in plan["floors"]:
		var w = StreetWorld.new()
		for o in f.get("obstacles", []):
			var obj: Dictionary = w.add(o[0], o[1], o[2], o[3], o[4], o[5], o[6], o[7])
			if o.size() > 8:
				obj["name"] = o[8]
			if o.size() > 9:
				obj["holds"] = o[9]  # a crate or a car with something inside: it falls out when it's smashed
			if o.size() > 10:
				obj["base"] = float(o[10])  # a ladder's foot, standing on a stack's top (level 6)
			if o.size() > 8 and f.get("opens", []).any(func(op): return op[1] == o[8]):
				obj["breakable"] = false  # it opens by itself when its wave falls, not before (the teams' pages: levels 4, 7, 8)
		for it in f.get("items", []):  # food, first aid, a weapon lying ready; a 4th number: lying up high (a roof)
			w.drop(it[0], it[1], it[2], it[3] if it.size() > 3 else 0.0)
		floors.append({"name": f["name"], "length": f["length"], "world": w, "waves": f.get("waves", []), "wave": 0,
			"active_wave": -1, "enemies": [], "waiting": []})
	on = 0
	hero = Fighter.new(tune, 200.0, 80.0, world)
	hero.falls_hurt = plan["floors"][0].get("stacks", false)
	if plan.get("start_weapon", "") != "":
		hero.take_weapon(plan["start_weapon"])  # (level 3: he walks in with the wrench from Big Mama)
	fight = Fight.new()
	flipped = {}
	boss_spawned = false
	arrived_x = -1.0e9
	lives = LIVES
	won = false
	lost = false
	tick = 0
	hero_down_for = 0
	events = []
	collected = []
	score = 0  # (a level restarted after the last life: its score starts again)
	score_parts = {}
	blocks_scored = {}
	health_lost = 0.0
	hits_taken = 0
	score_closed = false
	projectiles = Projectiles.new()
	held_guard = 0
	bass_at = -1
	wet = true
	mopped = false
	blocks_in_row = 0
	hug = {}
	tumbling = {}
	compound = false
	visited = {0: true}
	hint_until = -1
	hints_shown = {}
	hugs_thrown = false
	midnight_at = -1
	untied = false
	used_moves = {}
	rope_hit = {}
	hero_rope = {}
	rings = []
	cats_moved = {}
	cat_near = 0
	at_door = 0
	from_above = []
	from_above_next = -1
	crossing = {}
	live_until = -1
	strip_held = {}
	crane = {}
	dice.seed = dice_seed * 7919 + 1
	climbing_back = {}
	early = []
	friend = null
	tutor = null
	cat_with = 0
	var c: Array = plan["floors"][0].get("cat", [])
	cat = Vector2(c[0], c[1]) if c.size() == 2 else Vector2(-1.0e9, 0.0)
	if cat_fed:
		cat = Vector2(hero.x - 90.0, 80.0)  # fed in an earlier level: it comes along
	var spar: Dictionary = plan["floors"][0].get("friend", {})
	if not spar.is_empty():
		var t := Tuning.fresh()
		t["health"] = 999.0
		friend = Fighter.new(t, spar["x"], 80.0, floors[0]["world"])
		friend.team = 2  # his own side: blows land between him and the hero, never the thugs'
		friend.soft = true
		friend.facing = -1
		tutor = Tutor.new(friend, hero)
	_maybe_boss()


## The fighters on this floor now, the hero first (and the sparring friend, on his floor).
func everyone() -> Array:
	var out := [hero] + enemies.filter(func(e): return not e["gone"]).map(func(e): return e["f"])
	if friend != null and on == 0:
		out.append(friend)
	return out


## A small hint the first time (the team's level 3: "perfect-block his throw"): once a level.
func _show_hint(h: String) -> void:
	if tick < hint_until and hint_text != h:
		return  # one hint at a time (the team's level 5): it comes the next time its moment does
	if h != "" and not hints_shown.has(h):
		hints_shown[h] = true
		hint_text = h
		hint_until = tick + HINT_TICKS


## Hints that come at the moment, not with a wave (the team's level 4, word for word): "glow" when a Mauler's gloves
## first light up, "caught" the first time he has the hero, "too_slow" the first time a slow weapon misses a Dancer.
func _moment_hints() -> void:
	var hs: Dictionary = plan.get("hints", {})
	if hs.is_empty():
		return
	if hs.has("glow") and enemies.any(func(e): return not e["gone"] and e["kind"] == "grabber" and e["f"].attack_phase() == "startup"):
		_show_hint(hs["glow"])
	if hs.has("caught") and hero.state == "held":
		_show_hint(hs["caught"])
	if hs.has("shield"):  # a blow of his first bounces off a Doorman's shield (level 5)
		for ev in events:
			if ev.get("attacker") == hero and ev.get("result", "") == "shielded":
				_show_hint(hs["shield"])
	if hs.has("bash") and enemies.any(func(e): return not e["gone"] and e["kind"] == "doorman" and e["f"].attack_phase() == "startup"):
		_show_hint(hs["bash"])  # a Doorman's first bash glint: that's when the low kick works (Boromir, level 5)
	if hs.has("parry"):  # Madame Chrome first parries a combo used twice in a row
		for ev in events:
			if ev.get("attacker") == hero and ev.get("result", "") == "parried" \
					and enemies.any(func(e): return e["f"] == ev.get("target") and e["kind"] == "chrome"):
				_show_hint(hs["parry"])
	if hs.has("cane") and enemies.any(func(e): return not e["gone"] and e["kind"] == "chrome" and e["f"].attack_phase() == "startup"):
		_show_hint(hs["cane"])
	if hs.has("gap") and enemies.any(func(e): return not e["gone"] and not e["f"].defeated() \
			and at_gap(e["f"]) and absf(e["f"].x - hero.x) < 400.0):
		_show_hint(hs["gap"])  # a goon first stands at the balcony's railing gap, the hero near (level 4)
	if hs.has("crackle"):  # level 7: the first time he stands at a strip's edge while it crackles
		var strips: Array = plan["floors"][on].get("live", [])
		for i in strips.size():
			if strip_phase(i) == "crackle" and hero.on_ground() and not _on_strip(hero, strips[i]) \
					and hero.x > strips[i][0] - 120.0 and hero.x < strips[i][1] + 120.0:
				_show_hint(hs["crackle"])
	if hs.has("enforcer_parry"):  # level 7: an Enforcer first parries his punches
		for ev in events:
			if ev.get("attacker") == hero and ev.get("result", "") == "parried" \
					and enemies.any(func(e): return e["f"] == ev.get("target") and e["kind"] == "enforcer"):
				_show_hint(hs["enforcer_parry"])
	if hs.has("rail_gap") and plan["floors"][on].get("tanks_soak", false) and hero.on_ground() \
			and world.objects.any(func(o): return o["kind"] == "tank" and absf((o["x0"] + o["x1"]) * 0.5 - hero.x) < TANK_REACH):
		_show_hint(hs["rail_gap"])  # level 7: the first time he stands by a rail gap over a tank
	if hs.has("static_block") and events.any(func(ev): return ev.get("target") == hero and ev.get("kind", "") == "shock"):
		_show_hint(hs["static_block"])  # level 7's boss: a block first gets him shocked
	if hs.has("slam") and enemies.any(func(e): return not e["gone"] and e["kind"] == "static" and e.has("slam_at")):
		_show_hint(hs["slam"])  # Mr. Static's first floor slam, at its warning
	if hs.has("ring") and not rings.is_empty():
		_show_hint(hs["ring"])  # level 9: the first shock ring from a hard Bruiser's slam
	if hs.has("knife") and projectiles.flying.any(func(p): return p["alive"] and p["team"] != hero.team and p["kind"] == "knife"):
		_show_hint(hs["knife"])  # level 9: the first knife thrown at him
	if hs.has("feint") and events.any(func(ev): return ev.get("result", "") == "feint"):
		_show_hint(hs["feint"])  # level 9: a Dancer's first feint
	if hs.has("fast_grab") and hero.state == "held" and not hug.is_empty() and hug["by"].get("hard", false):
		_show_hint(hs["fast_grab"])  # level 9: the first fast grab
	if hs.has("coat"):  # level 10, round 1: the first blow that bounces off the Godfather's coat
		for ev in events:
			if ev.get("attacker") == hero and ev.get("result", "") == "bounced":
				_show_hint(hs["coat"])
	for g in enemies.filter(func(x): return x["kind"] == "godfather" and not x["f"].defeated()):
		if hs.has("gf_kick") and g.get("round", 1) == 2 and g["f"].attack_phase() == "startup" and g["f"].state in KICKS:
			_show_hint(hs["gf_kick"])  # round 2: his first kick
		if hs.has("gf_read") and g.get("round", 1) == 3 and events.any(func(ev): return ev.get("attacker") == hero \
				and ev.get("target") == g["f"] and ev.get("result", "") == "parried"):
			_show_hint(hs["gf_read"])  # round 3: the first combo he blocks
	if hs.has("grab_block"):  # level 8's gallery: a Mauler's grab goes through the hero's guard
		for ev in events:
			if ev.get("target") == hero and ev.get("result", "") == "grabbed" and hero_was_blocking:
				_show_hint(hs["grab_block"])
	if hs.has("rook_parry"):  # level 8's boss: Velvet Rook first parries K K K
		for ev in events:
			if ev.get("attacker") == hero and ev.get("result", "") == "parried" and ev.get("move", "") == "side_kick" \
					and enemies.any(func(e): return e["f"] == ev.get("target") and e["kind"] == "rook"):
				_show_hint(hs["rook_parry"])
	if hs.has("too_slow"):
		for ev in events:
			if ev.get("attacker") == hero and ev.get("result", "") == "dodged" and hero.weapon != "" \
					and enemies.any(func(e): return e["f"] == ev.get("target") and e["kind"] == "neon_dancer"):
				_show_hint(hs["too_slow"])


## The lesson's hint on screen, while the sparring friend is teaching ("" otherwise).
func hint() -> String:
	if tick < hint_until:
		return hint_text
	if tutor == null or on != 0 or (tutor.lesson == "done" and tutor.lesson_ticks > 150):
		return ""
	return tutor.hint()


## The enemies on this floor still on their feet (or down but not out).
func standing() -> Array:
	return enemies.filter(func(e): return not e["gone"] and not e["f"].defeated()).map(func(e): return e["f"])


## How far the hero may go along this floor right now: a wave being fought locks him near it.
## Where the fighters stop at the room's sides: a boxing ring's ropes stand RING_IN inside its walls (the team's level 4:
## "the ropes are the walls"), anywhere else just inside the edge.
func ropes() -> Vector2:
	var b := bounds()
	var m: float = RING_IN if plan["floors"][on].get("ring", false) else 40.0
	return Vector2(b.x + m, b.y - m)


func bounds() -> Vector2:
	var length: float = floors[on]["length"]
	if active_wave >= 0:
		var at: float = floors[on]["waves"][active_wave]["at"]
		return Vector2(maxf(0.0, at - LOCK_MARGIN), minf(length, at + LOCK_MARGIN))
	return Vector2(0.0, length)


## One tick: the hero on this input, every enemy on its own mind, the blows settled, the waves, switches and floors.
func step(inp: Dictionary) -> void:
	if won or lost or life_offer:
		return
	tick += 1
	last_inp = inp
	hero_was_blocking = hero.state in ["block", "block_hit"]
	var b := bounds()
	tune["street_left"] = b.x
	tune["street_right"] = b.y
	hero.step(inp)
	_release(hero)
	_take_turns()
	_twins()
	if friend != null and on == 0:
		friend.step(tutor.think())
	for e in enemies:
		if not e["gone"] and not e.has("shoved") and not e.has("over_rail") and not e.has("ride") and not e.has("hop"):  # (the Crane Operator flying out of his cab, a goon
			# going over the balcony's railing: _out_of_the_cab and _over_the_rail carry them)
			e["was"] = [e["f"].x, e["f"].y, e["f"].z]  # where he stood, should the stairs be full
			var think: Dictionary = _crossing(e) if not crossing.is_empty() and (crossing["a"] == e or crossing["b"] == e) \
					else (_step_in(e) if e.has("step_in") else e["brain"].think())
			if e.get("arguing", false) and e["brain"].dormant_until_within > 0.0:
				think = _argue(e)
			think = _hard_think(e, think)  # (before the throws below: the hard Snick's knife goes the Mechanic's way)
			if e.get("waits_below", false):  # fallen off a stack: he stays put till the hero is down at his level, near him
				var foot: float = float(e.get("gather_x", -1.0))
				if foot >= 0.0 and absf(e["f"].x - foot) > 25.0 and e["f"].state in ["idle", "walk"]:
					# out from between the stacks onto the open quay, then to the foot of the path down, to wait there (the page)
					think = {"mz": 1.0} if e["f"].z < 100.0 else {"mx": signf(foot - e["f"].x)}
				elif absf(hero.y - e["f"].y) > 30.0 or hero.state == "climb" or absf(hero.x - e["f"].x) > FALLEN_WAKE:
					think = {}
				else:
					e.erase("waits_below")
			# never more than two swinging at once, on every level, a boss's helpers included (the balance ruling)
			var swinging: Array = enemies.filter(func(o): return not o["gone"] and o["f"].attack_phase() != "") \
					+ projectiles.flying.filter(func(p): return p["alive"] and p["team"] != hero.team and p["kind"] == "knife")  # (a thrown knife
					# counts as one of the two swinging: level 9's page)
			var kind: String = e.get("kind", "")
			var same_busy: bool = kind in ONE_AT_A_TIME and enemies.any(func(o): return o != e and not o["gone"] \
					and o.get("kind", "") == kind and (o["f"].attack_phase() != "" or o.get("dashing", false)))
			var held: bool = hero.state == "held" and not hug.is_empty() and hug["by"] != e  # (someone else has him)
			if held:
				for k in ["hurl", "records", "throw", "punch", "kick", "sweep", "grab", "headbutt"]:
					think.erase(k)
				# his combo ends there (Legolas, 11-12: a hard Enforcer's next cut, pressed as the last one recovered,
				# still landed on a held hero, 4 times on level 10): no presses left, none queued, and a blow still
				# winding up or in the air is called off (the team's level 8 note: called off when a grab lands)
				e["brain"].plan.clear()
				e["f"].queue.clear()
				if e["f"].attack_phase() in ["startup", "active"]:
					e["f"]._enter("idle")
			if e["f"].attack_phase() == "" and (swinging.size() >= SWINGING_MAX or same_busy or held):
				for k in ["punch", "kick", "sweep", "grab", "headbutt", "throw"]:
					think.erase(k)  # (and Enforcers, and Dancers, one at a time: the team's second and third rulings; and
					# nobody hits a held hero: the team's house rule, level 4)
			if same_busy and not e.get("dashing", false):
				think.erase("run")  # (a Dancer waits for the other's skate-in before her own)
			e["dashing"] = think.get("run", false) and kind == "neon_dancer"
			if think.get("records", false):
				e["volley"] = RECORDS.duplicate()  # his records go one after another
				e["volley_at"] = tick
			if think.get("hurl", false) and plan["floors"][on].get("one_throw", false) \
					and projectiles.flying.any(func(p): return p["alive"] and p["team"] == e["f"].team and p.get("catchable", false)):
				think.erase("hurl")  # one wrench in the air at a time here (the team's level 4: the balcony, Boromir)
			if think.get("hurl", false) and hero.state in Fighter.AIR_STATES and hero.y > 1.0:
				think.erase("hurl")  # never a wrench at him mid-jump (level 6's gaps, Boromir)
			if think.get("hurl", false) and e["f"].weapon != "":
				# his throw winds up first: the wrench cranked back past his ear (the pose sheet's warning), then it flies
				think.erase("hurl")
				think["throw"] = true
				e["f"].hurling = true
			think = _coach(e, think)
			think = _chrome(e, think)
			think = _static(e, think)
			think = _rook(e, think)
			think = _crane_cab(e, think)
			_volley(e)
			think = _strip_wary(e, think)
			e["f"].step(think)
			var flen: float = floors[on]["length"]  # walked in from beyond the floor's end: never back out where the hero
			# can't follow (the team's call, 11-12: every level; level 5 at 1 of 3 still passes)
			if e["f"].x <= flen - 40.0 and e["f"].tune["street_right"] > flen:
				e["f"].tune["street_right"] = flen
			if e["f"].x >= 40.0 and e["f"].tune["street_left"] < 0.0:
				e["f"].tune["street_left"] = 0.0
			if active_wave >= 0 and e["wave"] == active_wave and e["f"].x < b.x:
				e["f"].x = b.x  # nobody walks back onto a screen the hero has cleared (the team's second ruling)
			_release(e["f"])
	var all := everyone()
	if plan["floors"][on].get("ring", false):  # inside the ropes, everyone
		var r := ropes()
		for f in all:
			if f == hero and hero_rope.is_empty() and (f.x < r.x or f.x > r.y) and f.state in ROPE_BOUNCE_STATES:
				# knocked into the ropes: they throw him back, and he gets the same safe moment as getting up from a
				# knockdown, so Coach can't hit him on the rebound (the team's level 4, Boromir)
				var side := 1.0 if f.x > r.y else -1.0
				hero_rope = {"dir": -side, "t": 0}
				rope_hit = {"side": side, "z": f.z, "at": tick}
				f.safe_until = f.clock + REBOUND_TICKS + int(f.tune["get_up_ticks"])
				early.append({"target": f, "result": "hero_ropes", "kind": "ropes"})
			f.x = clampf(f.x, r.x, r.y)
		if not hero_rope.is_empty():
			hero_rope["t"] += 1
			hero.x = clampf(hero.x + hero_rope["dir"] * REBOUND_SPEED * (1.0 - float(hero_rope["t"]) / REBOUND_TICKS), r.x, r.y)
			if hero_rope["t"] >= REBOUND_TICKS:
				hero_rope = {}
	used_moves[hero.state] = true
	for id in world.step_hits(all):  # something smashed: whatever was inside falls out
		var o: Dictionary = world.objects[id]
		if o.has("holds"):
			world.drop(o["holds"], (o["x0"] + o["x1"]) * 0.5, clampf((o["z0"] + o["z1"]) * 0.5, 0.0, tune["street_depth"]))
	_collect()
	# (he never blocks the street; and the twins crossing slip past each other, two lanes or one: the shop's counter)
	var crossers: Array = [] if crossing.is_empty() else [crossing["a"]["f"], crossing["b"]["f"]]
	Fight.separate(all.filter(func(f): return f != friend and not crossers.has(f)))
	was_dizzy = {}
	for f in all:
		if f.state == "dizzy":
			was_dizzy[f] = true
	if plan.get("keeps_lovelight", false):  # level 10: he can't put the Lovelight down on the roof (the team's answer,
		# 11-13): no knockdown, counter or perfect block knocks it loose, so no other sword is picked up there; the
		# Godfather's coat still takes it after round 1, and a throw still flies (he catches it)
		hero.keeps_weapon = hero.weapon == "lovelight"
		hero.grip = hero.weapon == "lovelight"
	events = fight.step(all, world)
	events.append_array(early)
	early = []
	events.append_array(projectiles.step(all, 0.0, floors[on]["length"]))
	_score_blows()
	_moment_hints()
	if tutor != null and on == 0:
		tutor.saw(events)
	_bass_drop()
	_kitchen()
	_cat()
	_roster_tricks()
	_chrome_after()
	_static_after()
	_rook_after()
	_godfather()
	_live_strips()
	_tank_push()
	_crane()
	_shoved_out()
	_out_of_the_cab()
	_through_the_gap()
	_over_the_rail()
	_vending()
	_ducks()
	_bag()
	_hops()
	_fallen()
	_cat_on_switch()
	_hard_tricks()
	_shutter()
	_from_above()
	_lift_ride()
	_chandelier()
	_stairs()
	_switches()
	_waves()
	_lift()
	_links()
	_downs()


## The nearest ATTACKERS enemies on their feet may attack; the others hang back until one of them goes down.
func _take_turns() -> void:
	var up := enemies.filter(func(e): return not e["gone"] and not e["f"].defeated())
	up.sort_custom(func(a, b): return absf(a["f"].x - hero.x) < absf(b["f"].x - hero.x))
	for i in up.size():
		up[i]["brain"].allowed = i < ATTACKERS


## A thrower's volley, one record every RECORD_GAP ticks, from his hand toward the hero.
func _volley(e: Dictionary) -> void:
	if not e.has("volley") or e["volley"].is_empty() or e["f"].defeated() or e["f"].state in Fighter.HURT_STATES:
		return
	if (tick - e["volley_at"]) % RECORD_GAP != 0:
		return
	var band: Array = e["volley"].pop_front()
	var f = e["f"]
	var dir := 1.0 if hero.x >= f.x else -1.0
	if e.get("kind", "") == "chrome":  # her cards
		projectiles.throw("card", f.x + dir * 40.0, f.z, band[0], band[1], dir * CARD_SPEED, CARD_DAMAGE, f.team)
		return
	projectiles.throw("record", f.x + dir * 40.0, f.z, band[0], band[1], dir * RECORD_SPEED, RECORD_DAMAGE, f.team)


## DJ Volt's Bass Drop: while either speaker stands, a guard held BASS_HOLD ticks brings the wave: it pushes the
## hero back. Smash both speakers and it's gone (the team's boss list: "smash them first").
func _bass_drop() -> void:
	var dj: Array = enemies.filter(func(e): return e.get("kind", "") == "dj_volt" and not e["f"].defeated())
	if dj.is_empty():
		return
	held_guard = held_guard + 1 if hero.blocking() != "" else 0
	var speakers: bool = world.objects.any(func(o): return o["kind"] == "speaker" and not o["broken"])
	if held_guard >= BASS_HOLD and speakers:
		held_guard = 0
		bass_at = tick
		hero._enter("idle")  # the wave tears his guard down
		hero.take_hit({"damage": 1.0, "effect": "push", "low": 0.0, "high": 300.0, "move": "bass"}, dj[0]["f"])
		events.append({"target": hero, "result": "bass", "kind": "bass"})


## A fighter's throw at its release frame: the weapon leaves his hand and flies (catchable, landing where its flight
## ends, or a step past whoever it meets), hurting a little more than a swing.
func _release(f) -> void:
	if f.state != "throw" or f.t != int(Moves.data("throw", f.tune)["startup"]) or f.weapon == "":
		return
	if f.hurling:  # (the Wrench Mechanic's hurl, after its wind-up: his own throw, as before)
		f.hurling = false
		_hurl(f)
		for e in enemies:  # the hard Mechanic has two wrenches: the second, once, straight after
			if e["f"] == f and e.get("hard", false) and e.get("kind", "") == "wrench_mechanic" and not e.get("second_wrench", false):
				e["second_wrench"] = true
				f.take_weapon("wrench")
		return
	var what: String = f.drop_weapon()
	var dir := float(f.facing)
	var p: Dictionary = projectiles.throw(what, f.x + dir * 40.0, f.z, 140.0, 230.0, dir * Weapons.THROW_SPEED,
		Weapons.TABLE[what]["damage"] + 1.0, f.team, "stagger")
	p["catchable"] = true
	p["hits"] = f.last_hits  # (it flies, and lands, worn as it was)
	p["range"] = Weapons.THROW_RANGE.get(what, Weapons.THROW_RANGE_DEFAULT)
	events.append({"target": f, "result": "thrown", "kind": what})


## The Wrench Mechanic hurls his weapon (the team's roster): it flies at the hero; a perfect block catches it (his
## now); landing on someone or flying past, it falls to the street.
func _hurl(f) -> void:
	var what: String = f.drop_weapon()
	var dir := 1.0 if hero.x >= f.x else -1.0
	var p: Dictionary = projectiles.throw(what, f.x + dir * 40.0, f.z, 120.0, 210.0, dir * 11.0, HURL_DAMAGE, f.team)
	p["catchable"] = true
	p["hits"] = f.last_hits


## The roster's tricks that live in the level: a thrown weapon falls a step past where it landed (not under the
## hero's feet, where he'd pick it straight up); an enemy who ducked or parried strikes straight back; the Dancer
## knocked off her feet loses her skates and is on foot after; the lookout's whistle; the
## bear hug's squeeze and throw.
func _roster_tricks() -> void:
	for ev in events:
		var p = ev.get("projectile")
		if p != null and p.get("catchable", false) and ev["result"] in ["hit", "blocked", "evaded", "landed", "parried", "dodged", "shielded"]:
			world.drop(p["kind"], clampf(p["x"] + signf(p["vx"]) * Fight.FLY * (0.0 if ev["result"] == "landed" else 1.0), 0.0, floors[on]["length"]), p["z"])["hits"] = int(p.get("hits", -1))
		if ev.get("result", "") in ["dodged", "parried"]:
			for e in enemies:
				if e["f"] == ev.get("target"):
					e["brain"].wait = 0  # he ducked it (or caught it on his blade): straight back at you
					if e.get("kind", "") == "wrench_mechanic" and ev["result"] == "dodged":
						e["brain"].plan = ["headbutt"]  # the Mechanic pops up out of the duck with a headbutt
						e["brain"].wait = e["brain"].kind["wait_min"]  # one hit, never leading into more (the balance ruling)
		if ev.get("result", "") == "grabbed":
			for e in enemies:
				if e["f"] == ev.get("attacker"):
					hug = {"by": e, "at": tick}
					e["brain"].wait = 9999
	for e in enemies:
		var f = e["f"]
		if e["gone"] or f.defeated():
			continue
		if e.get("kind", "") == "neon_dancer" and f.too_quick:  # on a smooth floor (level 5's slot floor) she's quicker
			if not e.has("skate_walk"):
				e["skate_walk"] = f.tune["walk_speed"]
				e["skate_run"] = f.tune["run_speed"]
			var smooth: bool = plan["floors"][on].get("smooth", []).any(func(r): return f.x >= float(r[0]) and f.x <= float(r[1]))
			var quick: float = float(plan["floors"][on].get("smooth_skate", 1.0)) if smooth else 1.0
			f.tune["walk_speed"] = e["skate_walk"] * quick
			f.tune["run_speed"] = e["skate_run"] * quick
		if e.get("kind", "") == "neon_dancer" and f.state in ["launch", "knockdown", "down"] and f.too_quick:
			f.too_quick = false  # off her skates for good: on foot, slow
			f.tune["walk_speed"] = Tuning.DEFAULTS["walk_speed"] * 0.8
			f.tune["run_speed"] = Tuning.DEFAULTS["run_speed"] * 0.8
		if e.get("kind", "") == "lookout" and active_wave >= 0:  # he runs from the hero, but not off the locked screen:
			var b := bounds()  # cornered, one hit drops him (the team's level 3)
			f.x = clampf(f.x, b.x + 30.0, b.y - 30.0)
		if e.get("kind", "") == "lookout" and f.y > 1.0 and f.state in ["idle", "walk", "run"] and not e.has("hop"):
			for o in world.objects:  # up on a stack (level 6): he runs along it, never off its edge...
				if o["solid"] and absf(float(o["top"]) - f.y) < 1.0 and f.x > o["x0"] - 40.0 and f.x < o["x1"] + 40.0 \
						and f.z < o["z1"] + 6.0:
					f.x = clampf(f.x, o["x0"] + 10.0, o["x1"] - 10.0)
					# ...but cornered at its lip, with the next lamp's stack a hop away, over he goes (lamp to lamp)
					var side: float = 1.0 if f.x >= o["x1"] - 12.0 else (-1.0 if f.x <= o["x0"] + 12.0 else 0.0)
					if side != 0.0 and absf(hero.y - f.y) < 30.0 and absf(hero.x - f.x) < 220.0 and signf(f.x - hero.x) == side:
						for o2 in world.objects:
							var near_edge: float = o2["x0"] if side > 0.0 else o2["x1"]
							if o2 != o and o2["solid"] and absf(float(o2["top"]) - f.y) < 1.0 and f.z < o2["z1"] + 6.0 \
									and (near_edge - f.x) * side > 0.0 and absf(near_edge - f.x) < 160.0:
								e["hop"] = {"t": 0, "x0": f.x, "x1": near_edge + side * 40.0, "y": f.y}
								events.append({"target": f, "result": "hop", "kind": "hop"})
								break
					break
		var paced: bool = e.get("paced", false)  # (level 6's Whistlers: the team's page times them from arrivals)
		if e.get("kind", "") == "lookout" and paced and e.has("called") and not e.has("next_whistle_set"):
			# the next whistle: six seconds after the last he called is in the fight (by the hero, or down: level 6's page)
			if (e["called"] as Array).all(func(c): return c.defeated() or absf(c.x - hero.x) < 300.0):
				e["next_whistle"] = tick + whistle_every()
				e["next_whistle_set"] = true
		if e.get("kind", "") == "lookout" and e.has("quiet_until_down") and enemies.any(func(o): return o["wave"] == e["wave"] \
				and o["kind"] == e["quiet_until_down"] and not o["f"].defeated()):
			continue  # he keeps quiet while that one's still standing (the team, level 6 screen 3: the Bruiser fights alone)
		if e.get("kind", "") == "lookout" and absf(hero.x - f.x) < WHISTLE_RANGE and tick >= e.get("next_whistle", 0) \
				and e.get("whistles", 99) > 0 and not (paced and (hero.state == "climb" or (e.has("called") and not e.has("next_whistle_set")))):
			e["next_whistle"] = tick + whistle_every()
			e.erase("next_whistle_set")
			e["called"] = []
			e["whistles"] = e.get("whistles", 99) - 1  # (a layout can give him only so many: level 3's has two)
			var sides := ["left", "right"] + (["right"] if e.get("hard", false) else [])  # (the hard Whistler calls three)
			if e.has("first_calls") and not e.get("whistled_once", false):
				sides = sides.slice(sides.size() - int(e["first_calls"]))  # his first whistle brings fewer (a layout's choice)
			e["whistled_once"] = true
			if plan.get("hints", {}).has("whistle"):
				_show_hint(plan["hints"]["whistle"])  # level 10: "Him first!" as he first whistles
			for i in sides.size():
				var side: String = sides[i]
				if side == "left" and not e.has("calls_x") and floorf(maxf(hero.x - LOCK_MARGIN + 40.0, 0.0) / SCREEN_W) < floorf(hero.x / SCREEN_W):
					side = "right"  # from behind would be onto a screen he's already cleared: ahead instead (the team's 11-04 rule)
				if standing().size() < MAX_ON_SCREEN:
					if e.has("calls_x"):  # up the ladder where it comes out (the team's level 3: Mechanics climb at you)
						var called := {"kind": e.get("calls", "glow_punk"), "dx": e["calls_x"] - hero.x + (0.0 if side == "left" else 50.0),
							"z": 30.0 if side == "left" else 70.0 + 30.0 * (i - 1), "whistled": true}
						if e.has("calls_y"):
							called["y"] = e["calls_y"]  # (they come up the ladder onto the stack: level 6's gate yard)
							called["z"] = 20.0 + 15.0 * i
						_arrive(called, hero.x, e["wave"])
					else:
						_arrive({"kind": e.get("calls", "glow_punk"), "from": side, "z": 80.0 + 40.0 * maxi(0, i - 1), "whistled": true}, hero.x, e["wave"])
			for c in enemies.slice(enemies.size() - sides.size()):
				if c.get("whistled", false):
					(e["called"] as Array).append(c["f"])
			events.append({"target": f, "result": "whistle", "kind": "whistle"})
	hero.held_by = hug["by"]["f"] if not hug.is_empty() and hero.state == "held" else null
	if not hug.is_empty():
		var g = hug["by"]["f"]
		if hero.state != "held" or g.defeated():
			if hero.state != "held" and not g.defeated():
				g._enter("stagger")  # wriggled free: he's off balance
			hug["by"]["brain"].wait = 40
			hug = {}
		elif tick - hug["at"] >= (HARD_HUG_TICKS if hug["by"].get("hard", false) else HUG_TICKS):
			hero._enter("idle")
			# his very first grab is the lesson, not the punishment (the team's level 4): a plain knockdown's damage
			var gentle: bool = plan.get("gentle_first_grab", false) and not hugs_thrown
			hugs_thrown = true
			hero.take_hit({"damage": GENTLE_THROW if gentle else HURL_DAMAGE, "effect": "knockdown", "low": 0.0, "high": 300.0,
				"move": "bear_hug_throw"}, g)
			events.append({"attacker": g, "target": hero, "result": "hit", "move": "bear_hug_throw", "drop": "", "counter": false, "broke": "", "worn": ""})
			hug["by"]["brain"].wait = 60
			hug = {}


## The stairs: the knocked-down tumble to the foot (skittles on the way), and no more than ON_STAIRS_MAX enemies on the
## slope (one more stepping on is put back where he stood).
func _stairs() -> void:
	for ev in events:
		var d = ev.get("target")
		if d == null or ev.get("result", "") != "hit" or tumbling.has(d) or world == null:
			continue
		var st: Dictionary = world.stairs_under(d.x, d.z, d.y)
		if st.is_empty() or d.y < 1.0 or not StreetWorld.on_slope(st, d.x):
			continue
		if ev.get("move", "") == "push_kick" or d.state in ["knockdown", "launch"]:
			_tumble(d, st)
	for f in tumbling.keys():
		var st: Dictionary = tumbling[f]
		var nx: float = f.x - TUMBLE_SPEED
		for g in everyone():  # whoever he rolls into goes down with him (not the hero: only a knockdown on him rolls him)
			if g != f and g != hero and not tumbling.has(g) and g.hittable() and g.x < f.x and g.x >= nx - 2.0 * Fight.BODY_HALF_WIDTH \
					and world.stairs_under(g.x, g.z, g.y) == st and g.y >= 1.0:
				_tumble(g, st)
		if nx > st["x0"]:
			f.x = nx
			f.y = StreetWorld.step_height(st, nx)
			continue
		f.x = st["x0"] - 30.0
		f.y = 0.0
		if f != hero:  # the hero's tumble is gentler (the team's level 3): no more hurt than a knockdown, his normal get-up
			f.health = maxf(0.0, f.health - TUMBLE_DAMAGE)
		f._enter("ko" if f.health <= 0.0 else "down")
		if f != hero:
			f.t = -TUMBLE_DOWN_EXTRA
		tumbling.erase(f)
		climbing_back[f] = st
	var on_slope := []
	for e in enemies:
		var f = e["f"]
		if e["gone"] or tumbling.has(f) or f.y < 1.0 or world == null:
			continue
		var st: Dictionary = world.stairs_under(f.x, f.z, f.y)
		if not st.is_empty() and StreetWorld.on_slope(st, f.x):
			on_slope.append(e)
	# the Bruiser never sets foot on a flight (the team's roster v3: his slam can't be dodged there): he waits at the
	# foot or on the landing; and no more than ON_STAIRS_MAX of the rest
	var held_back: Array = on_slope.filter(func(e): return KINDS.get(e["kind"], {}).get("no_stairs", false))
	on_slope = on_slope.filter(func(e): return not KINDS.get(e["kind"], {}).get("no_stairs", false))
	for e in held_back + on_slope.slice(ON_STAIRS_MAX):
		var was: Array = e.get("was", [])
		var st_was: Dictionary = {} if was.is_empty() else world.stairs_under(was[0], was[2], was[1])
		if not was.is_empty() and (st_was.is_empty() or was[1] < 1.0 or not StreetWorld.on_slope(st_was, was[0])):
			e["f"].x = was[0]  # the flight's full: he waits where he was, at the foot or on the landing
			e["f"].y = was[1]
			e["f"].z = was[2]


func _tumble(f, st: Dictionary) -> void:
	f.queue.clear()
	f._enter("tumble")
	tumbling[f] = st
	if f == hero and not hug.is_empty():
		hug = {}


## Coach Crusher (the team's roster, level 4's boss): "ball" throws the medicine ball; "tackle" sends him running at
## the hero along his line of the street until he hits him (a knockdown) or, the hero stepped aside, he slams into the
## ropes at the room's edge and stands dazed, open for K K K; dizzied twice, he gives up.
func _coach(e: Dictionary, think: Dictionary) -> Dictionary:
	if e.get("kind", "") != "coach":
		return think
	var f = e["f"]
	if f.defeated():
		return think
	if f.state == "dizzy" and not e.get("was_dizzy", false):
		e["dizzies"] = e.get("dizzies", 0) + 1
		if e["dizzies"] >= 2:  # he's had enough
			f.health = 0.0
			f._enter("ko")
			early.append({"target": f, "result": "gives_up", "kind": "gives_up"})
	e["was_dizzy"] = f.state == "dizzy"
	if e.has("rebound"):  # off the ropes: carried back by them, easing, then he stands dazed (a blow of the hero's ends it)
		var rb: Dictionary = e["rebound"]
		rb["t"] += 1
		if f.state != "stagger" or rb["t"] > REBOUND_TICKS:
			e.erase("rebound")
			if f.state == "stagger":
				f.t = -ROPES_DAZE
				early.append({"target": f, "result": "rebound", "kind": "rebound"})
			return {}
		var r0 := ropes()
		f.x = clampf(f.x + rb["dir"] * REBOUND_SPEED * (1.0 - float(rb["t"]) / REBOUND_TICKS), r0.x, r0.y)
		f.t = 0  # (held in his stagger while the ropes carry him)
		return {}
	if think.get("ball", false) and world.objects.any(func(o): return o["kind"] == "ball_rack") \
			and world.objects.filter(func(o): return o["kind"] == "ball_rack").all(func(o): return o["broken"]):
		return {}  # his rack of medicine balls smashed: nothing to throw (the team's level 4)
	if think.get("ball", false):
		var dir := 1.0 if hero.x >= f.x else -1.0
		projectiles.throw("ball", f.x + dir * 40.0, f.z, 110.0, 190.0, dir * BALL_SPEED, BALL_DAMAGE, f.team)
		return {}
	if think.get("tackle", false):
		e["tackle_next"] = true  # (pressed as his last jab recovers: he goes once he's free)
	if e.get("tackle_next", false) and f.state in Fighter.GROUND_STATES:
		e.erase("tackle_next")
		e["tackle"] = 1.0 if hero.x >= f.x else -1.0
		e["tackle_t"] = 0
		early.append({"target": f, "result": "tackle", "kind": "tackle"})
	elif f.state in Fighter.HURT_STATES:
		e.erase("tackle_next")
	if not e.has("tackle"):
		return think
	f.charging = e.has("tackle")
	if f.state in Fighter.HURT_STATES:
		e.erase("tackle")
		f.charging = false
		return think
	var dir: float = e["tackle"]
	e["tackle_t"] += 1
	if e["tackle_t"] <= TACKLE_WINDUP:
		f.facing = int(dir)
		if not f._blocked(f.x - dir * 2.4, f.z):
			f.x = clampf(f.x - dir * 2.4, ropes().x, ropes().y)  # backing off for the run-up, facing him
		return {}
	if absf(hero.x - f.x) < TACKLE_REACH and absf(hero.z - f.z) <= f.tune["hit_depth"] and hero.hittable() and signf(hero.x - f.x) == dir:
		hero.take_hit({"damage": TACKLE_DAMAGE, "effect": "knockdown", "low": 0.0, "high": 300.0, "move": "tackle"}, f)
		e.erase("tackle")
		f.charging = false
		e["brain"].wait = 60
		early.append({"attacker": f, "target": hero, "result": "hit", "move": "tackle", "drop": "", "counter": false, "broke": "", "worn": ""})
		return {}
	var b := ropes()
	if (dir > 0.0 and f.x >= b.y) or (dir < 0.0 and f.x <= b.x):
		e.erase("tackle")
		f.charging = false
		f._enter("stagger")  # into the ropes: they give, and throw him back (then he's dazed, open)
		e["rebound"] = {"dir": -dir, "t": 0}
		rope_hit = {"side": dir, "z": f.z, "at": tick}
		early.append({"target": f, "result": "ropes", "kind": "ropes"})
		return {}
	return {"run": true, "mx": dir}


## Madame Chrome (the team's roster, level 5's boss): her cards, three in a row, then she's open a moment (no guard,
## no parry), then the low cane sweep and the cane jab; any combo the hero uses twice in a row she parries at its
## finisher (mix it up); three kicks into her cane's wind-up snap it, and then she's done.
func _chrome(e: Dictionary, think: Dictionary) -> Dictionary:
	if e.get("kind", "") != "chrome" and not (e.get("kind", "") == "godfather" and e.get("round", 1) == 3):
		return think
	var f = e["f"]
	if f.defeated():
		return think
	var open: bool = tick < e.get("open_until", 0)
	# the same combo again: its finisher she parries (a different finish after the same opening isn't a repeat: the
	# finisher reads the whole combo; his chain reads empty on it)
	var now: String = _combo_of(hero.state) if hero.chain == "" else ""
	var again: bool = e.get("last_combo", "") != "" and now == e["last_combo"]
	if e.get("kind", "") == "godfather":
		f.parries = [hero.state] if again else []  # (his third round: he blocks the last combo used on him)
		return think
	f.parries = [hero.state] if again and not open else []
	if open:
		e["brain"].block_left = 0
	var lift: Dictionary = plan["floors"][on].get("chrome_lift", {})
	if e.get("kind", "") == "chrome" and not lift.is_empty():
		var up: bool = f.y > 1.0
		var hero_up: bool = hero.y > 1.0 or hero.state == "climb"
		if think.get("cards", false) and not up and not hero_up:  # up in her glass lift, to throw them down at him
			_ride(e, true)
			return {}
		if not up and e.has("down_after"):  # (off the balcony some other way: she just fights on down here)
			e.erase("down_after")
			e["brain"].wait = 0
		if up and not hero_up:  # up there with him below: she stays by her lift (never off the edge)
			if not e.has("cards_down") and not e.has("down_after"):  # her three cards down at him, shadow first
				e["cards_down"] = 3
				e["brain"].plan.clear()
				e["brain"].wait = 9999
			elif e.has("down_after") and tick >= e["down_after"]:  # open a moment after them; a second round up
				e.erase("down_after")  # there (time to follow her up the stair), then down for the sweep and the jab
				e["rounds_up"] = e.get("rounds_up", 0) + 1
				if e["rounds_up"] >= ROUNDS_UP:
					e["rounds_up"] = 0
					_ride(e, false)
			return {}
	if think.get("cards", false):
		e["volley"] = CARDS.duplicate()
		e["volley_at"] = tick
		e["open_until"] = tick + RECORD_GAP * CARDS.size() + CHROME_OPEN
		e["then"] = e["open_until"]  # then the sweep and the jab
		e["brain"].plan.clear()
		e["brain"].wait = 9999
		return {}
	if e.has("then") and tick >= e["then"]:
		e.erase("then")
		e["brain"].plan = ["sweep", "punch"]
		e["brain"].wait = 0
	return think


## Madame Chrome's glass lift (level 5's salon): she rides it up to the balcony or down to the floor, out of reach
## on the way (glass all round).
func _ride(e: Dictionary, going_up: bool) -> void:
	var lift: Dictionary = plan["floors"][on]["chrome_lift"]
	var f = e["f"]
	e["ride"] = {"t": 0, "up": going_up, "x0": f.x, "z0": f.z}
	e["brain"].plan.clear()
	e["brain"].wait = 9999
	f._enter("idle")
	f.safe_until = f.clock + LIFT_TICKS + 2
	early.append({"target": f, "result": "lift_up" if going_up else "lift_down", "kind": "lift"})


## The ride itself, and her cards down at him from the balcony (one at a time, each a shadow first).
func _lift_ride() -> void:
	var lift: Dictionary = plan["floors"][on].get("chrome_lift", {})
	if lift.is_empty():
		return
	for e in enemies:
		if e["gone"] or e.get("kind", "") != "chrome":
			continue
		var f = e["f"]
		if e.has("ride"):
			var r: Dictionary = e["ride"]
			r["t"] += 1
			var p: float = minf(float(r["t"]) / LIFT_TICKS, 1.0)
			var walk: float = minf(p * 4.0, 1.0)  # she steps into the lift first, then it rises (or sinks)
			var rise: float = clampf((p - 0.25) / 0.75, 0.0, 1.0)
			f.x = lerpf(r["x0"], float(lift["x"]), walk)
			if r["up"]:
				f.z = lerpf(r["z0"], float(lift["z_down"]), walk) if rise <= 0.0 else lerpf(float(lift["z_down"]), float(lift["z_up"]), rise)
				f.y = float(lift["top"]) * rise
			else:
				f.z = lerpf(float(lift["z_up"]), float(lift["z_down"]), rise)
				f.y = float(lift["top"]) * (1.0 - rise)
			if r["t"] >= LIFT_TICKS:
				e.erase("ride")
				f.y = float(lift["top"]) if r["up"] else 0.0
				e["brain"].wait = 0 if not r["up"] else 9999
				if not r["up"]:
					e["brain"].plan = ["sweep", "punch"]  # down again: the sweep and the jab
		elif e.get("cards_down", 0) > 0 and from_above.is_empty() and hero.state != "climb" \
				and tick >= e.get("next_card", 0):
			e["cards_down"] -= 1  # one more card down at him: its shadow first
			from_above.append({"x": hero.x + dice.randf_range(-25.0, 25.0), "z": hero.z, "at": tick + CRATE_WARN,
				"kind": "card", "damage": CARD_DAMAGE})
			e["next_card"] = tick + CRATE_WARN + CARD_DROP_GAP
			events.append({"target": f, "result": "card_down", "kind": "card"})
			if e["cards_down"] == 0:
				e.erase("cards_down")
				e["down_after"] = tick + CRATE_WARN + CHROME_OPEN  # (the last one lands, then she's open a moment)
				e["open_until"] = e["down_after"]


## Level 5's chandelier (Merry's optional extra, on the agreed page): a blow at its chain from the balcony drops it on
## whoever stands under it on the floor below; Madame Chrome under it is stunned a moment. Never needed to win.
const CHANDELIER_DIZZY := 90
func _chandelier() -> void:
	for o in world.objects:
		if o["kind"] != "chandelier" or o["broken"] or o.get("hits", 0) == o.get("hits_read", 0):
			continue
		o["hits_read"] = o["hits"]
		o["strength"] = 9999
		if o.get("hit_team", -1) != hero.team or o.get("hit_y", 0.0) < 100.0:
			continue  # (from the floor it's out of reach: only from the balcony)
		o["broken"] = true
		events.append({"target": null, "result": "chandelier_drop", "kind": "chandelier"})
		var cx: float = (o["x0"] + o["x1"]) * 0.5
		for f in everyone():
			if absf(f.x - cx) < 90.0 and f.y < 1.0 and f.z < 140.0 and f.hittable():
				f.take_hit({"damage": 2.0, "effect": "hurt", "low": 0.0, "high": 300.0, "move": "chandelier",
					"from_above": true}, {"x": cx, "y": 400.0})
				if f != hero:
					f.dizzy_left = CHANDELIER_DIZZY  # stunned a moment, open
					f._enter("dizzy")
				events.append({"target": f, "result": "hit", "kind": "chandelier", "move": "chandelier"})


## The presses a combo finisher ends (power_punch: "PPP"; the armed smash and rising swing as the punches they
## stand for), or "" for a move that ends none.
static func _combo_of(move: String) -> String:
	var armed := {"smash": "PPP", "rising_swing": "PKP"}
	if armed.has(move):
		return armed[move]
	for seq in Moves.COMBOS:
		if Moves.COMBOS[seq] == move and seq.length() == Moves.FINISHER_LENGTH:
			return seq
	return ""


## Madame Chrome after the blows: the combo the hero just finished on her (for her parry), and the kicks into her
## cane's wind-up (three snap it).
func _chrome_after() -> void:
	for e in enemies:
		if not e.get("kind", "") in ["chrome", "godfather"] or e["f"].defeated():
			continue
		var f = e["f"]
		for ev in events:
			if ev.get("attacker") != hero or ev.get("target") != f:
				continue
			if Moves.is_finisher(ev.get("move", "")):
				e["last_combo"] = _combo_of(ev["move"])
			if e["kind"] != "chrome":
				continue
			if ev.get("counter", false) and (ev.get("move", "") in KICKS or ev.get("from_kick", false)) and f.weapon == "cane":
				e["cane_kicks"] = e.get("cane_kicks", 0) + 1
				if e["cane_kicks"] >= CANE_KICKS:
					f.weapon_snaps = true
					Fight._disarm(f, world, hero.x)  # it bends and snaps
					f.health = 0.0
					f._enter("ko")
					events.append({"target": f, "result": "cane_snaps", "kind": "cane_snaps"})


## Mr. Static (the team's roster, level 7's boss): "slam" makes the floor live a second; while it is, the hero on his
## feet on the floor is shocked (once a slam): jump it.
func _static(e: Dictionary, think: Dictionary) -> Dictionary:
	if e.get("kind", "") != "static" or e["f"].defeated():
		return think
	var f = e["f"]
	if think.get("slam", false) and not e.has("slam_at") and f.weapon == "baton":  # (no baton, no slam)
		e["slam_at"] = tick + SLAM_WINDUP
		early.append({"target": f, "result": "slam", "kind": "slam"})
	if e.has("slam_at"):
		if f.state in Fighter.HURT_STATES:
			e.erase("slam_at")  # hit out of it
			f.slam_in = -1
			return think
		f.slam_in = e["slam_at"] - tick
		if f.slam_in <= 0:
			e.erase("slam_at")
			f.slam_in = -1
			live_until = tick + LIVE_TICKS
			e["shocked_this"] = false
			early.append({"target": f, "result": "live", "kind": "live"})
		return {}  # (standing, baton raised)
	return think


## Mr. Static after the blows: any block on his baton, plain or perfect, shocks the hero (unless he wears rubber
## gloves; the agreed level 7 page, 11-11); P P K'd by
## the water tank he shorts out, dizzy at once; and the live floor bites whoever's on it.
func _static_after() -> void:
	for e in enemies:
		if e.get("kind", "") != "static" or e["f"].defeated():
			continue
		var f = e["f"]
		for ev in events:
			if ev.get("attacker") == f and ev.get("target") == hero and ev["result"] in ["perfect", "blocked"] and f.weapon == "baton" and not hero.rubber:
				hero.health = maxf(0.0, hero.health - SHOCK_DAMAGE)
				hero._enter("hurt")
				events.append({"target": hero, "result": "shocked", "kind": "shock"})
			if ev.get("attacker") == hero and ev.get("target") == f and ev["result"] == "hit" and ev.get("move", "") == "push_kick":
				for o in world.objects:
					if o["kind"] == "tank" and absf((o["x0"] + o["x1"]) * 0.5 - f.x) < TANK_REACH:
						e["shorts"] = int(e.get("shorts", 0)) + 1  # twice in the tank and he's down (the team's page, 11-11)
						f.health = 0.0 if e["shorts"] >= STATIC_SHORTS else maxf(1.0, f.health - TANK_DAMAGE)
						f.dizzy_left = int(f.tune["dizzy_ticks"])
						f._enter("ko" if f.health <= 0.0 else "dizzy")
						events.append({"target": f, "result": "shorts_out", "kind": "shorts_out", "shorts": e["shorts"]})
						break
		var dry: bool = plan["floors"][on].get("dry", []).any(func(r): return hero.x >= r[0] and hero.x <= r[1])
		if tick < live_until and not e.get("shocked_this", true) and hero.y < 1.0 and hero.on_ground() and hero.hittable() and not dry:
			e["shocked_this"] = true
			hero.take_hit({"damage": SHOCK_DAMAGE, "effect": "push", "low": 0.0, "high": 300.0, "move": "live_floor"}, f)
			events.append({"target": hero, "result": "shocked", "kind": "live_floor"})


## The Godfather of Glow (the team's roster, level 10's boss), three rounds, each its own health: 1, armour (only the
## Lovelight cuts his coat; thrown, he catches it, and a perfect block on his next swing knocks it loose); 2, speed
## (the coat's off: only a blow into his wind-up lands); 3, rage (he blocks the last combo used on him; two combos make
## him dizzy, and the finisher landed while he's dazed saves your love). Lose a life and only the round restarts.
func _godfather() -> void:
	for e in enemies:
		if e.get("kind", "") != "godfather":
			continue
		var f = e["f"]
		if not e.has("round"):
			e["round"] = 1
			e["lives_seen"] = lives
		if lives < e["lives_seen"]:  # the hero lost a life: only this round starts again
			e["lives_seen"] = lives
			f.health = f.max_health
			if e["round"] == 1 and hero.weapon != "lovelight":  # (round 1 can't be won without it: the restart hands it back,
				# out of his hand or off the floor; the team's level 10 page, Pippin's fix)
				if f.weapon == "lovelight":
					f.drop_weapon()
				for it in world.items.filter(func(i): return i["kind"] == "lovelight"):
					world.items.erase(it)
				hero.drop_weapon()
				hero.take_weapon("lovelight")
			events.append({"target": f, "result": "round_again", "kind": "round", "round": e["round"]})
		if e["round"] == 3:
			for ev in events:
				if ev.get("attacker") == hero and ev.get("target") == f and ev["result"] == "hit" and Moves.is_finisher(ev.get("move", "")) \
						and e.get("was_dizzy", false):
					f.health = 0.0  # the dizzy finisher: it's over
					f._enter("ko")
					e["saved"] = true
					midnight_at = tick  # the clock strikes midnight as the finisher lands (the team's level 10 page)
					events.append({"target": f, "result": "saved", "kind": "ending"})
			e["was_dizzy"] = f.state == "dizzy"
		if f.health > 0.0 or e["round"] >= 3:
			continue
		# a round won: up he gets for the next
		e["round"] += 1
		if plan.get("boss", {}).has("later_rounds_health"):  # round 1 only had the extra (level 10: Pippin and Boromir, 11-13)
			f.max_health = float(plan["boss"]["later_rounds_health"])
		f.health = f.max_health
		if e["round"] == 2:  # the coat comes off: whatever the hero holds goes with it, out of reach by the clock face; fists
			# and feet from here, and nothing on the floor to pick up (the team's level 10 page: Pippin's pick, Boromir's word)
			hero.drop_weapon()
			if f.weapon != "":
				f.drop_weapon()
			for it in world.items.filter(func(i): return Weapons.is_weapon(i["kind"])):
				world.items.erase(it)
			events.append({"target": hero, "result": "coat_off", "kind": "round"})
		f._enter("stagger")
		f.armour = false
		f.only_counters = e["round"] == 2
		f.min_health = 1.0 if e["round"] == 3 else 0.0  # worn down in the rage round he won't fall
		f.reads_combos = e["round"] == 3
		f.stays_up = e["round"] == 3
		if e["round"] == 2:
			f.tune["walk_speed"] = f.tune["walk_speed"] * 1.5  # the coat's off: fast
			f.tune["run_speed"] = f.tune["run_speed"] * 1.5
		else:
			f.tune["walk_speed"] = f.tune["walk_speed"] / 1.5
			f.tune["run_speed"] = f.tune["run_speed"] / 1.5
		e["brain"].kind = Brain.TYPES["GODFATHER_%d" % e["round"]]
		events.append({"target": f, "result": "round", "kind": "round", "round": e["round"]})


## Level 10's clock face (the team's page: lit red on the boss's back wall, its hands near midnight; it strikes
## midnight as the finisher lands, scenery only). How many of the twelve strokes have rung, `since` ticks after the
## finisher (the level stops stepping once it's won, so the screen counts the ticks on): 0 before it lands.
const STROKE_TICKS := 16
const UNTIE_REACH := 90.0  # how close to the chair one press unties your love (level 10)  # twelve strokes in about three seconds, inside the "cleared" pause (main.gd END_TICKS 240)


func midnight_strokes(since: int) -> int:
	if midnight_at < 0 or since < 0:
		return 0
	return mini(12, 1 + since / STROKE_TICKS)


## Velvet Rook (the team's roster, level 8's boss; the team's level 8 page, 11-11): "Checkmate" when he's lost a third
## of his health, and again at two thirds: one Enforcer per door whose switch panel still stands (smash a panel and that
## door jams; both smashed before the first call, nobody comes), one at a time, the second waiting in his doorway till
## the first is down; while an Enforcer is in, Rook steps back behind his desk and watches. (An explicit "checkmate"
## from a test calls at once, not more often than CHECKMATE_EVERY.)
func _rook(e: Dictionary, think: Dictionary) -> Dictionary:
	if e.get("kind", "") != "rook" or e["f"].defeated():
		return think
	var f = e["f"]
	var done: int = e.get("checkmates", 0)
	var due: bool = done < 2 and f.health <= f.max_health * (1.0 - float(done + 1) / 3.0)
	if due or (think.get("checkmate", false) and tick >= e.get("next_checkmate", 0)):
		e["checkmates"] = done + 1
		e["next_checkmate"] = tick + CHECKMATE_EVERY
		var doors: Array = world.objects.filter(func(o): return o["kind"] == "door_switch" and not o["broken"])
		var called := 0
		var before: int = enemies.filter(func(x): return x["kind"] == "enforcer" and x["f"].defeated()).size()
		for o in doors.slice(0, 2):
			if standing().size() < MAX_ON_SCREEN:
				_arrive({"kind": "enforcer", "from": "door", "dx": (o["x0"] + o["x1"]) * 0.5 - hero.x}, hero.x, e["wave"])
				if called > 0:  # the second waits in his doorway till the first is down
					enemies[-1]["waits_till_down"] = before + called
					enemies[-1]["brain"].dormant_until_within = 1.0
				called += 1
		early.append({"target": f, "result": "checkmate", "kind": "checkmate", "called": called})
		if plan.get("hints", {}).has("checkmate"):
			_show_hint(plan["hints"]["checkmate"])  # (the first time: "Smash the panel, jam the door!")
		return {}
	if enemies.any(func(x): return x["kind"] == "enforcer" and not x["gone"] and not x["f"].defeated() \
			and not x.has("waits_till_down")):
		var desk: float = float(plan.get("boss", {}).get("x", f.x))  # one of his men in: back behind his desk, watching
		return {"mx": signf(desk - f.x)} if absf(desk - f.x) > 20.0 else {}
	think.erase("checkmate")
	return think


## Velvet Rook after the blows: a perfect block on his last cut (the third, the overhead) counts; the third breaks his
## sword, and he's only fists from then, slow and old.
func _rook_after() -> void:
	for e in enemies:
		if e.get("kind", "") != "rook" or e["f"].defeated():
			continue
		var f = e["f"]
		for ev in events:
			if ev.get("attacker") == f and ev.get("target") == hero and ev["result"] == "perfect" and ev.get("move", "") == "smash" \
					and f.weapon == "sword":
				e["sword_blocks"] = e.get("sword_blocks", 0) + 1
				if e["sword_blocks"] >= ROOK_BREAKS:
					f.weapon_snaps = true
					Fight._disarm(f, world, hero.x)
					f.tune["walk_speed"] = f.tune["walk_speed"] * 0.7
					e["brain"].kind = Brain.ROOK_OLD
					events.append({"target": f, "result": "sword_breaks", "kind": "sword_breaks"})


## The docks' crane (the team's roster, level 6's boss): while it runs and the hero is on one of its floors, every
## CRANE_EVERY a container swings along the floor, low (jump it, or be on another floor), then two crates drop near the
## hero (their shadows show first). A crane switch, once thrown, stays thrown: the container stops swinging along its
## floor for good (the team's roster v7); with every switch thrown the cab opens.
func _crane() -> void:
	var c: Dictionary = plan.get("crane", {})
	if c.is_empty():
		return
	if crane.is_empty():
		crane = {"next": tick + CRANE_EVERY, "container": {}, "crates": []}
	var on_its_floor: bool = c.get("floors", []).any(func(n): return int(n) == on)  # (numbers from a layout read as decimals)
	var running: bool = on_its_floor and not crane_stopped_here() and not plan_boss_down()
	var b := bounds()
	var box: Dictionary = crane["container"]
	if box.is_empty() and running and tick >= crane["next"] - CRANE_WARN and not crane.get("warned", false):
		crane["warned"] = true
		crane["from"] = -1.0 if hero.x > (b.x + b.y) * 0.5 else 1.0  # from the far side of him
		events.append({"target": hero, "result": "crane_warn", "kind": "crane"})
		if plan.get("hints", {}).has("crane"):
			_show_hint(plan["hints"]["crane"])  # (the first time: "Jump it, or climb!")
	if box.is_empty() and running and tick >= crane["next"]:
		var dir: float = -crane.get("from", 1.0)
		crane["container"] = {"x": b.x - CONTAINER_WIDTH if dir > 0.0 else b.y + CONTAINER_WIDTH, "dir": dir, "hit": false}
		box = crane["container"]
		crane["warned"] = false
	if not box.is_empty():
		var was_ahead: bool = (hero.x - box["x"]) * box["dir"] > 0.0
		box["x"] += box["dir"] * CONTAINER_SPEED
		if was_ahead and (hero.x - box["x"]) * box["dir"] <= 0.0 and not box["hit"]:
			events.append({"target": hero, "result": "container_under", "kind": "container"})  # it went under him
		var half := CONTAINER_WIDTH * 0.5 + Fight.BODY_HALF_WIDTH
		if not box["hit"] and absf(box["x"] - hero.x) < half and hero.y < CONTAINER_TOP and hero.hittable():
			box["hit"] = true
			hero.take_hit({"damage": CONTAINER_DAMAGE, "effect": "knockdown", "low": 0.0, "high": 300.0, "move": "container"}, {"x": box["x"] - box["dir"] * 10.0, "y": 0.0})
			events.append({"target": hero, "result": "hit", "kind": "container", "move": "container"})
		if (box["dir"] > 0.0 and box["x"] > b.y + CONTAINER_WIDTH) or (box["dir"] < 0.0 and box["x"] < b.x - CONTAINER_WIDTH):
			crane["container"] = {}
			crane["next"] = tick + CRANE_EVERY
			for k in 2:  # then the crates, near him
				crane["crates"].append({"x": clampf(hero.x + (k * 2 - 1) * dice.randf_range(20.0, 120.0), b.x + 40.0, b.y - 40.0),
					"z": hero.z, "at": tick + CRATE_WARN + k * 25})
	for cr in crane["crates"].duplicate():
		if tick >= cr["at"]:
			crane["crates"].erase(cr)
			if absf(cr["x"] - hero.x) < 55.0 and absf(cr["z"] - hero.z) < 40.0 and hero.y < 60.0 and hero.hittable():
				hero.take_hit({"damage": CRATE_DAMAGE, "effect": "knockdown", "low": 0.0, "high": 300.0, "move": "crate"}, {"x": cr["x"], "y": 0.0})
				events.append({"target": hero, "result": "hit", "kind": "crate", "move": "crate"})
			else:
				events.append({"target": hero, "result": "crate_smash", "kind": "crate"})
	hero.no_swing = plan["floors"][on].get("cab", false)


## Whether this floor's crane switch is thrown (then the container never swings along it again).
func crane_stopped_here() -> bool:
	var switches: Array = plan.get("switches", [])
	return range(switches.size()).any(func(i): return switches[i].get("crane", false) and int(switches[i]["floor"]) == on \
			and flipped.has(i))


func plan_boss_down() -> bool:
	return boss_spawned and enemies.filter(func(e): return e["boss"]).all(func(e): return e["f"].defeated())


## A glass lift (the team's levels page, level 5: "a fight in a moving glass lift", about six seconds): a floor
## ({"lift": {"to", "to_x", "ticks"}}) that rides while its fight goes on; once it has ridden its time and its fight
## is beaten, the doors open on the floor it was going to.
func _lift() -> void:
	var lift: Dictionary = plan["floors"][on].get("lift", {})
	if lift.is_empty():
		return
	var fl: Dictionary = floors[on]
	fl["ride"] = fl.get("ride", 0) + 1
	if fl["ride"] >= int(lift.get("ticks", 360)) and active_wave < 0 and cleared(on) and hero.on_ground():
		events.append({"target": hero, "result": "lift_arrives", "kind": "lift"})
		_go_to(int(lift["to"]), float(lift["to_x"]))


## How far the lift has ridden, 0 to 1 (0 when he's not in one): for the view's passing walls.
func lift_ride() -> float:
	var lift: Dictionary = plan["floors"][on].get("lift", {})
	if lift.is_empty():
		return 0.0
	return clampf(float(floors[on].get("ride", 0)) / float(lift.get("ticks", 360)), 0.0, 1.0)


## The Crane Operator push-kicked: shoved out of his cab onto a container, and that's it.
func _shoved_out() -> void:
	for ev in events:
		var d = ev.get("target")
		if ev.get("attacker") == hero and ev.get("result", "") == "hit" and ev.get("move", "") == "push_kick":
			for e in enemies:
				if e["f"] == d and e.get("kind", "") == "crane_operator" and not d.defeated() and not e.has("shoved"):
					d._enter("launch")  # out through the cab's open side, and down onto the container below
					e["shoved"] = {"dir": 1.0 if d.x >= hero.x else -1.0, "t": 0, "x0": d.x}
					events.append({"target": d, "result": "shoved_out", "kind": "shoved_out"})


## Level 8's big vase (the team's page: smash it, nothing inside but a laugh): a rubber duck that squeaks off along
## the floor, away from the hero, and is gone at the floor's end. Scenery: nobody picks it up.
const DUCK_SPEED := 7.0


func whistle_every() -> int:
	return int(round(float(plan.get("whistle_every_s", WHISTLE_EVERY / 60.0)) * 60.0))


func _ducks() -> void:
	for it in world.items.duplicate():
		if it["kind"] != "rubber_duck":
			continue
		if not it.has("vx"):
			it["vx"] = DUCK_SPEED * (1.0 if it["x"] >= hero.x else -1.0)
			events.append({"target": null, "result": "squeak", "kind": "rubber_duck"})
		it["x"] += it["vx"]
		if it["x"] < -60.0 or it["x"] > floors[on]["length"] + 60.0:
			world.items.erase(it)


## Level 5's vending machine (Pippin's joke, the team's page): the hero's first kick gives a snack, the second an
## apology note, the third tips it over, and it flattens whoever stands in front of it, a Doorman too (a knockdown
## from above, shield or no shield).
func _vending() -> void:
	for o in world.objects:
		if o["kind"] != "vending" or o["broken"] or o.get("hits", 0) == o.get("hits_read", 0):
			continue
		o["hits_read"] = o["hits"]
		if o.get("name", "") == "snack machine":  # level 7's: punch it (any blow of his) and out drops a chocolate bar, once
			if o.get("hit_team", -1) == hero.team and not o.get("emptied", false):
				o["emptied"] = true
				world.drop("chocolates", (o["x0"] + o["x1"]) * 0.5, clampf(o["z1"] + 30.0, 0.0, tune["street_depth"]))
			continue
		if o.get("hit_team", -1) != hero.team or not (o.get("hit_move", "") in KICKS or o.get("hit_kick", false)):
			continue
		o["kicks"] = o.get("kicks", 0) + 1
		var x: float = (o["x0"] + o["x1"]) * 0.5
		var front: float = clampf(o["z1"] + 30.0, 0.0, tune["street_depth"])
		match o["kicks"]:
			1:
				world.drop("snack", x, front)
			2:
				world.drop("note", x, front)
			_:
				o["broken"] = true  # over it goes, onto whoever's in front
				events.append({"target": null, "result": "vending_tipped", "kind": "vending"})
				for f in everyone():
					if f.x > o["x0"] - VENDING_REACH and f.x < o["x1"] + VENDING_REACH and f.z > o["z1"] and f.z < o["z1"] + VENDING_FALL \
							and f.hittable():
						f.take_hit({"damage": VENDING_DAMAGE, "effect": "knockdown", "low": 0.0, "high": 300.0, "move": "vending",
							"from_above": true}, {"x": x, "y": 0.0})
						events.append({"target": f, "result": "hit", "kind": "vending", "move": "vending"})


## Level 4's balcony Mechanics throwing down at the ring hall (the team's agreed page, screen 3): while the hero is on
## the floor below, inside the floor's "from_above" stretch, a wrench falls at him every so often, its shadow first
## (step out of it), one in the air at a time (one thrower at a time, Boromir); the moment he grabs the ladder they stop.
func _from_above() -> void:
	var fa: Dictionary = plan["floors"][on].get("from_above", {})
	if hero.state == "climb":
		from_above = []  # (they stop the moment he grabs the ladder: nobody throws at a climbing man)
		from_above_next = -1
		return
	for d in from_above.duplicate():
		if tick < d["at"]:
			continue
		from_above.erase(d)
		var what: String = d.get("kind", "wrench")
		if absf(d["x"] - hero.x) < 45.0 and absf(d["z"] - hero.z) < 35.0 and hero.y < 60.0 and hero.hittable():
			hero.take_hit({"damage": d.get("damage", HURL_DAMAGE), "effect": "hurt", "low": 0.0, "high": 300.0,
				"move": what + "_from_above"}, {"x": d["x"], "y": 300.0})
			events.append({"target": hero, "result": "hit", "kind": what + "_from_above", "move": what + "_from_above"})
		else:
			events.append({"target": hero, "result": what + "_clang", "kind": what + "_from_above"})
	if fa.is_empty():
		return
	var inside: bool = hero.x >= float(fa["x0"]) and hero.x <= float(fa["x1"])
	if not inside:
		from_above_next = -1
		return
	if from_above_next < 0:
		from_above_next = tick + int(float(fa.get("every", 120)) * 0.5)  # (a moment after he walks in under them)
	if from_above.is_empty() and tick >= from_above_next:
		from_above.append({"x": hero.x + dice.randf_range(-30.0, 30.0), "z": hero.z, "at": tick + CRATE_WARN})
		from_above_next = tick + int(fa.get("every", 120))


## For the bot (a person would follow her): Madame Chrome up on her balcony, the hero below: to the spiral stair's foot
## and up; she's back on the floor, he's up: to its top and down. {x, z, mz}, or {} when it's nothing to do with ladders.
func climb_cue() -> Dictionary:
	if hero.state == "climb":
		return {}
	# whoever he'd fight next: the nearest goon on his feet (Madame Chrome riding her lift: wait for her)
	var foe = null
	for e in enemies:
		if e["gone"] or e["f"].defeated() or e.has("ride") or e.get("waits_below", false):
			continue
		if e.get("kind", "") == "lookout" and e["f"].y - hero.y >= 60.0 and not enemies.any(func(o): return not o["gone"] \
				and not o["f"].defeated() and not o.get("waits_below", false) and absf(o["f"].y - hero.y) < 60.0 \
				and absf(o["f"].x - hero.x) < 250.0):
			foe = e["f"]  # a Whistler up above, nobody on his own level close: him first (level 6's screen 3)
			break
		if absf(e["f"].y - hero.y) < 60.0 and e["f"].flight().is_empty() == hero.flight().is_empty():
			return {}  # someone to fight on his own level: that first (no climbing away from a fight)
		if foe == null or absf(e["f"].x - hero.x) < absf(foe.x - hero.x):
			foe = e["f"]
	var want: float = -1.0  # the height to get to: the foe's, or (nobody to fight) a switch's up on a stack
	if foe != null and absf(foe.y - hero.y) >= 60.0 and foe.flight().is_empty() and hero.flight().is_empty():
		want = foe.y
	elif foe == null and absf(goal_y - hero.y) >= 60.0 and hero.flight().is_empty():
		want = goal_y
	if want < 0.0:
		return {}  # (on his level, or on a flight of stairs: no ladders)
	var up: bool = want > hero.y
	var best := {}
	for o in world.objects:  # the nearest ladder that goes the right way from where he stands
		if o["kind"] != "ladder":
			continue
		var from_y: float = float(o.get("base", 0.0)) if up else float(o["top"])
		var to_y: float = float(o["top"]) if up else float(o.get("base", 0.0))
		if absf(from_y - hero.y) > 2.0 or (up and to_y > want + 30.0) or (not up and to_y < want - 30.0):
			continue  # (from where he stands, and not past where the foe is)
		var cx: float = (o["x0"] + o["x1"]) * 0.5
		if best.is_empty() or absf(cx - hero.x) < absf(best["x"] - hero.x):
			best = {"x": cx, "z": o["z1"] + 10.0 if up else maxf(0.0, o["z0"] - 25.0), "mz": -1.0 if up else 1.0}
	if not best.is_empty():  # in line first, unless he stands at a ladder's top (a step in depth there takes him down it)
		best["z_first"] = not world.objects.any(func(o): return o["kind"] == "ladder" \
				and (absf(float(o["top"]) - hero.y) < 2.0 or absf(float(o.get("base", 0.0)) - hero.y) < 2.0) \
				and absf((o["x0"] + o["x1"]) * 0.5 - hero.x) < 50.0)  # (at either end of another ladder: off it sideways first)
	return best


## For the bot (a person sees it): a wrench's shadow on him, about to land: which way to step along the street to get
## out of it (0.0 when nothing's coming).
func shadow_cue() -> float:
	for d in from_above:
		if absf(d["x"] - hero.x) < 70.0 and absf(d["z"] - hero.z) < 35.0:
			var b := bounds()
			var away := 1.0 if hero.x >= d["x"] else -1.0
			if (away > 0.0 and hero.x > b.y - 100.0) or (away < 0.0 and hero.x < b.x + 100.0):
				away = -away  # (against the screen's edge: the other way)
			return away
	return 0.0


## The hard versions' choices: Snick out of reach too long throws her knife; the Dancer feints her first skate-in.
func _hard_think(e: Dictionary, think: Dictionary) -> Dictionary:
	if not e.get("hard", false):
		return think
	var f = e["f"]
	match e.get("kind", ""):
		"snick":
			var far: bool = absf(hero.x - f.x) > 350.0 or hero.y > 40.0
			var never: bool = hero.state == "climb" or not hero.flight().is_empty() or e["brain"].dormant_until_within > 0.0 \
					or e.has("waits_till_down")  # (never at a hero on a ladder or stairs; never a Snick waiting her turn: level 9's page)
			e["far_for"] = e.get("far_for", 0) + 1 if far and not never else 0
			if e["far_for"] >= HARD_FAR and f.weapon == "knife" and f.attack_phase() == "" and f.state in ["idle", "walk", "run"]:
				e["far_for"] = 0
				think["hurl"] = true  # she can't reach him: the knife flies (catch it with a perfect block)
		"neon_dancer":
			if tick < e.get("feint_until", -1):
				return {"mx": -signf(hero.x - f.x)}  # the feint: pulled up short, backing off
			var running: bool = think.get("run", false)
			if running and not e.get("feinted", false) and f.too_quick:
				e["feinted"] = true
				e["feint_until"] = tick + HARD_FEINT
				early.append({"target": f, "result": "feint", "kind": "feint"})
				return {"run": true, "mx": signf(hero.x - f.x)}
			if not running and e.get("was_running", false) and tick >= e.get("feint_until", -1) + 2:
				e["feinted"] = false  # (her real skate-in done: the next one starts with a feint again)
			e["was_running"] = running
	return think


## The hard versions' tricks that live in the level: the finisher twice (Glow Punk, Enforcer); the Doorman's shield
## bouncing the hero back when a blow of his bounces off it.
## Level 6's big white cat asleep on the first switch (the team's page): stand beside it a moment (no button) and it
## stretches and strolls off; stand at the locked door a while instead and the hint comes.
const CAT_WAKE := 60
const DOOR_HINT_TICKS := 480
func _cat_on_switch() -> void:
	var switches: Array = plan.get("switches", [])
	for i in switches.size():
		var s: Dictionary = switches[i]
		if not s.get("cat", false) or cats_moved.has(i) or int(s["floor"]) != on:
			continue
		var beside: bool = absf(hero.x - float(s["x"])) < 90.0 and absf(hero.y - float(s.get("y", 0.0))) < 30.0
		cat_near = cat_near + 1 if beside else 0
		if cat_near >= CAT_WAKE:
			cats_moved[i] = true
			events.append({"target": hero, "result": "cat_strolls", "kind": "cat"})
		var door: Array = world.objects.filter(func(o): return o.get("name", "") == s["opens"] and not o["broken"])
		var hs: Dictionary = plan.get("hints", {})
		if not door.is_empty() and hs.has("locked"):
			var at_it: bool = absf(hero.x - float(door[0]["x0"])) < 220.0 and hero.y < 1.0
			at_door = at_door + 1 if at_it else 0
			if at_door >= DOOR_HINT_TICKS:
				_show_hint(hs["locked"])


## Level 6's last wink (the team's page): the big white cat from the first switch sits on the crane cab's roof once the
## Crane Operator is out for good. Nothing to do; it's just there.
func cab_cat() -> bool:
	if not plan["floors"][on].get("roof_cat", false):
		return false
	return enemies.any(func(e): return e["kind"] == "crane_operator" and e["f"].defeated())


## The Whistler's hop from one lamp's stack to the next (level 6): a short arc over the gap.
const HOP_TICKS := 22
func _hops() -> void:
	for e in enemies:
		if not e.has("hop") or e["gone"]:
			continue
		var h: Dictionary = e["hop"]
		var f = e["f"]
		h["t"] += 1
		var p: float = minf(float(h["t"]) / HOP_TICKS, 1.0)
		f.x = lerpf(h["x0"], h["x1"], p)
		f.y = h["y"] + 70.0 * sin(PI * p)
		f.air_from = h["y"]
		if h["t"] >= HOP_TICKS:
			f.y = h["y"]
			e.erase("hop")


## A goon knocked off a container stack (level 6, the team's page): he lands hurt (about half his health) and waits
## where he fell, not moving off his spot, till the hero comes down onto the quay near him.
const FALLEN_HEALTH := 0.5
const FALLEN_WAKE := 500.0
func _fallen() -> void:
	for e in enemies:
		var f = e["f"]
		if e["gone"] or f.fell <= 0.0 or f == hero:
			continue
		f.fell = 0.0
		f.health = minf(f.health, f.max_health * FALLEN_HEALTH)
		e["waits_below"] = true
		var foot = plan["floors"][on].get("path_foot", null)  # (where the fallen gather: the foot of the path down)
		if foot != null and f.y < 1.0:
			e["gather_x"] = float(foot)
		events.append({"target": f, "result": "fell", "kind": "fell"})
	if hero.fell > 0.0:
		hero.fell = 0.0
		events.append({"target": hero, "result": "hero_fell", "kind": "fell"})


func _hard_tricks() -> void:
	for r in rings.duplicate():  # the shock rings spread; one catches the hero on the floor as it passes him (jump it)
		var rad: float = (tick - r["at"]) * RING_SPEED
		if rad > RING_MAX:
			rings.erase(r)
			continue
		var d: float = Vector2(hero.x - r["x"], (hero.z - r["z"]) * 2.0).length()
		if not r["hit"] and absf(d - rad) < RING_SPEED + 6.0 and hero.y < 15.0 and hero.hittable():
			r["hit"] = true
			hero.take_hit({"damage": RING_DAMAGE, "effect": "stagger", "low": 0.0, "high": 60.0, "move": "shock_ring"},
				{"x": r["x"], "y": 0.0})
			events.append({"target": hero, "result": "hit", "kind": "shock_ring", "move": "shock_ring"})
	for e in enemies:
		if e["gone"] or not e.get("hard", false):
			continue
		var f = e["f"]
		var fin: String = HARD_TWICE.get(e.get("kind", ""), "")
		if fin != "":
			var was: String = e.get("last_state", "")
			if was == fin and f.state != fin:
				if not e.get("twice_done", false) and f.state in ["idle", "walk"] and not f.defeated():
					e["twice_done"] = true
					f._enter(fin)  # again, straight away
					f.attack_serial += 1
				else:
					e["twice_done"] = false
			e["last_state"] = f.state
		if e.get("kind", "") == "bruiser" and f.state in ["power_punch", "smash"] and f.attack_phase() == "active" \
				and e.get("ring_serial", -1) != f.attack_serial:  # his slam lands: a shock ring along the floor
			e["ring_serial"] = f.attack_serial
			rings.append({"x": f.x + f.facing * 50.0, "z": f.z, "at": tick, "hit": false})
			events.append({"target": f, "result": "shock_ring", "kind": "shock_ring"})
		if e.get("kind", "") == "doorman":
			for ev in events:
				if ev.get("attacker") == hero and ev.get("target") == f and ev.get("result", "") == "shielded" and hero.hittable():
					hero.take_hit({"damage": 0.0, "effect": "push", "low": 0.0, "high": 300.0, "move": "shield_bounce"}, f)
					events.append({"target": hero, "result": "shield_bounce", "kind": "shield_bounce"})


## Level 4's punching bag: a blow swings it away from the one who hit it, and it knocks down whoever stands behind it.
func _bag() -> void:
	for o in world.objects:
		if o["kind"] != "bag":
			continue
		if o.get("hits", 0) != o.get("hits_read", 0):
			o["hits_read"] = o["hits"]
			o["strength"] = 9999  # (it never breaks)
			if tick >= o.get("swing_at", -BAG_SWING) + BAG_SWING:  # (still swinging from the last one: no new swing)
				var mid: float = (o["x0"] + o["x1"]) * 0.5
				o["swing_at"] = tick
				o["swing_dir"] = 1.0 if mid >= o.get("hit_x", mid - 1.0) else -1.0
				events.append({"target": null, "result": "bag_swing", "kind": "bag"})
		if tick != o.get("swing_at", -9999) + BAG_HIT_AT:
			continue
		var dir: float = o["swing_dir"]  # out at its widest: whoever stands behind it now is hit
		var near_edge: float = o["x1"] if dir > 0.0 else o["x0"]
		for f in everyone():
			var behind: float = (f.x - near_edge) * dir
			if behind > -20.0 and behind < BAG_REACH and f.z > o["z0"] - 40.0 and f.z < o["z1"] + 40.0 and f.y < 60.0 \
					and f.hittable():
				f.take_hit({"damage": BAG_DAMAGE, "effect": "knockdown", "low": 0.0, "high": 300.0, "move": "bag"},
					{"x": (o["x0"] + o["x1"]) * 0.5, "y": 0.0})
				events.append({"target": f, "result": "hit", "kind": "bag", "move": "bag"})


## The Crane Operator flying out of his cab (push-kicked): an arc out through its open side, over the edge, gone.
func _out_of_the_cab() -> void:
	for e in enemies:
		if not e.has("shoved") or e["gone"]:
			continue
		var s: Dictionary = e["shoved"]
		var d = e["f"]
		s["t"] += 1
		var p: float = float(s["t"]) / SHOVE_TICKS
		d.x = s["x0"] + s["dir"] * SHOVE_DISTANCE * p
		d.y = SHOVE_HEIGHT * sin(PI * p) - SHOVE_DROP * p * p * p
		if s["t"] >= SHOVE_TICKS:
			if not e.get("came_back", false):  # the first time he climbs back up into his cab for a second round
				e["came_back"] = true  # (the team's level 6 page: once, like Twin Loans; the second P P K ends it)
				e.erase("shoved")
				e["back_at"] = tick + CAB_CLIMB_BACK
				e["cab_x"] = s["x0"]
				d.x = -5000.0  # (down on the container below, out of sight, climbing)
				d.y = 0.0
				d._enter("idle")
				e["brain"].wait = 9999
				events.append({"target": d, "result": "out_of_cab", "kind": "out_of_cab", "again": true})
				continue
			d.health = 0.0
			d._enter("ko")
			e["gone"] = true  # out of the cab, down on the container below: out of the fight
			events.append({"target": d, "result": "out_of_cab", "kind": "out_of_cab"})
	for e in enemies:  # back up into the cab, same moves
		if e.has("back_at") and tick >= e["back_at"]:
			e.erase("back_at")
			var d = e["f"]
			d.x = e["cab_x"]
			d.z = 80.0
			d.facing = -1 if d.x > hero.x else 1
			e["brain"].wait = 30
			events.append({"target": d, "result": "climbs_back", "kind": "climbs_back"})


## The balcony's railing gap on this floor, [x0, x1] ([] if none).
func railing_gap() -> Array:
	return plan["floors"][on].get("railing_gap", [])


## Whether a fighter stands at the railing gap: inside it along the balcony, at its front edge.
func at_gap(f) -> bool:
	var g: Array = railing_gap()
	return not g.is_empty() and f.x >= float(g[0]) and f.x <= float(g[1]) and f.z >= tune["street_depth"] - GAP_REACH \
			and f.y < 1.0


## A goon at the gap push-kicked or knocked down by the hero: over the railing he goes.
func _through_the_gap() -> void:
	if railing_gap().is_empty():
		return
	for ev in events:
		var d = ev.get("target")
		if ev.get("attacker") != hero or ev.get("result", "") != "hit" or d == null:
			continue
		if not (ev.get("move", "") == "push_kick" or d.state in ["knockdown", "launch", "ko"]):  # (knocked out there: over too)
			continue
		for e in enemies:
			if e["f"] == d and not e["gone"] and not e["boss"] and not e.has("over_rail") and at_gap(d) and not (d.state == "ko" and e["dropped"]):
				e["over_rail"] = {"t": 0, "z0": d.z, "x0": d.x}
				e["dropped"] = true  # (nothing left behind: it all goes over with him)
				if ev.get("drop", "") != "":  # a weapon knocked loose by the same blow goes over too
					for i in range(world.items.size() - 1, -1, -1):
						if world.items[i]["kind"] == ev["drop"]:
							world.items.remove_at(i)
							break
				d._enter("launch")
				events.append({"target": d, "result": "over_the_rail", "kind": "over_the_rail"})


## Over the bar and down to the ring hall below, out of sight: out of the fight, counted as beaten.
func _over_the_rail() -> void:
	for e in enemies:
		if not e.has("over_rail") or e["gone"]:
			continue
		var s: Dictionary = e["over_rail"]
		var d = e["f"]
		s["t"] += 1
		var p: float = float(s["t"]) / GAP_TICKS
		d.x = s["x0"]
		d.z = s["z0"] + GAP_FORWARD * minf(p * 2.0, 1.0)
		d.y = 40.0 * sin(PI * minf(p * 2.0, 1.0)) - GAP_DROP * maxf(p - 0.4, 0.0) * maxf(p - 0.4, 0.0) / 0.36
		if s["t"] >= GAP_TICKS:
			d.health = 0.0
			d._enter("ko")
			e["gone"] = true
			events.append({"target": d, "result": "down_below", "kind": "over_the_rail"})


## When the bot should jump the crane's container: it's coming at him and about to reach him.
func crane_jump_cue() -> bool:
	if gap_jump_cue():
		return true
	return _crane_cue()


## For the bot on a container stack (level 6): at a gap's lip, walking on, it jumps (a person would).
func gap_jump_cue() -> bool:
	if not plan["floors"][on].get("stacks", false) or hero.y < 1.0 or not hero.state in ["idle", "walk", "run"]:
		return false
	var ahead: float = hero.x + hero.facing * 45.0
	return world.floor_at(ahead, hero.z, hero.y) < hero.y - Fighter.HIGH_EDGE and world.floor_at(ahead + hero.facing * 160.0, hero.z, hero.y + 1.0) >= hero.y - 1.0


func _crane_cue() -> bool:
	var box: Dictionary = crane.get("container", {})
	if box.is_empty():
		return false
	var ahead: float = (hero.x - box["x"]) * box["dir"]  # how far it still has to come
	# (a jump needs about 15 frames to get above it: 4 crouching, 11 rising; at 16 px a frame that's 240 px of warning)
	return ahead > 0.0 and ahead < CONTAINER_WIDTH * 0.5 + Fight.BODY_HALF_WIDTH + 240.0


## The Crane Operator in his cab: "horn" blasts the hero back (a push, if he's close); P P K's push kick shoves him
## out of the cab, and that's it.
func _crane_cab(e: Dictionary, think: Dictionary) -> Dictionary:
	if e.get("kind", "") != "crane_operator" or e["f"].defeated():
		return think
	var f = e["f"]
	if think.get("horn", false):
		early.append({"target": f, "result": "horn", "kind": "horn"})
		if absf(hero.x - f.x) < HORN_REACH and hero.hittable():
			hero.take_hit({"damage": 1.0, "effect": "push", "low": 0.0, "high": 300.0, "move": "horn"}, f)
		return {}
	return think


## Live floor strips (the team's level 7 page, 11-11): a floor's "live": [[x0, x1, on, off, (z0, z1)]]. Each beat
## (on + off) starts quiet, crackles STRIP_CRACKLE ticks (the warning: stripes glow, sparks), then is live for "on".
## Whoever stands on it while it's live gets one shock a beat: the hero 2 health and a hop back off it, never a knockdown,
## never his last point; a goon the same hop, then stunned a moment (a Neon Dancer on her skates too: the balance
## ruling, 11-04). It never goes live while the hero is climbing a ladder over it. (z0, z1: a dry path along it.)
func strip_phase(i: int) -> String:
	var strip: Array = plan["floors"][on].get("live", [])[i]
	var beat: int = int(strip[2]) + int(strip[3])
	if strip_held.get(i, -1) == tick / beat:
		return "quiet"
	var p: int = tick % beat
	if p >= beat - int(strip[2]):
		return "live"
	return "crackle" if p >= beat - int(strip[2]) - STRIP_CRACKLE else "quiet"


func _on_strip(f, strip: Array) -> bool:
	var dry: bool = strip.size() > 5 and (f.z < strip[4] or f.z > strip[5])
	return f.x >= strip[0] and f.x <= strip[1] and not dry


func _live_strips() -> void:
	var strips: Array = plan["floors"][on].get("live", [])
	for i in strips.size():
		var strip: Array = strips[i]
		var beat: int = int(strip[2]) + int(strip[3])
		if tick % beat == 0:
			shocked_beat = {}
		if hero.state == "climb" and hero.on_ladder and hero.x >= strip[0] - 40.0 and hero.x <= strip[1] + 40.0:
			strip_held[i] = tick / beat
		if strip_phase(i) != "live":
			continue
		for f in everyone():
			if shocked_beat.has(f) or f.y >= 1.0 or not f.hittable() or not _on_strip(f, strip):
				continue
			shocked_beat[f] = true
			var dmg: float = STRIP_SHOCK if f != hero else minf(STRIP_SHOCK, maxf(0.0, hero.health - 1.0))
			f.health = maxf(0.0, f.health - dmg)
			f.knock_dir = -1 if f.x < (strip[0] + strip[1]) * 0.5 else 1  # hopped back off it, the near way
			if f != hero:
				f.dizzy_left = STRIP_STUN  # stunned once the hop's done: open for a combo
			f._enter("push")
			events.append({"target": f, "result": "shocked", "kind": "live_floor", "damage": dmg})


## Goons don't step onto a strip on purpose while it crackles or is live (knocked or pushed on, they take what comes).
func _strip_wary(e: Dictionary, think: Dictionary) -> Dictionary:
	var strips: Array = plan["floors"][on].get("live", [])
	var f = e["f"]
	for i in strips.size():
		var strip: Array = strips[i]
		if strip_phase(i) == "quiet" or _on_strip(f, strip):
			continue
		var mx: float = think.get("mx", 0.0)
		var dry: bool = strip.size() > 5 and (f.z < strip[4] or f.z > strip[5])
		if not dry and ((mx > 0.0 and f.x < strip[0] and f.x > strip[0] - 60.0) or (mx < 0.0 and f.x > strip[1] and f.x < strip[1] + 60.0)):
			think["mx"] = 0.0
	return think


## Open water tanks below a catwalk (the team's level 7 page, 11-11). The hero never goes in (the rail's a wall for him).
## A push kick or any knockdown by a tank's rail gap sends a goon splash in. On a floor with "tanks_soak" (level 7) he
## isn't out: he climbs back up at the far end of the catwalk (the floor's "soak_x"), soaked, at half health, and waits
## there, staying put until the hero reaches him (level 6's fallen-goon rule); a second splash puts him out. On a floor
## with "tanks_knock_out" the first splash does (level 4's own trick).
const SOAKED_HEALTH := 0.5
## A soaked goon waiting at the far end doesn't hold his wave's lock (else the hero could never reach him).
func _soaked_away(e: Dictionary) -> bool:
	return e.get("soaked", false) and e.get("waits_below", false) and not e["gone"]


func _tank_push() -> void:
	var fl: Dictionary = plan["floors"][on]
	var soak: bool = fl.get("tanks_soak", false)
	if not soak and not fl.get("tanks_knock_out", false):
		return
	for ev in events:
		var d = ev.get("target")
		if ev.get("attacker") != hero or ev.get("result", "") != "hit" or d == null:
			continue
		if ev.get("move", "") != "push_kick" and not d.state in ["knockdown", "launch"]:
			continue
		var who: Array = enemies.filter(func(e): return e["f"] == d and not e["boss"] and not e["gone"])
		if who.is_empty() or not world.objects.any(func(o): return o["kind"] == "tank" \
				and absf((o["x0"] + o["x1"]) * 0.5 - d.x) < TANK_REACH):
			continue
		var e: Dictionary = who[0]
		if soak and not e.get("soaked", false):
			e["soaked"] = true
			d.health = maxf(1.0, minf(d.health, d.max_health * SOAKED_HEALTH))
			d.x = float(fl.get("soak_x", fl["length"] - 150.0))  # out at the far end, dripping
			d.y = 0.0
			d.vy = 0.0
			d._enter("idle")
			e["waits_below"] = true  # (staying put till the hero comes near: level 6's rule)
			e.erase("gather_x")
			events.append({"target": d, "result": "splash", "kind": "tank"})
		else:
			d.health = 0.0
			d._enter("ko")
			events.append({"target": d, "result": "into_the_tank", "kind": "tank"})


## Twin Loans (the team's roster, level 3's boss): while one brother attacks, the other holds his guard up and waits his
## turn; halfway through a combo they swap places ("Interest"), so an answer meant for the one swinging lands on the
## one guarding; at half their health together, both rush the hero at once ("Compound"). Knocked down a flight, a
## brother climbs back slowly.
func _twins() -> void:
	var twins: Array = enemies.filter(func(e): return not e["gone"] and KINDS.get(e["kind"], {}).get("twin", false))
	if twins.is_empty():
		return
	for e in twins:  # slow back up a flight he was knocked down; a pair: the one waiting his turn stays close, guard up
		var f = e["f"]
		e["brain"].close_guard = true
		if not e.has("walk"):
			e["walk"] = f.tune["walk_speed"]
		if climbing_back.has(f):
			var st: Dictionary = climbing_back[f]
			if f.y >= st["top"] - 1.0 or (f.flight().is_empty() and hero.flight().is_empty() and f.state in Fighter.GROUND_STATES):
				climbing_back.erase(f)  # back up top (or the fight's come down to the floor)
		f.tune["walk_speed"] = e["walk"] * (TWIN_CLIMB if climbing_back.has(f) and not f.flight().is_empty() else 1.0) \
				* (2.0 if not twins_opened and not compound and not climbing_back.has(f) and not f.flight().is_empty() else 1.0)  # (down the stairs in a hurry to open with his brother)
	var up: Array = twins.filter(func(e): return not e["f"].defeated())
	if up.size() < 2:
		return
	var hp: float = up.reduce(func(s, e): return s + e["f"].health, 0.0)
	var most: float = up.reduce(func(s, e): return s + e["f"].max_health, 0.0)
	# the opening (the team's third ruling): once both are up on one flight, near each other and he's coming, they open
	# with their swap, the brother nearer him starting a combo from where he stands; nothing rocks him till they've
	# swapped. After that a quick player can cut a combo short as before.
	if not twins_opened and not compound and up[0]["f"].flight() == up[1]["f"].flight() \
			and absf(up[0]["f"].x - up[1]["f"].x) < 500.0 and up.all(func(e): return e["brain"].dormant_until_within <= 0.0) \
			and up.any(func(e): return absf(e["f"].x - hero.x) < TWIN_OPEN_RANGE and e["f"].state in Fighter.GROUND_STATES + ["block"]):
		twins_opened = true
		var att: Dictionary = up[0] if absf(up[0]["f"].x - hero.x) <= absf(up[1]["f"].x - hero.x) else up[1]
		var other: Dictionary = up[1] if att == up[0] else up[0]
		att["brain"].plan = (Brain.TYPES["TWIN"]["combos"][0] as Array).duplicate()
		att["brain"].wait = 0
		att["brain"].block_left = 0
		att["f"].facing = 1 if hero.x >= att["f"].x else -1
		att["f"].unflinching = true
		other["swapped"] = false
		early.append({"target": att["f"], "result": "opening", "kind": "opening"})
	for e in up:
		if e["f"].unflinching and crossing.is_empty() and (e.get("swapped", false) or (e["brain"].plan.is_empty() and e["f"].attack_phase() == "")):
			e["f"].unflinching = false
	if not compound and hp <= most * 0.5:  # (roster v3: at half their health)
		compound = true
		early.append({"target": up[0]["f"], "result": "compound", "kind": "compound"})
	if compound:
		for e in up:
			e["brain"].allowed = true  # both at once
			e["f"].unflinching = false
		return
	if not crossing.is_empty():
		return  # (mid-crossing: _crossing has them)
	for i in 2:
		var me: Dictionary = up[i]
		var other: Dictionary = up[1 - i]
		var busy: bool = other["f"].attack_phase() != "" or not other["brain"].plan.is_empty()
		if busy:
			me["brain"].allowed = false  # his brother's turn
			if me["f"].state in Fighter.GROUND_STATES or me["f"].state == "block":
				me["brain"].block_left = maxi(me["brain"].block_left, 2)  # and his guard up meanwhile
		# Interest: the second press of his combo, and they've swapped places
		var b = other["brain"]
		if b.plan.is_empty() and other["f"].attack_phase() == "":
			other["swapped"] = false  # his combo's over: the next one may swap again
		if b.plan.size() == 1 and not other.get("swapped", false) \
				and (me["f"].state in Fighter.GROUND_STATES + ["block"] or other["f"].unflinching) and me["f"].flight() == other["f"].flight() \
				and absf(me["f"].x - other["f"].x) < 500.0:  # (both on the shop floor, or both on the same stairs)
			other["swapped"] = true  # once a combo
			# they cross: each walks to where the other stood, passing on different lanes, in their own steps (the
			# testers on cd9f7fe: "show them actually crossing", the team's "a second or two"); _crossing walks them
			if other["f"].unflinching:
				me["f"].unflinching = true  # (the opening's crossing: nothing rocks either of them till it's done)
			crossing = {"a": other, "b": me, "t": 0,
				"a_from": Vector2(other["f"].x, other["f"].z), "b_from": Vector2(me["f"].x, me["f"].z),
				"a_to": Vector2(me["f"].x, me["f"].z), "b_to": Vector2(other["f"].x, other["f"].z)}
			early.append({"target": other["f"], "result": "swap", "kind": "swap"})
	if not twins_opened:
		for e in up:
			e["brain"].allowed = false  # till they've opened together: they hang back, guards up, and nothing rocks them
			e["f"].unflinching = true


## Twin Loans crossing ("Interest"): each brother walks to where the other stood, the attacker passing in front and his
## brother behind, in their own steps; arrived, they turn to the hero and the attacker's combo goes on from there.
## A blow that rocks either one cuts it short where they stand (nothing rocks the opener: the team's opening).
func _crossing(e: Dictionary) -> Dictionary:
	var c: Dictionary = crossing
	var mine: String = "a" if c["a"] == e else "b"
	var f = e["f"]
	if mine == "a":
		c["t"] += 1
	if c["a"]["f"].state in Fighter.HURT_STATES or c["b"]["f"].state in Fighter.HURT_STATES or c["a"]["f"].defeated() \
			or c["b"]["f"].defeated() or c["t"] > SWAP_TICKS_MAX:
		_crossed(false)  # (rocked, down, or blocked too long: cut short where they stand)
		return {}
	if f.chain != "":  # the combo's window covers the crossing, for the swap only: the third blow is still the finisher
		# (the power punch from his new side; Pippin's call, 11-12)
		f.chain_until = maxi(f.chain_until, f.clock + int(f.tune["combo_window_ticks"]))
	var from: Vector2 = c[mine + "_from"]
	var to: Vector2 = c[mine + "_to"]
	var total: float = maxf(1.0, absf(to.x - from.x))
	var p: float = clampf(1.0 - absf(to.x - f.x) / total, 0.0, 1.0)
	var lane: float = (SWAP_LANE if mine == "a" else -SWAP_LANE) * sin(PI * p)  # (out to his lane mid-way, back at the end)
	var want_z: float = clampf(lerpf(from.y, to.y, p) + lane, 0.0, tune["street_depth"])
	var inp := {}
	if absf(to.x - f.x) > 6.0:
		inp["mx"] = signf(to.x - f.x)
	if absf(want_z - f.z) > 3.0:
		inp["mz"] = clampf((want_z - f.z) / 12.0, -1.0, 1.0)
	if mine == "b" and inp.is_empty() and absf(c["a_to"].x - c["a"]["f"].x) <= 6.0:
		_crossed(true)  # both there
	return inp


## After the crossing, the brother whose combo it is steps in to reach before its last blow, the window held open
## while he walks: from his new side he could be 369 px off, and the power punch missed (the testers on 86edcef, 11-13:
## "is the finishing punch meant to miss? If it must reach, show it landing". It isn't).
const STEP_IN_REACH := 120.0  # in this close (the power punch reaches 160) before he throws it
const STEP_ROUND := 60.0  # round his brother this far over in the street's depth
const STEP_IN_MAX := 150  # at most two and a half seconds of stepping in


func _step_in(e: Dictionary) -> Dictionary:
	var f = e["f"]
	f.facing = 1 if hero.x >= f.x else -1
	if f.state in Fighter.HURT_STATES or f.defeated() or e["brain"].plan.is_empty():
		e.erase("step_in")  # (rocked or down: the combo's over, as any blow on him cuts it)
		e.erase("step_in_for")
		return {}
	e["step_in_for"] = e.get("step_in_for", 0) + 1
	if e["step_in_for"] > STEP_IN_MAX:  # (he can't get there: the finisher's dropped, never a fight stood still)
		e.erase("step_in")
		e.erase("step_in_for")
		e["brain"].plan.clear()
		f.chain = ""
		return {}
	var gap: float = absf(hero.x - f.x)
	if gap > STEP_IN_REACH or absf(hero.z - f.z) > 20.0:
		if f.chain != "":
			f.chain_until = maxi(f.chain_until, f.clock + int(f.tune["combo_window_ticks"]))
		var want_z: float = hero.z
		var round_him := false
		for o in enemies:  # his brother between him and the hero: round him on the other lane (the swap leaves the
			# one whose combo it is behind his brother)
			var bf = o["f"]
			if o != e and KINDS.get(o["kind"], {}).get("twin", false) and not o["gone"] and not bf.defeated() \
					and (bf.x - f.x) * (hero.x - f.x) > 0.0 and absf(bf.x - f.x) < absf(hero.x - f.x):
				round_him = true
				want_z = bf.z + STEP_ROUND if bf.z + STEP_ROUND <= tune["street_depth"] else bf.z - STEP_ROUND
		var inp := {}
		if gap > STEP_IN_REACH and not (round_him and absf(want_z - f.z) > Fight.BODY_HALF_WIDTH):
			inp["mx"] = signf(hero.x - f.x)  # (onto the other lane first, then past him)
		if absf(want_z - f.z) > 6.0:
			inp["mz"] = clampf((want_z - f.z) / 12.0, -1.0, 1.0)
		if gap > STEP_IN_REACH:
			Brain.around(f, signf(hero.x - f.x), inp)  # (a prop in the way, Twin Loans' counter: round it, as the robot does)
		if inp.get("mz", 0.0) != 0.0 and f.world != null and f.world.blocks(f.x, f.z + signf(inp["mz"]) * 8.0, f.y):
			inp["mx"] = signf(hero.x - f.x)  # (a prop between him and the hero's lane: on along it till it ends)
		return inp
	e.erase("step_in")
	e.erase("step_in_for")
	return e["brain"].think()  # in reach: the finisher


## The crossing over: where they stand, facing the hero; the opener rockable again. (false: cut short)
func _crossed(done: bool) -> void:
	var c: Dictionary = crossing
	crossing = {}
	for k in ["a", "b"]:
		var f = c[k]["f"]
		if not f.defeated():
			f.facing = 1 if hero.x >= f.x else -1
	if done and not c["a"]["f"].defeated() and not c["a"]["brain"].plan.is_empty():
		c["a"]["step_in"] = true  # his finisher's still to come: in to reach first (_step_in)
	c["a"]["f"].unflinching = false  # (the opening's done)
	c["b"]["f"].unflinching = false
	early.append({"target": c["a"]["f"], "result": "swapped" if done else "swap_cut", "kind": "swap"})


## Two of a wave squaring off (the team's level 3: two Snicks arguing over who gets the hero first): each faces the
## other and slashes now and then (they're on one side: the blows don't land), until the hero comes close.
func _argue(e: Dictionary) -> Dictionary:
	var f = e["f"]
	for o in enemies:
		if o != e and o.get("arguing", false) and o["wave"] == e["wave"] and not o["f"].defeated():
			f.facing = 1 if o["f"].x >= f.x else -1
			if f.state in Fighter.GROUND_STATES and (tick + int(f.x)) % 55 == 0:
				return {"punch": true}
			break
	return {}


## The stray cat (level 1, screen 7): stand by it a moment and it's fed; then it trots at his heels.
func _cat() -> void:
	if cat.x < -1.0e8:
		return
	if not cat_fed:
		if absf(hero.x - cat.x) < 70.0 and absf(hero.z - cat.y) < 50.0 and hero.state in ["idle", "stand"]:
			cat_with += 1
			if cat_with >= CAT_FEED_TICKS:
				cat_fed = true
				collected.append("cat")
				events.append({"target": hero, "result": "cat", "kind": "cat"})
		else:
			cat_with = 0
		return
	var want := Vector2(hero.x - hero.facing * 90.0, clampf(hero.z + 20.0, 0.0, tune["street_depth"]))
	cat = cat.lerp(want, 0.06)


## Big Mama Noodle's kitchen: the soup, the wet patch, the mop, the tap (the floor's "kitchen": {wet: [x0, x1], tap: x}).
func _kitchen() -> void:
	var room: Dictionary = plan["floors"][on].get("kitchen", {})
	if room.is_empty():
		return
	var mama: Array = enemies.filter(func(e): return e.get("kind", "") == "big_mama" and not e["f"].defeated())
	if mama.is_empty():
		return
	var m = mama[0]["f"]
	# her soup: the hero's third block in a row (a blow of his landing on her breaks the run)
	for e in events:
		if e.get("attacker") == m and e.get("target") == hero:
			blocks_in_row = blocks_in_row + 1 if e["result"] in ["blocked", "perfect"] else 0
		elif e.get("attacker") == hero and e.get("result") == "hit":
			blocks_in_row = 0
	if blocks_in_row >= SOUP_AFTER_BLOCKS:
		blocks_in_row = 0
		var dir := 1.0 if hero.x >= m.x else -1.0
		projectiles.throw("soup", m.x + dir * 40.0, m.z, 110.0, 200.0, dir * 10.0, SOUP_DAMAGE, m.team)
		events.append({"target": hero, "result": "soup", "kind": "soup"})
	# the wet patch: running onto it she slips and is dazed at once
	var patch: Array = room.get("wet", [])
	if wet and patch.size() == 2 and m.state == "run" and m.x >= patch[0] and m.x <= patch[1]:
		m.dizzy_left = SLIP_DAZE
		m._enter("dizzy")
		events.append({"target": m, "result": "slip", "kind": "slip"})
	# at half health she mops it dry; a blow on the tap floods it again
	if not mopped and m.health <= m.max_health * 0.5:
		mopped = true
		wet = false
		events.append({"target": m, "result": "mopped", "kind": "mopped"})
	var box: Dictionary = hero.hit_box()
	if not wet and not box.is_empty() and room.has("tap") and box["x0"] - 30.0 <= room["tap"] and room["tap"] <= box["x1"] + 30.0:
		wet = true
		events.append({"target": hero, "result": "flooded", "kind": "tap"})


## Walking over a collectible (a matchbook, the torn photo) keeps it.
const COLLECTIBLES := ["matchbook", "photo", "trophy", "glove", "whistle", "coins", "note", "key"]  # (for score: level 3's trophy, level 4's
# signed boxing glove and Coach's whistle; level 5's slot coins, the vending machine's note, the casino key)


func _collect() -> void:
	for it in world.items.duplicate():
		if it["kind"] in COLLECTIBLES and absf(it["x"] - hero.x) <= 40.0 and absf(it["z"] - hero.z) <= 40.0 \
				and absf(it.get("y", 0.0) - hero.y) < 20.0:
			world.items.erase(it)
			collected.append(it["kind"])
			_add_score("finds", Score.for_collectible(it["kind"]))


func _spawn(kind: String, x: float, z: float, weapon := "", health := -1.0, wave_index := -1) -> void:
	var t := Tuning.fresh()
	t["health"] = health if health > 0.0 else KINDS[kind]["health"]
	t["street_right"] = floors[on]["length"] + 2000.0  # enemies walk in from beyond the lock
	t["street_left"] = -2000.0
	t["flat_line"] = tune.get("flat_line", false)
	var f = Fighter.new(t, x, z, world)
	f.team = 1
	var st: Dictionary = world.stairs_under(x, z, StreetWorld.step_height_at(world, x, z))
	if not st.is_empty():
		f.y = StreetWorld.step_height(st, x)  # placed on a flight of stairs (the team's Snick on the top step)
	f.can_climb = false  # enemies don't climb ladders (level 2)
	f.falls_hurt = plan["floors"][on].get("stacks", false)
	f.facing = -1 if x > hero.x else 1
	if weapon != "":
		f.take_weapon(weapon)
	f.shrugs = KINDS[kind].get("shrugs", [])
	if weapon == "" and KINDS[kind].has("weapon"):
		f.take_weapon(KINDS[kind]["weapon"])  # an enemy type's own weapon (Snick's knife)
	# a pipe Bruiser's pipe bends and breaks till Madame Chrome is beaten; after her it's yours to keep (roster v6)
	f.weapon_snaps = KINDS[kind].get("snaps", false) and not plan.get("after_chrome", false)
	f.dodges = KINDS[kind].get("dodges", [])
	f.parries = KINDS[kind].get("parries", [])
	f.gloves = KINDS[kind].get("gloves", [])
	f.grip = KINDS[kind].get("grip", false)
	f.hit_scale = KINDS[kind].get("hit_scale", 1.0)
	f.keeps_weapon = KINDS[kind].get("keeps_weapon", false)
	f.catches = KINDS[kind].get("catches", false)
	f.armour = kind == "godfather"  # (round one)
	f.reads_combos = KINDS[kind].get("reads", false)
	f.too_quick = KINDS[kind].get("too_quick", false)
	for k in ["walk_speed", "run_speed"]:
		f.tune[k] = f.tune[k] * KINDS[kind].get("speed", 1.0)
	var how: Dictionary = Brain.TYPES[KINDS[kind]["brain"]]
	enemies.append({"f": f, "brain": Brain.new(f, hero, dice_seed * 100 + tick + enemies.size(), how), "gone": false,
		"down_for": 0, "boss": false, "wave": wave_index, "kind": kind, "dropped": false})


## Where an enemy of a wave comes in: walking in from off screen left or right, out of a door at the back of the
## street, or already there (hidden: he waits, still, until the hero comes close, then jumps out).
func _arrive(e: Dictionary, at: float, wave_index: int) -> void:
	var from: String = e.get("from", "here")
	var x: float = at + e.get("dx", 0.0)
	var z: float = e.get("z", 80.0)
	match from:
		"left":
			x = at - LOCK_MARGIN + 40.0  # from behind, at the fight's own screen edge: never back across a cleared one
		"right":
			x = at + OFF_SCREEN
		"door":
			z = 0.0
	if from in ["left", "right"]:  # never from behind a wall or a shut door across the whole street: the near side of it
		for o in world.objects:
			if o["solid"] and not o["broken"] and o["z0"] <= 2.0 and o["z1"] >= tune["street_depth"] - 2.0 and o["top"] > 200.0:
				if from == "right" and o["x0"] > at and x > o["x0"] - 60.0:
					x = o["x0"] - 60.0
				elif from == "left" and o["x1"] < at and x < o["x1"] + 60.0:
					x = o["x1"] + 60.0
	_spawn(e["kind"], x, z, e.get("weapon", ""), -1.0, wave_index)
	for k in ["calls", "whistles", "hard", "whistled", "calls_x", "calls_y", "paced", "quiet_until_down", "first_calls"]:  # the lookout's: who he whistles in, and how many times; a hard
		# version's tag; a goon he whistled in (the robot's numbers name him apart, the team's ask 11-05)
		if e.has(k):
			enemies[-1][k] = e[k]
	if e.has("y"):  # standing up on a container stack (level 6): on its top
		enemies[-1]["f"].y = float(e["y"])
		enemies[-1]["f"].air_from = float(e["y"])
	if harder:
		enemies[-1]["hard"] = true  # the harder mode: every enemy is his hard version (the team's agreed list)
	if e.get("hard", false) or harder:  # the hard version: a bit more health and a shorter glint (the roster's level 9)
		var hf = enemies[-1]["f"]
		hf.max_health *= HARD_HEALTH
		hf.health = hf.max_health
		hf.tune["glint_cut"] = HARD_GLINT
	if e.get("hidden", false):
		enemies[-1]["brain"].dormant_until_within = AMBUSH
	if e.has("waits_till_down"):  # in plain sight, waiting his turn (the team's level 5: the second Snick at the escalator's top)
		enemies[-1]["waits_till_down"] = int(e["waits_till_down"])
	if e.has("waits_for"):  # holds back till the hero's taken that pick-up, or a while has passed (level 7's screen 6: the
		# Enforcer waits for the first-aid kit to be taken, or about 5 seconds: Pippin's call, 11-12)
		enemies[-1]["waits_for"] = e["waits_for"]
		enemies[-1]["waits_until"] = tick + int(e.get("or_ticks", 300))
		enemies[-1]["brain"].dormant_until_within = 1.0
	if e.get("arguing", false):  # squaring off with another of his wave, slashing at him, till the hero comes close
		enemies[-1]["arguing"] = true
		enemies[-1]["brain"].dormant_until_within = e.get("wake", 420.0)
	if e.has("calls_x"):
		enemies[-1]["calls_x"] = e["calls_x"]
	if e.has("drops"):
		enemies[-1]["drops"] = e["drops"]


func _waves() -> void:
	var fl: Dictionary = floors[on]
	var waves: Array = fl["waves"]
	if fl["active_wave"] < 0 and fl["wave"] < waves.size() and hero.x >= waves[fl["wave"]]["at"] - 300.0:
		fl["active_wave"] = fl["wave"]
		fl["wave"] += 1
		fl["waiting"] = (waves[fl["active_wave"]]["enemies"] as Array).duplicate()
		var h: String = waves[fl["active_wave"]].get("hint", "")
		if not used_moves.has(waves[fl["active_wave"]].get("unless_used", "-")):
			_show_hint(h)  # (unless he's already used the move it teaches: level 5's escalator, the push kick)
	# a wave's enemies come in as they may: those with "after_down" once that many of the wave are down, and never more
	# than MAX_ON_SCREEN standing at once (the rest wait off screen)
	if fl["active_wave"] >= 0 and not fl["waiting"].is_empty():
		var at: float = waves[fl["active_wave"]]["at"]
		var down: int = enemies.filter(func(e): return e["wave"] == fl["active_wave"] and (e["f"].defeated() or _soaked_away(e))).size()
		for e in (fl["waiting"] as Array).duplicate():
			if standing().size() >= MAX_ON_SCREEN:
				break
			var kind_down: bool = not e.has("after_kind") or (enemies.any(func(o): return o["wave"] == fl["active_wave"] \
					and o["kind"] == e["after_kind"]) and enemies.filter(func(o): return o["wave"] == fl["active_wave"] \
					and o["kind"] == e["after_kind"]).all(func(o): return o["f"].defeated()))  # (level 8: the Doorman only once the Mauler's down)
			if int(e.get("after_down", 0)) <= down and kind_down:
				fl["waiting"].erase(e)
				_arrive(e, at, fl["active_wave"])
	for e in enemies:  # one holding back for a pick-up (level 7's Enforcer and the first-aid kit)
		if e.has("waits_for"):
			var there: bool = world.items.any(func(it): return it["kind"] == e["waits_for"])
			if not there or tick >= e["waits_until"] or e["f"].health < e["f"].max_health:
				e.erase("waits_for")
				e["brain"].dormant_until_within = 0.0
			else:
				e["brain"].dormant_until_within = 1.0
	# one waiting his turn holds still till that many of his kind in his wave are down, or till he's hit
	for e in enemies:
		if e.has("waits_till_down"):
			var gone_of_wave: int = enemies.filter(func(o): return o["wave"] == e["wave"] and o != e and o["kind"] == e["kind"] \
					and o["f"].defeated()).size()  # (his own kind: the second Snick waits for the first, not the Doorman)
			if gone_of_wave >= e["waits_till_down"] or e["f"].health < e["f"].max_health:
				e.erase("waits_till_down")
				e["brain"].dormant_until_within = 0.0
			else:
				e["brain"].dormant_until_within = 1.0
	# what the put-down leave behind (the Glow Punk his food, the Bruiser his bat)
	for e in enemies:
		if e["f"].defeated() and not e["dropped"]:
			e["dropped"] = true
			if e["boss"]:
				_add_score("bosses", Score.GODFATHER if e.get("kind", "") == "godfather" else Score.BOSS)
			else:
				_add_score("goons", Score.ENEMY)
			var drop: String = e.get("drops", KINDS.get(e["kind"], {}).get("drops", ""))  # (a layout can say: level 10's kit)
			var at_y: float = world.floor_at(e["f"].x, e["f"].z, e["f"].y + 1.0)  # (up on a stack, it lies up there: level 6)
			if drop != "" and plan.get("no_food_drops", false) and Fighter.HEALS.has(drop) and not e.has("drops"):
				drop = ""  # a level whose page lists every bite (level 10: the soda, the tea, the kit): goons drop no food
				# there (Legolas, 11-12: takeaway from the Glow Punks, the Whistler and the Maulers, 14 in 3 runs)
			if drop != "":
				world.drop(drop, e["f"].x, e["f"].z, at_y)
			if e.get("also_drops", "") != "":
				world.drop(e["also_drops"], e["f"].x + 50.0, e["f"].z, at_y)  # (a boss's second prize: Coach's whistle)
	if fl["active_wave"] >= 0 and fl["waiting"].is_empty() and not enemies.any(func(e): return e["wave"] == fl["active_wave"] and not e["gone"] and not e["f"].defeated() and not _soaked_away(e)):
		# a locker that swings open by itself when its wave falls (the team's level 4: food before the Mauler)
		for op in plan["floors"][on].get("opens", []):
			if int(op[0]) == fl["active_wave"]:
				for o in world.objects:
					if o.get("name", "") == op[1] and not o["broken"]:
						o["broken"] = true
						if o.has("holds"):
							world.drop(o["holds"], (o["x0"] + o["x1"]) * 0.5, clampf(o["z1"] + 20.0, 0.0, tune["street_depth"]))
		var kit: String = waves[fl["active_wave"]].get("kit_when_down", "")
		if kit != "":  # dropped by whichever fell last, once they're all down, never mid-fight (level 10's roof, Pippin's)
			var fallen: Array = enemies.filter(func(o): return o["wave"] == fl["active_wave"] and o["f"].defeated())
			fallen.sort_custom(func(a, b): return a["down_for"] < b["down_for"])
			if not fallen.is_empty():
				world.drop(kit, fallen[0]["f"].x, fallen[0]["f"].z)
		fl["active_wave"] = -1  # its thugs beaten: the floor opens on (a boss waiting further on doesn't hold it)
	var bosses: Array = enemies.filter(func(e): return e["boss"])
	var boss_down: bool = boss_spawned and not bosses.is_empty() and bosses.all(func(e): return e["f"].defeated())
	if boss_down and plan.get("untie", false) and not untied:  # level 10 (the team's answer, 11-13): the hero unties your love
		# with one press at the chair, no timer; till then the level isn't won (and nobody is left to hit the hero)
		var love = plan["floors"][on].get("love", null)
		if love != null and absf(hero.x - float(love)) <= UNTIE_REACH and (last_inp.get("punch", false) or last_inp.get("kick", false)):
			untied = true
			events.append({"target": hero, "result": "untied", "kind": "ending"})
	if boss_down and (untied or not plan.get("untie", false)):
		won = true
	var win: Dictionary = plan.get("win", {})  # a level with no boss (level 9): won when he takes what it's for
	if not win.is_empty() and on == int(win.get("floor", on)) and hero.weapon == win.get("weapon", "-") and _through(win):
		won = true
	if won:
		close_score()


## Level 9's last room (the team's page): the steel shutter over the stair to the roof. Every hit clangs off it (the hint
## the first time: "Try the new blade!"); a blow of the Lovelight cuts it open. Won only once he's through it.
func _shutter() -> void:
	for o in world.objects:
		if o["kind"] != "shutter" or o["broken"] or o.get("hits", 0) == o.get("hits_read", 0):
			continue
		o["hits_read"] = o["hits"]
		if o.get("hit_team", -1) != hero.team:
			continue
		if o.get("hit_weapon", "") == "lovelight":
			o["broken"] = true
			events.append({"target": null, "result": "shutter_cut", "kind": "shutter"})
		else:
			o["strength"] = 9999.0
			events.append({"target": null, "result": "clang", "kind": "shutter"})
			if plan.get("hints", {}).has("shutter"):
				_show_hint(plan["hints"]["shutter"])


func _through(win: Dictionary) -> bool:
	if not win.has("through"):
		return true
	for o in world.objects:
		if o.get("name", "") == win["through"]:
			return o["broken"] and hero.x >= o["x1"] + 20.0
	return true


## The helper's price for another life: 2,000, 3,000 in the harder mode.
func life_price() -> int:
	return Score.LIFE_HARDER if harder else Score.LIFE


## Yes to "Another life?": never refused; the price comes off the run's total (the earlier levels first, then this
## level's), and a total short of it drops to zero; the level's score is kept; he's up again where he fell.
func buy_life() -> void:
	if not life_offer:
		return
	var price: int = life_price()
	var from_bank: int = mini(bank, price)
	bank -= from_bank
	var rest: int = mini(score, price - from_bank)
	score -= rest
	score_parts["helper"] = score_parts.get("helper", 0) - rest
	life_offer = false
	helper_used = true
	lives = 1
	hero.health = hero.max_health
	hero._enter("get_up")
	events.append({"target": hero, "result": "life_bought", "kind": "helper", "price": price})


## No to "Another life?": the level's lost, as without the helper.
func decline_life() -> void:
	if life_offer:
		life_offer = false
		lost = true


## The level's end in the score: health left, and a no-hit bonus (once).
func close_score() -> void:
	if score_closed:
		return
	score_closed = true
	_add_score("health", mini(int(hero.health) * Score.HEALTH_LEFT, Score.HEALTH_MAX))
	if health_lost <= 0.0:
		_add_score("no_hit", Score.NO_HIT)


## Points into the score, in their part (×1.5 in the harder mode).
func _add_score(part: String, points: int) -> void:
	var n: int = int(round(points * (Score.HARDER if harder else 1.0)))
	score += n
	score_parts[part] = score_parts.get(part, 0) + n


## The score's blows: a combo's last blow landing on someone; a blow landing on the hero (for the no-hit bonus).
func _score_blows() -> void:
	for ev in events:
		var r: String = ev.get("result", "")
		if r == "perfect" and ev.get("target") == hero and ev.get("broke_combo", false) and ev.get("projectile") == null:
			var a = ev.get("attacker")
			if blocks_scored.get(a, 0) < Score.PERFECT_BLOCKS_MAX:
				blocks_scored[a] = blocks_scored.get(a, 0) + 1
				_add_score("blocks", Score.PERFECT_BLOCK)
		if r != "hit":
			continue
		if ev.get("attacker") == hero and ev.get("target") != hero and Moves.is_finisher(ev.get("move", "")):
			_add_score("finishers", Score.DIZZY_FINISHER if was_dizzy.has(ev.get("target")) else Score.FINISHER)
		if ev.get("target") == hero:
			hits_taken += 1
	if hero.health < hero_was:
		health_lost += hero_was - hero.health  # (lost to anything: blows, crates, the container, live floors, falls)
	hero_was = hero.health


## Where the way on is, for a bot: the x of a doorway or ladder on this floor once its waves are beaten, or -1.
var goal_is_switch := false  # next_door() points at a switch to hit, not a way to walk through
var goal_y := 0.0  # the height of the switch the bot should throw next (up on a stack: climb to it)


func next_door() -> float:
	goal_is_switch = false
	goal_y = 0.0
	if plan.get("untie", false) and not untied and plan["floors"][on].has("love") and boss_spawned \
			and enemies.filter(func(e): return e["boss"]).all(func(e): return e["f"].defeated()):
		goal_is_switch = true  # (the robot: over to the chair, and one press unties your love)
		return float(plan["floors"][on]["love"])
	if active_wave >= 0:
		return -1.0
	var switches: Array = plan.get("switches", [])
	for i in switches.size():  # a switch on this floor still to throw first: it opens the way (a door, the crane's cab)
		if int(switches[i]["floor"]) == on and not flipped.has(i) and _waves_done_before(switches[i]["x"]):
			goal_y = float(switches[i].get("y", 0.0))
			goal_is_switch = absf(goal_y - hero.y) < 30.0  # (up on a stack: climb to it first, then hit it)
			return float(switches[i]["x"])
	for l in plan.get("links", []):  # (a way to a floor he hasn't been on; back down a ladder or a cable too)
		if int(l["from"]) == on and not l.get("auto", false) and int(l["to"]) < on and not visited.has(int(l["to"])) and _waves_done_before(l["x"]) \
				and not plan.get("links", []).any(func(u): return int(u["from"]) == on and int(u["to"]) > on and not visited.has(int(u["to"]))):
			return float(l["x"])
		if int(l["from"]) == on and int(l["to"]) < on and not l.get("auto", false) and visited.has(int(l["to"])) and _floor_done_here() \
				and cleared(on):
			return float(l["x"])  # all done up here: back down the way he came (the switch thrown)
	for l in plan.get("links", []):
		if not _waves_done_before(l["x"]):
			continue  # (a fight before the way on: that first)
		if int(l["from"]) == on and l.get("kind", "") == "stairs" and int(l["to"]) > on:
			var st: Dictionary = stairs_of(l)
			# up the flight: first onto its bottom step, then on up to the landing's end
			var on_its_line: bool = hero.z <= st["z1"] + 2.0 and hero.x >= st["x0"] - 40.0
			return st["x1"] if not hero.flight().is_empty() or on_its_line else st["x0"] + 30.0
		if int(l["from"]) == on and not l.get("auto", false) and int(l["to"]) > on and not visited.has(int(l["to"])):
			return float(l["x"])
	return -1.0


## Every fight on this floor that comes before x (by where it starts) beaten: the way at x is his to take.
func _waves_done_before(x: float) -> bool:
	var fl: Dictionary = floors[on]
	var waves: Array = fl["waves"]
	for i in waves.size():
		if waves[i]["at"] - 300.0 < x and (i >= fl["wave"] or i == fl["active_wave"]):
			return false
	return true


## Nothing left to do on this floor (no switch to throw, no floor further on from here): the way back is the way on.
func _floor_done_here() -> bool:
	if plan.get("links", []).any(func(u): return int(u["from"]) == on and int(u["to"]) > on and not visited.has(int(u["to"]))):
		return false
	return not plan.get("links", []).any(func(u): return int(u["from"]) == on and u.get("auto", false))


## The flight a stairs link stands on (its landing at the link's x).
func stairs_of(l: Dictionary) -> Dictionary:
	for o in floors[int(l["from"])]["world"].objects:
		if o["kind"] == "stairs" and l["x"] >= o["x0"] and l["x"] <= o["x1"]:
			return o
	return {}


## A floor's waves all beaten?
func cleared(floor_index: int) -> bool:
	var fl: Dictionary = floors[floor_index]
	return fl["active_wave"] < 0 and fl["wave"] >= fl["waves"].size()


## The stairs: walking into a doorway at the back of the street (or, for the last stairs of a short layout, just
## reaching them) takes him to the floor it leads to, once this floor's waves are beaten.
func _links() -> void:
	if active_wave >= 0:
		return
	if arrived_x > -1.0e8:
		if absf(hero.x - arrived_x) > DOORWAY or hero.z > DOORWAY_Z + 30.0:
			arrived_x = -1.0e9  # he's stepped away from the doorway he came through
		else:
			return
	for l in plan.get("links", []):
		if int(l["from"]) != on:
			continue
		if l.get("kind", "") == "stairs":  # up a flight inside the screen: the landing's end leads on to the floor above
			if not hero.flight().is_empty() and hero.x >= l["x"] and hero.on_ground():
				_go_to(int(l["to"]), l["to_x"])
				return
			continue
		var auto: bool = l.get("auto", false)
		var at_door: bool = absf(hero.x - l["x"]) <= DOORWAY and hero.z <= DOORWAY_Z
		if (auto and hero.x >= l["x"] and cleared(on)) or (not auto and at_door and hero.on_ground() \
				and (not l.get("requires_clear", false) or cleared(on)) and _door_open(l.get("requires_open", ""))):  # (a way down only
				# once its fight is won; level 8's lift cable only once the switch has opened the stair door)
			_go_to(int(l["to"]), l["to_x"], l.get("to_y", 0.0), l.get("to_z", 80.0))  # (to_y, to_z: back onto a landing)
			return


## Is the door of that name open (a switch thrown, or "" for no door)? Any floor's.
func _door_open(door_name: String) -> bool:
	if door_name == "":
		return true
	for fl in floors:
		for o in fl["world"].objects:
			if o.get("name", "") == door_name:
				return o["broken"]
	return true


func _go_to(floor_index: int, x: float, at_y := 0.0, at_z := 80.0) -> void:
	if plan["floors"][floor_index].get("cab", false) and hero.weapon != "" and plan.get("cab_door_drop", false):
		# no room to swing in the cab (level 6): he sets his weapon down at its door, and picks it up after
		if plan.get("hints", {}).has("cab"):
			_show_hint(plan["hints"]["cab"])
		world.drop(hero.drop_weapon(), hero.x - 60.0, hero.z)["hits"] = hero.last_hits
	on = floor_index
	hero.falls_hurt = plan["floors"][on].get("stacks", false)  # (container stacks: level 6's falls and edges)
	visited[floor_index] = true
	hero.world = world
	hero.x = x
	hero.y = at_y
	hero.z = at_z
	hero._enter("idle")
	arrived_x = x
	_maybe_boss()


## The boss waits on his floor: he steps out the first time the hero arrives there.
func _maybe_boss() -> void:
	var boss: Dictionary = plan.get("boss", {})
	if boss_spawned or boss.is_empty() or int(boss.get("floor", 0)) != on:
		return
	boss_spawned = true
	# the boss, and any who fight with him (Twin Loans: two brothers, each where the layout puts him, up a flight or not)
	for b in [boss] + boss.get("with", []):
		_spawn(b.get("kind", "boss"), b.get("x", 1200.0), b.get("z", 80.0), b.get("weapon", ""), b.get("health", -1.0))
		enemies[-1]["boss"] = true
		if harder:  # the harder mode: a quarter more health and the shorter warning flash (the team's agreed list)
			var bf = enemies[-1]["f"]
			bf.max_health *= HARDER_BOSS
			bf.health = bf.max_health
			bf.tune["glint_cut"] = HARD_GLINT
		for k in ["drops", "also_drops"]:  # (a layout's prize for him: Coach's first-aid kit and his whistle)
			if b.has(k):
				enemies[-1][k] = b[k]


## A blow that reaches a switch flips it, once: the door it names opens, on whatever floor it stands.
func _switches() -> void:
	var box: Dictionary = hero.hit_box()
	if box.is_empty():
		return
	var switches: Array = plan.get("switches", [])
	for i in switches.size():
		var s: Dictionary = switches[i]
		if flipped.has(i) or int(s["floor"]) != on:
			continue
		if absf(hero.y - float(s.get("y", 0.0))) > 30.0:
			continue  # (up on a stack, level 6: he has to be up there with it)
		if s.get("cat", false) and not cats_moved.has(i):
			continue  # the big white cat asleep on it: nothing doing till it strolls off (level 6)
		if box["x0"] - SWITCH_REACH <= s["x"] and s["x"] <= box["x1"] + SWITCH_REACH:
			flipped[i] = true
			if s.get("crane", false):  # a crane switch: thrown for good, the container stops along this floor; all of them
				# thrown open the cab
				events.append({"target": hero, "result": "crane_stopped", "kind": "switch"})
				var all_crane: Array = range(switches.size()).filter(func(k): return switches[k].get("crane", false))
				if all_crane.all(func(k): return flipped.has(k)):
					for fl in floors:
						for o in fl["world"].objects:
							if o.get("name", "") == "cab":
								o["broken"] = true
					events.append({"target": hero, "result": "cab_open", "kind": "switch"})
			var all_of_it: bool = range(switches.size()).filter(func(k): return switches[k].get("opens", "") == s["opens"]) \
					.all(func(k): return flipped.has(k))  # (level 6's gate: both its switches)
			if s["opens"] != "" and all_of_it:
				for fl in floors:
					for o in fl["world"].objects:
						if o.get("name", "") == s["opens"]:
							o["broken"] = true  # an open door no longer blocks
				events.append({"target": hero, "result": "opened", "kind": "switch", "what": s["opens"]})


func _downs() -> void:
	for e in enemies:
		if not e["gone"] and e["f"].defeated() and not e["boss"]:
			e["down_for"] += 1
			if e["down_for"] >= DOWN_TICKS:
				e["gone"] = true  # he's out of the fight; his weapon, if any, already lies on the street
	if hero.defeated():
		hero_down_for += 1
		if hero_down_for >= DOWN_TICKS:
			hero_down_for = 0
			lives -= 1
			if lives <= 0:
				if helper:
					life_offer = true  # "Another life for 2,000?" (the level waits for the answer)
					return
				lost = true
				return
			hero.health = hero.max_health  # a life lost: up again, the fight goes on where it was
			hero._enter("get_up")
