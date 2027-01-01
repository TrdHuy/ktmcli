# Nhận ra món thật sự vào túi sau mỗi lần chế (KiemTheMobile#492). Server báo chế xong mà không nói ra món nào, nên so số lượng các thành phẩm
# của công thức trước lúc gửi với lúc này. Món có thể vào túi trước hoặc sau lời báo một chút.
extends RefCounted

# Chờ món thêm chừng này giây sau lời báo rồi thôi, không đoán.
const PATIENCE := 1.5

var expected := {}             # thành phẩm của lần đang chờ -> số có trước lúc gửi
var open := []                 # các lần đã báo xong mà chưa thấy món: {"turn", "before", "left"}
var results := []              # {"turn", "items": {mã món: số nhận thêm}}, forge_desk.gd lấy đi

func expect(recipe:Dictionary,stock:Dictionary):
	expected = {}
	for product in recipe.ListProduceOut:
		expected[int(product.ItemTemplateID)] = stock.get(int(product.ItemTemplateID),0)

func close(turn:int):
	if expected:
		open.append({"turn":turn,"before":expected,"left":PATIENCE})
	expected = {}

func cancel():
	expected = {}

func advance(delta:float):
	for row in open:
		row.left -= delta

func watch(stock:Dictionary):
	while open:
		var row:Dictionary = open[0]
		var gained := {}
		for id in row.before:
			if stock.get(id,0)>row.before[id]:
				gained[id] = stock.get(id,0)-row.before[id]
		if not gained and row.left>0:
			return
		open.pop_front()
		results.append({"turn":row.turn,"items":gained})
		# Lần sau đã gửi trước khi món này kịp vào túi: món này không phải của lần sau.
		for later in [expected]+open.map(func(next): return next.before):
			for id in gained:
				if later.has(id):
					later[id] = maxi(later[id],stock.get(id,0))

func take() -> Array:
	var ready := results
	results = []
	return ready
