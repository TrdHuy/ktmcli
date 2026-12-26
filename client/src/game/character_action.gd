extends RefCounted

# The action clock is independent of movement permissions and attack cooldowns.
const FIGHT_TIME := 10.0
const DEATH_TIME := 0.5
# First use of a pose takes one to two seconds to load on the web (#245).
const LOAD_WAIT := 2.0
var pose := ""
var facing := 0
var elapsed := 0.0
var held := 0.0
var resumed_at := 0.0
# Each attack, spell and wound replaces the previous request. While stunned
# the displayed pose stays frozen until the next request can actually start.
var waiting := {}
var cutoff := 0.0
var duration := 0.0
var hits := 1
var fight := 0.0
var initial_stand := 0.0
var dead := false
var last_layer := ""
var replay := false
var cursor := 0
var playback := 0
var cycle := preload("character_cycle.gd").new()
var remaining := 0
var next_frame := 0.0
var repeat_wait := false
var resumed_stand := false
const CharacterWait = preload("character_wait.gd")
var reload_wait:CharacterWait

static func spawned():
	var action = new()
	action.initial_stand = 0.5
	return action

func reset():
	reload_wait = null
	initial_stand = 0.0
	waiting.clear()
	cycle.interrupt(0)
	resumed_stand = false
	pose = ""
	fight = 0.0
	dead = false

func play(name:String,heading:int,span:float,count:=1):
	waiting.clear()
	resumed_stand = false
	pose = name
	facing = posmod(heading,8)
	duration = span
	resumed_at = 0.0
	cutoff = span
	elapsed = 0.0
	held = 0.0
	hits = count
	last_layer = ""
	replay = true

func cast(skill:Dictionary,special:bool,direction:int,attack_speed:int,cast_speed:int,airborne:bool,stunned:=false):
	var action:int = skill.get("CastActionID",0)
	if dead or airborne or action not in [9,11]:
		return
	initial_stand = 0.0
	var speed := attack_speed if skill.get("IsPhysical",true) else cast_speed
	var span := (700-6*clampi(speed,0,100))/1000.0
	var count:int = skill.get("FixedAttackActionCount",-1) if action==9 else -1
	if count>0:
		span = 0.7
	elif skill.get("IsSkillNoAddAttackSpeedCooldown",false):
		span = 0.2
	var name := "Magic" if action==11 else ("CritAttack" if special else "NormalAttack")
	if stunned:
		waiting = {"name":name,"direction":direction,"span":span,"count":maxi(1,count)}
		return
	play(name,direction,span,maxi(1,count))
	fight = FIGHT_TIME

# A burst of slot updates restarts one pending reload. Read the current
# pose on the next frame, never the pose captured at equipment change.
func gear_changed():
	if not reload_wait:
		reload_wait = CharacterWait.new()
	reload_wait.skip(1)

func resume():
	cycle.interrupt(cycle.cursor)
	replay = true
	# A resumed do_stand uses Stand even during the fight idle interval.
	if pose=="FightStand":
		pose = ""
		resumed_stand = true

