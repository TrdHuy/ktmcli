extends Node2D

# World prefabs anchor the model at (-160, -120) in Y-up coordinates.
# Existing sheets encode (-160, +140) in canvas space. Body layers, trails and
# attached effects share the same model anchor. Keep the shared poses intact.
const MODEL_OFFSET := Vector2(0,120-140)

const Prop = preload("contract/prop.gd")
const Overlays = preload("overlays.gd")
# Scene-facing NPC IDs are offset, as in game/sprite_index.gd.
const NPC_BASE := 0x7F000000

var player_clips := {}
var player_sheets := {}
var textures := {}
var clips := {}
var state := {}
var shine := preload("equipment_glow.gd").new()
var crowd = preload("crowd.gd").new()
var onscreen := []
var props = preload("props.gd").new()
var trail_slots = preload("sprite_trail.gd").Slots.new()

# A scene owns its submitted frame. Invalidate the references on teardown,
# never when a live actor merely switches direction, equipment or action.
func release_frame():
	state = {}
	onscreen = []
	shine.clear()
	props.clear()
	material = null
	queue_redraw()

func collect_units(area:Rect2,origin:Vector2):
	onscreen = crowd.visible(area,origin)

func render(data:Dictionary):
	var next_material := shine.begin(data)
	props.sample(data)
	if props.visible:
		next_material = shine.material
		props.blow(next_material)
	if material!=next_material:
		material = next_material
	state = data
	if data.get("trail") and data.display[5]==0:
		sample_trail(data,data.focus,true)
	for mob in onscreen:
		if mob.get("trail") and mob.get("prefs",data.display)[7]==0:
			var pose:Dictionary = crowd.frame(mob,data.elapsed)
			if pose and mob.trail.due():
				mob.trail.capture(mob.pos-data.origin,mob.tint,[[0,pose.image,pose.rect]],trail_slots)
	for peer in data.get("players",[]):
		if peer.get("trail") and peer.get("prefs",data.display)[6]==0:
			sample_trail(peer,peer.pos,false)
	queue_redraw()

func sample_trail(unit:Dictionary,point:Vector2,leader:bool):
	var trail = unit.trail
	if not trail.due():
		return
	var parts:Array = unit.get("outfit" if leader else "parts",[])
	if not parts:
		parts = []
		var pose:Array
		var sheet:Texture2D
		if leader:
			var model:Dictionary = state.get("paused_model",state)
			var clip:Dictionary = clips[model.action]
			pose = clip.poses[leader_frame(model,clip)]
			sheet = textures[model.action]
		else:
			pose = player_clips[unit.player].poses[unit.frame]
			sheet = player_sheets[unit.player]
		for box in pose:
			parts.append([0,sheet,box])
	trail.capture(point-state.origin+Vector2.UP*unit.lift,unit.get("tint",Color.WHITE),parts,trail_slots)

static func leader_frame(model:Dictionary,clip:Dictionary) -> int:
	if model.has("body_frame"):
		return model.facing*int(clip.count)+model.body_frame
	return model.facing*int(clip.count)+floori(model.fraction*clip.count)%int(clip.count)

func draw_trail(trail,origin:Vector2):
	for frame in trail.frames:
		var tint:Color = trail.faded(frame)
		for layer in frame.layers:
			draw_texture_rect_region(layer[0],Rect2(origin+frame.point+MODEL_OFFSET+layer[1],layer[2].size),layer[2],tint)

var font := ThemeDB.fallback_font
const GOLD := Color("ffdf92")
const INK := Color("14191ce8")

func label(s:String,p:Vector2,sz:int,c:Color=Color.WHITE):
	var at := (p-Vector2(300,0)).round()
	draw_string_outline(font,at,s,HORIZONTAL_ALIGNMENT_CENTER,600,sz,5,Color("16120f"))
	draw_string(font,at,s,HORIZONTAL_ALIGNMENT_CENTER,600,sz,c)

