extends RefCounted

static func run(root,Field,Spells,Session):
	var session = Session.new()
	root.add_child(session)
	var prefs = session.driver.preferences
	prefs.load_role("")
	prefs.data[3][4] = [1,-1,-1,-1,-1]
	prefs.data[1][11] = [2,-1,-1,-1,-1]
	var encoded:String = prefs.encode()
	prefs.load_role(" "+encoded.left(5)+"\r\n"+encoded.substr(5)+"\t")
	assert(not prefs.needs_save)
	var field = Field.new()
	root.add_child(field)
	field.spells = Spells.new({"skills":{"1":{"Type":1,"IsArua":false},"2":{"Type":1,"IsArua":false}}})
	var state:Dictionary = session.snapshot()
	state.phase = "playing"
	state.learned = [{2:1,3:1,6:0},{2:2,3:1,6:0}]
	field.restore_auto(state)
	assert(field.train_skills[0]==1 and field.duel_skills[0]==2)
	# Closing the panel mutates the source lists, not the applied skill slots.
	prefs.data[3][4][0] = 2
	prefs.data[1][11][0] = 1
	for phase in ["loading_region","playing"]:
		state.phase = phase
		field.restore_auto(state)
	assert(field.train_skills[0]==1 and field.duel_skills[0]==2)
	field.update_auto(prefs.data)
	assert(field.train_skills[0]==2 and field.duel_skills[0]==1)
	# Only new role data reruns the learned-skill filter.
	state.learned[1][3] = 0
	field.restore_auto(state)
	assert(field.train_skills[0]==2)
	prefs.load_role(prefs.encode())
	var fresh:Dictionary = session.snapshot()
	fresh.phase = "playing"
	fresh.learned = state.learned
	field.restore_auto(fresh)
	assert(field.train_skills[0]==-1 and field.duel_skills[0]==1)
	field.free()
	session.free()
	print("PASS auto skill cache across closed panel, map transfer, save and role reload")
