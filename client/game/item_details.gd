extends "res://game/rating.gd"

const Dates = preload("res://game/math/values.gd")
const Format = preload("res://game/tasks.gd")
const Refine = preload("res://game/crystals.gd")
const POSITIONS := [3,3,3,1,7,8,6,4,2,0,5,9,10,11,12,13,14,15,16]
const TYPES := ["Chưa mở","Vũ Khí","Vũ Khí","Áo","Nhẫn","Hạng Liên","Phù","Giày","Lưng","Mũ","Tay","Bội","Ngựa","Mặt Nạ","Mật Tịch","Trận pháp","Ấn","Phi Phong","Quan Ấn"]
const ELEMENTS := ["Vô","Kim","Mộc","Thủy","Hỏa","Thổ"]
const HUES := ["ffffff","ffff1a","00ff00","8abdff","ffac47","c8bcbc"]
const RESISTS := ["ngũ hành tương ứng","độc công","lôi công","hỏa công","vật công","băng công"]
const RECOMMEND := {1:"12345",2:"12345",3:"34251",4:"25413",5:"34251",6:"53124",7:"53124",8:"25413",9:"12345",10:"41532",11:"41532"}
const ACROSS := [[1,8],[7,2],[9,5],[8,1],[3,0],[4,6],[0,3],[5,9],[2,7],[6,4],[10,10],[11,11],[12,12]]
const PREVIOUS := [0,5,3,1,2,4]
const SLOT_NAMES := ["Mũ","Áo","Lưng","Vũ khí","Giày","Tay","Phù","Nhẫn","Hạng liên","Bội","Ngựa","Mặt nạ","Mật tịch"]
const COINS := ["Bạc khóa","Bạc","Đồng","Đòng khóa"]
var markup := RegEx.create_from_string("<[a-zA-Z/].*?>")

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
	return "Giá mua: %s %s"%[Format.money(maxi(0,cost)),COINS[unit] if unit in [0,1,2,3] else "Unknow"]

static func author(params:Dictionary,shop:Dictionary,context:Dictionary) -> String:
	if params.get(3):
		return params[3]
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
						return "Danh vọng %s (Cấp %d) - %s"%[category.Name,rank,tier.Name]
	if offer.get(8,0)>0:
		return "Vinh dự tài phú cấp %d"%offer[8]
	return ""

static func requirements(item:Dictionary,context:Dictionary,lines:Array):
	lines.append(["Yêu cầu trang bị:","057aff"])
	var values := {}
	for req in item.get("ListReqProp",[]):
		var value:int = req.ReqPropValue
		values[int(req.ReqPropType)] = value
		match int(req.ReqPropType):
			5:
				lines.append(["Yêu cầu cấp độ: %d"%value,"5d8bda" if context.get("level",0)<value else "ffffff"])
			8:
				lines.append(["Giới tính: "+("Nam" if value==0 else "Nữ"),"5d8bda" if context.get("sex",-1)!=value else "ffffff"])
	var faction:Dictionary = context.get("factions",{}).get(str(values.get(6,-1)),{})
	if faction:
		lines.append(["Yêu cầu phái: "+faction.Name,"5d8bda" if context.get("faction",-1)!=faction.ID else "ffffff"])
		var route:Dictionary = faction.Subs.get(str(values.get(1,-1)),{})
		if route:
			lines.append(["Yêu cầu nhánh: "+route.Name,"5d8bda" if context.get("route",-1)!=route.ID else "ffffff"])
		var element:int = values.get(7,-1)
		if element>=0 and element<ELEMENTS.size():
			lines.append(["Yêu cầu ngũ hành: "+ELEMENTS[element],"5d8bda" if faction.Elemental!=element else HUES[element]])

static func lifetime(milliseconds:int) -> String:
	var seconds := milliseconds/1000
	if seconds<=3600:
		return "dưới 1 giờ"
	if seconds<86400:
		return "%d giờ"%(seconds/3600)
	return "%d ngày"%(seconds/86400)

func property_text(name:String,values:Array,series:int,symbols:Dictionary) -> String:
	if name=="damage_series_resist":
		return "Kháng %s: %s"%[RESISTS[series],values[0]]
	var record:Dictionary = symbols.get("names",{}).get(name,{})
	if record.is_empty():
		return "Symbol Not Found :"+name
	var text:String = markup.sub(record.Description,"",true)
	for i in values.size():
		text = text.replace("{%d}"%i,str(values[i]))
	return text

