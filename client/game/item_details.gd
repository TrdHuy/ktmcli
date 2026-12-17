extends "res://game/rating.gd"

const Spells = preload("res://game/spells.gd")
const Effects = preload("res://game/effect_text.gd")
const SET_SLOTS := ["Head","Body","Belt","Weapon","Foot","Cuff","Amulet","Ring","Necklace","Pendant"]
const Dates = preload("res://game/math/values.gd")
const Format = preload("res://game/tasks.gd")
const Refine = preload("res://game/crystals.gd")
const POSITIONS := [3,3,3,1,7,8,6,4,2,0,5,9,10,11,12,13,14,15,16]
const TYPES := ["Chưa mở","Vũ Khí","Vũ Khí","Áo","Nhẫn","Hạng Liên","Phù","Giày","Lưng","Mũ","Tay","Bội","Ngựa","Mặt Nạ","Mật Tịch","Trận pháp","Ấn","Phi Phong","Quan Ấn"]
const ELEMENTS := ["Vô","Kim","Mộc","Thủy","Hỏa","Thổ"]
const HUES := ["ffffff","ffff1a","00ff00","8abdff","ffac47","c8bcbc"]
const RESISTS := ["ngũ hành tương ứng","độc công","lôi công","hỏa công","vật công","băng công"]
const RECOMMEND := {1:"12345",2:"12345",3:"34251",4:"25413",5:"34251",6:"53124",7:"53124",8:"25413",9:"12345",10:"41532",11:"41532"}
const Equipment = preload("res://game/equipment.gd")
const SLOT_NAMES := ["Mũ","Áo","Lưng","Vũ Khí","Giày","Tay","Phù","Nhẫn","Hạng Liên","Bội","Ngựa","Mặt Nạ","Mật Tịch","Trận pháp","Ấn","Phi Phong","Quan Ấn"]
const COINS := ["Bạc khóa","Bạc","Đồng","Đòng khóa"]
var suites := {}
const Core = preload("res://infra/network/driver/core_mode.gd")
# ktmcore/gameplay: tooltips come from ktmcore gameplay/item_details
# ItemDetails. The host adds the card color and the actions.
var mirror := Core.create("gameplay",&"KtmItemDetails")
var detail_rating:RefCounted
var spell_data = null
var spell_book:RefCounted

func native() -> bool:
	return mirror!=null and Core.mode("gameplay")=="native"

# The spell book for the tooltip's skill lines, loaded once per data table.
func core_spells(context:Dictionary) -> RefCounted:
	var data = context.get("spells",{})
	if not data is Dictionary or not data.has("skills") or not data.has("curves"):
		return null
	if not is_same(data,spell_data):
		spell_data = data
		spell_book = Spells.new(data).core_book()
	return spell_book

func finish(card:Dictionary) -> Dictionary:
	card.color = Color(COLORS.get(card.quality,"ffffff"))
	return card
var markup := RegEx.create_from_string("<[a-zA-Z/].*?>")
var unsupported := RegEx.create_from_string("<(?!/color>|color=(?:#[0-9a-fA-F]{6}(?:[0-9a-fA-F]{2})?|[a-zA-Z]+)>)[a-zA-Z/].*?>")

static func slot_name(slot:int) -> String:
	return SLOT_NAMES[slot] if slot>=0 and slot<SLOT_NAMES.size() else TYPES[0]

static func type_name(detail:int) -> String:
	return TYPES[detail] if detail>=0 and detail<TYPES.size() else TYPES[0]

static func compare_slot(detail:int) -> int:
	return POSITIONS[detail] if detail>=0 and detail<POSITIONS.size() else 3

static func currency(unit:int) -> String:
	return COINS[unit] if unit>=0 and unit<COINS.size() else "Unknow"

static func sex_name(value:int) -> String:
	return ["Nam","Nữ"][value] if value in [0,1] else "Không rõ"

static func price(row:Dictionary,item:Dictionary,items:Dictionary,shop:Dictionary) -> String:
	if not shop:
		return "Giá bán: %s %s"%[Format.money(maxi(0,int(item.Price)/2)),COINS[0 if row[10]==1 else 1]]
	var listing:Dictionary = shop.listing
	if listing.get(10,0)>0:
		return "Giá mua: %d Bang cống"%listing[10]
	if listing.get(11,0)>0:
		var token:Dictionary = items.get(str(listing[11]),{})
		return "Giá mua: %d %s"%[listing[12],token.Name] if token else ""
	var unit:int = shop.currency
	var cost:int = listing.get(12,0) if unit in [2,3] else item.Price
	return "Giá mua: %s %s"%[Format.money(maxi(0,cost)),currency(unit)]

