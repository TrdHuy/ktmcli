extends RefCounted
const Buffers = preload("browser_buffers.gd")
const HUD := ["Joytick","Joytick_Click","Male_1","Avarta_Class","Background_Level","Bottom_Icon_KyNang","Bottom_Icon_NhanVat","Bottom_Icon_TuiDo"]
const ACTIONS := ["FreeNormalStand","FreeWalk","FreeRun","FreeAttack","MeleeWNormalStand","MeleeWWalk","MeleeWRun","MeleeWCut"]
var terrain := ZIPReader.new()
var visible := {}
var map_tiles := preload("map_tiles.gd").new()

func texture(zip:ZIPReader,key:String,entries:Dictionary={}):
	var image = picture(zip,key,entries)
	return ImageTexture.create_from_image(image) if image else null

func picture(zip:ZIPReader,key:String,entries:Dictionary={}):
	var image := Image.new()
	if (entries.has(key+".webp") if entries else zip.file_exists(key+".webp")):
		if image.load_webp_from_buffer(Buffers.read(zip,key+".webp"))!=OK:
			return null
	elif image.load_png_from_buffer(Buffers.read(zip,key+".png"))!=OK:
		return null
	return image

# Gói nhân vật nén ASTC 4x4 (KiemTheMobile#361): clip.astc chuẩn với đầu 16 byte, đi cùng texture.json. Số version là của
# định dạng, danh mục ghi số khác thì client dùng PNG.
const ASTC := "astc4x4"
const ASTC_VERSION := 1
const ASTC_HEAD := [0x13,0xAB,0xA1,0x5C,4,4,1]
const ASTC_SIDE := 2048

# GPU có giữ hình ở dạng ASTC không. Renderer Compatibility luôn báo lại đúng định dạng lúc tạo, kể cả khi driver không nhận
# ASTC và Godot đã giải nén ra RGBA. Số byte sau update() mới là của dữ liệu đã nạp: một ô 4x4 là 16 byte ASTC hoặc 64 byte RGBA.
# Số byte đó là của cả game, nên hình khác tạo hay bỏ đúng lúc này làm lệch một lần đo. Chỉ kết luận khi hai cỡ hình cùng ra đúng
# ASTC hoặc cùng ra đúng RGBA, còn lại thì đo lại. Hết lượt mà vẫn lệch thì dùng PNG.
const ASTC_PROBES := [[20,28],[44,12]]
const ASTC_TRIES := 8

func keeps_astc() -> bool:
	for turn in ASTC_TRIES:
		if turn:
			OS.delay_msec(1)
		var pixel := ASTC_PROBES.map(func(side): return float(astc_bytes(side[0],side[1]))/(side[0]*side[1]))
		if pixel==[1.0,1.0] or pixel==[4.0,4.0]:
			return pixel[0]==1.0
	return false

# Số byte GPU giữ thêm cho một hình ASTC cỡ này. ASTC 4x4 là một byte mỗi điểm ảnh.
func astc_bytes(width:int,height:int) -> int:
	var blocks := PackedByteArray()
	blocks.resize(width*height)
	var image := Image.create_from_data(width,height,false,Image.FORMAT_ASTC_4x4,blocks)
	# Hình luồng khác đang chờ được nạp hết ở đây, nếu không thì chúng nạp ngay giữa hai lần đọc.
	RenderingServer.force_sync()
	var used := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)
	var probe := ImageTexture.create_from_image(image)
	probe.update(image)
	return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)-used