func actor(key:String,pose:Array,p:Vector2,title:String,color:Color,remote:=false,tint:=Color.WHITE,lift:=0.0):
	if state.trial.actors or not textures.has("role_foot_shadow"):
		draw_set_transform(p,0,Vector2(1,0.32))
		draw_circle(Vector2.ZERO,25,Color(0,0,0,0.32))
		draw_set_transform(Vector2.ZERO)
	p.y -= lift
	var top := -88.0
	for r in pose:
		var size := Vector2(r[2],r[3])
		top = minf(top,r[5])
		draw_texture_rect_region(player_sheets[key] if remote else textures[key],Rect2(p+MODEL_OFFSET+Vector2(r[4],r[5]),size),Rect2(Vector2(r[0],r[1]),size),tint)
	label(title,p+Vector2(0,top-8),18,color)

# The shadow is a sibling of the lifted body, not a frame of the wearable art.
# Only the foot shadow participates in the character's status color group.
func role_shadow(point:Vector2,mounted:bool,tint:Color):
	var texture:Texture2D = textures.get("role_ride_shadow" if mounted else "role_foot_shadow")
	if texture:
		draw_texture(texture,point+Vector2(0,10)-texture.get_size()/2,Color.WHITE if mounted else tint)

func resident_shadow(at:Vector2,span:Vector2,tint:Color):
	draw_texture_rect(textures.role_foot_shadow,Rect2(at-span/2,span),false,tint)

# Sort on the sampled transform without changing any screen point. Keep
# an outfit together on equal depth and use live Y for a consistent tie.
# by_foot: map có vật đứng chung với người thì mọi mục xếp theo chỗ chân thật, owners cũng là chỗ chân.
static func order(units:Array,origin:Vector2,owners:Dictionary,by_foot:=false):
	var front := []
	for i in units.size():
		var row:Array = units[i]
		var layer:float = row[0].y
		if row.size()==3:
			var depth:float = row.pop_back()
			if not by_foot:
				layer = origin.y-depth
		elif by_foot and row[1] is Dictionary and row[1].has("foot"):
			layer = row[1].foot.y
		elif not by_foot and row[1] is Dictionary and row[1].has("depth"):
			layer = origin.y-row[1].depth
		elif row[1] is Dictionary and row[1].has("effect") and row[1].has("owner") and owners.has(row[1].owner):
			layer = origin.y-owners[row[1].owner]+(-0.09 if row[1].ground else 0.09)
		row.append(Vector3(layer,row[0].y,i))
		if row[1] is Dictionary and row[1].has("parts"):
			var upper := split_front(row)
			if upper:
				front.append([row[0],upper,Vector3(layer+(EFFECT_RANK+1)*0.01,row[0].y,i)])
	units.append_array(front)
	units.sort_custom(func(a,b): return a[2]<b[2])

# Unity draws a body effect at part rank 9 inside the role (EffectAnimation2D.cs:211,
# CharacterAnimation2D.cs:766, rank/1e6 against Y/1e4). Ranks above it, such as a
# swung weapon, stay in front of the effect. Rank 9 itself ties in Unity and stays behind.
const EFFECT_RANK := 9

static func split_front(row:Array) -> Dictionary:
	var model:Dictionary = row[1]
	var back := []
	var ahead := []
	var top := -88.0
	for part in model.parts:
		top = minf(top,part[2][5])
		if part[0]>EFFECT_RANK:
			ahead.append(part)
		else:
			back.append(part)
	if ahead.is_empty():
		return {}
	# The name is drawn once, after the front parts.
	var base := model.duplicate()
	base.parts = back
	base.unlabeled = true
	row[1] = base
	var upper := model.duplicate()
	upper.parts = ahead
	upper.top = top
	return upper