static func byline(params:Dictionary,shop:Dictionary,context:Dictionary) -> Dictionary:
	if params.get(3):
		return {"author":params[3]}
	var offer:Dictionary = shop.get("listing",{})
	var reputation:int = offer.get(5,0)
	var rank:int = offer.get(6,0)
	if reputation>0 and rank>0:
		for group in context.get("reputation",[]):
			if group.Id!=reputation/100:
				continue
			for category in group.Class:
				if category.Id!=reputation%100:
					continue
				for tier in category.Level:
					if tier.Id==rank:
						var text:String = "Danh vọng %s (Cấp %d) - %s"%[category.Name,rank,tier.Name]
						var entries = context.get("standing")
						if entries is Array:
							for row in entries:
								if row[1]==reputation:
									return {"author":text,"unmet":row[2]<rank}
						return {"author":text,"unmet":true}
	var honor:int = offer.get(8,0)
	if honor>0:
		var levels:Array = context.get("mantles",[])
		var amount := Vector2(Vector2(context.get("wealth",0),0).x/10000.0,0).x
		var best := -1
		# Rank is the original list index of the highest eligible threshold.
		for i in levels.size():
			if levels[i].RoleValue<=amount and (best<0 or levels[i].RoleValue>levels[best].RoleValue):
				best = i
		return {"author":"Vinh dự tài phú cấp %d"%honor,"unmet":best+1<honor}
	return {"author":""}

static func recommended(detail:int,series:int) -> int:
	if series<1 or series>5 or not RECOMMEND.has(detail):
		return 0
	return int(RECOMMEND[detail][series-1])

func requirement(caption:String,value:String,met:bool) -> Array:
	return colored_row(caption+": "+(value if met else tinted(value,"5d8bda")))

func requirements(item:Dictionary,context:Dictionary,lines:Array):
	lines.append(["Yêu cầu trang bị:","057aff"])
	var values := {}
	for req in item.get("ListReqProp",[]):
		var value:int = req.ReqPropValue
		values[int(req.ReqPropType)] = value
		match int(req.ReqPropType):
			5:
				lines.append(requirement("Yêu cầu cấp độ",str(value),context.get("level",0)>=value))
			8:
				var sex := sex_name(value)
				lines.append(requirement("Giới tính",sex,context.get("sex",-1)==value))
	var faction:Dictionary = context.get("factions",{}).get(str(values.get(6,-1)),{})
	if faction:
		lines.append(requirement("Yêu cầu phái",faction.Name,context.get("faction",-1)==faction.ID))
		var route:Dictionary = faction.Subs.get(str(values.get(1,-1)),{})
		if route:
			lines.append(requirement("Yêu cầu nhánh",route.Name,context.get("route",-1)==route.ID))
		var element:int = values.get(7,-1)
		if element!=-1:
			var index := element if element in [1,2,3,4,5] else 0
			var hue:String = HUES[index] if faction.Elemental==element else "5d8bda"
			lines.append(colored_row("Yêu cầu ngũ hành: "+tinted(ELEMENTS[index],hue)))

static func lifetime(milliseconds:int) -> String:
	var seconds := milliseconds/1000
	if seconds<=3600:
		return "dưới 1 giờ"
	if seconds<86400:
		return "%d giờ"%(seconds/3600)
	return "%d ngày"%(seconds/86400)

func property_text(name:String,values:Array,series:int,symbols:Dictionary,colored:=false) -> String:
	if name=="damage_series_resist":
		return "Kháng %s: %s"%[RESISTS[series],values[0]]
	return format_property(name,values,symbols,colored)

func format_property(name:String,values:Array,symbols:Dictionary,colored:bool) -> String:
	var record:Dictionary = symbols.get("names",{}).get(name,{})
	if record.is_empty():
		return "Symbol Not Found :"+name
	var text:String = record.Description if colored else markup.sub(record.Description,"",true)
	for i in values.size():
		text = text.replace("{%d}"%i,str(values[i]))
	return text

static func arguments(values:Array) -> Array:
	return ["%+d"%values[0],Effects.argument("1/18",values,{}),values[2]]

static func scale_roll(base:Dictionary,upgraded:Dictionary,field:String,roll:int) -> int:
	if roll==-1:
		return 0
	var span := int(base[field+"Max"])-int(base[field+"Min"])
	var percent := roll*100/span if span else 0
	var start := int(upgraded[field+"Min"])
	return start+((int(upgraded[field+"Max"])-start)*maxi(0,percent))/100

func activation(item:Dictionary,series:int,context:Dictionary,has_rolls:bool,count:int,lines:Array) -> int:
	var slots := Equipment.activation(Equipment.slot(item.DetailType))
	if not slots:
		return -1
	var needed:int = Equipment.FED_BY[series]
	var target:String = " ("+ELEMENTS[needed]+")" if needed else ""
	var faction:Dictionary = context.get("factions",{}).get(str(context.get("faction",-1)),{})
	var active := 0
	var names := PackedStringArray()
	for slot in slots:
		var equipped:Dictionary = context.worn.get(slot,{})
		var matched := Equipment.fits(Equipment.FEEDS,equipped.get(13,0),series)
		active += int(matched)
		names.append(tinted(slot_name(slot)+target,"ffff05" if matched else "c2c2c2"))
	# The unrolled preview highlights matching slots but reports zero active.
	var own:int = faction.get("Elemental",0) if has_rolls else 0
	var matches:bool = Equipment.fits(Equipment.FEEDS,own,series) or (has_rolls and context.unlock)
	active += int(matches)
	names.append(tinted("Nhân vật"+target,"ffff05" if matches else "c2c2c2"))
	lines.append(["Kích hoạt ngũ hành: (%d/%d)"%[active if has_rolls else 0,count],"057aff"])
	lines.append(colored_row(" - ".join(names)))
	return (count if context.unlock else active) if has_rolls else 0

