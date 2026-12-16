extends RefCounted
const PRIORITY := {"+":1,"-":1,"*":2,"/":2}
var infix:String

func _init(text:String):
	infix = RegEx.create_from_string("\\s").sub(text,"",true)

func postfix() -> String:
	var out := PackedStringArray()
	var stack := []
	var number := ""
	for token in infix:
		if token in "0123456789.":
			number += token
			continue
		if not number.is_empty():
			out.append(number)
			number = ""
		if token=="(":
			stack.append(token)
		elif token==")":
			while not stack.is_empty():
				var op:String = stack.pop_back()
				if op=="(":
					break
				out.append(op)
		elif PRIORITY.has(token):
			while not stack.is_empty() and PRIORITY.get(stack.back(),0)>=PRIORITY[token]:
				out.append(stack.pop_back())
			stack.append(token)
	if not number.is_empty():
		out.append(number)
	while not stack.is_empty():
		out.append(stack.pop_back())
	return " ".join(out)

func result():
	var numbers := PackedFloat32Array()
	for token in postfix().split(" "):
		if not PRIORITY.has(token):
			if not token.is_valid_float():
				return "FormatException"
			numbers.append(token.to_float())
			continue
		if numbers.is_empty():
			return "InvalidOperationException"
		var right := numbers[-1]
		numbers.resize(numbers.size()-1)
		var left := 0.0
		if not numbers.is_empty():
			left = numbers[-1]
			numbers.resize(numbers.size()-1)
		match token:
			"+": numbers.append(left+right)
			"-": numbers.append(left-right)
			"*": numbers.append(left*right)
			"/": numbers.append(left/right)
	return numbers[-1]
