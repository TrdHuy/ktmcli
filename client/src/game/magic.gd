extends RefCounted
# Float accumulation at 60 Hz can put the third cleanup just below 3.0.
# Keep sub-microsecond drift from retaining an expired effect for another second.
const CLOCK_EPSILON := 0.000001
const FLIGHT_SECONDS := 0.5
const EXPLOSION_SECONDS := 0.5
# The scene reserves separate groups for flying, exploding and attached
# effects. Check live records after replacements but before loading art.
const FLIGHT_LIMIT := 200
const EXPLOSION_LIMIT := 200
const AURA_LIMIT := 200
# Gói xếp cả vài hiệu ứng quấn quanh thân vào loại "head". Đáy hình cao hơn chân từng này điểm mới là hình nằm trên đầu: trong gói, nhóm quanh
# thân cao nhất là 20, nhóm trên đầu thấp nhất là 66.
const OVERHEAD := 45.0
const SEAT := 20.0                                           # cảnh vẽ mọi hiệu ứng cao hơn số ghi trong gói từng này (MODEL_OFFSET của stage)
const Fx = preload("effect_state.gd")

var clips := {}
var pending := {}
var running := []
var motion := []
var auras := {}
var aura_timer := preload("aura_timer.gd").new()
var sounds := {}
var voices := {}
var epoch := 0
var cleanup := 0.0

func clear():
	epoch += 1
	cleanup = 0.0
	clips.clear()
	pending.clear()
	running.clear()
	motion.clear()
	auras.clear()
	sounds.clear()
	voices.clear()

func request(id:int,phase:String,direction:int) -> String:
	var key := "%d/%s/%d"%[id,phase,direction]
	if not clips.has(key) and not pending.has(key):
		pending[key] = {"id":id,"phase":phase,"direction":direction,"key":key,"epoch":epoch}
	return key

func take() -> Dictionary:
	for key in pending:
		if not pending[key].get("busy"):
			pending[key].busy = true
			return pending[key]
	return {}

func complete(job:Dictionary,clip:Dictionary):
	if job.epoch!=epoch:
		return
	pending.erase(job.key)
	if clip.has("companion"):
		var pair:Dictionary = clip.companion
		clip.erase("companion")
		var paired_key := "%d/%s/%d"%[job.id,pair.phase,job.direction]
		if not pending.has(paired_key):
			clips[paired_key] = pair.clip
	if clip.get("head",false) and clip.get("frames"):
		var bottom:float = clip.frames.reduce(func(low,box): return minf(low,-box[5]-box[3]),INF)+SEAT
		if bottom>=OVERHEAD:
			clip.base = SEAT-clip.low if clip.has("low") else bottom
	clips[job.key] = clip

func burst(row:Dictionary,points:Dictionary,rate:float,hidden:bool):
	if rate<=20 or hidden or not is_finite(row[5]):
		return
	var target:int = row[6] if points.has(row[6]) else -1
	var id:int = row[2]
	var delay := maxf(0,row[5])
	if target!=-1:
		for i in range(running.size()-1,-1,-1):
			var old:Dictionary = running[i]
			if old.target!=target or old.id!=id or old.has("retire"):
				continue
			# The previous effect remains visible until the replacement begins.
			# An older pending effect that cannot appear in that interval is redundant.
			if delay==0 or old.lived+delay<=old.delay:
				running.remove_at(i)
			else:
				old.retire = old.lived+delay
			break
	if running.size()>=EXPLOSION_LIMIT:
		return
	running.append({"lived":0.0,"key":request(id,"Explode",0),"id":id,"age":0.0,"delay":delay,"target":target,"point":Vector2(row[3],row[4])})

