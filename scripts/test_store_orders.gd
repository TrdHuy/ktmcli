extends SceneTree

const Orders = preload("res://src/infra/network/driver/store_orders.gd")
const Codec = preload("res://src/infra/network/driver/proto.gd")

func _initialize():
	var store := Orders.new()
	var context := {"role":17,"token":"sample","device":"fixture","server":3,"zone":4,"platform":"ANDROID"}
	assert(not store.ready() and store.price("a")=="" and store.request("a",context).is_empty())
	assert(store.initialize(["a"],"IOS").is_empty())
	assert(store.initialize([],"ANDROID").is_empty())
	assert(store.initialize(["a"],"ANDROID")==["a"])
	store.failed()
	assert(store.initialize(["b"],"ANDROID")==["a","b"])
	var products := {"a":{"price":"local","available":true,"transaction":"old"},"b":{"available":false}}
	store.initialized(products,false)
	assert(not store.ready() and store.request("a",context).is_empty())
	store.initialized(products,true)
	assert(store.ready() and store.price("a")=="local")
	assert(store.initialize(["c"],"ANDROID").is_empty())
	assert(store.request("b",context).is_empty() and store.request("missing",context).is_empty())
	var bytes := store.request("a",context)
	assert(store.loading!="")
	var row = Codec.decode("payment_request",bytes)
	assert(row=={1:17,2:"sample",3:"old",4:"a",5:3,6:"fixture",7:"ANDROID"})
	var result := store.response(Codec.encode("payment_request_rep",{3:"a",4:"issued"}),false)
	assert(store.loading=="" and result=={"product":"a","order":"issued"})
	# Order id comes from the authorization. Verification uses the current zone.
	assert(Codec.decode("recipe_verify",store.receipt("synthetic",context))==
		{1:17,2:"sample",3:"issued",4:"synthetic",5:4})
	assert(store.response(Codec.encode("payment_verify_rep",{2:"ok"}),true)==
		{"title":"Mua gói thành công","text":"ok"})
	assert(store.loading=="")
	for verify in [false,true]:
		var kind := "payment_verify_rep" if verify else "payment_request_rep"
		assert(store.response([],verify).text==Orders.MAINTENANCE)
		assert(store.response([],verify,false).is_empty()==verify)
		assert(store.response(Codec.encode(kind,{1:2}),verify).is_empty())
		assert(store.response(Codec.encode(kind,{1:-2,2:"declined"}),verify).text=="declined")
		assert(store.response(PackedByteArray([128]),verify).is_empty())
	assert(store.response(Codec.encode("payment_request_rep",{2:"incomplete"}),false).is_empty())
	print("PASS native store lifecycle and payment messages without external I/O")
	quit()