func attributes(item:Dictionary,row:Dictionary,symbols:Dictionary,series:int,context:Dictionary,lines:Array):
	var generated = context.get("generated",{}).get(row[1])
	var has_rolls:bool = row.get(8)!=null and row[8]!=""
	if has_rolls and not generated is Dictionary:
		return
	for group in [["ListBasicProp",1,"05ffe6"],["GreenProp",5,"2df600"],["HiddenProp",7,"c2c2c2"]]:
		var props:Array = item.get(group[0],[]).duplicate()
		if group[1]==5 and not has_rolls:
			lines.append(["","ffffff"])
		if props.is_empty():
			continue
		props.sort_custom(func(a,b):return a.Index<b.Index)
		var count:int = props.size()
		var offsets := []
		if has_rolls:
			count = mini(count,generated.get(group[1],0))
			if count<=0:
				continue
			var values = generated.get(group[1]+1)
			if not values is Array or values.size()<3*count:
				continue
			offsets = values
			if group[1]==5:
				lines.append(["","ffffff"])
		var active := 0
		if group[1]==7:
			active = activation(item,series,context,has_rolls,count,lines)
			if active<0:
				continue
		for i in count:
			var prop:Dictionary = props[i]
			var args := [0,0,0]
			var name:String
			var bounds := ""
			if group[1]==1:
				name = prop.BasicPropType
				for k in 3:
					var offset:int = offsets[3*i+k] if has_rolls else 0
					if offset!=-1:
						args[k] = int(prop["BasicPropPA%dMin"%(k+1)])+offset
				args = arguments(args)
			else:
				name = prop.MagicName
				var base := modifier(prop)
				var upgraded:Dictionary = modifiers.get(name,{}).get(int(prop.MagicLevel)+int(row[4]),{})
				if not upgraded or (has_rolls and not base):
					continue
				if has_rolls:
					for k in 3:
						args[k] = scale_roll(base,upgraded,"MA%d"%(k+1),offsets[3*i+k])
					if group[1]==7 and (name.contains("_resisttime") or name.contains("_resistrate")):
						args[0] = -args[0]
					args = arguments(args)
					bounds = " "+tinted("(%d - %d)"%[upgraded.MA1Min,upgraded.MA1Max],"ff4de4")
				else:
					args = arguments([upgraded.MA1Min,upgraded.MA2Min,upgraded.MA3Min])
					args[0] += " đến %d"%upgraded.MA1Max
			var hidden:bool = group[1]==7
			var available:bool = not hidden or active>0
			var label := property_text(name,args,series,symbols,available or not has_rolls)
			if label.begins_with("Symbol Not Found :"):
				lines.append([label,"ffffff"])
				continue
			lines.append(colored_row(label+bounds,"2df600" if hidden and available else group[2]))
			if hidden and available:
				active -= 1
		if group[1]==5:
			lines.append(["","ffffff"])

func enhancement(item:Dictionary,forge:int,series:int,symbols:Dictionary,lines:Array):
	if item.DetailType<1 or item.DetailType>11 or not item.get("ListEnhance"):
		return
	var maximum := 0
	for step in item.ListEnhance:
		maximum = maxi(maximum,step.EnhTimes)
	lines.append(["","ffffff"])
	lines.append(["Cường hóa: (%d/%d)"%[forge,maximum],"057aff"])
	for step in item.ListEnhance:
		var name:String = step.EnhMAName
		var value:int = step.EnhMAPA1Min
		if name.contains("_resisttime") or name.contains("_resistrate"):
			value = -value
		var args := arguments([value,step.EnhMAPA2Min,step.EnhMAPA3Min])
		if not symbols.get("names",{}).has(name):
			lines.append(["Symbol Not Found :"+name,"ffffff"])
			continue
		var reached:bool = forge>=step.EnhTimes
		if name=="ignoreresist_p":
			args = [element_text(series) if reached else ELEMENTS[series],args[0]]
		var prefix := "(+%d) "%step.EnhTimes
		if step.EnhTimes<10 and maximum>=10:
			prefix += "  "
		var text := format_property(name,args,symbols,reached)
		lines.append(colored_row(prefix+text,"2df600" if reached else "c2c2c2"))

