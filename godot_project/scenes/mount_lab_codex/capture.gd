extends RefCounted
## Actual rendered frames. Only the camera for the size chart is orthographic.
const Lab := preload("mount_lab.gd")
const Strike := preload("mount_strike.gd")
const Actor := preload("mount_actor.gd")
var lab: Lab
var demo: Strike
var path: String
var errors := 0


func render(host: Lab, output: String) -> int:
	lab = host
	demo = host.demo
	path = output
	demo.slow = false
	demo.left = lab.mobile
	demo.elevation = 1 if lab.mobile else 0
	demo.select(2 if lab.mobile else 1)
	demo.assist = true
	demo.set_light(not lab.mobile)
	demo.clock = 0.18
	demo.begin(Strike.Mode.STRIKE)
	demo.advance(demo.contact - (0.106 if lab.mobile else 0.065))
	await photo("mobile_1872x864.png" if lab.mobile else "pc_1920x1080.png")
	if lab.mobile:
		return errors
	lab.hud.hide()
	for id: int in [1,2,3]:
		demo.select(id)
		demo.clock = 0.0
		demo.begin(Strike.Mode.IDLE)
		# 5 idle samples, then real time at 25 fps, including the 50 ms freeze.
		for n: int in 55:
			if n == 5:
				demo.begin(Strike.Mode.STRIKE)
			else:
				demo.advance(0.04)
			await photo("action_%02d_%02d.tmp" % [id+1,n],true)
		print("Action %02d / 55 frames" % (id+1))
	for id: int in [0,2]:
		demo.select(id)
		demo.begin(Strike.Mode.MOVE)
		demo.advance(0.33 if id == 0 else 0.40)
		await photo("move_%02d.tmp" % (id+1),true)
	# Match the clock, motion and camera exactly across the A/B pair.
	for id: int in [1,2,4,5]:
		demo.select(id)
		demo.clock = 0.174
		demo.begin(Strike.Mode.IDLE)
		for enabled: bool in [false,true]:
			demo.assist = enabled
			demo.advance(0)
			var point := demo.camera.unproject_position(demo.unit.grip())
			var rect := Rect2i(roundi(point.x)-316,roundi(point.y)-194,552,440)
			await photo("wing_%02d_%d.tmp" % [id+1,int(enabled)],false,rect)
	await lineup()
	return errors


func photo(file: String, half: bool = false, region: Rect2i = Rect2i()) -> void:
	lab.hud.queue_redraw()
	await RenderingServer.frame_post_draw
	var frame := lab.get_viewport().get_texture().get_image()
	if region.has_area():
		frame = frame.get_region(region)
	if half:
		frame.resize(960,540,Image.INTERPOLATE_BILINEAR)
	var result := frame.save_png(path.path_join(file))
	if result != OK:
		errors += 1
		push_error("Frame write failed " + file)


func lineup() -> void:
	demo.begin(Strike.Mode.IDLE)
	demo.unit.hide()
	demo.enemy.hide()
	demo.stage.lutz.hide()
	for bank: Node3D in [demo.stage.lane,demo.stage.ledge]:
		for node: Node3D in bank.get_children():
			if node != demo.stage.ledge and not (node is MeshInstance3D and node.mesh is BoxMesh):
				node.hide()
	# Neutral backdrop behind the common baseline for pixel-height comparisons.
	var backdrop := MeshInstance3D.new()
	var flat := QuadMesh.new()
	flat.size = Vector2(15,5)
	backdrop.mesh = flat
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("475978")
	backdrop.material_override = mat
	backdrop.position = Vector3(0,1,-1.9)
	backdrop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	demo.add_child(backdrop)
	var view := Basis(Vector3.RIGHT,-0.105)
	demo.camera.basis = view
	demo.camera.position = Vector3(0,0.79,0) + view.z * 8.0
	demo.camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	demo.camera.keep_aspect = Camera3D.KEEP_WIDTH
	demo.camera.size = 13.2
	var meta := Actor.read_meta()
	var centers := [-5.90, -4.59, -2.74, -0.58, 1.40, 3.22, 5.35]
	for i: int in 7:
		var actor := Actor.new()
		demo.add_child(actor)
		actor.position.x = centers[i]
		if i == 0:
			actor.infantry("elias")
			actor.stand(view,0,false)
		else:
			actor.mount(meta,i-1,Actor.RIDERS[i-1])
			actor.pose(view,"idle",0.0,0.0,false,0,0,false)
	await photo("scale.tmp",false,Rect2i(0,336,1920,380))
