class_name FieldModels
extends RefCounted
## Deterministic timber frames, pottery and field stations. Shared textures are
## the same offline maps used by the Overgrowth art pipeline.

const BARK := preload("res://assets/textures/bark_hardwood.png")
const SOIL := preload("res://assets/textures/forest_soil.png")
const ROCK := preload("res://assets/textures/cliff_rock.png")
const LEAF := preload("res://assets/models/fern_clump.glb")
const WOOD := Color("bb9469")
const CLAY := Color("c47d53")

static func material(texture: Texture2D, color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = texture
	mat.albedo_color = color
	mat.roughness = 0.91
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


static func beam(root: Node3D, a: Vector3, b: Vector3, r: float, mat: Material, top: float = -1) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.radial_segments = 10
	m.rings = 1
	m.height = a.distance_to(b)
	m.bottom_radius = r
	m.top_radius = r * 0.92 if top < 0 else top
	m.material = mat
	var node := MeshInstance3D.new()
	node.mesh = m
	node.position = (a+b)*0.5
	node.quaternion = Quaternion(Vector3.UP, (b-a).normalized())
	root.add_child(node)
	return node


static func jar(parent: Node3D, origin: Vector3, mat: Material) -> void:
	var radii: Array[float] = [0.16,0.24,0.26,0.14,0.14,0.18]
	var levels: Array[float] = [0.0,0.12,0.34,0.48,0.56,0.60]
	for i: int in 5:
		beam(parent,origin+Vector3.UP*levels[i],origin+Vector3.UP*levels[i+1],radii[i],mat,radii[i+1])
	beam(parent,origin+Vector3.UP*0.6,origin+Vector3.UP*0.61,0.145,material(SOIL,Color("36271d")))


static func frame(root: Node3D, public_well: bool) -> void:
	var wood: Material = material(BARK,WOOD)
	var cane: Material = material(BARK,Color("af955c") if not public_well else Color("497e71"))
	for side: float in [-1.0,1.0]:
		for z: float in [-0.92,0.92]:
			beam(root,Vector3(side*1.18,-0.4,z),Vector3(side*1.18,1.76,z),0.082,wood)
			beam(root,Vector3(side*1.45,1.54,z),Vector3(0,2.48,z),0.07,wood)
			beam(root,Vector3(side*1.18,1.12,z),Vector3(side*0.56,1.69,z),0.048,wood)
		beam(root,Vector3(side*1.18,1.69,-1.22),Vector3(side*1.18,1.69,1.22),0.07,wood)
		for i: int in 17:
			var x: float = side * i * 0.092
			var y: float = 2.52 - absf(x)*0.64
			beam(root,Vector3(x,y,-1.29),Vector3(x,y,1.29),0.079,cane,0.077)
	beam(root,Vector3(0,2.62,-1.36),Vector3(0,2.62,1.36),0.09,wood)
	for i: int in 7:
		var y: float = 0.12 + i*0.2
		beam(root,Vector3(-1.18,y,-0.94),Vector3(1.18,y,-0.94),0.108,wood)
	for s: float in [-0.8,0.8]:
		beam(root,Vector3(s,-0.3,-0.44),Vector3(s,0.82,-0.44),0.13,wood)
	for i: int in 5:
		beam(root,Vector3(-1.09,0.84,-0.69+i*0.12),Vector3(1.09,0.84,-0.69+i*0.12),0.075,wood)
	jar(root,Vector3(-0.64,0.91,-0.42),material(ROCK,CLAY))
	if public_well:
		jar(root,Vector3(0.64,0.91,-0.42),material(ROCK,CLAY))
		var stone: Material = material(ROCK, Color("a18a72"))
		for i: int in 4:
			beam(root,Vector3(0,i*0.16,0.38),Vector3(0,i*0.16+0.15,0.38),0.62,stone,0.63)
		beam(root,Vector3(0,0.63,0.38),Vector3(0,0.65,0.38),0.54,material(ROCK,Color("428587")))
		beam(root,Vector3(0,0.72,-0.14),Vector3(0,1.61,-0.14),0.058,wood)
		beam(root,Vector3(0,1.54,-0.14),Vector3(0,1.48,0.42),0.067,wood)
		var water: StandardMaterial3D = material(ROCK,Color("77b3bf"))
		beam(root,Vector3(0,0.65,0.42),Vector3(0,1.46,0.42),0.022,water)


static func build(kind: String, stage: int = 0) -> Node3D:
	var root := Node3D.new()
	var wood: Material = material(BARK,WOOD)
	var rock: Material = material(ROCK,Color("958979"))
	match kind:
		"shelter","cistern":
			frame(root,kind=="cistern")
		"plot":
			for s: float in [-0.63,0.63]:
				beam(root,Vector3(s,0.13,-0.71),Vector3(s,0.13,0.71),0.11,wood)
				beam(root,Vector3(-0.7,0.15,s),Vector3(0.7,0.15,s),0.11,wood)
			for x: int in 5:
				beam(root,Vector3(-0.44+x*0.22,0.09,-0.62),Vector3(-0.44+x*0.22,0.09,0.62),0.14,material(SOIL,Color("846245")))
			if stage > 0:
				for i: int in 9:
					var sprout: Node3D = LEAF.instantiate()
					sprout.position = Vector3((i%3-1)*0.39,0.21,(floori(i/3.0)-1)*0.39)
					sprout.scale = Vector3.ONE * (0.16 + stage*0.18)
					sprout.rotation.y = i*1.7
					root.add_child(sprout)
		"fire","kiln":
			var kiln: bool = kind=="kiln"
			if kiln:
				var clay: Material = material(ROCK,CLAY)
				beam(root,Vector3.DOWN*0.16,Vector3.UP*0.65,0.61,clay,0.53)
				beam(root,Vector3.UP*0.65,Vector3.UP*1.03,0.54,clay,0.31)
				beam(root,Vector3.UP*1.03,Vector3.UP*1.31,0.26,clay,0.22)
				beam(root,Vector3.UP*1.31,Vector3.UP*1.32,0.18,material(SOIL,Color("241d19")))
			for i: int in 11:
				var p := Vector3(cos(i*TAU/11),0,sin(i*TAU/11))*0.57
				beam(root,p-Vector3.UP*0.08,p+Vector3.UP*(0.16+0.025*sin(i)),0.18,rock)
			var offset := Vector3(0,0.30,0.53) if kiln else Vector3(0,0.14,0)
			var hot: bool = not kiln or stage==1
			var glow: StandardMaterial3D = material(SOIL,Color("281e16"))
			if hot:
				glow.emission_enabled = true
				glow.emission = Color("ff7624")
				glow.emission_energy_multiplier = 2.4
				var light := OmniLight3D.new()
				light.position = offset + Vector3(0,0.45,0.18)
				light.light_color = Color("ffad64")
				light.omni_range = 4.0
				root.add_child(light)
			if kiln:
				beam(root,offset,offset+Vector3(0,0,0.09),0.21,glow)
				if stage==2:
					jar(root,Vector3(0,1.32,0),material(ROCK,CLAY))
			else:
				for i: int in 7:
					var end := Vector3(cos(i*TAU/7),0,sin(i*TAU/7))*0.39
					beam(root,end,Vector3.UP*0.43-end*0.3,0.06,wood)
					beam(root,end*0.71,Vector3.UP*(0.22+0.16*absf(sin(i))),0.083,glow,0.015)
	return root
