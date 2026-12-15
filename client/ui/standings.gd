extends Panel

var heading := Label.new()
var list = preload("res://ui/standings_rows.gd").new()
var factions := {}
const ELEMENTS := {1:Color("ffff1a"),2:Color("00ff00"),3:Color("8abdff"),4:Color("ffac47"),5:Color("c8bcbc")}

func _ready():
	hide()
	size = Vector2(880,510)
	var close := Button.new()
	add_child(close)
	close.position = Vector2(735,12)
	close.size = Vector2(120,48)
	close.text = "Đóng"
	close.pressed.connect(hide)
	add_child(heading)
	heading.position = Vector2(24,12)
	heading.size = Vector2(696,48)
	heading.clip_text = true
	add_child(list)
	list.position = Vector2(24,75)
	list.size = Vector2(832,411)

func display(code:int,data:Dictionary):
	list.clear()
	match code:
		50064,50081:
			if code==50081 and data[4]==1:
				heading.text = "Thi đấu môn phái"
				var matches := {}
				if data[3]:
					for row in data[3]:
						var stage:int = row[4]
						var arena:int = row[5]
						if stage in [1,2,3,4] and arena>0 and arena<=(8>>(stage-1)):
							matches[Vector2i(stage,arena)] = row
				list.bracket(matches)
			else:
				if not data[1] or (code==50081 and data[4]!=0):
					hide()
					return
				players(data,code==50064)
		50124:
			achievements(data)
		26:
			if not data[1]:
				hide()
				return
			teams(data[1])
		_:
			hide()
			return
	show()

func players(data:Dictionary,with_camp:bool):
	var rows:Array = data[1]
	var own:int = rows[-1][1]
	heading.text = "Tống %s · Kim %s      Hạng của bạn %d"%[data[2],data[3],own] if with_camp else "Môn phái      Hạng của bạn %d/%d"%[own,rows.size()]
	var widths := [55,174 if with_camp else 269,60,128,90,64,105]
	var labels := ["Hạng","Nhân vật","Cấp","Môn phái","Điểm","Hạ","Liên trảm"]
	if with_camp:
		widths.append(92)
		labels.append("Phe")
	list.line(widths,labels,{},true)
	for i in rows.size()-1:
		var row:Dictionary = rows[i]
		var faction:Dictionary = factions.get(str(row[4]),{})
		var color:Color = ELEMENTS.get(int(faction.get("Elemental",0)),Color.WHITE)
		var fields := [row[1],row[2],row[3],faction.get("Name",""),row[6],row[5],row[7]]
		if with_camp:
			fields.append(row[8])
		list.line(widths,fields,{3:color})

func achievements(data:Dictionary):
	heading.text = "Chiến công"
	if data[1]:
		heading.text += "    Điểm %d    Phá trụ %d    Hạ %d"%[data[1][1],data[1][2],data[1][3]]
	if data[2]:
		var widths := [533,258]
		list.line(widths,["Thành viên","Điểm"],{},true)
		for member in data[2]:
			list.line(widths,[member[1],member[2]])
	if data[3]:
		var widths := [392,200,197]
		list.line(widths,["Bản đồ","Điểm","Hạng"],{},true)
		for area in data[3]:
			list.line(widths,[area[1],area[2],area[3]],{2:Color.GREEN if area[3]==1 else Color.RED})

static func time_label(ticks:int) -> String:
	# The wire value is a .NET wall-clock time. Do not apply a device timezone.
	@warning_ignore("integer_division")
	var date := Time.get_datetime_dict_from_unix_time(ticks/10000000-62135596800)
	return "%02d:%02d - %02d/%02d/%04d"%[date.hour,date.minute,date.day,date.month,date.year]

func teams(rows:Array):
	heading.text = "Võ lâm liên đấu     Cập nhật %s"%time_label(rows[0][10])
	var widths := [54,143,194,69,54,66,198]
	list.line(widths,["Hạng","Đội","Thành viên","Điểm","Bậc","Trận","Thắng gần nhất"],{},true)
	for team in rows:
		var members:String = ", ".join(team[3].values()) if team[3] else ""
		var last := "Chưa có" if team[11]==0 else time_label(team[11])
		list.line(widths,[team[8],team[2],members,team[5],team[7],team[6],last])