func signet(params:Dictionary,series:int,lines:Array):
	# Both tracks share a single parse in the original tooltip. Keep the fields
	# parsed before an incomplete pair and default the rest to zero.
	var ranks := [0,0]
	var progress := [0,0]
	var required := [0,0]
	for i in 2:
		var pair := signet_fields(params,i)
		if pair.is_empty():
			break
		ranks[i] = pair[0]
		if pair.size()<2:
			break
		progress[i] = pair[1]
		required[i] = levels.get(str(ranks[i]),{}).get("UpgardeExp",0)
	for i in 2:
		if i:
			lines.append(["","ffffff"])
		var label := "Nhược hóa" if i else "Cường hóa"
		var amount := "(Luyện thành: %d/%d)"%[progress[i],required[i]]
		lines.append(colored_row(tinted(label+" ngũ hành tương khắc:","58e600")+" "+tinted("%+d"%ranks[i],"ffdd1f")+" "+tinted(amount,"1ffff8")))
		if series:
			var target:int = Equipment.DEFEATED_BY[series] if i else Equipment.DEFEATS[series]
			var effect := "Giảm thiểu hiệu quả khắc chế của " if i else "Tăng cường hiệu quả khắc chế đối với "
			lines.append(colored_row("  "+effect+tinted("Môn phái hệ "+element_text(target),HUES[target])))

func setup(data:Dictionary):
	super.setup(data)
	suites.clear()
	for record in data.get("sets",[]):
		suites.get_or_add(int(record.SuiteID),record)
	if mirror:
		detail_rating = ClassDB.instantiate(&"KtmRating") as RefCounted
		detail_rating.configure(data)
		mirror.configure(data.get("sets",[]),levels)

func suite(item:Dictionary,items:Dictionary,symbols:Dictionary,context:Dictionary,lines:Array):
	var id := int(item.get("SuiteID",0))
	if id<=0 or not suites.has(id):
		return
	var record:Dictionary = suites[id]
	var active := {}
	var count := 0
	# Set totals count every equipped item below 100. Named slots only
	# determine the highlights, even when the total exceeds three.
	for key in context.get("owned",context.worn):
		var slot:int = key.get(3,0) if key is Dictionary else key
		var piece:Dictionary = key if key is Dictionary else context.worn[slot]
		if slot>=0 and slot<100 and items.get(str(piece[2]),{}).get("SuiteID",0)==id:
			count += 1
			active[slot] = true
	lines.append(["","ffffff"])
	lines.append(["%s(%d/3)"%[record.Name,count],"6060ff"])
	for slot in SET_SLOTS.size():
		var title:String = record.get(SET_SLOTS[slot],"")
		if title!="":
			lines.append([title,"fff200" if active.has(slot) else "c2c2c2"])
	for i in mini(record.ListActive.size(),2):
		var effect:Dictionary = record.ListActive[i]
		var name:String = effect.SuiteName
		var first := int(effect.SuiteMAPA1)
		if name.contains("_resisttime") or name.contains("_resistrate"):
			first = -first
		var values := ["%+d"%first,int(effect.SuiteMAPA2),int(effect.SuiteMAPA3)]
		var text := format_property(name,values,symbols,true) if symbols.get("names",{}).has(name) else ""
		lines.append(colored_row("(%d cái)"%(i+2)+text,"2df600" if count>=i+2 else "c2c2c2"))

func mount(item:Dictionary,row:Dictionary,symbols:Dictionary,series:int,context:Dictionary,lines:Array):
	if row.get(8)!=null and row[8]!="":
		attributes({"ListBasicProp":item.get("ListBasicProp",[])},row,symbols,series,context,lines)
	lines.append(["Thuộc tính thú cưỡi:","057aff"])
	for prop in item.get("RiderProp",[]):
		var values := [int(prop.RidePropPA1Min),int(prop.RidePropPA2Min),int(prop.RidePropPA3Min)]
		var text := format_property(prop.RidePropType,values,symbols,true)
		lines.append(colored_row(text,"05ffe6" if symbols.get("names",{}).has(prop.RidePropType) else "ffffff"))
	lines.append(["","ffffff"])

func book_attributes(item:Dictionary,row:Dictionary,params:Dictionary,context:Dictionary,lines:Array):
	var rolled:bool = row.get(8)!=null and row[8]!=""
	var offsets := []
	var level := 1
	var exp := "0"
	var limit := "240" if item.Level>1 else "200"
	if rolled:
		var generated = context.get("generated",{}).get(row[1])
		if not generated is Dictionary or not generated.get(3,false) or not params.has(0):
			return
		if not generated.get(4) is Array or generated[4].size()<4:
			return
		offsets = generated[4]
		level = int(params[0])
		exp = str(params.get(1,""))
		limit = str(params.get(2,""))
	lines.append(colored_row("Cấp: "+tinted(str(level),"ffda05")))
	var progress := "%s/%s"%[exp,limit]
	lines.append(["Luyện: "+progress,"ffffff"] if progress.contains("<") else colored_row("Luyện: "+tinted(progress,"ffda05")))
	lines.append(["","ffffff"])
	lines.append(["Thuộc tính cơ bản:","057aff"])
	for i in 4:
		var key:String = ["Str","Dex","Vit","Eng"][i]
		var title:String = ["Sức","Thân","Ngoại","Nội"][i]
		var low := int(item.BookProperty.get(key+"InitMin",0)/100.0)
		var value := ""
		if rolled and offsets[i]!=-1:
			value = "%+d"%(low+int(offsets[i])+int(item.FightPower)*level)
		elif not rolled and low>0:
			var high := int(item.BookProperty.get(key+"InitMax",0)/100.0)
			value = "%+d đến %d"%[low,high]
		if value!="":
			lines.append(colored_row(tinted(title+":","93f500")+" "+tinted(value,"ffda05")))

