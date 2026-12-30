extends RefCounted
var progress := 0.0
func step(stretch: float, dt: float, waist: bool) -> bool:
	if stretch < 0.3:
		progress = maxf(0.0, progress - dt * 0.8)
	else:
		progress += dt * minf(stretch / 0.3, 2.0) / (2.5 if waist else 1.5)
	return progress >= 1.0
