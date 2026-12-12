extends SubViewport

const Ink = preload("res://code/card_ink.gd")
var world: Node3D
var camera: Camera3D
var furniture: Node3D
var cards: Dictionary = {}
var textures: Dictionary = {}
var flights: Array = []
var card_meshes: Dictionary = {}
var elapsed: float = 0
var height_units: float = 1280
var render_scale: float = 1.0
var stock: Node3D
var base: Node3D
var hover_slot: int = -1
var reduced: bool = false
var last_spec: String = ""
var back_art: Texture2D = preload("res://assets/harbor/card-back-shell.png")
var draw_bounds := Rect2()
var base_bounds := Rect2()
var landings: Array = []
var reject_time: Dictionary = {}
signal card_landed(center: Vector2)
signal final_card_settled
var finale_age: float = -1
const FINALE_HOLD: float = .1
const FINALE_SLOW: float = .3
const FINALE_SPEED: float = .5
var lamp_materials: Array = []

func _init() -> void:
	size=Vector2i(720,1280)
	transparent_bg=true
	own_world_3d=true
	gui_disable_input=true
	msaa_3d=Viewport.MSAA_4X
	render_target_update_mode=SubViewport.UPDATE_ALWAYS

func _ready() -> void:
	world=Node3D.new()
	add_child(world)
	camera=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=12.8
	camera.position=Vector3(0,18,9)
	world.add_child(camera)
	camera.look_at(Vector3.ZERO)
	camera.current=true
	var environment := WorldEnvironment.new()
	var settings := Environment.new()
	settings.background_mode=Environment.BG_COLOR
	settings.background_color=Color(0,0,0,0)
	settings.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	settings.ambient_light_color=Color("b4c8cc")
	settings.ambient_light_energy=.68
	settings.tonemap_mode=Environment.TONE_MAPPER_LINEAR
	environment.environment=settings
	world.add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-52,-32,-8)
	sun.light_color=Color("ffe5b4")
	sun.light_energy=1.0
	sun.shadow_enabled=false
	sun.directional_shadow_max_distance=40
	sun.shadow_bias=.02
	sun.shadow_normal_bias=.5
	world.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees=Vector3(-60,135,0)
	fill.light_color=Color("8ebbc9")
	fill.light_energy=.42
	world.add_child(fill)
	furniture=Node3D.new()
	world.add_child(furniture)
	_build_table()

