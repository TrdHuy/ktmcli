extends RefCounted

# Shared alpha timeline for an image or a text control. The caller supplies
# frame delta, so pausing and time scaling match the rest of the UI.
var duration := 2.0
var elapsed := 0.0
var rising := true
var hold := 0
var alpha := 0.0
var playing := false

func play():
	elapsed = 0
	rising = true
	hold = 0
	alpha = 0
	playing = true

func stop():
	playing = false

func advance(delta:float) -> float:
	if not playing:
		return alpha
	if hold>0:
		hold -= 1
		return alpha
	# A non-positive half skips interpolation and only yields its endpoints.
	if duration<=0:
		alpha = 1.0 if rising else 0.0
		rising = not rising
		hold = 1
		return alpha
	elapsed += delta
	var ratio := clampf(elapsed/(duration/2),0.0,1.0)
	alpha = ratio if rising else 1.0-ratio
	if ratio>=1:
		rising = not rising
		elapsed = 0
		# Yield the final alpha once, then the following step's initial alpha.
		hold = 2
	return alpha
