extends RefCounted

# The action clock is independent of movement permissions and attack cooldowns.
const FIGHT_TIME := 10.0
const DEATH_TIME := 0.5
var pose := ""
var facing := 0
var elapsed := 0.0
var duration := 0.0
var hits := 1
var fight := 0.0
var dead := false
var last_layer := ""
var replay := false
var clip_start := 0.0

func reset():
	pose = ""
	fight = 0.0
	dead = false

func play(name:String,heading:int,span:float,count:=1):
	pose = name
	facing = posmod(heading,8)
	duration = span
	elapsed = 0.0
	hits = count
	last_layer = ""
	clip_start = 0.0

func cast(skill:Dictionary,special:bool,direction:int,attack_speed:int,cast_speed:int,airborne:bool):
	var action:int = skill.get("CastActionID",0)
	if dead or airborne or action not in [9,11]:
		return
	var speed := attack_speed if skill.get("IsPhysical",true) else cast_speed
	var span := (700-6*clampi(speed,0,100))/1000.0
	var count:int = skill.get("FixedAttackActionCount",-1) if action==9 else -1
	if count>0:
		span = 0.7
	elif skill.get("IsSkillNoAddAttackSpeedCooldown",false):
		span = 0.2
	var name := "Magic" if action==11 else ("CritAttack" if special else "NormalAttack")
	play(name,direction,span,maxi(1,count))
	fight = FIGHT_TIME

func advance(dt:float,alive:bool,moving:bool,mounted:bool,travel:bool,direction:int,hurt:float,hidden:=false):
	if hidden:
		replay = true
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
	if moving or travel:
		pose = ""
		return
	if hurt>0.0:
		if pose!="Wound":
			play("Wound",direction,hurt)
		else:
			elapsed += dt
		return
	if pose=="Wound":
		pose = ""
	if pose and pose!="FightStand":
		elapsed += dt
		if elapsed+0.000001<duration:
			return
		pose = ""
	if mounted or fight<=0.000001:
		pose = ""
	elif pose!="FightStand" or facing!=direction:
		play("FightStand",direction,1.0)
	else:
		elapsed += dt

func sample(frames:Array,layer:String) -> Array:
	if not frames or not pose:
		return []
	# Equipment and visibility changes restart playback, never the skill timer.
	if replay or (last_layer and last_layer!=layer):
		clip_start = elapsed
		replay = false
	last_layer = layer
	var phase := (elapsed-clip_start)/duration
	if pose=="FightStand":
		phase = fmod(phase,1.0)
	if hits>1 and phase<1.0:
		phase = fmod(phase*hits,1.0)
	return frames[mini(frames.size()-1,floori(phase*frames.size()))]

# Only the skill broadcast supplies the casting direction and critical variant.
# Its position correction is inclusive at a distance of 100 world units.
static func remote(peer:Dictionary,session:Dictionary,row:Dictionary,skill:Dictionary):
	if not peer.has("combat_pose") or peer.hp<=0:
		return
	peer.motion.cancel()
	if row.has(4) and row.has(5):
		var at := Vector2(row[4],row[5])
		if peer.point.distance_to(at)>=100:
			peer.point = at
	peer.motion.facing = posmod(row.get(2,peer.motion.facing),8)
	var stats:Dictionary = session.get("nearby",{}).get(row[1],session.get("bot_headers",{}).get(row[1],{}))
	peer.combat_pose.cast(skill,row.get(6,false),peer.motion.facing,stats.get(48,0),stats.get(55,0),peer.posture.flying)