func _draw():
	if state.is_empty():
		return
	var trial:Dictionary = state.trial
	var focus:Vector2 = state.focus
	var origin:Vector2 = state.origin
	var area:Rect2 = state.area
	var model:Dictionary = state.get("paused_model",state)
	var action:String = model.action
	var elapsed:float = state.elapsed
	var title:String = state.title
	var prefs:Array = state.get("display",[])
	var units := []
	var owners := {}
	var attached:bool = not state.get("auras",[]).is_empty()
	var by_foot:bool = not state.get("scenery",[]).is_empty()
	Overlays.effects(units,state.get("auras",[]),origin)
	Overlays.effects(units,state.get("magic",[]),origin)
	if not trial.actors:
		# Body visibility never disables its separate ground shadow.
		var footprint:Texture2D = textures.get("role_foot_shadow")
		if footprint:
			for entry in onscreen:
				if entry.get("portal",false):
					continue
				var actor = entry.get("actor")
				# The area prefab retains its serialized sliced renderer dimensions.
				var zone:bool = actor is Array and actor.size()>3 and actor[3]=="zone"
				var span := Vector2(2.1,0.96) if zone else footprint.get_size()
				resident_shadow(entry.pos+Vector2(0,10),span,entry.get("tint",Color.WHITE))
		for peer in state.get("players",[]):
			role_shadow(peer.pos,peer.get("mounted",false),peer.get("tint",Color.WHITE))
		role_shadow(focus,state.get("mounted",false),state.get("tint",Color.WHITE))
	if not prefs or prefs[5]==0:
		if state.get("trail"):
			draw_trail(state.trail,origin)
		var outfit:Array = state.get("outfit",[])
		units.append([focus,null if not outfit else {"parts":outfit,"lift":state.get("lift",0.0),"title":title,"self":true,"tint":state.get("tint",Color.WHITE)}])
		if state.has("depth") and not trial.actors:
			units.back().append(state.depth)
			if attached and state.has("local_actor"):
				owners[state.local_actor] = origin.y-focus.y if by_foot else state.depth
	if trial.actors==50:
		for i in 49:
			var pos := focus + Vector2((i%10-4.5)*106,(floori(i/10.0)-2)*108)
			units.append([pos,i])
	if not trial.actors:
		if textures.has("selection") and state.get("selection")!=null:
			var ring:Texture2D = textures.selection
			draw_texture(ring,state.selection-ring.get_size()/2)
		for entry in state.get("players",[]):
			if not prefs or entry.get("prefs",prefs)[6]==0:
				if entry.get("trail"):
					draw_trail(entry.trail,origin)
				units.append([entry.pos,entry])
				if attached and entry.has("depth"):
					owners[entry.id] = origin.y-entry.pos.y if by_foot else entry.depth
		for entry in onscreen:
			if not prefs or entry.get("prefs",prefs)[7]==0 or entry.portal:
				if entry.get("trail"):
					draw_trail(entry.trail,origin)
				units.append([entry.pos,entry])
				if attached and not entry.portal and entry.has("depth") and entry.actor.size()==3:
					var owner:int = entry.actor[0] if entry.hostile else NPC_BASE+entry.actor[0]
					owners[owner] = origin.y-entry.pos.y if by_foot else entry.depth
	if state.has("scene_marks"):
		Overlays.marks(units,state.scene_marks,origin)
	for drop in state.get("loot",[]):
		units.append([drop.get("sort_at",drop.world),drop])
	order(units,origin,owners,by_foot)
	if by_foot:
		props.arrange(units)
	for entry in units:
		var u = entry[1]
		if u is Prop:
			props.draw(self,u)
		elif u is Dictionary and u.has("effect"):
			draw_effect(u,origin)
		elif u is Dictionary and u.has("scene_mark"):
			draw_rect(Overlays.bounds(entry[0],u),Overlays.MARK_TINT)
		elif u is Dictionary and u.has("world"):
			preload("drop_draw.gd").paint(self,u,textures)
		elif u is int:
			var anim:Dictionary = clips["MeleeWNormalStand"]
			var f:int = (u%8)*int(anim.count)+(floori(elapsed*10)+u)%int(anim.count)
			actor("MeleeWNormalStand",anim.poses[f],entry[0],"Khách",GOLD)
		elif u is Dictionary and u.has("parts"):
			var top:float = u.get("top",-88.0)
			var model_at:Vector2 = entry[0]+MODEL_OFFSET+Vector2.UP*u.get("lift",0.0)
			for part in u.parts:
				var box:Array = part[2]
				var span := Vector2(box[2],box[3])
				top = minf(top,box[5])
				var batch := shine.batch(u.get("id",0),part,model_at,u.get("tint",Color.WHITE))
				if batch:
					draw_multimesh(batch,part[1])
				else:
					draw_texture_rect_region(part[1],Rect2(model_at+Vector2(box[4],box[5]),span),Rect2(Vector2(box[0],box[1]),span),u.get("tint",Color.WHITE))
			if not state.get("role_headers",false) and not u.has("unlabeled"):
				label("" if prefs and prefs[3] and not u.has("self") else u.title,entry[0]+Vector2(0,top-8),18,Color("a8efff"))
		elif u is Dictionary and u.has("player"):
			actor(u.player,player_clips[u.player].poses[u.frame],entry[0],"" if state.get("role_headers",false) or (prefs and prefs[3]) else u.title,Color("a8efff"),true,u.get("tint",Color.WHITE),u.get("lift",0.0))
		elif u is Dictionary:
			var sample:Dictionary = crowd.frame(u,elapsed)
			if sample.is_empty():
				continue
			var rect:Array = sample.rect
			var size := Vector2(rect[2],rect[3])
			var where:Vector2 = entry[0]+MODEL_OFFSET+Vector2(rect[4],rect[5])
			draw_texture_rect_region(sample.image,Rect2(where,size),Rect2(Vector2(rect[0],rect[1]),size),u.get("tint",Color.WHITE))
		elif u==null:
			var clip:Dictionary = clips[action]
			var frame:int = leader_frame(model,clip)
			actor(action,clip.poses[frame],focus,"" if state.get("role_headers",false) else title,Color("a8efff"),false,state.get("tint",Color.WHITE),state.get("lift",0.0))