func material(color: Color, roughness: float = .7, metallic: float = 0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color=color
	m.roughness=roughness
	m.metallic=metallic
	return m

func point(pixel: Vector2, elevation: float = 0) -> Vector3:
	var ray: Vector3 = camera.project_ray_origin(pixel * render_scale)
	var normal: Vector3 = camera.project_ray_normal(pixel * render_scale)
	return ray+normal*((elevation-ray.y)/normal.y)

func dims(rect: Rect2) -> Vector2:
	var a: Vector3 = point(rect.position)
	var b: Vector3 = point(rect.end)
	return Vector2(absf(b.x-a.x),absf(b.z-a.z))

func ring(w: float, d: float, radius: float, y: float) -> PackedVector3Array:
	var points := PackedVector3Array()
	var r: float = minf(radius,minf(w,d)/2-.001)
	for corner in 4:
		var c := Vector2((w/2-r)*[1,1,-1,-1][corner],(d/2-r)*[-1,1,1,-1][corner])
		for j in 7:
			var angle: float = -PI/2+corner*PI/2+j*PI/12
			points.append(Vector3(c.x+cos(angle)*r,y,c.y+sin(angle)*r))
	return points

func rounded(w: float, d: float, h: float, radius: float, bevel: float = .012) -> ArrayMesh:
	var key: String = str([w,d,h,radius,bevel])
	if card_meshes.has(key): return card_meshes[key]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	var lower: PackedVector3Array = ring(w-bevel*2,d-bevel*2,radius-bevel,0)
	var rings: Array = [lower,ring(w,d,radius,bevel),ring(w,d,radius,h-bevel),ring(w-bevel*2,d-bevel*2,radius-bevel,h)]
	for layer in 3:
		var a: PackedVector3Array = rings[layer]
		var b: PackedVector3Array = rings[layer+1]
		for i in a.size():
			var n: int = (i+1)%a.size()
			for vertex in [a[i],b[i],a[n],a[n],b[i],b[n]]: tool.add_vertex(vertex)
	var top: PackedVector3Array = rings.back()
	for i in top.size():
		for vertex in [Vector3(0,h,0),top[i],top[(i+1)%top.size()]]: tool.add_vertex(vertex)
	tool.generate_normals()
	var mesh: ArrayMesh = tool.commit()
	card_meshes[key]=mesh
	return mesh

func solid(parent: Node3D, mesh: Mesh, mat: Material, where: Vector3) -> MeshInstance3D:
	var object := MeshInstance3D.new()
	object.mesh=mesh
	object.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	object.material_override=mat
	object.position=where
	parent.add_child(object)
	return object

func _build_table() -> void:
	for child in furniture.get_children(): child.queue_free()
	lamp_materials.clear()


func configure(new_height: float, pixel_width: float = 720) -> void:
	var next_scale: float = clampf(pixel_width / 720, 1.0, 2.0)
	if is_equal_approx(height_units,new_height) and is_equal_approx(render_scale,next_scale): return
	height_units=new_height
	render_scale=next_scale
	size=Vector2i(roundi(720 * render_scale),roundi(new_height * render_scale))
	camera.size=new_height/100
	_build_table()
	last_spec=""

func ink(value: int, compact: bool = false) -> Texture2D:
	var key: int=value+(100 if compact and value>=0 else 0)
	if textures.has(key): return textures[key]
	var viewport := SubViewport.new()
	var density: int=2
	viewport.size=Vector2i(192,272)*density
	viewport.transparent_bg=true
	viewport.disable_3d=true
	viewport.gui_disable_input=true
	viewport.set_meta("ink_value",value)
	viewport.render_target_update_mode=SubViewport.UPDATE_ONCE
	add_child(viewport)
	var drawing := Ink.new()
	drawing.value=value
	drawing.compact=compact
	drawing.reverse=back_art
	drawing.size=Vector2(192,272)
	drawing.scale=Vector2.ONE*density
	viewport.add_child(drawing)
	textures[key]=viewport.get_texture()
	return textures[key]

func make_card(value: int, rect: Rect2, compact: bool = false) -> Node3D:
	var root := Node3D.new()
	world.add_child(root)
	var d: Vector2 = dims(rect)
	var body: MeshInstance3D = solid(root,rounded(d.x,d.y,.049,.08,.012),material(Color("c7b695"),.82),Vector3.ZERO)
	body.name="PaperEdge"
	var lip: MeshInstance3D = solid(root,rounded(d.x-.008,d.y-.008,.014,.078,.005),material(Color("fff2d9"),.78),Vector3(0,.046,0))
	lip.name="IvoryLip"
	var plane := PlaneMesh.new()
	plane.size=Vector2(d.x-.012,d.y-.012)
	var face := material(Color.WHITE,.88)
	face.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	face.albedo_texture=ink(value,compact)
	face.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	face.cull_mode=BaseMaterial3D.CULL_DISABLED
	var top: MeshInstance3D = solid(root,plane,face,Vector3(0,.062,0))
	top.name="PrintedFace"
	root.set_meta("rect",rect)
	root.set_meta("value",value)
	root.set_meta("rest",point(rect.get_center())+Vector3(0,.09,0))
	root.position=root.get_meta("rest")
	return root

func sync(logic: RefCounted, rects: Array, reserve_rect: Rect2, surface_rect: Rect2, show_covered: bool, motion: bool) -> void:
	reduced=not motion
	draw_bounds=reserve_rect
	base_bounds=surface_rect
	var key: String = str([logic.origin.field,logic.origin.head,logic.geometry.points,height_units,render_scale])
	if key!=last_spec:
		for item in cards.values(): item.queue_free()
		cards.clear()
		last_spec=key
	for slot in rects.size():
		if logic.vanished & (1<<slot):
			if cards.has(slot): cards[slot].queue_free(); cards.erase(slot)
			continue
		var face_up: bool = logic.exposed(slot) or show_covered
		var compact: bool=logic.origin.field.size()>10
		var value: int = int(logic.origin.field[slot]) if face_up else -1
		if cards.has(slot) and cards[slot].get_meta("value")!=value:
			cards[slot].queue_free()
			cards.erase(slot)
			var revealed: Node3D = make_card(value,rects[slot],compact)
			cards[slot]=revealed
			if motion:
				revealed.rotation.x=-.7
				var tween := revealed.create_tween()
				tween.tween_property(revealed,"rotation:x",0.0,.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		if not cards.has(slot): cards[slot]=make_card(value,rects[slot],compact)
		var item: Node3D = cards[slot]
		var rest: Vector3 = point(rects[slot].get_center())+Vector3(0,.055+slot*.0035,0)
		item.set_meta("rest",rest)
		if reduced: item.position=rest
	if is_instance_valid(stock): stock.queue_free()
	stock=Node3D.new()
	world.add_child(stock)
	for i in mini(6,logic.reserve.size()):
		var layer: Node3D = make_card(-1,reserve_rect)
		layer.reparent(stock)
		layer.position=point(reserve_rect.get_center())+Vector3(i*.013,.055+i*.023,0)
	if is_instance_valid(base): base.queue_free()
	if not logic.surface.is_empty():
		base=make_card(int(logic.surface.back()),surface_rect)
		base.position=point(surface_rect.get_center())+Vector3(0,.075,0)
	for i in lamp_materials.size():
		var lit: bool = logic.run >= [3,5,8][i]
		lamp_materials[i].emission_enabled=lit
		lamp_materials[i].emission=Color("ffc76c")
		lamp_materials[i].albedo_color=Color("ffcf72") if lit else Color("73623f")

func polygon(slot: int) -> PackedVector2Array:
	var output := PackedVector2Array()
	if not cards.has(slot): return output
	var node: Node3D = cards[slot]
	var d: Vector2 = dims(node.get_meta("rect"))
	for corner in [Vector3(-d.x/2,.063,-d.y/2),Vector3(d.x/2,.063,-d.y/2),Vector3(d.x/2,.063,d.y/2),Vector3(-d.x/2,.063,d.y/2)]:
		output.append(camera.unproject_position(node.to_global(corner)) / render_scale)
	return output

func hit(point_2d: Vector2) -> int:
	var order: Array = cards.keys()
	order.sort()
	order.reverse()
	for slot in order:
		if Geometry2D.is_point_in_polygon(point_2d,polygon(int(slot))): return int(slot)
	return -1

func fly_card(slot: int, final_card: bool = false) -> void:
	if not cards.has(slot) or reduced: return
	var item: Node3D = cards[slot]
	cards.erase(slot)
	flights.append({"node":item,"from":item.position,"to":point(base_bounds.get_center())+Vector3(0,.12,0),"age":0.0,"trail":[],"final":final_card})

func fly_draw(value: int) -> void:
	if reduced: return
	var item: Node3D = make_card(value,draw_bounds)
	flights.append({"node":item,"from":item.position,"to":point(base_bounds.get_center())+Vector3(0,.12,0),"age":0.0,"trail":[]})

func reject(slot: int) -> void:
	if not reduced and cards.has(slot): reject_time[slot] = .24

func clear_motion() -> void:
	for flight in flights: flight.node.queue_free()
	flights.clear()
	hover_slot=-1
	reject_time.clear()
	landings.clear()
	finale_age=-1
	if is_instance_valid(base): base.scale=Vector3.ONE

func _process(dt: float) -> void:
	elapsed+=dt
	if finale_age>=0:
		finale_age+=dt
		if is_instance_valid(base):
			var t: float = clampf((finale_age-FINALE_HOLD)*FINALE_SPEED/.15,0,1)
			base.scale=Vector3.ONE*(1.0+sin(t*PI)*.06)
		if finale_age>=FINALE_HOLD+FINALE_SLOW:
			finale_age=-1
			final_card_settled.emit()
	for slot in cards:
		var item: Node3D = cards[slot]
		var rest: Vector3 = item.get_meta("rest")
		var lift: float = .17 if slot==hover_slot and not reduced else 0.0
		item.position=item.position.lerp(rest+Vector3.UP*lift,minf(1,dt*15))
		if reject_time.has(slot):
			reject_time[slot]-=dt
			if reject_time[slot]<=0:
				reject_time.erase(slot)
				item.position=rest
			else: item.position=rest+Vector3.RIGHT*sin((.24-reject_time[slot])*PI*24)*.045
	for flight in flights:
		flight.age+=dt
		var t: float = clampf(flight.age/.34,0,1)
		var ease: float = 1-pow(1-t,3)
		flight.node.position=flight.from.lerp(flight.to,ease)+Vector3.UP*sin(t*PI)*.9
		flight.node.rotation.z=sin(t*PI)*.14
		flight.trail.append(camera.unproject_position(flight.node.position)/render_scale)
		while flight.trail.size()>4: flight.trail.pop_front()
		if t>=1:
			flight.node.queue_free()
			card_landed.emit(base_bounds.get_center())
			if flight.get("final",false):
				finale_age=0
			elif is_instance_valid(base):
				var landed: Node3D = base
				var tween := landed.create_tween()
				tween.tween_property(landed,"scale",Vector3.ONE*1.06,.07)
				tween.tween_property(landed,"scale",Vector3.ONE,.09)
	flights=flights.filter(func(f): return f.age<.34)

func set_shell_back(active: bool) -> void:
	back_art = load("res://assets/harbor/card-back-shell.png" if active else "res://assets/card-back-compass.png")
	textures.erase(-1)
	for child in get_children():
		if child is SubViewport and child.get_meta("ink_value",-100) == -1: child.queue_free()
	last_spec = ""
