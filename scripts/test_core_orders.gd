extends SceneTree

# Store purchase states and messages. The native store is inactive in games.
const Core = preload("res://infra/network/driver/core_mode.gd")
const Orders = preload("res://infra/network/driver/store_orders.gd")
const Proto = preload("res://infra/network/driver/proto.gd")

var checks := 0

func same(actual,expected,label:String):
	checks += 1
	assert(actual==expected,"%s %s != %s"%[label,actual,expected])

func _initialize():
	verify.call_deferred()

func verify():
	var mode := Core.mode("orders")
	assert((Orders.new().bridge!=null)==(mode!="script"))
	var context := {"role":9,"token":"t","server":3,"device":"d","platform":"ANDROID","zone":5}
	var rows := {"gold":{"price":"20.000đ","available":true,"transaction":"tx"},"off":{"price":"1đ","available":false},
		"plain":{"price":"5đ","available":true}}
	for platform in ["ANDROID","IOS"]:
		for ids in [null,[],["gold"],["gold","plain"]]:
			var orders := Orders.new()
			same(orders.initialize(ids,platform),[] if platform=="IOS" or not ids else ids,"initialize")
	var orders := Orders.new()
	same(orders.ready(),false,"not ready")
	same(orders.request("gold",context),PackedByteArray(),"early")
	orders.initialize(["gold"],"ANDROID")
	same(orders.initialize(["plain"],"ANDROID"),["gold","plain"],"append")
	orders.initialized(rows,false)
	same(orders.ready(),false,"extensions")
	orders.initialized(rows,true)
	same([orders.ready(),orders.price("gold"),orders.price("none")],[true,"20.000đ",""],"prices")
	for id in ["gold","plain","off","none"]:
		for platform in ["ANDROID","IOS"]:
			var local := context.duplicate()
			local.platform = platform
			var sent := orders.request(id,local)
			same(sent.is_empty(),not (id in ["gold","plain"] and platform=="ANDROID"),"request "+id)
			same(orders.loading,"" if sent.is_empty() else "Vui lòng đợi khởi tạo gói mua","loading "+id)
	var replies := [[{1:0,2:"",3:"gold",4:"ord"},false],[{1:0,2:"",3:"",4:"ord"},false],[{1:-3,2:"Hết hàng"},false],
		[{1:2},false],[{1:0,2:"Xong"},true],[{1:-1,2:"Sai"},true]]
	for reply in replies:
		var kind := "payment_verify_rep" if reply[1] else "payment_request_rep"
		orders.response(Proto.encode(kind,reply[0]),reply[1])
		same(orders.loading,"","idle")
	# Absent string fields decode as null: no product or order, no message.
	for reply in [{2:"incomplete"},{1:0,3:"gold"},{1:0,4:"ord2"}]:
		same(orders.response(Proto.encode("payment_request_rep",reply),false),{},"absent fields")
	same(orders.transaction,"ord","transaction")
	var receipt := orders.receipt("r",context)
	same(Proto.decode("recipe_verify",receipt)[3],"ord","receipt order")
	same(orders.loading,"Xác thực hóa đơn","verify stage")
	for verify in [false,true]:
		for ok in [false,true]:
			orders.response(PackedByteArray(),verify,ok)
	print("PASS orders ",mode," ",checks)
	quit()