func special_skills(item:Dictionary,symbols:Dictionary,context:Dictionary,lines:Array):
	var data:Dictionary = context.get("spells",{})
	if not data.has("skills") or not data.has("curves"):
		return
	var spells := Spells.new(data)
	var support := spells.support(context.get("learned",[]),context.get("faction",0),context.get("route",0))
	if item.DetailType==14:
		for i in range(1,5):
			var id := int(item.BookProperty.get("SkillID%d"%i,-1))
			var skill := spells.skill(id)
			if skill.is_empty():
				continue
			lines.append(["","ffffff"])
			lines.append(colored_row(tinted("Kỹ năng %d: "%i+tinted(skill.Name,"f5e400"),"057aff")))
			lines.append(["","ffffff"])
			lines.append(colored_row(skill.FullDesc,"b8f2ff"))
			for level in [1,10]:
				lines.append(["","ffffff"])
				lines.append(["[Cấp %d]"%level,"00f2fa"])
				skill_lines(skill,spells.properties(id,level),level,spells,symbols,lines,support)
			lines.append(["","ffffff"])
	else:
		lines.append(["Hiệu quả trận pháp:","ff0ad2"])
		for level in [1,5]:
			if level==1:
				lines.append(["Cấp 1","52f1ff"])
			else:
				lines.append(["","ffffff"])
				lines.append(colored_row(tinted("Cấp 5","52f1ff")+" [<color=red>Cấp cao nhất</color>]"))
			for entry in [["NearbyZhenSkill","Hiệu quả toàn bản đồ"],["ZhenSkillID","Hiệu quả lân cận"]]:
				var id := int(item.get(entry[0],-1))
				var skill := spells.skill(id)
				if skill:
					lines.append([entry[1],"3aff33"])
					skill_lines(skill,spells.properties(id,level),level,spells,symbols,lines,support)

# Keep the plain label available to non-visual consumers. Only catalog templates
# supply inline colors, never seller captions, chat or player names.
func colored_row(text:String,tint:="ffffff") -> Array:
	text = text.replace("<enter>","\n").replace("<br>","\n").replace("<color>","</color>")
	var plain := markup.sub(text,"",true)
	if text.contains("<color="):
		# Keep the same label when an item has a malformed tag next to valid colors.
		text = unsupported.sub(text,"",true)
		return [plain,tint,text]
	return [plain,tint]

static func tinted(text:String,tint:String) -> String:
	return "<color=#%s>%s</color>"%[tint,text]

static func element_text(series:int) -> String:
	var i := series if series in [1,2,3,4,5] else 0
	return tinted(ELEMENTS[i],["cccccc","ffe552","77ff33","61d7ff","ff4242","debba0"][i])