# Byte ASTC đưa thẳng lên GPU, không giải nén. Trả null và ghi lý do khi gói sai.
# Gói nhiều tấm thì truyền tên tấm và phần texture.json của tấm đó.
func astc_texture(zip:ZIPReader,name:="clip",info=null) -> ImageTexture:
	if name=="clip" and zip.file_exists("texture.json"):
		info = JSON.parse_string(Buffers.read(zip,"texture.json").get_string_from_utf8())
	var wrong := ""
	if not info is Dictionary or not [info.get("version"),info.get("width"),info.get("height"),info.get("mipmaps")].all(integer):
		wrong = "texture.json"
	elif info.version!=ASTC_VERSION or not info.get("profile") is String or info.profile!=ASTC or info.mipmaps!=1:
		wrong = "profile"
	elif [info.width,info.height].any(func(side): return side<=0 or side>ASTC_SIDE or int(side)%4!=0):
		wrong = "size"
	var data := PackedByteArray() if wrong else Buffers.read(zip,name+".astc")
	if not wrong:
		var width := int(info.width)
		var height := int(info.height)
		if data.size()<16 or data.slice(0,7)!=PackedByteArray(ASTC_HEAD):
			wrong = "header"
		elif [data.decode_u32(7)&0xFFFFFF,data.decode_u32(10)&0xFFFFFF,data.decode_u16(13)|data[15]<<16]!=[width,height,1]:
			wrong = "header size"
		else:
			# Godot tự từ chối khi số byte không khớp kích thước.
			var image := Image.create_from_data(width,height,false,Image.FORMAT_ASTC_4x4,data.slice(16))
			var sheet := ImageTexture.create_from_image(image) if not image.is_empty() else null
			if sheet:
				return sheet
			wrong = "texture"
	print("ASTC_INVALID ",wrong)
	return null

func animations(path:String,full:bool) -> Dictionary:
	var zip := ZIPReader.new()
	if Buffers.open(zip,path)!=OK:
		return {}
	var metadata = JSON.parse_string(Buffers.read(zip,"index.json").get_string_from_utf8())
	var required:Array = ACTIONS if full else ACTIONS.slice(0,4)
	if not metadata is Dictionary or not metadata.has_all(required):
		return {}
	for name in required:
		if not metadata.has("Female-"+name):
			return {}
	if metadata.size()!=2*required.size():
		return {}
	# Gói ASTC (KiemTheMobile#361): texture.json có một mục cho mỗi tấm.
	var packed = JSON.parse_string(Buffers.read(zip,"texture.json").get_string_from_utf8()) if zip.file_exists("texture.json") else null
	var sheets := {}
	for key in metadata:
		var clip = metadata[key]
		if key.trim_prefix("Female-") not in ACTIONS or not clip is Dictionary or not clip.get("poses") is Array:
			return {}
		if not integer(clip.get("count")) or int(clip.count)<=0 or not integer(clip.get("period")) or int(clip.period)<=0:
			return {}
		if clip.poses.size()!=8*int(clip.count):
			return {}
		var sheet = astc_texture(zip,key,packed.get(key)) if packed is Dictionary else texture(zip,key)
		if not sheet:
			return {}
		if clip.has("layers"):
			if not clip.layers is Array or clip.layers.size()!=clip.poses.size():
				return {}
		var frame := -1
		for pose in clip.poses:
			frame += 1
			if not pose is Array or pose.is_empty():
				return {}
			if clip.has("layers"):
				var order = clip.layers[frame]
				if not order is Array or order.size()!=pose.size():
					return {}
				var previous := -1
				for layer in order:
					if not integer(layer) or layer<0 or layer<previous:
						return {}
					previous = int(layer)
			for r in pose:
				if not r is Array or r.size()!=6:
					return {}
				for value in r:
					if typeof(value) not in [TYPE_INT,TYPE_FLOAT]:
						return {}
				if r[0]<0 or r[1]<0 or r[2]<=0 or r[3]<=0 or r[0]+r[2]>sheet.get_width() or r[1]+r[3]>sheet.get_height():
					return {}
		sheets[key] = sheet
	zip.close()
	return {"clips":metadata,"textures":sheets}

# Progress is based on completed groups of work, not elapsed time.
# Leave the final 100% for activation of the validated set.
const CONFIG_GROUPS := 12

static func report_group(progress:Dictionary,done:int,index:=0,count:=1):
	var percent := floori(100.0*(done+float(index)/count)/CONFIG_GROUPS)
	var redraw:bool = percent>progress.percent
	if not redraw and (not progress.has("measure") or progress.measure.group==done):
		return
	if redraw:
		progress.percent = percent
	if progress.has("measure"):
		var clock := Time.get_ticks_usec()
		var measure:Dictionary = progress.measure
		var group:int = measure.group
		if group!=done:
			measure.times[group] = measure.elapsed+(clock-measure.clock)
			measure.elapsed = 0
			measure.group = done
		else:
			measure.elapsed += clock-measure.clock
		if redraw:
			await Engine.get_main_loop().process_frame
		measure.clock = Time.get_ticks_usec()
		return
	await Engine.get_main_loop().process_frame

