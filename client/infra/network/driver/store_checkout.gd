extends Node

# IAPManager: the two payment posts around the platform store. Unity keeps this
# class on the scene but never starts it: UITokenShop.cs:229 has the call
# commented out and sends 50200. Nothing here creates this node either.
# The operator supplies the base address, and a store adapter supplies
# initialize(ids) -> Dictionary (empty on failure), buy(product, order) and the
# "purchased"(receipt) and "failed" signals.
signal notice(title:String,text:String)
signal loading(text:String)
const Orders = preload("res://infra/network/driver/store_orders.gd")
const Portal = preload("res://infra/network/driver/recharge_portal.gd")
const CREATE := "PaymentCreate.aspx"
const VERIFY := "PaymentVerify.aspx"
const TIMEOUT := 10.0
var orders := Orders.new()
var base := ""
var context := {}
var store

func setup(address:String,adapter,account:Dictionary) -> bool:
	if not address.ends_with("/") or Portal.page(address).is_empty():
		return false
	base = address
	store = adapter
	context = account
	store.purchased.connect(confirm)
	store.failed.connect(func():
		orders.failed()
		loading.emit(""))
	return true

func open(ids:Array):
	var wanted := orders.initialize(ids,context.platform)
	if wanted.is_empty():
		return
	var rows:Dictionary = await store.initialize(wanted)
	if rows.is_empty():
		orders.failed()
	else:
		orders.initialized(rows,true)
	loading.emit("")

func buy(id:String):
	var body := orders.request(id,context)
	loading.emit(orders.loading)
	if not body.is_empty():
		post(CREATE,body,false)

func confirm(receipt:String):
	var body := orders.receipt(receipt,context)
	loading.emit(orders.loading)
	post(VERIFY,body,true)

func post(page:String,body:PackedByteArray,verify:bool):
	var http := HTTPRequest.new()
	http.timeout = TIMEOUT
	http.max_redirects = 0
	http.body_size_limit = 65536
	add_child(http)
	var reply := [HTTPRequest.RESULT_CANT_CONNECT,0,[],PackedByteArray()]
	if http.request_raw(base+page,["Content-Type: application/octet-stream"],HTTPClient.METHOD_POST,body)==OK:
		reply = await http.request_completed
	http.queue_free()
	var result := orders.response(reply[3],verify,reply[0]==HTTPRequest.RESULT_SUCCESS and reply[1]>=200 and reply[1]<300)
	loading.emit(orders.loading)
	if result.has("order"):
		store.buy(result.product,result.order)
	elif result:
		notice.emit(result.title,result.text)