func advance(dt:float,points:Dictionary,zones:=PackedByteArray(),side:=0) -> Array:
	cleanup += dt
	for i in range(running.size()-1,-1,-1):
		var job:Dictionary = running[i]
		if job.has("retire") and Vector2(job.lived,0).x>=Vector2(job.retire,0).x:
			running.remove_at(i)
		else:
			job.lived += dt
	for job in motion:
		job.lived += dt
	if cleanup+CLOCK_EPSILON>=1.0:
		cleanup = 0.0
		motion = motion.filter(func(job): return job.uid==-1 or job.lived+CLOCK_EPSILON<(30.0 if job.ground else 5.0))
		running = running.filter(func(job): return job.target==-1 or job.lived+CLOCK_EPSILON<3.0)
	sounds.clear()
	for key in voices.keys():
		if clips.has(key):
			var clip:Dictionary = clips[key]
			if clip.get("sound"):
				sounds[clip.name] = clip.sound
			voices.erase(key)
	var output := []
	var keep := []
	for job in running:
		if points.has(job.target):
			job.point = points[job.target]
		# The terrain sampler belongs to the live object, even before its sprite starts.
		Fx.terrain(job,dt,zones,side)
		if job.delay>0:
			if Vector2(job.lived-dt,0).x<Vector2(job.delay,0).x:
				keep.append(job)
				continue
			job.delay = 0.0
		if pending.has(job.key):
			keep.append(job)
			continue
		var clip:Dictionary = clips.get(job.key,{})
		# Destruction runs independently from the sprite player. A slow frame
		# may shorten the sequence but cannot extend the explosion's lifetime.
		if not clip.get("frames") or job.age+CLOCK_EPSILON>=EXPLOSION_SECONDS:
			continue
		var slot := Fx.sample(job,clip.frames.size(),false,dt,EXPLOSION_SECONDS)
		if slot<0:
			continue
		cue(job,clip,slot)
		output.append(Fx.frame(job,job.point,clip,slot))
		keep.append(job)
	running = keep
	advance_motion(dt,points,output,zones,side)
	return output

static func direction(vector:Vector2) -> int:
	var angle := fposmod(rad_to_deg(vector.angle()),360.0)
	# The original 16-way table has a narrow gap which uses the default heading.
	if angle>=123.72 and angle<123.75:
		return 12
	return posmod(12-floori((angle+11.25)/22.5),16)

func spawn(row:Dictionary,points:Dictionary,rate:float,hidden:bool):
	if row.has("remove"):
		motion = motion.filter(func(old): return old.uid!=row.remove)
		return
	if rate<=20 or not is_finite(row[9]) or not is_finite(row[11]):
		return
	var start := Vector2(row[3],row[4])
	var end := Vector2(row[5],row[6])
	var chasing:bool = row[7]!=-1
	if chasing and not points.has(row[7]):
		return
	var fixed := not chasing and start==end
	if not fixed or row[1]!=-1:
		motion = motion.filter(func(old): return old.uid!=row[1])
	if hidden or (chasing and row[8]<=10) or motion.size()>=FLIGHT_LIMIT:
		return
	# A non-moving linear request uses the stationary path, with the default
	# lifetime rather than the lifetime passed to explicitly stationary effects.
	var still:bool = fixed or (not chasing and row[8]<=0)
	var heading := 0 if still else direction(points.get(row[7],end)-start)
	var duration := float(row[9]) if fixed else 20.0
	if still and not row[10]:
		duration = FLIGHT_SECONDS
	elif not chasing and not still:
		duration = clampf(start.distance_to(end)/float(row[8]),0.1,20.0)
	motion.append({"ground":row.get("ground",false),"lived":0.0,"uid":row[1],"id":row[2],"start":start,"end":start if still else end,"point":start,"target":row[7],
		"direction":heading,"speed":row[8],"still":still,"duration":duration,"loop":row[10],
		"age":0.0,"elapsed":-maxf(0,row[11]),"phase":"Fly","key":request(row[2],"Fly",heading)})

func change_flight(job:Dictionary,phase:String,heading:int):
	job.key = request(job.id,phase,heading)
	job.direction = heading
	job.phase = phase
	job.first = false
	job.age = 0.0
	job.erase("slot")

func move_flight(job:Dictionary,dt:float,points:Dictionary) -> bool:
	if job.phase=="FadeOut":
		return true
	if job.target!=-1:
		if not points.has(job.target):
			return false
		var point:Vector2 = points[job.target]
		var heading := direction(point-job.start)
		if heading!=job.direction:
			change_flight(job,"Fly",heading)
		job.point = job.point.move_toward(point,dt*job.speed)
		return job.point.distance_to(point)>10
	var height := 0.0
	if job.still:
		if pending.has(job.key):
			return true
		var action:Dictionary = clips.get(job.key,{}).get("action",{})
		height = maxf(0,action.get("StartHeight",10)-10)
		if height>0:
			job.duration = action.LifeTime/18.0
	# A linear journey includes its endpoint. A stationary wait expires at equality.
	if not job.still or height>0:
		if job.duration>0 and job.elapsed<=job.duration:
			job.point = (job.start+Vector2(0,height)).lerp(job.end,job.elapsed/job.duration)
			return true
		if not job.still:
			return false
	elif job.elapsed<job.duration:
		return true
	job.point = job.end
	change_flight(job,"FadeOut",0)
	return true

