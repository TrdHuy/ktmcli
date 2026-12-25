extends SceneTree

const Checkout = preload("res://src/infra/network/driver/store_checkout.gd")
const Codec = preload("res://src/infra/network/driver/proto.gd")

class Store:
	extends RefCounted
	signal purchased(receipt:String)
	signal failed
	var rows := {"a":{"price":"1","available":true,"transaction":"old"}}
	var bought := []
	func initialize(_ids:Array) -> Dictionary: return rows
	func buy(product:String,order:String): bought.append([product,order])

var server := TCPServer.new()
var seen := []

# One request per reply. An empty status drops the connection.
func serve(status:String,body:PackedByteArray):
	while not server.is_connection_available():
		await process_frame
	var peer := server.take_connection()
	var data := PackedByteArray()
	var end := -1
	var length := 0
	while end<0 or data.size()<end+length:
		peer.poll()
		if peer.get_available_bytes()>0:
			data.append_array(peer.get_data(peer.get_available_bytes())[1])
			if end<0:
				var at := data.get_string_from_ascii().find("\r\n\r\n")
				if at>=0:
					end = at+4
					for line in data.slice(0,at).get_string_from_ascii().split("\r\n"):
						if line.to_lower().begins_with("content-length:"):
							length = int(line.get_slice(":",1))
		await process_frame
	seen.append([data.get_string_from_ascii().get_slice("\r\n",0),data.slice(end,end+length)])
	if status:
		peer.put_data(("HTTP/1.1 %s\r\nContent-Length: %d\r\nConnection: close\r\n\r\n"%[status,body.size()]).to_ascii_buffer()+body)
	for i in 5:
		await process_frame
	peer.disconnect_from_host()

func _initialize():
	run.call_deferred()

func run():
	assert(server.listen(0,"127.0.0.1")==OK)
	var context := {"role":17,"token":"sample","device":"fixture","server":3,"zone":4,"platform":"ANDROID"}
	var pages := "http://127.0.0.1:%d/pay/"%server.get_local_port()
	var store := Store.new()
	var node := Checkout.new()
	root.add_child(node)
	for bad in ["","https://host","https://host/pay","ftp://host/"]:
		assert(not node.setup(bad,store,context))
	assert(node.setup(pages,store,context))
	var notices := []
	var stages := []
	node.notice.connect(func(title,text): notices.append([title,text]))
	node.loading.connect(func(text): stages.append(text))
	node.buy("a")
	assert(stages==[""] and not server.is_connection_available())
	await node.open(["a"])
	node.buy("missing")
	assert(stages.pop_back()=="")

	node.buy("a")
	assert(stages.pop_back()=="Vui lòng đợi khởi tạo gói mua")
	await serve("200 OK",Codec.encode("payment_request_rep",{3:"a",4:"issued"}))
	assert(store.bought==[["a","issued"]] and stages.pop_back()=="")
	assert(seen[0][0].begins_with("POST /pay/PaymentCreate.aspx "))
	assert(Codec.decode("payment_request",seen[0][1])=={1:17,2:"sample",3:"old",4:"a",5:3,6:"fixture",7:"ANDROID"})

	store.purchased.emit("receipt")
	assert(stages.pop_back()=="Xác thực hóa đơn")
	await serve("200 OK",Codec.encode("payment_verify_rep",{2:"ok"}))
	assert(seen[1][0].begins_with("POST /pay/PaymentVerify.aspx "))
	assert(Codec.decode("recipe_verify",seen[1][1])=={1:17,2:"sample",3:"issued",4:"receipt",5:4})
	assert(notices.pop_back()==["Mua gói thành công","ok"])

	# Replies that must not reach the store.
	for row in [["200 OK",PackedByteArray(),["Lỗi đăng nhập",Checkout.Orders.MAINTENANCE]],
		["200 OK",Codec.encode("payment_request_rep",{1:-2,2:"từ chối"}),["Lỗi thanh toán","từ chối"]],
		["500 Error",PackedByteArray(),["Lỗi thanh toán","Không thể kết nối với máy chủ"]],
		["302 Found",PackedByteArray(),["Lỗi thanh toán","Không thể kết nối với máy chủ"]],
		["",PackedByteArray(),["Lỗi thanh toán","Không thể kết nối với máy chủ"]]]:
		node.buy("a")
		await serve(row[0],row[1])
		for i in 20:
			await process_frame
		assert(notices.pop_back()==row[2] and stages.back()=="","%s"%[row[0]])
	assert(store.bought.size()==1 and notices.is_empty())
	store.failed.emit()
	assert(stages.back()=="")
	node.free()
	print("PASS store checkout posts, replies and receipts")
	quit()
