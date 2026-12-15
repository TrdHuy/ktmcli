extends RefCounted

static func check(ui,model,charts):
	var chart = ui.chart
	var list = chart.list
	chart.factions = {"4":{"Name":"Water","Elemental":3}}
	for code in [50064,50081]:
		var packet := {1:[{1:2,2:"Visitor",3:30,4:4,5:8,6:92,7:5},{1:1,2:"Unknown",4:10},{1:6,2:"Self"}]}
		if code==50064:
			packet[2] = "91"
			packet[3] = "88"
			packet[1][0][8] = "A"
		ui.accept(code,charts.decode(code,model.encode(charts.TYPES[code],packet)))
		assert(list.item_count==2 and list.entries[0][1].text=="Visitor")
		assert(list.entries[0][3].text=="Water" and list.entries[0][3].get_theme_color("font_color")==Color("8abdff"))
		assert(list.entries[0][4].text=="92" and list.entries[0][5].text=="8" and list.entries[0][6].text=="5")
		assert(list.entries[1][3].text.is_empty() and list.entries[1][3].get_theme_color("font_color")==Color.WHITE)
		if code==50064:
			assert(chart.heading.text.contains("91") and chart.heading.text.contains("88"))
			assert(list.entries[0][7].text=="A" and chart.heading.text.ends_with("6"))
		else:
			assert(chart.heading.text.ends_with("6/3") and list.entries[0].size()==7)
	var matches := [{1:"A",2:"B",4:4,5:1},{1:"C",2:"D",4:1,5:2},{1:"E",2:"F",4:4,5:1},{1:"X",4:4,5:2}]
	ui.accept(50081,charts.decode(50081,model.encode(charts.TYPES[50081],{4:1,3:matches})))
	assert(list.item_count==2 and list.entries[0][1].text=="C" and list.entries[1][1].text=="E")
	assert(list.entries[1][2].text=="F" and list.entries[1][0].text=="Đài 1")
	for stage in 4:
		assert(list.content.get_child(0).get_child(stage).get_child_count()==1+(8>>stage))
	ui.accept(50081,charts.decode(50081,model.encode(charts.TYPES[50081],{4:1})))
	assert(list.item_count==0 and chart.visible)
	var report := {1:{1:42,2:7,3:3},2:[{1:"Player",2:20}],3:[{1:"West",2:24,3:1},{1:"East",2:18,3:2}]}
	ui.accept(50124,charts.decode(50124,model.encode(charts.TYPES[50124],report)))
	assert(chart.heading.text.contains("Điểm 42") and chart.heading.text.contains("Phá trụ 7"))
	assert(list.item_count==3 and list.entries[0][0].text=="Player" and list.entries[0][1].text=="20")
	assert(list.entries[1][2].get_theme_color("font_color")==Color.GREEN)
	assert(list.entries[2][2].get_theme_color("font_color")==Color.RED)
	var epoch := 621355968000000000
	var day := 864000000000
	assert(chart.time_label(0)=="00:00 - 01/01/0001")
	assert(chart.time_label(epoch-1)=="23:59 - 31/12/1969")
	var raw := PackedByteArray()
	model.append_value(raw,1,"team_battle_info",{2:"First",3:{1:"A",2:"B"},5:8,6:12,7:4,8:2,10:epoch+day,11:epoch+36000000000})
	model.append_value(raw,1,"team_battle_info",{2:"Second",8:3})
	ui.accept(26,charts.decode(26,raw))
	assert(chart.heading.text.contains("00:00 - 02/01/1970"))
	assert(list.entries[0][2].text=="A, B" and list.entries[0][4].text=="4" and list.entries[0][5].text=="12")
	assert(list.entries[0][6].text=="01:00 - 01/01/1970" and list.entries[1][6].text=="Chưa có")
	print("PASS event ranking rows, faction colours, bracket replacement, territories and team times")