static func arguments(values:Array) -> Array:
	return ["%+d"%values[0],float(int(values[1]*10.0/18.0))/10.0,values[2]]

static func scale_roll(base:Dictionary,upgraded:Dictionary,field:String,roll:int) -> int:
	if roll==-1:
		return 0
	var span := int(base[field+"Max"])-int(base[field+"Min"])
	var percent := roll*100/span if span else 0
	var start := int(upgraded[field+"Min"])
	return start+((int(upgraded[field+"Max"])-start)*maxi(0,percent))/100

static func activation(item:Dictionary,series:int,context:Dictionary,has_rolls:bool,count:int,lines:Array) -> int:
	var position:int = POSITIONS[int(item.DetailType)]
	if position>=ACROSS.size():
		return -1
	var needed:int = PREVIOUS[series]
	var target:String = " ("+ELEMENTS[needed]+")" if needed else ""
	var faction:Dictionary = context.get("factions",{}).get(str(context.get("faction",-1)),{})
	var active := 0
	var names := PackedStringArray()
	for slot in ACROSS[position]:
		var equipped:Dictionary = context.worn.get(slot,{})
		if equipped.get(13,0)==needed:
			active += 1
		names.append(SLOT_NAMES[slot]+target)
	if has_rolls and (faction.get("Elemental",0)==needed or context.unlock):
		active += 1
	names.append("Nhân vật"+target)
	lines.append(["Kích hoạt ngũ hành: (%d/%d)"%[active if has_rolls else 0,count],"057aff"])
	lines.append([" - ".join(names),"c2c2c2"])
	return (count if context.unlock else active) if has_rolls else 0

func attributes(item:Dictionary,row:Dictionary,symbols:Dictionary,series:int,context:Dictionary,lines:Array):
	var generated = context.get("generated",{}).get(row[1])
	var has_rolls:bool = row.get(8)!=null and row[8]!=""
	if has_rolls and not generated is Dictionary:
		return
	for group in [["ListBasicProp",1,"05ffe6"],["GreenProp",5,"2df600"],["HiddenProp",7,"c2c2c2"]]:
		var props:Array = item.get(group[0],[]).duplicate()
		if props.is_empty():
			continue
		props.sort_custom(func(a,b):return a.Index<b.Index)
		var count:int = props.size()
		var offsets := []
		if has_rolls:
			count = mini(count,generated.get(group[1],0))
			var values = generated.get(group[1]+1)
			if not values is Array or values.size()<3*count:
				continue
			offsets = values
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
				if not base or not upgraded:
					continue
				if has_rolls:
					for k in 3:
						args[k] = scale_roll(base,upgraded,"MA%d"%(k+1),offsets[3*i+k])
					if group[1]==7 and (name.contains("_resisttime") or name.contains("_resistrate")):
						args[0] = -args[0]
					args = arguments(args)
					bounds = " (%d - %d)"%[upgraded.MA1Min,upgraded.MA1Max]
				else:
					args = arguments([upgraded.MA1Min,upgraded.MA2Min,upgraded.MA3Min])
					args[0] += " đến %d"%upgraded.MA1Max
			lines.append([property_text(name,args,series,symbols)+bounds,"2df600" if i<active else group[2]])

func enhancement(item:Dictionary,forge:int,series:int,symbols:Dictionary,lines:Array):
	if item.DetailType<1 or item.DetailType>11 or not item.get("ListEnhance"):
		return
	var maximum := 0
	for step in item.ListEnhance:
		maximum = maxi(maximum,step.EnhTimes)
	lines.append(["Cường hóa: (%d/%d)"%[forge,maximum],"057aff"])
	for step in item.ListEnhance:
		var name:String = step.EnhMAName
		var value:int = step.EnhMAPA1Min
		if name.contains("_resisttime") or name.contains("_resistrate"):
			value = -value
		var args := arguments([value,step.EnhMAPA2Min,step.EnhMAPA3Min])
		if name=="ignoreresist_p":
			args = [ELEMENTS[series],args[0]]
		lines.append(["(+%d) "%step.EnhTimes+property_text(name,args,series,symbols),"2df600" if forge>=step.EnhTimes else "c2c2c2"])

