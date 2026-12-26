# Gia tộc và bang hội.
extends "parts/suite.gd"

func cases() -> Array[Callable]:
	return [check_family,
		check_roster,
		check_officers,
		check_guild,
		check_membership,
		check_treasury,
		check_guild_vote,
		check_recruit,
		check_lands]

func check_family():
	preload("res://tests/social_windows.gd").run(root,AidTransport,preload("res://tests/social_wire.gd"),preload("res://src/ui/view.gd"))
	preload("res://tests/family_ui.gd").run(root,preload("res://src/ui/family.gd"),preload("res://src/infra/network/family.gd"),preload("res://src/infra/network/proto.gd"))
	const Proto = preload("res://src/infra/network/proto.gd")
	var family = preload("res://src/infra/network/family.gd").new()
	var view = preload("res://src/ui/family.gd").new()
	root.add_child(view)
	var tips := []
	var packet := PackedByteArray()
	for size in [29,30]:
		Proto.append_value(packet,1,"family_info",{1:size,2:"Test",5:"Req",7:size})
	family.receive(50085,packet)
	view.receive(family.snapshot().merged({"member":false}))
	assert(view.rows.item_count==2 and view.message.text=="Req")
	view.apply()
	assert(view.events.is_empty() and view.popup.dialog.visible)
	view.popup.dialog.accept.pressed.emit()
	var join:Dictionary = view.events.pop_front()
	assert(family.request(join,9,0,tips)==[50083,"9:29"])
	assert(family.request(join,9,3,tips).is_empty())
	join.id = 30
	assert(family.request(join,9,0,tips).is_empty())
	join.id = 0
	assert(family.request(join,9,0,tips).is_empty())
	for title in ["","!!!","Á!"]:
		var result:Array = family.request({"action":"create","title":title},9,0,tips)
		assert(result==([50082,"9:Á!"] if title=="Á!" else []))
	assert(tips.size()==5)
	view.dismiss()
	family.request(view.events.pop_front(),9,0,tips)
	packet.clear()
	Proto.append_value(packet,1,"family_info",{1:1})
	family.receive(50085,packet)
	view.receive(family.snapshot().merged({"member":false}))
	assert(view.message.text=="")
	view.receive({"mode":"create"})
	family.receive(50082,PackedByteArray())
	view.receive(family.snapshot())
	assert(not view.panel.visible)
	view.free()

func check_roster():
	const Proto = preload("res://src/infra/network/proto.gd")
	var family = preload("res://src/infra/network/family.gd").new()
	var view = preload("res://src/ui/family.gd").new()
	root.add_child(view)
	var tips := []
	assert(family.request({"action":"open"},9,0,tips)==[] and tips.size()==1)
	assert(family.request({"action":"open"},9,33,tips)==[50092,"33"])
	var data := {1:33,2:"Lotus",7:[{1:9,2:"Leader",4:1}],9:[{2:23,3:"Guest"}]}
	family.receive(50092,Proto.encode("family",data))
	view.receive(family.snapshot())
	assert(view.rows.item_count==1 and view.info.fields[1].text=="Leader")
	family.receive(50090,"200:23:Guest".to_utf8_buffer())
	assert(not family.pending and family.roster[9].size()==1)
	family.receive(50090,"200:23:Guest:2:0:11:100:1".to_utf8_buffer())
	assert(family.roster[9].is_empty() and view.rows.item_count==1)
	family.receive(50089,"23:2".to_utf8_buffer())
	family.receive(50087,Proto.encode("change_slogen_family",{1:33,2:"Welcome"}))
	view.receive(family.snapshot())
	assert(view.rows.item_count==2 and view.info.fields[2].text=="Guest" and view.info.slogan.text=="Welcome")
	family.receive(50084,"-1:23".to_utf8_buffer())
	assert(family.roster[7].size()==2)
	family.receive(50084,"1:23".to_utf8_buffer())
	assert(family.roster[7].size()==1)
	family.clear()
	assert(not family.roster and not family.pending)
	view.free()