func load_set(world:String,actors:String,progress:Dictionary) -> Dictionary:
	var data := animations(actors,true)
	if data.is_empty() or Buffers.open(terrain,world)!=OK:
		return {}
	await report_group(progress,1)
	data.effects = JSON.parse_string(Buffers.read(terrain,"effects.json").get_string_from_utf8())
	if not data.effects is Dictionary or not data.effects.get("buffs") is Dictionary or not data.effects.get("icons") is Dictionary:
		return {}
	if terrain.file_exists("stickers.png"):
		data.textures.stickers = texture(terrain,"stickers")
	if terrain.file_exists("config_back.png") or terrain.file_exists("config_back.webp"):
		data.textures.config_back = texture(terrain,"config_back")
		progress.background = data.textures.config_back
	# Absent from packs built before the login screen stopped borrowing map 6.
	if terrain.file_exists("login_scene.webp") or terrain.file_exists("login_scene.png"):
		data.textures.login_scene = texture(terrain,"login_scene")
	if terrain.file_exists("map_back.png") or terrain.file_exists("map_back.webp"):
		for key in ["map_back","map_track","map_fill","map_handle"]:
			data.textures[key] = texture(terrain,key)
			if not data.textures[key]:
				return {}
	data.textures.skill_icons = texture(terrain,"skill_icons")
	if not data.textures.skill_icons:
		return {}
	await report_group(progress,2)
	data.spells = JSON.parse_string(Buffers.read(terrain,"spells.json").get_string_from_utf8())
	if not data.spells is Dictionary:
		return {}
	for table in ["skills","curves","auto","enchant"]:
		if not data.spells.get(table) is Dictionary:
			return {}
	data.codes = {}
	if terrain.file_exists("codes.json"):
		var codes = JSON.parse_string(Buffers.read(terrain,"codes.json").get_string_from_utf8())
		if not codes is Dictionary or not codes.get("TCPCmdProtocolVer") is Dictionary:
			return {}
		data.codes = codes
	data.symbols = JSON.parse_string(Buffers.read(terrain,"symbols.json").get_string_from_utf8())
	if not data.symbols is Dictionary or not data.symbols.get("ids") is Dictionary or not data.symbols.get("names") is Dictionary:
		return {}
	await report_group(progress,3)
	data.items = JSON.parse_string(Buffers.read(terrain,"items.json").get_string_from_utf8())
	data.upgrades = JSON.parse_string(Buffers.read(terrain,"upgrades.json").get_string_from_utf8())
	if not data.upgrades is Dictionary or not data.upgrades.get("levels") is Dictionary or not data.upgrades.get("recipes") is Array or not data.upgrades.get("values") is Dictionary:
		return {}
	data.icons = JSON.parse_string(Buffers.read(terrain,"icons.json").get_string_from_utf8())
	if not data.items is Dictionary or not data.icons is Dictionary:
		return {}
	data.drop_pivots = {}
	if terrain.file_exists("drop_pivots.json"):
		var pivots = JSON.parse_string(Buffers.read(terrain,"drop_pivots.json").get_string_from_utf8())
		if not pivots is Dictionary:
			return {}
		for key in pivots:
			var p = pivots[key]
			if not data.icons.has(key) or not p is Array or p.size()!=2:
				return {}
			if typeof(p[0]) not in [TYPE_FLOAT,TYPE_INT] or typeof(p[1]) not in [TYPE_FLOAT,TYPE_INT]:
				return {}
			data.drop_pivots[key] = Vector2(p[0],p[1])
	var atlases := ["items1","items2"]
	if terrain.file_exists("items3.webp") or terrain.file_exists("items3.png"):
		atlases.append("items3")
	var sheets := atlases.duplicate()
	for optional in ["lucky","shells","skill_tree","crystals","enhance","refine","family","system_menu","advertise","bag_window","shop","tooltip","prayer","rounds","skill_bar","event_board","disconnect"]:
		if terrain.file_exists(optional+".webp"):
			sheets.append(optional)
	var sheet_index := 0
	for atlas in sheets:
		await report_group(progress,4,sheet_index,sheets.size())
		sheet_index += 1
		data.textures[atlas] = texture(terrain,atlas)
		if not data.textures[atlas]:
			return {}
	for box in data.icons.values():
		if not box is Array or box.size()!=5 or not integer(box[0]) or int(box[0])<1 or int(box[0])>atlases.size():
			return {}
		var image:Texture2D = data.textures["items%d"%int(box[0])]
		if box[1]<0 or box[2]<0 or box[3]<=0 or box[4]<=0 or box[1]+box[3]>image.get_width() or box[2]+box[4]>image.get_height():
			return {}
	var fallback:Array = data.icons.get("Icon/EquipIcon1.unity3d/hoicham",[])
	if fallback:
		var missing := AtlasTexture.new()
		missing.atlas = data.textures["items%d"%int(fallback[0])]
		missing.region = Rect2(fallback[1],fallback[2],fallback[3],fallback[4])
		data.textures["item_fallback"] = missing
	await report_group(progress,5)
	data.tables = tables(Buffers.read(terrain,"tables.json"))
	if data.tables.is_empty():
		return {}
	data.journal = journal(Buffers.read(terrain,"journal.json"))
	if data.journal.is_empty():
		return {}
	await report_group(progress,6)
	data.sounds = await preload("actor_animation.gd").new().load_sounds(terrain)
	if data.sounds.is_empty():
		return {}
	data.visuals = visuals(Buffers.read(terrain,"visuals.json"))
	if data.visuals.is_empty():
		return {}
	data.visuals.panels = preload("panel_layouts.gd").read(terrain)
	await report_group(progress,7)
	data.travel = JSON.parse_string(Buffers.read(terrain,"travel.json").get_string_from_utf8())
	if not valid_graph(data.travel):
		return {}
	await report_group(progress,8)
	# ZIPReader scans the central directory on each lookup. Reuse its names
	# only for this load, so switching packs cannot retain a stale index.
	var entries := {}
	for name in terrain.get_files():
		entries[name] = true
	for key in HUD:
		data.textures[key] = texture(terrain,key,entries)
		if not data.textures[key]:
			return {}
	var header_icons := ["selection","PK 1","PK 2","PK 3","PK 4","Icon_Doitruong","Icon_Doivien","Background_TheLuc","Avarta_ClassKhac","Scene_HPThumb","Scene_MPThumb"]
	header_icons.append_array(["PK_HoaBinh","PK_ToDoi","Pk_Bang","Pk_TatCa","Pk_ThienAc","Pk_Custom","Background_bg_thongtin","Icon_Infor","Line_Infor"])
	header_icons.append_array(["Loading_NhatDo","Loading_NhatDo_Load","btn_dung","btn_dung_active","Btn_Support_KhinhCong","Btn_Support_Thien","Icon_chat","Background_Chat"])
	for group in ["offices","mantles"]:
		for row in data.tables.get(group,[]):
			header_icons.append_array(row.SpriteNames)
	header_icons.append_array(["Enemy Icon", "GrowPoint Icon", "Leader Icon", "Monster Icon", "NPC Minimap", "Other Icon", "Teammate Icon", "Teleport Icon"])
	for series in [1001,1022,1002,1023,1003,1024]:
		for frame in range(1,21):
			header_icons.append("%d-%d"%[series,frame])
	for series in [3479,3481,3480,3482,3496,3498,3492,3494,3499,3500]:
		for frame in range(1,2 if series in [3479,3481] else 11):
			header_icons.append("%d-%d"%[series,frame])
	header_icons.append_array(["Brn_ngua2","btn_auto","Btn_GM","cham","Btn_gan","Bottom_Icon_HaoHuu","Bottom_Icon_NhiemVu","Bottom_Icon_KyNangSong","Bottom_Icon_BangHoi","Bottom_Icon_CaiDat","Bottom_Icon_GiaToc","Bottom_Icon_HopThu","Bottom_Icon_TimNguoiChoi_2","bottom_base","bottom_toggle","top_functions","recharge","daily","welfare","decoration","monthly","milestones","query_progress","bag_effects"])
	header_icons.append_array(["Btn_Haohuu","Btn_Haohuu_Active","Btn_Chan","Btn_Chan_Active","btn_kethu","btn_kethu_active","Btn_Prev","Btn_Prev_Disable","Btn_Next","Btn_Next_Disable"])
	header_icons.append_array(["team_Avatar","team_Background_Avatar","team_Btn_dongy","team_Btn_tuchoi"])
	header_icons.append_array(["team_Btn_ThanhVien","team_Btn_ThanhVien_Active","team_Btn_xinvaodoi","team_Btn_xinvaodoi_active","team_Icon_Doitruong"])
	header_icons.append_array(["team_Icon_Plus","team_Btn_TaoNhom","team_Btn_NhuongDoi","team_Btn_RoiNhom","team_Btn_TrucXuat"])
	header_icons.append_array(["team_Btn_Close","team_Input_Class","team_Input_Class_Active","team_Input_Name_Level","team_Background"])
	for key in ["Icon_BacKhoa","Icon_Bac","Icon_Gold","Icon_GoldKhoa","icon_tiencu"]:
		header_icons.append("token_"+key)
	for index in range(1,7):
		header_icons.append("token_icon_goi_%d"%index)
	header_icons.append_array(["Input_ThongBao","event_BXHTongKim","event_Icon_BxhMonphai","event_icon_chiencong"])
	header_icons.append_array(["auto_arrow","hand_skill"])
	header_icons.append("mini_frame")
	header_icons.append_array(["editor_Input","editor_Btn_close","editor_chep-do","editor_Btn_xacnhan","editor_Background"])
	header_icons.append_array(["role_foot_shadow","role_ride_shadow"])
	header_icons.append_array(["Background_name","Background_HP","Background_MP","Background_Physical","ExpBar","ExpBar_Thumb"])
	header_icons.append("submission")
	header_icons.append("resource_bonus")
	header_icons.append_array(["login_controls","challenge_glyphs"])
	var icon_index := 0
	for key in header_icons:
		await report_group(progress,9,icon_index,header_icons.size())
		icon_index += 1
		if key not in data.textures and entries.has(key+".png"):
			data.textures[key] = texture(terrain,key,entries)
			if not data.textures[key]:
				return {}
	await report_group(progress,10)
	for entry in data.visuals.portraits.values():
		var key:String = entry.SpriteName
		if key not in data.textures and entries.has(key+".png"):
			data.textures[key] = texture(terrain,key,entries)
			if not data.textures[key]:
				return {}
	await report_group(progress,11)
	for family in ["Metal","Wood","Water","Fire","Earth"]:
		for field in ["BigImage","SmallImage","NormalImage"]:
			var key:String = data.visuals.elements.get(family,{}).get(field,"")
			if key and entries.has(key+".png"):
				data.textures[key] = texture(terrain,key,entries)
				if not data.textures[key]:
					return {}
	return data

