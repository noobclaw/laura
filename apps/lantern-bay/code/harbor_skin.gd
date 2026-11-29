extends RefCounted

const PLATE = preload("res://assets/card-face-soft.png")

static func draw_on(canvas: CanvasItem, area: Rect2, tint: Color = Color.WHITE) -> void:
	var source: Vector2=PLATE.get_size()
	var cut: float=source.y*.09
	var edge: float=minf(area.size.y*.34,24)
	var sx: Array=[0.0,cut,source.x-cut,source.x]
	var sy: Array=[0.0,cut,source.y-cut,source.y]
	var dx: Array=[area.position.x,area.position.x+edge,area.end.x-edge,area.end.x]
	var dy: Array=[area.position.y,area.position.y+edge,area.end.y-edge,area.end.y]
	for row in 3:
		for col in 3:
			canvas.draw_texture_rect_region(PLATE,Rect2(dx[col],dy[row],dx[col+1]-dx[col],dy[row+1]-dy[row]),Rect2(sx[col],sy[row],sx[col+1]-sx[col],sy[row+1]-sy[row]),tint)