func check_officers():
	const Proto = preload("res://src/infra/network/proto.gd")
	var family = preload("res://src/infra/network/family.gd").new()
	var view = preload("res://src/ui/family.gd").new()
	root.add_child(view)
	var tips := []
	var data := {1:33,2:"Lotus",7:[{1:9,2:"Leader",4:1},{1:15,2:"Peer"}],9:[{2:23,3:"Guest"}]}
	family.receive(50092,Proto.encode("family",data))
	view.receive(family.snapshot().merged({"rank":1,"role":9}))
	var actor := {1:9,8:33,39:1}
	view.choose("requests")
	view.choose("admit")
	assert(view.events.is_empty())
	view.popup.dialog.accept.pressed.emit()
	var intent:Dictionary = view.events.pop_front()
	assert(family.manage(intent,actor,tips)==[50090,"23:1:33"])
	intent.action = "deny"
	assert(family.manage(intent,actor,tips)==[50090,"23:0:33"])
	intent.action = "quit"
	assert(not family.manage(intent,actor,tips))
	assert(view.page=="requests")
	view.cancel.pressed.emit()
	view.select(1)
	view.choose("ranks")
	view.choose("appoint",2)
	view.popup.dialog.accept.pressed.emit()
	intent = view.events.pop_front()
	assert(family.manage(intent,actor,tips)==[50089,"15:2"])
	actor[39] = 2
	assert(not family.manage(intent,actor,tips))
	intent.rank = 0
	assert(family.manage(intent,actor,tips)==[50089,"15:0"])
	intent.action = "kick"
	assert(family.manage(intent,actor,tips)==[50084,"15:33"])
	intent.id = 9
	assert(not family.manage(intent,actor,tips))
	for action in ["notice","condition"]:
		view.choose(action)
		view.title.text = ""
		view.apply()
		assert(view.events.is_empty())
		view.title.text = "Test"
		view.apply()
		var packet:Array = family.manage(view.events.pop_front(),actor,tips)
		assert(packet[0]==(50087 if action=="notice" else 50088))
		assert(Proto.decode("change_slogen_family",packet[1])=={1:33,2:"Test"})
	actor[39] = 0
	intent.id = 15
	assert(not family.manage(intent,actor,tips))
	intent.action = "quit"
	assert(family.manage(intent,actor,tips)==[50091,"9:33"])
	view.free()

func check_guild():
	preload("res://tests/guild_ui.gd").run(root,preload("res://src/ui/guild.gd"),preload("res://src/infra/network/guild.gd"),preload("res://src/infra/network/proto.gd"))
	const Proto = preload("res://src/infra/network/proto.gd")
	var guild = preload("res://src/infra/network/guild.gd").new()
	var role := {1:9,6:0,38:0}
	var tips := []
	assert(not guild.request({"action":"open"},role,tips))
	for name in ["","!!!"]:
		assert(not guild.request({"action":"create","title":name},role,tips))
	assert(guild.request({"action":"create","title":"Thử"},role,tips)==[50100,"Th?"])
	assert(guild.snapshot().close)
	assert(not guild.receive(50100,"-1:3:Test".to_utf8_buffer(),role,tips) and role[6]==0)
	assert(guild.receive(50100,"0:3:Test".to_utf8_buffer(),role,tips)==[50101,"9:3"])
	assert(role[6]==3 and role[38]==1)
	assert(not guild.request({"action":"create","title":"Test"},role,tips))
	guild.receive(50101,Proto.encode("guild_infomation",{1:3,2:"Test",8:12,12:"Leader"}),role,tips)
	var view = preload("res://src/ui/guild.gd").new()
	root.add_child(view)
	view.receive(guild.snapshot().merged({7:"0",9:"0",10:"0"}))
	assert(view.summary.text.contains("Leader") and view.summary.text.contains("12%"))
	view.free()

