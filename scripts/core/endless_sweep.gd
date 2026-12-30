extends RefCounted
## Exact continuous contact between moving and stationary axis-aligned boxes.
## Expand the stationary box by moving half-extents; find the first hit on
## the center segment using the slab method (including the start overlap).
static func contact_time(a: Vector2, b: Vector2, box: Rect2, half_size: Vector2) -> float:
	var min_corner := box.position-half_size
	var max_corner := box.end+half_size
	var d := b-a
	var enter := 0.0
	var exit := 1.0
	for axis in 2:
		if absf(d[axis])<0.000001:
			if a[axis]<min_corner[axis] or a[axis]>max_corner[axis]:
				return INF
		else:
			var t1 := (min_corner[axis]-a[axis])/d[axis]
			var t2 := (max_corner[axis]-a[axis])/d[axis]
			enter=maxf(enter,minf(t1,t2))
			exit=minf(exit,maxf(t1,t2))
			if enter>exit: return INF
	return enter