func skill_lines(skill:Dictionary,props:Dictionary,level:int,spells:Spells,symbols:Dictionary,lines:Array,support:Dictionary={},child:=false,chain:Array=[],preview:=false):
	var start := lines.size()
	var bonus:Dictionary = support.get(int(skill.get("ID",0)),{})
	if bonus and not preview:
		props = props.duplicate()
		Spells.merge_values(props,bonus.props)
	var additions := {}
	var by_name := {}
	for key in props:
		var name:String = symbols.get("ids",{}).get(str(key),{}).get("SymbolName","")
		if name!="":
			by_name[name] = props[key].values
	if not child:
		if by_name.has("skill_cost_v"):
			lines.append(colored_row(property_text("skill_cost_v",by_name.skill_cost_v,0,symbols,true),"3d9eff"))
		var radius:Array = by_name.get("skill_attackradius",[int(skill.get("AttackRadius",0))])
		if radius[0]>0:
			lines.append(colored_row(property_text("skill_attackradius",radius,0,symbols,true),"3d9eff"))
	for key in props:
		var name:String = symbols.get("ids",{}).get(str(key),{}).get("SymbolName","")
		var values:Array = props[key].values
		var text := ""
		match name:
			"skill_statetime","missile_lifetime_v":
				if name=="missile_lifetime_v" or (not child and values[0]>0):
					text = property_text(name,[Effects.argument("0/18",values,{})],0,symbols,true)
			"missile_hitcount","skill_maxmissile":
				text = property_text(name,values,0,symbols,true)
			"missile_ablility","missile_speed_v","missile_range","skill_attackradius":
				if preview:
					text = property_text(name,[values[2] if name=="missile_range" else values[0]],0,symbols,true)
			"skill_cost_v":
				continue
			"skill_param1_v":
				if skill.RawPropertiesConfig=="miyingzong":
					text = "Cự ly di chuyển tối đa: "+tinted(str(values[0]),"ffff1a")
			"seriesdamage_r":
				var series := int(skill.get("ElementalSeries",0))
				var element := element_text(series)
				text = property_text(name,[values[0],element],0,symbols,true)
			"addedwith_enemycount":
				lines.append(colored_row(property_text(name,[values[2],values[1]],0,symbols,true),"ffffff"))
				var link := Vector2i(key,values[0])
				if spells.skill(link.y) and not chain.has(link):
					# The child supplies the properties, the parent supplies its elemental context.
					skill_lines(skill,spells.properties(link.y,level),level,spells,symbols,lines,support,true,chain+[link])
			"addmissilethroughrate","addpowerwhencol","addrangewhencol","addmissilenum","decautoskillcdtime", \
			"addmissilerange","addmissilerange2","addmissilerange3","addmissilerange4","addmissilerange5","addmissilerange6":
				var args := [Effects.argument("2/18",values,{})] if name=="decautoskillcdtime" else [values[1],values[2]]
				additions.get_or_add(values[0],[]).append(colored_row(property_text(name,args,0,symbols,true),"ffffff"))
			"addstartskill","addflyskill","addvanishskill":
				var source := spells.skill(values[0])
				var rows:Array = additions.get_or_add(values[0],[])
				# Only the start event reads the second slot for the linked skill.
				var id:int = values[1] if name=="addstartskill" else values[0]
				var linked := spells.skill(id)
				var link := Vector2i(key,id)
				if source and linked and not chain.has(link):
					rows.append(colored_row("Khi thi triển <color=yellow>[%s]</color> đồng thời thi triển <color=yellow>[%s]</color>"%[source.Name,linked.Name]))
					skill_lines(linked,spells.properties(id,values[2]),values[2],spells,symbols,rows,support,true,chain+[link])
			_:
				var rule:Array = symbols.get("rules",{}).get(str(key),[])
				if rule:
					var args := []
					for op in rule[1]:
						args.append(Effects.argument(op,values,symbols.get("states",{})))
					text = symbols.ids[rule[0]].Description
					for i in args.size():
						text = text.replace("{%d}"%i,args[i])
		if text!="" and not text.contains("{"):
			lines.append(colored_row(text))
	if not child and bonus.get("damage",0)>0:
		lines.append(colored_row("Sát thương cộng thêm từ các kỹ năng hỗ trợ: "+tinted("%d%%"%bonus.damage,"ffff1a")))
	var previous := "0"
	for name in ["skill_mintimepercast_v","skill_mintimepercastonhorse_v"]:
		var delay := Effects.argument("0/18",by_name.get(name,[0]),{})
		if delay!="0" and delay!=previous:
			lines.append(colored_row(property_text(name,[delay],0,symbols,true),"ffffff"))
		previous = delay
	if not child:
		for id in range(1793,1799):
			if not props.has(id):
				continue
			var values:Array = props[id].values
			var target := spells.skill(values[0])
			if target:
				var name:String = symbols.ids[str(id)].SymbolName
				lines.append(colored_row(property_text(name,[target.Name,values[1],values[2]],0,symbols,true),"4ce600"))
	for id in additions:
		var target := spells.skill(id)
		if target:
			lines.append(colored_row("Hỗ trợ: "+tinted("[%s]"%target.Name,"0dff00"),"f868f1"))
			lines.append_array(additions[id])
	if not child:
		if by_name.has("addenchant"):
			var pair:Array = by_name.addenchant
			var related:Dictionary = spells.data.get("enchant",{}).get(str(pair[0]),{}).get("related",{})
			if related and pair[1]>0 and lines.size()>start:
				lines.append(["","ffffff"])
			for key in related:
				var target := spells.skill(int(key))
				if target and pair[1]>0:
					lines.append(colored_row("Hỗ trợ: "+tinted("[%s]"%target.Name,"0dff00"),"f868f1"))
					skill_lines(target,spells.enchant(pair[0],int(key),pair[1]),pair[1],spells,symbols,lines,support,true,chain,true)
		for event in [["skill_startevent","StartSkillID","Đồng thời thi triển"],
				["skill_flyevent","","Đồng thời thi triển"],["skill_vanishedevent","VanishSkillID","Kết thúc thi triển"],
				["skill_collideevent","FinishSkillID","Đánh trúng thi triển"]]:
			var id := int(by_name.get(event[0],[skill.get(event[1],-1)])[0])
			var target := spells.skill(id)
			if target and target.RawPropertiesConfig!="empty":
				if lines.size()>start:
					lines.append(["","ffffff"])
				lines.append(colored_row(event[2]+": "+tinted("[%s (Cấp %d)]"%[target.Name,level],"0dff00"),"ffadfa"))
				var before := lines.size()
				skill_lines(target,spells.properties(id,level),level,spells,symbols,lines,support,true,chain)
				# AppendLine also emits an empty line for a child with no visible properties.
				if lines.size()==before:
					lines.append(["","ffffff"])
	if by_name.has("autoskill") and spells.data.has("auto"):
		var auto:Array = by_name.autoskill
		if not chain.has(auto[0]):
			automatic(auto[0],auto[1],spells,symbols,lines,chain+[auto[0]],support)
	while lines.size()>start and lines.back()[0]=="":
		lines.pop_back()