func check_membership():
	const Proto = preload("res://src/infra/network/proto.gd")
	var guild = preload("res://src/infra/network/guild.gd").new()
	var view = preload("res://src/ui/guild_members.gd").new()
	root.add_child(view)
	var role := {1:9,6:24,38:1}
	var tips := []
	var rows := {1:[{1:33,2:"Lotus"}],2:[{1:9,2:"Me"},{1:22,2:"Other"}],3:1,4:2}
	var data := Proto.encode("guild_member_data",rows)
	guild.receive(50102,data,role,tips)
	view.display(guild.snapshot())
	assert(view.back.disabled and not view.forward.disabled)
	view.page(1)
	assert(guild.request(view.events.pop_front(),role,tips)==[50102,"9:24:2"])
	view.select(0)
	assert(not view.options.visible)
	view.select(1)
	assert(view.ranks.get_selected_id()==2)
	view.change.pressed.emit()
	view.confirm.pressed.emit()
	var intent:Dictionary = view.events.pop_front()
	assert(guild.request(intent,role,tips)==[50103,"22:2"])
	view.ask()
	assert(view.events.is_empty() and view.popup.dialog.visible)
	view.popup.dialog.accept.pressed.emit()
	assert(guild.request(view.events.pop_back(),role,tips)==[50104,"24:33"])
	assert(guild.receive(50103,"2".to_utf8_buffer(),role,tips)==[50102,"9:24:1"])
	assert(role[38]==2)
	guild.receive(50102,data,role,tips)
	assert(not guild.request(intent,role,tips))
	intent.rank = 4
	assert(guild.request(intent,role,tips)==[50103,"22:4"])
	view.display(guild.snapshot())
	view.select(1)
	view.interact("Kết bạn")
	assert(guild.request(view.events.pop_back(),role,tips)==[146,"22"])
	assert(guild.receive(50104,"1".to_utf8_buffer(),role,tips)==[50102,"9:0:1"])
	assert(not role[38] and not role[6])
	view.free()

func check_treasury():
	const Proto = preload("res://src/infra/network/proto.gd")
	var guild = preload("res://src/infra/network/guild.gd").new()
	var view = preload("res://src/ui/guild.gd").new()
	root.add_child(view)
	var actor := {1:9,6:24,7:300,38:2,39:1}
	var tips := []
	guild.receive(50101,Proto.encode("guild_infomation",{1:24,2:"River",7:900,8:65,10:15,12:"Test"}),actor,tips)
	view.receive(guild.snapshot().merged({7:"900",9:"0",10:"15","silver":300,"family_rank":1}))
	view.edit("donate")
	view.donation.pressed.emit()
	view.numbers.dialog.edit.text = "301"
	view.numbers.dialog.edit.text_changed.emit("301")
	assert(view.numbers.dialog.edit.text=="300" and not view.events)
	view.numbers.dialog.accept.pressed.emit()
	view.submit()
	assert(not view.events and view.numbers.dialog.visible and view.numbers.dialog.title.text=="Cống hiến")
	view.numbers.dialog.accept.pressed.emit()
	assert(guild.request(view.events.pop_front(),actor,tips)==[50108,"9:24:300"])
	guild.receive(50108,"1200".to_utf8_buffer(),actor,tips)
	assert(guild.snapshot().donated==1200)
	for amount in [49,50,100,101]:
		var result:Array = guild.request({"action":"profit","value":amount},actor,tips)
		assert(result==([50113,"24:%d"%amount] if amount in [50,100] else []))
	assert(guild.info[8]==65)
	guild.receive(50113,"80".to_utf8_buffer(),actor,tips)
	assert(guild.info[8]==80)
	assert(guild.request({"action":"withdraw","value":15},actor,tips)==[50120,"15"])
	guild.receive(50120,"1".to_utf8_buffer(),actor,tips)
	assert(not guild.request({"action":"withdraw","value":1},actor,tips))
	assert(guild.request({"action":"quit","confirmed":true},actor,tips)==[50121,"24"])
	var packet:Array = guild.request({"action":"slogan","title":"Hello"},actor,tips)
	assert(packet[0]==50114)
	guild.receive(50114,packet[1],actor,tips)
	assert(guild.info[11]=="Hello")
	actor[38] = 0
	assert(not guild.request({"action":"profit","value":80},actor,tips))
	view.free()