static func effect_position(effect:Dictionary,origin:Vector2) -> Vector2:
	var box:Array = effect.rect
	var factor:float = effect.get("scale",1.0)
	# Every Unity effect prefab, attached or free, holds its Model at (-160,-120).
	return origin+effect.point*Vector2(1,-1)-Vector2(0,effect.get("rise",0.0))+(Vector2(box[4],box[5])+MODEL_OFFSET)*factor

func draw_effect(effect:Dictionary,origin:Vector2):
	var box:Array = effect.rect
	var size := Vector2(box[2],box[3])
	var factor:float = effect.get("scale",1.0)
	var point := effect_position(effect,origin)
	draw_texture_rect_region(effect.image,Rect2(point,size*factor),Rect2(Vector2(box[0],box[1]),size),effect.tint)

static func whole(value) -> bool:
	return typeof(value) in [TYPE_INT,TYPE_FLOAT] and int(value)==value

static func valid_region(region,atlas:Vector2) -> bool:
	if not region is Array or region.size()!=6:
		return false
	for value in region:
		if not whole(value):
			return false
	return region[0]>=0 and region[1]>=0 and region[2]>0 and region[3]>0 and region[0]+region[2]<=atlas.x and region[1]+region[3]<=atlas.y

# Custom outfits contain one record per layer. A head or mount can
# arrive before the armor sprite. Bundled poses use one packed atlas.
func leader_visible(state:Dictionary) -> bool:
	if state.outfit:
		for part in state.outfit:
			if part.size()>=4 and part[3]==5 and part[1] is Texture2D and valid_region(part[2],part[1].get_size()):
				return true
		return false
	var model:Dictionary = state.get("paused_model",state)
	var action:String = model.get("action","")
	var clip:Dictionary = clips.get(action,{})
	var sheet:Texture2D = textures.get(action)
	if not sheet or clip.get("count",0)<=0 or not model.has_all(["facing","fraction"]):
		return false
	var frame:int = leader_frame(model,clip)
	var poses:Array = clip.get("poses",[])
	if frame<0 or frame>=poses.size() or not poses[frame]:
		return false
	for region in poses[frame]:
		if not valid_region(region,sheet.get_size()):
			return false
	return true
