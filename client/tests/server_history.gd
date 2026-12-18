extends RefCounted

static func check(History,Proto):
	var history = History.new()
	history.path = "user://test-server-%d.cfg"%history.get_instance_id()
	assert(History.order("",7)=="7,")
	assert(History.order("4,3,7,1,5",7)=="7,4,3,1,5")
	assert(History.order("4,3,7,1,5",6)=="6,4,3,7,1")
	history.select(7)
	var first = Proto.decode("client_server_list_data_ex",history.visit("A:B",7,12345))
	assert(first[1]==12345 and first[2]=="827CCB0EEA8A706C4C34A16891F84E7B")
	assert(first[3]==7 and first[4]=="AB")
	var resumed = History.new()
	resumed.path = history.path
	assert(resumed.visit("AB",7,12346).is_empty())
	assert(resumed.visit("AB",8,12347).size()>0)
	assert(resumed.visit("CD",8,12348).size()>0)
	assert(resumed.visit("-1",8,12349).is_empty())
	assert(Proto.decode("client_server_list_data_ex",resumed.visit(":",9,12350))[4]=="LastServerInfoID")
	assert(resumed.preferences.get_value("last","id")==9)
	assert(DirAccess.remove_absolute(ProjectSettings.globalize_path(history.path))==OK)
