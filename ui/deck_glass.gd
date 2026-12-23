extends RefCounted
## Fine anodized rims with a cut on each corner.
static func contour(r: Rect2, cut: float) -> PackedVector2Array:
	var x := r.position.x
	var y := r.position.y
	var u := r.end.x
	var v := r.end.y
	return PackedVector2Array([Vector2(x+cut,y),Vector2(u-cut,y),Vector2(u,y+cut),
		Vector2(u,v-cut),Vector2(u-cut,v),Vector2(x+cut,v),Vector2(x,v-cut),Vector2(x,y+cut)])


static func panel(c: Control, r: Rect2, cut: float, ink: Color, edge: Color, accent := false) -> void:
	var pts := contour(r, cut)
	c.draw_colored_polygon(pts,ink)
	pts.append(pts[0])
	if accent:
		for i in 5:
			c.draw_polyline(pts,Color(edge,0.065),4.0+i*3,true)
	c.draw_polyline(pts,edge,2.3 if accent else 1.1,true)


static func wave(c: Control, samples: Array, r: Rect2, k: float, tint: Color) -> void:
	var n := int(r.size.x / 4.0)
	for i in n:
		var t := float(i) / (n-1)
		var v := 0.16 if samples.is_empty() else float(samples[roundi(t*(samples.size()-1))])*0.01
		var pos := Vector2(r.position.x+r.size.x*t,r.get_center().y)
		var a := Vector2(0, 1.3+v*r.size.y*0.48)
		var col := tint if t <= k else Color(0.94,0.90,0.87,0.42)
		if t<=k:
			c.draw_line(pos-a, pos+a, Color(tint,0.15),5,true)
		c.draw_line(pos-a,pos+a,col,2.4,true)


## Ambient rotation, shuffle the collection, stop.
static func mode_icon(b: Button, index: int, at := Vector2(INF, INF)) -> void:
	var c := at if at.is_finite() else b.size * 0.5
	var ink := Color.WHITE if b.has_focus() or b.is_hovered() else b.get_theme_color("font_color")
	match index:
		0:
			for i in 5:
				var p := c + Vector2(4.5*(i-2),0)
				var h := Vector2(0,[4,8,5,10,3][i])
				b.draw_line(p-h,p+h,ink,2.2,true)
		1:
			for i in [-1,1]:
				var tip := c+Vector2(10,i*6)
				b.draw_polyline(PackedVector2Array([c+Vector2(-10,-i*6),c+Vector2(-6,-i*6),c+Vector2(5,i*6),tip]),ink,2.0,true)
				b.draw_polyline(PackedVector2Array([tip+Vector2(-3,-3),tip,tip+Vector2(-3,3)]),ink,2.0,true)
		2:
			b.draw_rect(Rect2(c-Vector2(6,6),Vector2(12,12)),ink)
