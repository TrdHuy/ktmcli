extends RefCounted

# Bring a driver with a preset role to the point where command 106 may be sent:
# the 104 and 105 replies of an ordinary login, without a server.
static func prepare(entry,role:int,Proto):
	entry.start(role,"qa","model","device")
	assert(entry.sync_body(Proto.encode("role_data",{1:role,2:"QA",12:1,13:1,14:1}),0))
	assert(entry.synchronized_reply("%d:0:0"%role,0))