func welcome_art(path:String) -> Dictionary:
	var zip := ZIPReader.new()
	if Buffers.open(zip,path)!=OK:
		return {}
	if not zip.file_exists("role_intro_welcome.webp") or not zip.file_exists("role_intro_ok.png"):
		return {}
	return {"frame":texture(zip,"role_intro_welcome"),"ok":texture(zip,"role_intro_ok")}

func roster_art(path:String,animation:bool=true,cached:Dictionary={}) -> Dictionary:
	if cached and not animation:
		return {"skins":cached}
	var zip := ZIPReader.new()
	if Buffers.open(zip,path)!=OK:
		return {}
	var skins := cached
	if cached.is_empty():
		skins = {}
		for part in ["scene","logo","back","slot","picked","exit","enter","male","male_on","female","female_on","name","create"]:
			var key:String = "role_intro_"+part
			if zip.file_exists(key+".png"):
				var skin = texture(zip,key)
				if not skin:
					return {}
				skins[part] = skin
	if not animation:
		return {"skins":skins}
	# Gói mới có nhân vật uốn bằng shader; gói cũ hoặc bản mới bị hỏng thì lật khung như trước.
	var live := [preload("live_role.gd").read(zip,0),preload("live_role.gd").read(zip,1)]
	if live[0] and live[1]:
		return {"clips":live,"sheets":[live[0].image_body,live[1].image_body],"skins":skins}
	var clips = JSON.parse_string(Buffers.read(zip,"role_intro.json").get_string_from_utf8())
	if not clips is Array or clips.size()!=2:
		return {}
	var sheets := []
	for i in 2:
		var image = texture(zip,"role_intro_%d"%i)
		if not image or not valid_intro(clips[i],image.get_size()):
			return {}
		sheets.append(image)
	return {"clips":clips,"sheets":sheets,"skins":skins}