static func trigger(row:Dictionary,spells:Spells) -> String:
	if row.ActivateIfLostBuff!=-1:
		var buff := spells.skill(int(row.ActivateIfLostBuff))
		return "Khi mất trạng thái <color=#ffd429>[%s]</color>, có tỷ lệ"%buff.Name if buff else ""
	if row.ActivateWhenBeHit and row.ActivateIfHitTarget:
		return "Khi bị đánh trúng hoặc bị đánh trúng có tỷ lệ"
	if row.ActivateIfHitTarget:
		return "Đánh trúng mục tiêu có tỷ lệ"
	if row.ActivateWhenHPPercentDropBelow!=-1:
		return "Khi sinh lực giảm xuống dưới <color=#ffd429>%d%%</color>, có tỷ lệ"%row.ActivateWhenHPPercentDropBelow
	if row.ActivateWhenBeHit:
		return "Khi bị đánh trúng có tỷ lệ"
	if row.ActivateWhenDoCritHit:
		return "Khi đánh chí mạng có tỷ lệ"
	if row.ActivateAfterDie:
		return "Khi bị trọng thương có tỷ lệ"
	if row.ActivateAfterDoTotalCritHit>0:
		return "Khi đánh chí mạng tổng cộng %d lần, có"%row.ActivateAfterDoTotalCritHit
	for condition in [["ActivateWhenBeHitBySkills","Khi bị đánh trúng bởi"],["ActivateWhenHitWithSkills","Khi đánh trúng mục tiêu bằng"]]:
		if row[condition[0]]:
			var names := []
			for id in row[condition[0]]:
				var other := spells.skill(int(id))
				if other:
					names.append("<color=yellow>[%s]</color>"%other.Name)
			return "%s một trong các kỹ năng %s, có"%[condition[1],", ".join(names)]
	for timer in [["ActivateIfNoUseSkillForFrame","Nếu không dùng kỹ năng trong vòng"],
			["ActivateIfNoUseSkillCauseLostInvisibilityForFrame","Nếu không dùng kỹ năng làm mất trạng thái ẩn thân trong vòng"],
			["ActivateEachFrame","Sau mỗi"]]:
		if row[timer[0]]!=-1:
			return "%s %s giây, có"%[timer[1],Effects.argument("0/18",[row[timer[0]]],{})]
	return ""

func automatic(id:int,level:int,spells:Spells,symbols:Dictionary,lines:Array,chain:Array,support:Dictionary={}):
	var values := spells.automatic(id,level)
	if not values:
		return
	var entry:Dictionary = spells.data.auto[str(id)]
	var target := spells.skill(int(entry.CastSkillID))
	var condition := trigger(entry,spells)
	if not target or condition=="":
		return
	var cast:int = level if values.CastSkillLevel==-1 else values.CastSkillLevel
	lines.append(colored_row("%s <color=#ffd429>%d%%</color> kích hoạt:"%[condition,values.CastPercent]))
	lines.append(["%s (Cấp %d)"%[target.Name,cast],"42ff29"])
	skill_lines(target,spells.properties(int(entry.CastSkillID),cast),cast,spells,symbols,lines,support,false,chain)
	var delay := int(values.DelayPerCast/18.0)
	if delay>0:
		lines.append(colored_row("Giãn cách kích hoạt liên tục: "+tinted("%d giây"%delay,"ffd429")))
	if values.MaxCastCount>0:
		lines.append(colored_row("Kích hoạt tối đa: "+tinted("%d lần"%values.MaxCastCount,"ffd429")))