func check_guild_vote():
	const Proto = preload("res://src/infra/network/proto.gd")
	var guild = preload("res://src/infra/network/guild.gd").new()
	var view = preload("res://src/ui/guild_board.gd").new()
	root.add_child(view)
	var actor := {1:9,6:24}
	var tips := []
	var ballot := {1:7,2:"A",3:"B",5:[{1:5,2:"Other",5:30,9:"Guest",13:40,14:3}],6:2,7:1}
	guild.receive(50105,Proto.encode("guild_vote_info",ballot),actor,tips)
	view.display(guild.snapshot().board)
	assert(not view.vote.disabled)
	view.submit()
	var intent:Dictionary = view.events.pop_front()
	assert(guild.request(intent,actor,tips)==[50107,"9:24:5"])
	assert(guild.receive(50107,"Other".to_utf8_buffer(),actor,tips)==[50105,"9:24:1"])
	ballot[4] = "Other"
	guild.receive(50105,Proto.encode("guild_vote_info",ballot),actor,tips)
	view.display(guild.snapshot().board)
	assert(view.vote.disabled and not guild.request(intent,actor,tips))
	var shares := {1:2,2:1,3:[{1:1,4:"A",7:5.129,8:"Test",9:1}]}
	guild.receive(50115,Proto.encode("guild_share_info",shares),actor,tips)
	view.display(guild.snapshot().board)
	assert(view.rows.get_item_text(0).ends_with("5.12%"))
	view.page(1)
	assert(guild.request(view.events.pop_front(),actor,tips)==[50115,"24:2"])
	guild.receive(50106,Proto.encode("office_rank_info",{1:3,2:[{2:"Other",3:"A",4:"B"}]}),actor,tips)
	view.display(guild.snapshot().board)
	assert(view.rows.item_count==1 and not view.vote.visible)
	view.free()

func check_recruit():
	const People = preload("res://src/ui/people.gd")
	var guild = preload("res://src/infra/network/guild.gd").new()
	var family := {1:9,6:0,8:33,38:0,39:1}
	var leader := {1:21,6:24,8:57,38:1,39:1}
	assert(People.guild_action([24,1,57,1],{35:0,38:33,41:1})=="recruit")
	assert(People.guild_action([24,2,57,1],{35:0,38:33,41:1})=="")
	assert(People.guild_action([0,0,33,1],{35:24,40:1})=="apply")
	assert(People.guild_action([0,0,33,2],{35:24,40:1})=="")
	var prompts := []
	guild.invitation(50116,"9:Other:33:Lotus",family,prompts)
	guild.invitation(50118,"21:Leader:24:River",leader,prompts)
	assert(not prompts)
	guild.invitation(50116,"9:Other:33:Lotus",leader,prompts)
	guild.invitation(50118,"21:Leader:24:River",family,prompts)
	assert(prompts.size()==2)
	var view = preload("res://src/ui/message_box.gd").new()
	root.add_child(view)
	view.present(prompts[0])
	view.reply(true)
	assert(guild.request(view.events.pop_front(),leader,[])==[50117,"1:9:33:24"])
	view.present(prompts[1])
	view.reply(false)
	assert(guild.request(view.events.pop_front(),family,[])==[50119,"0:21:24:33:9"])
	view.free()

func check_lands():
	const Proto = preload("res://src/infra/network/proto.gd")
	var guild = preload("res://src/infra/network/guild.gd").new()
	var view = preload("res://src/ui/guild_land.gd").new()
	root.add_child(view)
	var role := {1:9,6:24,38:2}
	var request := {"action":"land"}
	assert(guild.request(request,role,[])==[50109,"24"])
	var rows := {1:2,2:[{2:1,3:"A",6:2,8:1},{2:6,3:"B",6:4}]}
	guild.receive(50109,Proto.encode("territory_info",rows),role,[])
	view.display(guild.snapshot().land)
	assert(view.castle.disabled)
	view.rows.select(1)
	view.select(1)
	view.ask()
	assert(view.events.is_empty() and view.popup.dialog.visible)
	view.popup.dialog.accept.pressed.emit()
	assert(guild.request(view.events.pop_front(),role,[])==[50110,"24:6"])
	for tax in [0,1,5,6]:
		var packet:Array = guild.request({"action":"tax","id":1,"tax":tax},role,[])
		assert(packet==([50111,"24:1:%d"%tax] if tax in [1,5] else []))
	assert(guild.receive(50111,PackedByteArray(),role,[])==[50109,"24"])
	role[38] = 0
	assert(not guild.request({"action":"tax","id":1,"tax":2},role,[]))
	guild.request({"action":"leave_land"},role,[])
	assert(not guild.receive(50110,PackedByteArray(),role,[]))
	view.free()