static func valid_intro(clip,extent:Vector2) -> bool:
	if not clip is Dictionary or not clip.get("frames") is Array:
		return false
	for key in ["first","repeat","scale"]:
		if typeof(clip.get(key)) not in [TYPE_INT,TYPE_FLOAT] or clip[key]<=0:
			return false
	if not integer(clip.get("start")) or not integer(clip.get("stop")):
		return false
	if clip.start<0 or clip.start>=clip.stop or clip.stop>clip.frames.size():
		return false
	for frame in clip.frames:
		if not frame is Array or frame.size()!=6:
			return false
		for value in frame:
			if typeof(value) not in [TYPE_INT,TYPE_FLOAT]:
				return false
		if frame[2]<=0 or frame[3]<=0 or not Rect2(Vector2.ZERO,extent).encloses(Rect2(frame[0],frame[1],frame[2],frame[3])):
			return false
	return true

func clear_tiles():
	visible.clear()
	map_tiles.clear()

func prepare_tile(id:int,onscreen:bool) -> bool:
	var data:PackedByteArray = map_tiles.read(terrain,id)
	if data.is_empty() or not onscreen:
		return not data.is_empty()
	# Decode into a private image off the rendering thread. Only publish
	# the GPU texture after joining and checking the archive is still active.
	var archive := terrain
	var generation := map_tiles.generation
	var image := Image.new()
	var job := WorkerThreadPool.add_task(image.load_webp_from_buffer.bind(data))
	while not WorkerThreadPool.is_task_completed(job):
		await Engine.get_main_loop().process_frame
	if WorkerThreadPool.wait_for_task_completion(job)!=OK or image.is_empty() or terrain!=archive or generation!=map_tiles.generation:
		return false
	visible[id] = ImageTexture.create_from_image(image)
	return true

