extends Panel

var heading := Label.new()
var list := ItemList.new()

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
				if data[3]:
					for round_data in data[3]:
						if round_data[4] in [1,2,3,4] and round_data[5]>0:
							list.add_item("Vòng %d · Đài %d    %s   –   %s"%[round_data[4],round_data[5],round_data[1],round_data[2]])
			else:
				if not data[1] or (code==50081 and data[4]!=0):
					return
				var rows:Array = data[1]
				var own:int = rows[-1][1]
				heading.text = "Tống %s · Kim %s      Hạng của bạn %d"%[data[2],data[3],own] if code==50064 else "Môn phái      Hạng của bạn %d/%d"%[own,rows.size()]
				for i in rows.size()-1:
					var row:Dictionary = rows[i]
					list.add_item("%d    %s    Cấp %d    Hạ %d    Điểm %d    Liên trảm %d    %s"%[row[1],row[2],row[3],row[5],row[6],row[7],row.get(8,"")])
		50124:
			heading.text = "Chiến công"
			if data[1]:
				heading.text += "    Điểm %d    Phá trụ %d    Hạ %d"%[data[1][1],data[1][2],data[1][3]]
			if data[2]:
				for member in data[2]:
					list.add_item("%s    %d điểm"%[member[1],member[2]])
			if data[3]:
				for area in data[3]:
					list.add_item("%s    %d điểm    Hạng %d"%[area[1],area[2],area[3]])
		26:
			heading.text = "Võ lâm liên đấu"
			for team in data[1]:
				var members:String = ", ".join(team[3].values()) if team[3] else ""
				list.add_item("%d    %s    %s    Điểm %d    Trận %d    Bậc %d"%[team[8],team[2],members,team[5],team[6],team[7]])
		_:
			return
	show()