func advance(dt:float,alive:bool,moving:bool,mounted:bool,travel:bool,direction:int,hurt:float,hidden:=false,stunned:=false,due:=true):
	# The direction setter reissues the current animation. It must not
	# restart the skill clock or duplicate an equipment reload in this frame.
	var restart := hidden
	if pose and direction>=0 and direction<8 and facing!=direction:
		facing = direction
		restart = true
	if reload_wait and reload_wait.take():
		reload_wait = null
		restart = true
	if restart:
		resume()
	if not alive:
		if not dead:
			reset()
			dead = true
			play("Die",direction,DEATH_TIME)
		else:
			elapsed += dt
		return
	if dead:
		reset()
	fight = maxf(0.0,fight-dt)
	# Wall time continues on skipped passes. Only a scheduled actor may
	# finish a pose, start a pending one or refresh a wound.
	if not due:
		if not stunned:
			initial_stand = maxf(0.0,initial_stand-dt)
			if pose and pose!="FightStand":
				elapsed += dt
		return
	if stunned:
		if hurt>0 and pose!="Wound":
			waiting = {"name":"Wound","direction":direction,"span":hurt,"count":1}
		# On resume the action lasts as long as it ran before the stun.
		# Keep the original span for animation frame spacing.
		if pose and pose!="FightStand" and elapsed>resumed_at:
			cutoff = elapsed+(elapsed-resumed_at)
			resumed_at = elapsed
		return
	if moving or travel or hurt>0 or mounted:
		initial_stand = 0.0
	else:
		initial_stand = maxf(0.0,initial_stand-dt)
	if moving or travel:
		waiting.clear()
		resumed_stand = false
		pose = ""
		return
	# Refresh precedes action processing. An active wound must finish under
	# its own clock even when the status is extended by another packet.
	if hurt>0 and pose!="Wound":
		play("Wound",direction,hurt)
		return
	if waiting:
		play(waiting.name,waiting.direction,waiting.span,waiting.count)
		if pose!="Wound":
			fight = FIGHT_TIME
		return
	if pose and pose!="FightStand":
		elapsed += dt
		if elapsed+0.000001<cutoff:
			return
		pose = ""
	if resumed_stand or mounted or maxf(fight,initial_stand)<=0.000001:
		pose = ""
	elif pose!="FightStand":
		play("FightStand",direction,1.0)
	else:
		elapsed += dt

# An attack whose clip is still loading has not been seen yet. Without this its
# clock runs out first and the hit lands with no swing (#246).
func hold():
	if pose in ["NormalAttack","CritAttack","Magic"] and not last_layer and held<LOAD_WAIT:
		held += elapsed
		elapsed = 0.0

func run_attack():
	waiting.clear()
	if not dead:
		resumed_stand = false
		pose = ""
		fight = FIGHT_TIME

# Call only when the matching layer is loaded. The action clock still decides
# when another action interrupts playback. A long frame advances one sprite.
func sample(frames:Array,layer:String) -> Array:
	if not frames or not pose:
		return []
	var interval := duration/(hits*frames.size())
	if replay or last_layer!=layer:
		playback += 1
		replay = false
		last_layer = layer
		cursor = 0
		remaining = hits
		next_frame = elapsed+interval
		repeat_wait = false
	elif repeat_wait:
		playback += 1
		# Repeating stances yield one frame before the next cycle.
		repeat_wait = false
		cursor = 0
		next_frame = elapsed+interval
	elif remaining>0 and elapsed+0.000001>=next_frame:
		next_frame = elapsed+interval
		if cursor+1<frames.size():
			cursor += 1
		elif pose=="FightStand":
			repeat_wait = true
		else:
			# The multi-hit completion callback starts its next attack at once.
			remaining -= 1
			if remaining>0:
				playback += 1
				cursor = 0
	cycle.interrupt(cursor)
	if repeat_wait:
		cycle.cursor = -1
	return frames[mini(cursor,frames.size()-1)]

# Only the skill broadcast supplies the casting direction and critical variant.
# Its position correction is inclusive at a distance of 100 world units.
static func remote(peer:Dictionary,session:Dictionary,row:Dictionary,skill:Dictionary,due:=true):
	if not peer.has("combat_pose") or peer.hp<=0:
		return
	peer.motion.cancel()
	if row.has(4) and row.has(5):
		var at := Vector2(row[4],row[5])
		if peer.point.distance_to(at)>=100:
			peer.point = at
	peer.motion.facing = posmod(row.get(2,peer.motion.facing),8)
	var stats:Dictionary = session.get("nearby",{}).get(row[1],session.get("bot_headers",{}).get(row[1],{}))
	peer.combat_pose.cast(skill,row.get(6,false),peer.motion.facing,stats.get(48,0),stats.get(55,0),peer.posture.flying,
		not due or peer.conditions.active.has(peer.conditions.STUN))