func tiles(ids:Array,margin:Array=[]) -> Dictionary:
	var next := {}
	var active := map_tiles.warming
	if active and (WorkerThreadPool.is_task_completed(map_tiles.worker) or (active in ids and active not in margin)):
		var ready:Image = map_tiles.finish()
		if ready and active in ids:
			next[active] = ImageTexture.create_from_image(ready)
	for id in ids:
		if next.has(id):
			continue
		if visible.has(id):
			next[id] = visible[id]
		elif id in margin:
			map_tiles.begin(terrain,id)
		else:
			var image:Image = map_tiles.decode(terrain,id)
			if image:
				next[id] = ImageTexture.create_from_image(image)
	visible = next
	return next.duplicate()

static func integer(value) -> bool:
	return typeof(value) in [TYPE_INT,TYPE_FLOAT] and value==int(value)

func valid_graph(data) -> bool:
	if not data is Dictionary or not data.get("items") is Dictionary or not data.get("groups") is Dictionary:
		return false
	if not data.get("sets") is Array or not data.get("common") is Array:
		return false
	for indices in data.items.values():
		if not indices is Array:
			return false
		for index in indices:
			if not integer(index) or index<0 or index>=data.sets.size():
				return false
	for group in data.sets+[data.common]:
		if not group is Array:
			return false
		for link in group:
			if not link is Array or link.size()!=7:
				return false
			for value in link:
				if not integer(value):
					return false
			if link[6] not in [1.0,10.0,100.0]:
				return false
	return true

static func tables(bytes:PackedByteArray) -> Dictionary:
	var records = JSON.parse_string(bytes.get_string_from_utf8())
	if not records is Dictionary:
		return {}
	for name in ["maps","atlas","colonies","cross","titles","ranks","trades"]:
		if not records.get(name) is Dictionary:
			return {}
	for name in ["offices","mantles"]:
		if not records.get(name) is Array:
			return {}
	if records.maps.is_empty() or not records.trades.get("TotalRecipe") is Array:
		return {}
	return records

static func visuals(bytes:PackedByteArray) -> Dictionary:
	var records = JSON.parse_string(bytes.get_string_from_utf8())
	if not records is Dictionary:
		return {}
	for key in ["portraits","factions","effects","elements","circle","monsters","actions","cues","glow"]:
		if not records.get(key) is Dictionary:
			return {}
	if not records.get("prayers") is Array or not records.get("clips") is Array:
		return {}
	if not records.monsters.get("Monsters") is Dictionary or not records.actions.get("ResDatas") is Dictionary:
		return {}
	return records