func signet(params:Dictionary,lines:Array):
	for i in 2:
		var pair := str(params.get(i,"")).split("|")
		if pair.size()<2 or not pair[0].is_valid_int() or not pair[1].is_valid_int():
			continue
		var threshold:int = levels.get(str(pair[0].to_int()),{}).get("UpgardeExp",0)
		lines.append(["%s ngũ hành tương khắc: %+d (Luyện thành: %d/%d)"%["Nhược hóa" if i else "Cường hóa",pair[0].to_int(),pair[1].to_int(),threshold],"58e600"])

func card(row:Dictionary,item:Dictionary,items:Dictionary,symbols:Dictionary,context:Dictionary,shop:Dictionary) -> Dictionary:
	var params:Dictionary = row[14] if row.get(14) is Dictionary else {}
	var forge:int = row[4]
	var lines := []
	var score := calculate(item,forge,params) if item.IsEquip else {}
	var quality:String = score.get("NameColor","green" if item.IsEquip else "")
	var lock := "Đã khóa" if row[10]==1 else "Không khóa"
	var sale := "Có thể bán" if item.BindType<3 else "Không thể bán"
	var now:int = context.get("now",Dates.milliseconds(Time.get_datetime_string_from_system(false)))
	if item.IsEquip:
		var detail:int = item.DetailType
		var series:int = row.get(13,0)
		if series<0 or series>=ELEMENTS.size():
			series = 0
		var refine := Refine.refined(row,item,now)>=0
		lines.append(["Tài phú: %.4f"%(float(score.get("Value",0))/10000.0),"50ff29"])
		lines.append(["%s - %s - %s - %s"%[TYPES[detail] if detail>=0 and detail<TYPES.size() else TYPES[0],lock,sale,"Có thể phân giải" if refine else "Không thể phân giải"],"ffffff"])
		requirements(item,context,lines)
		if series>0 and RECOMMEND.has(detail):
			var recommended:int = int(RECOMMEND[detail][series-1])
			lines.append(["Dùng cho Môn phái hệ "+ELEMENTS[recommended],HUES[recommended]])
		var durability:int = row.get(12,0)
		lines.append(["Độ bền: %d/100"%durability,"ff3029" if durability<=30 else ("ffb224" if durability<=70 else "3aff24")])
		lines.append(["Cấp trang bị: %d"%item.Level,"ffc124"])
		lines.append(["Ngũ hành trang bị: "+ELEMENTS[series],HUES[series]])
		if detail in [1,2,3,4,5,6,7,8,9,10,11,17,18]:
			attributes(item,row,symbols,series,context,lines)
			enhancement(item,forge,series,symbols,lines)
		elif detail==16:
			signet(params,lines)
	else:
		lines.append([lock+" - "+sale,"ffffff"])
	if row.get(6):
		var remaining := Dates.milliseconds(row[6])-now
		if remaining>0:
			lines.append(["Thời gian sử dụng còn "+lifetime(remaining),"ffee2e"])
	if item.get("Intro"):
		var intro:String = item.Intro.replace("<enter>","\n").replace("<br>","\n")
		lines.append([markup.sub(intro,"",true),"ffffff"])
	return {"name":label(item,forge),"quality":quality,"color":Color(COLORS.get(quality,"ffffff")),
		"units":int(score.get("StarLevel",0)),"icon":item.IconBundleDir+"/"+item.Icon,
		"price":price(row,item,items,shop),"author":author(params,shop,context),"lines":lines}

func details(row:Dictionary,worn:Dictionary,items:Dictionary,symbols:Dictionary,context:Dictionary={},shop:Dictionary={},actions:Array=[]) -> Dictionary:
	var item:Dictionary = items.get(str(row.get(2,-1)),{})
	if item.is_empty():
		return {}
	context = context.duplicate()
	context.worn = worn
	context.unlock = false
	for equipped_row in worn.values():
		var effects:Array = items.get(str(equipped_row[2]),{}).get("ListEnhance",[])
		if effects.any(func(prop):return prop.EnhMAName=="active_all_ornament"):
			context.unlock = true
			break
	var selected := {1:-1,3:-1,4:0,10:0}
	selected.merge(row,true)
	var result := {"main":card(selected,item,items,symbols,context,shop),"other":{},"actions":actions}
	if item.IsEquip:
		var detail:int = item.DetailType
		var position:int = POSITIONS[detail] if detail>=0 and detail<POSITIONS.size() else 3
		var equipped:Dictionary = worn.get(position,{})
		if equipped and equipped[1]!=selected[1] and items.has(str(equipped[2])):
			result.other = card(equipped,items[str(equipped[2])],items,symbols,context,{})
	return result