func play_flight(job:Dictionary,dt:float,output:Array) -> bool:
	if not pending.has(job.key):
		var clip:Dictionary = clips.get(job.key,{})
		var fading:bool = job.phase=="FadeOut"
		if clip.get("frames"):
			var slot := Fx.sample(job,clip.frames.size(),job.loop and not fading,dt,FLIGHT_SECONDS)
			if slot>=0:
				if job.slot<0:
					job.first = false
				else:
					cue(job,clip,slot)
				job.visible_key = job.key
				job.visible_slot = slot
			elif fading:
				return false
		elif fading:
			return false
	# A completed non-looping sprite stays on screen until the movement ends.
	# A direction change also leaves it visible while the new sheet loads.
	if job.has("visible_key"):
		output.append(Fx.frame(job,job.point,clips[job.visible_key],job.visible_slot))
	return true

func advance_motion(dt:float,points:Dictionary,output:Array,zones:PackedByteArray,side:int):
	var keep := []
	for job in motion:
		if job.elapsed<0:
			job.elapsed = minf(0,job.elapsed+dt)
			Fx.terrain(job,dt,zones,side)
			keep.append(job)
			continue
		if not move_flight(job,dt,points):
			continue
		Fx.terrain(job,dt,zones,side)
		if play_flight(job,dt,output):
			job.elapsed += dt
			keep.append(job)
	motion = keep

func cue(job:Dictionary,clip:Dictionary,slot:int):
	if slot==0 and not job.get("first") and clip.get("sound"):
		sounds[clip.name] = clip.sound
	job.first = slot==0

func monster_rank(owner:int,kind:int,rate:float):
	var effect:int
	match kind:
		1: effect = 72
		2,4: effect = 73
		3,7: effect = 74
		_: return
	aura({1:owner,3:effect,5:-1,7:1},0,rate)

func allows_aura(rate:float) -> bool:
	return rate>20

func aura(row:Dictionary,now:int,rate:float):
	var id := Vector2i(row[1],row[3])
	auras.erase(id)
	if row[7]==0:
		return
	if not allows_aura(rate) or auras.size()>=AURA_LIMIT:
		return
	var key := request(row[3],"Aura",0)
	var age := 0.0
	auras[id] = {"key":key,"age":age,"time":-1.0 if row[5]==-1 else maxf(0,(row[4]+row[5]-now)/1000.0)}

func duel(result:Dictionary,local_id:int,players:Dictionary,rate:float):
	if result.is_empty() or result.winner==-1 or local_id<=0 or rate<=20:
		return
	var won:bool = result.winner==local_id
	for owner in [local_id,result.opponent]:
		if owner!=local_id and not players.has(owner):
			continue
		var winner:bool = won if owner==local_id else not won
		var effect := 62 if winner else 63
		decorate(owner,effect,rate)
		var id := Vector2i(owner,effect)
		if auras.has(id) and not auras[id].has("duel_age"):
			auras[id].duel_age = 0.0