func switch_images(path:String,count:int) -> bool:
	var candidate := ZIPReader.new()
	if count<=0 or Buffers.open(candidate,path)!=OK:
		return false
	for i in range(1,count+1):
		if not candidate.file_exists("t%d.webp"%i):
			candidate.close()
			return false
	terrain = candidate
	clear_tiles()
	return true

func unit_clip(path:String) -> Dictionary:
	var zip := ZIPReader.new()
	if Buffers.open(zip,path)!=OK:
		return {}
	var frames = JSON.parse_string(Buffers.read(zip,"poses.json").get_string_from_utf8())
	var atlas = astc_texture(zip) if zip.file_exists("clip.astc") else texture(zip,"clip")
	zip.close()
	if not atlas or not frames is Array or frames.is_empty():
		return {}
	for rect in frames:
		if not rect is Array or rect.size()!=6:
			return {}
		for n in rect:
			if not integer(n):
				return {}
		if rect[0]<0 or rect[1]<0 or rect[2]<=0 or rect[3]<=0:
			return {}
		if rect[0]+rect[2]>atlas.get_width() or rect[1]+rect[3]>atlas.get_height():
			return {}
	return {"frames":frames,"image":atlas}

# Mép dưới của phần nhìn thấy, thấp nhất trong mọi khung, tính từ điểm đặt như số thứ sáu của khung. Khung hình còn chừa chỗ cho quầng sáng
# nhạt dần, nên đáy khung thấp hơn đáy hình người chơi thấy. Điểm mờ hơn một phần tư coi như không thấy. Trả null khi không đọc được hình.
const SEEN := 64

func visible_low(path:String,frames:Array):
	var zip := ZIPReader.new()
	if Buffers.open(zip,path)!=OK:
		return null
	var image = null
	if zip.file_exists("clip.astc"):
		var data := Buffers.read(zip,"clip.astc")
		image = Image.create_from_data(data.decode_u16(7),data.decode_u16(10),false,Image.FORMAT_ASTC_4x4,data.slice(16))
		if image.decompress()!=OK:
			image = null
	else:
		image = picture(zip,"clip")
	zip.close()
	if not image:
		return null
	image.convert(Image.FORMAT_RGBA8)
	var pixels:PackedByteArray = image.get_data()
	var low = null
	for box in frames:
		for y in range(int(box[3])-1,-1,-1):
			var from:int = (int(box[1]+y)*image.get_width()+int(box[0]))*4+3
			if range(from,from+int(box[2])*4,4).any(func(at): return pixels[at]>=SEEN):
				low = box[5]+y+1 if low==null else maxf(low,box[5]+y+1)
				break
	return low

static func journal(bytes:PackedByteArray) -> Dictionary:
	var data = JSON.parse_string(bytes.get_string_from_utf8())
	if not data is Dictionary:
		return {}
	for category in ["tasks","schedule"]:
		if not data.get(category) is Dictionary:
			return {}
		for key in data[category]:
			var row = data[category][key]
			if not row is Dictionary or str(int(row.get("ID",-1)))!=key:
				return {}
			if category=="schedule" and (not row.get("Time") is Array or not row.has("State")):
				return {}
	return data

func component(path:String) -> Dictionary:
	var zip := ZIPReader.new()
	if Buffers.open(zip,path)!=OK:
		return {}
	var rows = JSON.parse_string(Buffers.read(zip,"parts.json").get_string_from_utf8())
	var sheet = astc_texture(zip) if zip.file_exists("clip.astc") else texture(zip,"clip")
	zip.close()
	if not sheet or not rows is Array or not rows or rows.size()>2048:
		return {}
	var frames := {}
	for row in rows:
		if not row is Array or row.size()!=8 or not row.all(integer):
			return {}
		if row[0]<0 or int(row[1]) not in [0,1,5,6,7,8,9,12,13,14,16]:
			return {}
		if row[2]<0 or row[3]<0 or row[4]<=0 or row[5]<=0:
			return {}
		if row[2]+row[4]>sheet.get_width() or row[3]+row[5]>sheet.get_height():
			return {}
		var id := int(row[0])
		if not frames.has(id):
			frames[id] = {}
		if frames[id].has(int(row[1])):
			return {}
		frames[id][int(row[1])] = row.slice(2)
	return {"frames":frames,"image":sheet}