func card(row:Dictionary,item:Dictionary,items:Dictionary,symbols:Dictionary,context:Dictionary,shop:Dictionary) -> Dictionary:
	var params:Dictionary = row[14] if row.get(14) is Dictionary else {}
	var forge:int = row[4]
	var lines := []
	var score := calculate(item,forge,params) if item.IsEquip else {}
	var quality:String = score.get("NameColor","green" if item.IsEquip else "")
	var lock := "Đã khóa" if row[10]==1 else "Không khóa"
	var sale := "Có thể bán" if item.BindType<3 else "Không thể bán"
	var now:int = context.get("now",Dates.milliseconds(Time.get_datetime_string_from_system(false)))
	var stones = Refine.refined(row,item,now)
	if item.IsEquip:
		var detail:int = item.DetailType
		var series:int = row.get(13,0)
		if series<0 or series>=ELEMENTS.size():
			series = 0
		var wealth := wealth_text(score.get("Value",0))
		lines.append(colored_row(tinted("Tài phú:","05ffe6")+" "+tinted(wealth,"50ff29")))
		lines.append(["%s - %s - %s - %s"%[type_name(detail),lock,sale,"Có thể phân giải" if stones!=null else "Không thể phân giải"],"ffffff"])
		lines.append(["","ffffff"])
		requirements(item,context,lines)
		lines.append(["","ffffff"])
		if series>0 and RECOMMEND.has(detail):
			var preferred := recommended(detail,series)
			lines.append(colored_row("Dùng cho "+tinted("Môn phái hệ "+ELEMENTS[preferred],HUES[preferred])))
		var durability:int = row.get(12,0)
		var hue := "ff3029" if durability<=30 else ("ffb224" if durability<=70 else "3aff24")
		lines.append(colored_row("Độ bền: "+tinted("%d/100"%durability,hue)))
		lines.append(colored_row("Cấp trang bị: "+tinted(str(int(item.Level)),"ffc124")))
		lines.append(colored_row("Ngũ hành trang bị: "+tinted(ELEMENTS[series],HUES[series])))
		lines.append(["","ffffff"])
		if detail in [1,2,3,4,5,6,7,8,9,10,11,17,18]:
			attributes(item,row,symbols,series,context,lines)
			suite(item,items,symbols,context,lines)
			enhancement(item,forge,series,symbols,lines)
		elif detail==12:
			mount(item,row,symbols,series,context,lines)
		elif detail==14 and item.get("BookProperty"):
			book_attributes(item,row,params,context,lines)
			special_skills(item,symbols,context,lines)
		elif detail==15:
			special_skills(item,symbols,context,lines)
		elif detail==16 and row.get(14) is Dictionary:
			signet(params,series,lines)
	else:
		lines.append([lock+" - "+sale,"ffffff"])
	if stones!=null:
		lines.append(["","ffffff"])
		lines.append(colored_row("Phân giải thu được <color=yellow>%d Ngũ Hành Hồn Thạch</color>"%stones,"64ff0a"))
	if row.get(6):
		var remaining := Dates.milliseconds(row[6])-now
		if remaining>0:
			lines.append(colored_row("Thời gian sử dụng còn "+tinted(lifetime(remaining),"ff42e0"),"ffee2e"))
	if item.get("Intro"):
		lines.append(colored_row(item.Intro.replace("<color=gold>","<color=yellow>")))
	var footer := byline(params,shop,context)
	return {"name":label(item,forge),"quality":quality,"color":Color(COLORS.get(quality,"ffffff")),
		"units":int(score.get("StarLevel",0)),"icon":item.IconBundleDir+"/"+item.Icon,
		"price":price(row,item,items,shop),"author":footer.author,"unmet":footer.get("unmet",false),"lines":lines}

# Comparison uses GetEquipData's first matching record, even if the
# catalog cannot resolve it. Element activation instead skips unknown IDs.
func comparison(row:Dictionary,worn:Dictionary,items:Dictionary,context:Dictionary) -> Dictionary:
	var item:Dictionary = items.get(str(row.get(2,-1)),{})
	if not item.get("IsEquip",false):
		return {}
	var detail:int = item.DetailType
	var position:int = compare_slot(detail)
	if context.has("owned"):
		for record in context.owned:
			if record.get(3,-1)==position:
				return record
		return {}
	return worn.get(position,{})

func equipment_context(worn:Dictionary,items:Dictionary,context:Dictionary) -> Dictionary:
	context = context.duplicate()
	context.worn = {} if context.has("owned") else worn
	context.unlock = false
	# Set progress uses only worn pieces. The ornament unlock scans every
	# equipped position, including the secondary outfit.
	for equipped_row in context.get("owned",worn.values()):
		if equipped_row.get(3,0)<0:
			continue
		var key := str(equipped_row[2])
		if not items.has(key):
			continue
		var slot:int = equipped_row.get(3,0)
		if context.has("owned") and not context.worn.has(slot):
			context.worn[slot] = equipped_row
		if context.unlock:
			continue
		var effects:Array = items[key].get("ListEnhance",[])
		if effects.any(func(prop):return prop.EnhMAName=="active_all_ornament"):
			context.unlock = true
	return context

func details(row:Dictionary,worn:Dictionary,items:Dictionary,symbols:Dictionary,context:Dictionary={},shop:Dictionary={},actions:Array=[]) -> Dictionary:
	if not mirror or not detail_rating:
		return script_details(row,worn,items,symbols,context,shop,actions)
	var now:int = context.get("now",Dates.milliseconds(Time.get_datetime_string_from_system(false)))
	var result:Dictionary = mirror.details(row,worn,items,symbols,context,shop,detail_rating,core_spells(context),now,
		Callable(Dates,"milliseconds"))
	if result:
		finish(result.main)
		if result.other:
			finish(result.other)
		result.actions = actions
	if native():
		return result
	var expected := script_details(row,worn,items,symbols,context.merged({"now":now}),shop,actions)
	Core.check("gameplay","item details",result,expected)
	return expected

func script_details(row:Dictionary,worn:Dictionary,items:Dictionary,symbols:Dictionary,context:Dictionary={},shop:Dictionary={},actions:Array=[]) -> Dictionary:
	var item:Dictionary = items.get(str(row.get(2,-1)),{})
	if item.is_empty():
		return {}
	context = equipment_context(worn,items,context)
	var selected := {1:-1,3:-1,4:0,10:0}
	selected.merge(row,true)
	var result := {"main":card(selected,item,items,symbols,context,shop),"other":{},"actions":actions}
	if item.IsEquip:
		var equipped := comparison(selected,worn,items,context)
		var same_slot:bool = selected[3]>=0 and selected[3]<100 and selected[3]==equipped.get(3,-1)
		if equipped and (not same_slot or equipped.get(1)!=selected[1]) and items.has(str(equipped[2])):
			result.other = card(equipped,items[str(equipped[2])],items,symbols,context,{})
	return result