func overlays(points:Dictionary,hidden:bool,dt:float,hide_cast:=false,owners:Dictionary={},dead:Dictionary={},turns:Variant=null) -> Array:
	var result := []
	for id in auras.keys():
		var job:Dictionary = auras[id]
		if not points.has(id.x) and not dead.has(id.x):
			auras.erase(id)
			continue
		# Death skips the buff expiry check, but time and attached animation
		# keep advancing. The first live tick must see any expired buff.
		if job.time>=0:
			if aura_timer.expired(job,dt,dead.has(id.x),turns==null or turns.has(id.x),CLOCK_EPSILON):
				auras.erase(id)
				continue
		if job.erase("restart"):
			continue
		if job.has("duel_age"):
			if Vector2(job.duel_age,0).x>=5.0:
				auras.erase(id)
				continue
			job.duel_age += dt
		if pending.has(job.key):
			continue
		var clip:Dictionary = clips.get(job.key,{})
		# A buff may still be downloading when the cast arrives. Resolve the
		# duplicate only after we know whether the existing effect loops.
		if not clip or not clip.get("frames"):
			auras.erase(id)
			continue
		if job.has("queued_cast") and not clip.loop:
			if not job.queued_cast:
				auras.erase(id)
				continue
			job = {"key":job.key,"age":0.0,"time":-1.0,"cast":true,"monster_cast":job.queued_monster}
			auras[id] = job
		if job.erase("queued_cast"):
			job.erase("queued_monster")
		if not Fx.attached(job,dt,hide_cast if job.get("cast") else hidden,owners.get(id.x,1.0)):
			continue
		var frame := Fx.sample(job,clip.frames.size(),clip.loop and not job.get("monster_cast",false),dt)
		if frame<0:
			auras.erase(id)
			continue
		var layer := Fx.frame(job,points.get(id.x,dead.get(id.x)),clip,frame,clip.ground)
		layer.owner = id.x
		if clip.has("base"):
			layer.base = clip.base
		result.append(layer)
	return result

# Nâng hình trên đầu lên khỏi nhãn (KiemTheMobile#445). heights: Surface.label_heights. Các hình của một người nâng cùng một khoảng nên không đè
# lên nhau thêm. Nhãn chưa chạm hình nào thì mọi hình giữ chỗ cũ.
static func clear_labels(layers:Array,rows:Array,heights:Dictionary,origin:Vector2,focus:Vector2,zoom:float):
	var raised := layers.filter(func(layer): return layer.has("base") and heights.has(layer.owner))
	if not raised:
		return
	var tops := {}
	for row in rows:
		if heights.has(row.id):
			tops[row.id] = focus.y+(row.point.y-heights[row.id]-focus.y)/zoom
	var rises := {}
	for layer in raised:
		if tops.has(layer.owner):
			var bottom:float = origin.y-layer.point.y-layer.base
			rises[layer.owner] = maxf(rises.get(layer.owner,0.0),bottom-tops[layer.owner])
	for layer in raised:
		layer.rise = rises.get(layer.owner,0.0)

func cast(owner:int,skill:Dictionary,sex:int,rate:float,hidden:bool):
	if not skill:
		return
	if not hidden:
		decorate(owner,skill.CastEffectID,rate,sex==-1)
	if rate<=20:
		return
	if sex in [0,1]:
		var name:String = skill.MaleCastSound if sex==0 else skill.FemaleCastSound
		if name:
			var key := "Cast/"+name
			if not clips.has(key) and not pending.has(key):
				pending[key] = {"phase":"Cast","name":name,"epoch":epoch,"key":key}
			voices[key] = true

# Monster casts are single plays even when the resource normally loops as a buff.
# Replacing a non-looping instance destroys it and yields one frame before playback.
func decorate(owner:int,effect:int,rate:float,monster:=false):
	if owner<=0 or effect<=0:
		return
	var id := Vector2i(owner,effect)
	var old:Dictionary = auras.get(id,{})
	if old:
		if not old.get("monster_cast",false):
			if pending.has(old.key):
				old.queued_cast = rate>20
				old.queued_monster = monster
				return
			if clips.get(old.key,{}).get("loop",false):
				return
		auras.erase(id)
	if not allows_aura(rate) or auras.size()>=AURA_LIMIT:
		return
	var job := {"key":request(effect,"Aura",0),"age":0.0,"time":-1.0,"cast":true,"monster_cast":monster}
	if old:
		job.restart = true
	auras[id] = job

# Entry snapshots carry skill IDs, unlike live visual events. Resolve the
# effect with the same table and remaining server time as on the HUD.
func recover_buffs(owner:int,entries,skills:Dictionary,now:int,rate:float):
	if owner<=0 or not entries is Array:
		return
	for buff in entries:
		var resource:int = skills.get(str(buff[1]),{}).get("StateEffectID",0)
		if resource>0 and (buff[3]==-1 or buff[2]+buff[3]>now):
			aura({1:owner,3:resource,4:buff[2],5:buff[3],7:1},now,rate)
