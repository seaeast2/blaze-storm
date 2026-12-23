extends SceneTree
# Optional art baker. The playable project loads the saved resources directly.
const OUT = "res://scenery/"
var noise = FastNoiseLite.new()
var rng = RandomNumberGenerator.new()
var atlas
var vertices = PackedVector3Array()
var uv = PackedVector2Array()
var indices = PackedInt32Array()

func n(x,y):
	return noise.get_noise_2d(x,y)*0.5+0.5

func material(img,name):
	var tex=ImageTexture.create_from_image(img)
	var path=OUT+name+".res"
	assert(ResourceSaver.save(tex,path)==OK)
	var mat=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.texture_repeat=false
	mat.albedo_texture=load(path)
	return mat

func sky(s):
	var img=Image.create(256,256,false,Image.FORMAT_RGB8)
	var tint=[Color("22d5ce"),Color("fc5026"),Color("419fff"),Color("ff6229")][s]
	for y in 256:
		for x in 256:
			var p=Vector2(x,y)
			var clouds=n(x+80*s,y*1.6)
			var c=Color("040b20")
			if s==0:
				# Wind streaks, sand bars and a strip of sunlight on deep water.
				var surf=n(x*0.7,y*4.0+18*clouds)
				var shelf=n(x*0.54+clouds*12,y*0.38)
				c=Color("05132f").lerp(Color("0b6083"),surf*0.58+shelf*0.34)
				c+=tint*(maxf(0,shelf-0.51)*1.55+maxf(surf-0.69,0)*0.9)
				c+=Color("b0ffe7")*maxf(0.0,1.0-absf(x-68+clouds*32)/34)*pow(surf,6)*2
				if shelf>0.68:
					c=Color("274d5b")*clouds if shelf>0.707 else Color("6bf6ea")*surf
			elif s==1:
				var r=n(x*1.3+clouds*36,y*0.93+clouds*24)
				var vein=absf(r-0.52)
				var heat=clampf(0.56+0.48*sin(x*0.035+y*0.019),0.05,1)
				c=Color("110f26")+Color("623243")*clouds*0.85
				c+=Color("c3250a")*exp(-vein*30)*heat+Color("ffad38")*exp(-vein*180)*heat
			else:
				var dust=pow(n(x*0.75,y+clouds*24),3)
				c+=Color("2c246b")*clouds+Color("4a317d")*dust
				c+=tint*dust*0.54
				if rng.randf()<0.011:c+=Color("accfff")*rng.randf_range(0.25,0.9)
				var d=p-(Vector2(89,108) if s==2 else Vector2(166,120))
				var radius=56.0 if s==2 else 67.0
				var dist=d.length()-radius
				var glow=exp(-maxf(0,dist)*0.073)
				if s==2:
					c+=tint*glow*0.58
					if dist<0:
						var z=sqrt(maxf(0,radius*radius-d.length_squared()))
						var lambert=maxf(0,(-d.x*0.56-d.y*0.75+z*0.26)/radius)
						var haze=n(x*0.85,y*2.8+z*0.3)
						c=Color("0b1231")+Color("4986d8")*lambert+Color("adfeff")*lambert*pow(haze,3)
						c+=Color("4bcffa")*exp(dist*0.27)
					var ring=d.rotated(0.4)
					var span=Vector2(ring.x,ring.y*4.2).length()
					if (dist>0 or ring.y>0) and span>68 and span<96:
						c=c.lerp(Color("86cbff"),0.23+sin(span*2)*0.15)
						if absf(span-72)<1 or absf(span-93)<1:c=Color("affdff")
				else:
					var rays=n(100*cos(d.angle()),100*sin(d.angle()))
					c+=tint*glow*(0.4+1.2*rays)+Color("ff2848")*pow(glow,0.34)*clouds*0.58
					if dist<0:c=Color("170e28")+Color("912452")*exp(dist*0.08)
					c+=Color("ffb34f")*exp(-absf(dist)*0.33)*1.8
			img.set_pixel(x,y,c*0.79)
	return material(img,["lagoon","fault","selene","corona"][s])

func hull_map():
	var img=Image.create(256,256,false,Image.FORMAT_RGB8)
	var colors=["355476","162035","56738d","243248","8b4a40","161e33","946148","392439","53528a","272643","566baa","231a40","724463","2c1732","965132","290f2e"]
	for y in 256:
		for x in 256:
			var k=(x>>6)+4*(y>>6)
			var lamp=[Color("39faff"),Color("ff8323"),Color("76e6ff"),Color("ff516e")][k>>2]
			var u=x%64
			var v=y%64
			var c=Color(colors[k])*(0.8+0.3*n(x*4,y*4))
			if u%32==0 or v%16==0:c*=0.37
			if u%32==1 or v%16==1:c*=1.38
			if u in [4,59] and v%8<3:c=lamp
			if u>12 and u<51 and v>10 and v<53:
				if k%4==1:c*=0.32 if v%4<2 else 0.76
				if k%4==2 and v%19<6:c=lamp if u%9<7 else c*0.43
				if k%4==3:c=lamp*(0.4+0.6*sin(u*PI/64))
			if v>55 and v<60 and u>20 and u<44:c=Color("ffb13a") if (u+v)%8<4 else Color("171521")
			img.set_pixel(x,y,c)
	return material(img,"panels")
# Atlas cells are 64 px. Clockwise winding matches Godot.
func face(a,b,c,d,k):
	var base=vertices.size()
	vertices.append_array([a,b,c,d])
	var lo=Vector2(k%4,k>>2)*0.25+Vector2.ONE/256
	var hi=lo+Vector2.ONE*62/256
	uv.append_array([lo,Vector2(hi.x,lo.y),hi,Vector2(lo.x,hi.y)])
	indices.append_array([base,base+1,base+2,base,base+2,base+3])

func block(center,size,k,angle=0.0):
	var u=Vector3.RIGHT.rotated(Vector3.BACK,angle)*size.x/2
	var v=Vector3.UP.rotated(Vector3.BACK,angle)*size.y/2
	var w=Vector3.BACK*size.z/2
	var a=center-u+v+w
	var b=center+u+v+w
	var c=center+u-v+w
	var d=center-u-v+w
	var z=w*2
	var side=(k&12)+1
	face(a,b,c,d,k)
	face(a-z,b-z,b,a,side)
	face(b-z,c-z,c,b,side)
	face(c-z,d-z,d,c,side)
	face(d-z,a-z,a,d,side)

func mesh_resource(mat):
	var mesh=ArrayMesh.new()
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_TEX_UV]=uv
	arrays[Mesh.ARRAY_INDEX]=indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_material(0,mat)
	vertices=PackedVector3Array()
	indices=PackedInt32Array()
	uv=PackedVector2Array()
	return mesh

func attach(root,label,pos,mesh,angle=0.0):
	var node=MeshInstance3D.new()
	node.name=label
	root.add_child(node)
	node.owner=root
	node.position=pos
	node.rotation.z=angle
	node.mesh=mesh

func wheel(s,segments):
	var k=s*4
	for i in segments:
		var a=TAU*i/segments
		var axis=Vector3(cos(a),sin(a),0)
		block(axis*4,Vector3(0.67,26.0/segments,0.7),k+(2 if i%4==0 else 0),a)
		block(axis*3.55,Vector3(0.15,23.0/segments,0.23),k+3,a)
		if i%4==0:
			block(axis*4.02+Vector3.BACK*0.44,Vector3(1.53,1.16,0.85),k+1,a)
			block(axis*4.02+Vector3.BACK*0.99,Vector3(0.68,0.83,0.28),k+2,a)
	return mesh_resource(atlas)

func wharf(s):
	var k=s*4
	block(Vector3.ZERO,Vector3(3.3,13.7,1.1),k+1)
	for i in 5:
		var y=(i-2)*2.64
		block(Vector3(0,y,0.65),Vector3(2.7,2.51,0.34),k)
		for side in [-1,1]:
			var h=rng.randf_range(0.6,2.3)
			block(Vector3(side*1.45,y,h/2+0.6),Vector3(0.79,2.3,h),k+2)
			block(Vector3(side*0.9,y,0.87),Vector3(0.09,2.29,0.04),k+3)
			if i%2==0:
				block(Vector3(side*2.3,y,0.01),Vector3(2.4,0.54,0.67),k+1)
				block(Vector3(side*3.47,y,0.6),Vector3(0.36,0.8,1.82),k+2)
	return mesh_resource(atlas)

func array_panel(s):
	var k=s*4
	block(Vector3.ZERO,Vector3(11.4,0.21,0.28),k)
	for side in [-1,1]:
		for i in 3:
			block(Vector3(side*(1.7+i*1.61),0,0),Vector3(1.52,2.41,0.16),k+1)
			block(Vector3(side*(1.7+i*1.61),1.15,0.15),Vector3(1.46,0.072,0.12),k+3)
	block(Vector3.ZERO,Vector3(1.9,3.2,1.34),k)
	block(Vector3.BACK,Vector3(1.34,1.48,0.88),k+2)
	return mesh_resource(atlas)

func sector(s):
	var root=Node3D.new()
	root.name=["SaltHarbor","SunkenLine","GlassOrbit","EyeOfDawn"][s]
	face(Vector3(-24,24,0),Vector3(24,24,0),Vector3(24,-24,0),Vector3(-24,-24,0),0)
	uv=PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN])
	attach(root,"Horizon",Vector3(0,0,-12),mesh_resource(sky(s)))
	var horizon=root.get_node("Horizon")
	# Cover the full flight path, including bank and bomb recoil.
	if s<2:
		horizon.position.y=32
		horizon.scale=Vector3(1.75,2,1)
	else:
		# Distant, camera-facing sky for slower parallax in orbit.
		horizon.position=Vector3(0,41,-42)
		horizon.rotation.x=PI/6
		horizon.scale=Vector3.ONE*2.5
	var ring=wheel(s,24)
	var dock=wharf(s)
	var satellite=array_panel(s)
	match s:
		0:
			attach(root,"WestPier",Vector3(-9.1,1,2),dock,-0.09)
			attach(root,"EastPier",Vector3(8.7,-2,2),dock,0.11)
			attach(root,"Lighthouse",Vector3(10,8,0),ring)
			attach(root,"Relay",Vector3(-6,-10,-2),satellite,0.12)
		1:
			attach(root,"Refinery",Vector3(-8,6,1),ring,0.26)
			attach(root,"Vent",Vector3(9,-6,3),ring)
			attach(root,"Bridge",Vector3(11,7,1),dock,-0.7)
			attach(root,"Wreck",Vector3(-10,-6,1),satellite,0.84)
		2:
			attach(root,"SolarArray",Vector3(7,5,0),satellite,0.68)
			attach(root,"TransitRing",Vector3(-8,-6,3),ring)
			attach(root,"Probe",Vector3(7,-6,3),satellite,-0.54)
		3:
			attach(root,"LeftBlade",Vector3(-9,4,2),dock,0.49)
			attach(root,"RightBlade",Vector3(9,4,2),dock,-0.49)
			attach(root,"Iris",Vector3(0,-9,1),ring,0.19)
	if s==0 or s==2:
		attach(root,"OrbitalSpire",Vector3(8,4,0) if s==0 else Vector3(-10,3,1),load(OUT+"station_05.res"))
		root.get_node("OrbitalSpire").rotation=Vector3(1.15,0.2,0.38)
	else:
		attach(root,"Bastion",Vector3(8,0,-1) if s==1 else Vector3(-7,-4,-1),load(OUT+"station_06.res"))
		root.get_node("Bastion").rotation=Vector3(0.84,0.3,-0.65)
	if s==0 or s==1:
		for side in [-1,1]:
			var k=s*4
			block(Vector3.ZERO,Vector3(2.2,2.2,2.2),k+1)
			block(Vector3(0,0,1.65),Vector3(1.56,1.56,2.7),k+2)
			block(Vector3(0,0,3.15),Vector3(1.92,1.92,0.28),k)
			block(Vector3(0,0,3.55),Vector3(1.1,1.1,0.52),k+3)
			block(Vector3(0,0,4.27),Vector3(0.12,0.12,1.0),k+2)
			attach(root,"BeaconWest" if side<0 else "BeaconEast",Vector3(side*8.7,side*2,1.7),mesh_resource(atlas))
	# Approach landmarks and the boss arenas. Y increases along the route.
	match s:
		0:
			attach(root,"CustomsDock",Vector3(-8,16,1),dock,-0.32)
			attach(root,"HarborRadar",Vector3(9,18,2),satellite,0.49)
			attach(root,"OuterPier",Vector3(8,29,1),dock,0.22)
			attach(root,"WestLock",Vector3(-9,30,2),ring)
			attach(root,"Breakwater",Vector3(-6,40,0),dock,1.36)
			attach(root,"EastLock",Vector3(10,41,0),ring)
		1:
			attach(root,"CrackedSpan",Vector3(-7,17,1),dock,0.92)
			attach(root,"CoolingTower",Vector3(9,18,2),ring)
			attach(root,"Intake",Vector3(-10,27,0),ring,0.15)
			attach(root,"RupturedPipe",Vector3(7,30,2),dock,-0.52)
			attach(root,"Furnace",Vector3(-6,39,1),ring)
			attach(root,"Debris",Vector3(8,41,-1),satellite,0.88)
		2:
			attach(root,"WestArray",Vector3(-8,15,2),satellite,-0.81)
			attach(root,"TransferHub",Vector3(9,17,1),ring)
			attach(root,"OrbitalDock",Vector3(-9,27,0),dock,-0.24)
			attach(root,"EastArray",Vector3(8,29,2),satellite,0.75)
			attach(root,"AstrolabeRing",Vector3(-8,40,1),ring,0.25)
			attach(root,"FarArray",Vector3(8,41,0),satellite,-0.62)
		3:
			for side in [-1,1]:
				var wing="West" if side<0 else "East"
				attach(root,wing+"Turret",Vector3(side*9,17,1),ring)
				attach(root,wing+"Rampart",Vector3(side*8,30,2),dock,side*0.32)
				attach(root,wing+"Crown",Vector3(side*10,42,1),ring)
			attach(root,"Core",Vector3(0,45,0),ring,0.19)
	var scene=PackedScene.new()
	assert(scene.pack(root)==OK)
	assert(ResourceSaver.save(scene,OUT+"sector_%d.tscn"%[1,6,7,8][s])==OK)
	root.free()

# One unit grid, matching the ground anchors in scripts/ground.dum.
func dune_height(x:float,y:float) -> float:
	var k=TAU/256
	var a=k*(y*17+x*7+sin(x*8*k+y*4*k)*37+cos(y*6*k-x*4*k)*22)
	return 1.16*sin(a)-0.34*sin(2*a)+0.44*cos(k*(x*15-y*6))

func dune_strip(start):
	var img=Image.create(256,256,false,Image.FORMAT_RGB8)
	for row in 256:
		for col in 256:
			var x=(col+0.5)*56/256-28
			var y=start+48-(row+0.5)*48/256
			var h=dune_height(x,y)
			var dx=(dune_height(x+0.06,y)-h)/0.06
			var dy=(dune_height(x,y+0.06)-h)/0.06
			var slope=0.78*dy+0.42*dx
			var shade=smoothstep(-0.32,-0.05,slope)
			var grain=n(x*52,y*52)
			var ripple=sin(8*y+2*x+3*h+2*n(x*3,y*3))
			var c=Color("884632").lerp(Color("e39750"),shade)
			c=c.lerp(Color("ffe199"),clampf((h+0.5)*0.25+slope*0.62,0,0.96))
			c*=0.92+grain*0.1+ripple*0.042+0.038*sin(x+0.6*y)
			img.set_pixel(col,row,c)
	for row in 49:
		for col in 57:
			var x=col-28
			var y=start+48-row
			vertices.append(Vector3(x,y,dune_height(x,y)))
			uv.append(Vector2(col/56.0,row/48.0))
			if row<48 and col<56:
				var v=row*57+col
				indices.append_array([v,v+1,v+58,v,v+58,v+57])
	return mesh_resource(material(img,"sand_%d"%start))

func desert():
	var root=Node3D.new()
	root.name="DuneSea"
	for i in 4:
		attach(root,"Dunes%d"%(i+1),Vector3.ZERO,dune_strip(-16+48*i))
	var scene=PackedScene.new()
	assert(scene.pack(root)==OK)
	assert(ResourceSaver.save(scene,OUT+"sector_3.tscn")==OK)
	root.free()

# Four terrestrial routes share an atlas. Each bank stays below the 4096 vertex limit.
func night_city():
	var city=Image.create(256,256,false,Image.FORMAT_RGB8)
	var lights=RandomNumberGenerator.new()
	lights.seed=2702
	var roofs=[Color("233956"),Color("173657"),Color("333358"),Color("194361")]
	var lamps=[Color("429fbf"),Color("ea9b55"),Color("8c88cc")]
	city.fill(Color("091328"))
	# Draw blocks back to front, leaving alleys and pools of street light.
	for row in 16:
		for col in 16:
			var x=col*16
			var y=row*16
			var lamp=lamps[lights.randi_range(0,2)]
			city.fill_rect(Rect2i(x,y,16,1),lamp*0.32)
			city.fill_rect(Rect2i(x,y,1,16),Color("193857"))
			for j in 4:
				if lights.randf()<0.12:continue
				var u=x+2+(j%2)*7
				var v=y+2+(j/2)*7
				var w=lights.randi_range(4,6)
				var h=lights.randi_range(3,5)
				var rise=mini(v,lights.randi_range(2,6))
				var roof=roofs[lights.randi_range(0,3)]
				city.fill_rect(Rect2i(u+1,v+1,w,h+rise),Color("060c1e"))
				city.fill_rect(Rect2i(u,v-rise,w,h+rise),Color("101934"))
				for floor_y in range(v+h-rise,v+h,2):
					for window in range(u,u+w,2):
						if lights.randf()<0.62:
							city.set_pixel(window,floor_y,lamp*lights.randf_range(0.48,0.95))
				city.fill_rect(Rect2i(u,v-rise,w,h),roof)
				city.fill_rect(Rect2i(u,v-rise,w,1),roof*1.5)
				city.fill_rect(Rect2i(u+1,v-rise+1,2,2),roof*0.6)
	# The lower diagonal road passes beneath a winding elevated expressway.
	for road in 2:
		for y in 256:
			var center=roundi(128+0.84*(y-150)) if road==0 else roundi(128+30*sin(y*0.038+0.6))
			for offset in range(-5,9):
				var x=center+offset
				if x<0 or x>=256:continue
				var c=Color("202944")
				if offset>5:c=city.get_pixel(x,y)*0.28
				elif abs(offset)==5:c=Color("102037")
				elif abs(offset)==4:c=Color("397c99") if road==0 else Color("bb6d39")
				elif offset==0:c=Color("58607a")
				elif abs(offset)==2 and lights.randf()<0.13:
					c=Color("8dcde3") if offset<0 else Color("ed653d")
				city.set_pixel(x,y,c)
	return material(city,"terrain_2")

# Waterline X/Y, exposed height, horizontal lean and compass angle.
const RUINS = [
	[-10,1,5.8,0.48,-0.3], [9,10,7.3,-0.58,0.42],
	[-6,19,4.7,-0.46,0.24], [12,27,4.3,0.61,-0.52],
	[-11,34,7.8,0.62,0.32], [5,42,5.4,-0.52,-0.31],
	[-5,53,6.1,0.49,-0.45]
]

func drowned_city():
	var sea=Image.create(256,256,false,Image.FORMAT_RGB8)
	for y in 256:
		for x in 256:
			var swell=n(x*0.63,y*1.8)
			var ripple=n(x*1.5,y*6.5+8*swell)
			var c=Color("081b34").lerp(Color("217585"),swell*0.72+ripple*0.26)
			c+=Color("56969f")*maxf(0,ripple-0.64)*1.8
			var point=Vector2((x+0.5)*84/256-42,80-(y+0.5)*96/256)
			for t in RUINS:
				var d=point-Vector2(t[0],t[1])
				if d.length_squared()>60:continue
				var local=d.rotated(-t[4])
				var edge=Vector2(local.x*0.75,local.y).length()+0.75*(ripple-0.5)
				if (d-Vector2(1.2,-1.6)).length()<3.0:c*=0.56
				if edge<3.4:c=c.lerp(Color("388e90"),0.36)
				if absf(edge-1.83)<0.27 or absf(edge-2.6)<0.13:
					c=c.lerp(Color("b0ede3"),ripple*0.93)
			sea.set_pixel(x,y,c)
	return material(sea,"terrain_4")

func ruined_concrete():
	var img=Image.create(256,256,false,Image.FORMAT_RGB8)
	for y in 64:
		for x in 256:
			var grime=n(x*4,y*3)
			var c=Color("889396")*(0.55+grime*0.55)
			if x<64:
				if x%10<7 and y%7<5:c=Color("152637")*(0.5+grime)
				if y%7==5:c=Color("3c4651")
				if grime>0.65:c=c.lerp(Color("994e2c"),0.65)
			elif x<128:
				if x%16<2 or y%16<2:c*=0.46
			else:c*=0.44
			img.set_pixel(x,y,c)
	return material(img,"ruined_concrete")

func sunken_towers(root):
	for t in RUINS:
		var start=vertices.size()
		var h=t[2]
		var z=Vector3.BACK
		var a=Vector3(-1.55,1.25,h)
		var b=Vector3(1.55,1.25,h)
		var c=Vector3(1.55,-1.25,h)
		var d=Vector3(-1.55,-1.25,h)
		var depth=z*(h+2)
		face(a-depth,b-depth,b,a,0)
		face(b-depth,c-depth,c,b,0)
		face(c-depth,d-depth,d,c,0)
		face(d-depth,a-depth,a,d,0)
		face(a,b,c,d,1)
		# Broken upper floors, exposed uprights and a collapsed slab.
		block(Vector3(-0.62,0.35,h+0.47),Vector3(1.8,1.75,0.94),1)
		block(Vector3(-0.94,0.52,h+1.15),Vector3(1.13,1.3,0.45),2)
		block(Vector3(0.8,-0.53,h+0.17),Vector3(1.1,1.14,0.35),1,0.34)
		for j in 4:
			var height=0.6+0.45*((j+int(h))%3)
			block(Vector3(1.36 if j<2 else -1.36,1.1 if j%2 else -1.1,h+height/2),Vector3(0.16,0.17,height),2)
		for i in range(start,vertices.size()):
			var p=vertices[i].rotated(Vector3.UP,t[3]).rotated(z,t[4])
			vertices[i]=p+Vector3(t[0],t[1],-12)
	attach(root,"SunkenTowers",Vector3.ZERO,mesh_resource(ruined_concrete()))

func terrain_map(s):
	if s==4:return drowned_city()
	if s==2:return night_city()
	var img=Image.create(256,256,false,Image.FORMAT_RGB8)
	for y in 256:
		for x in 256:
			var f=n(x,y)
			var p=n(2*x,2*y)
			var c=Color("15253f")
			match s:
				5:
					c=Color("072224").lerp(Color("6ec133"),pow(p,2)*f*1.9)
					if abs(x-126-13*sin(y*0.042)-12*f)<5:c=Color("138998")*(0.55+0.55*p)
				7:
					c=Color("1648a4").lerp(Color("74cbff"),float(y)/256)
					c=c.lerp(Color("e0f7ff"),clampf((f+0.3*p-0.55)*3.7,0,1))*0.78
			img.set_pixel(x,y,c)
	if s==5:paint_forest(img)
	return material(img,"terrain_%d"%s)

func terrain_sector(s):
	var root=Node3D.new()
	root.name={2:"NeonCity",4:"FallenCity",5:"EmeraldForest",7:"HighSky"}[s]
	face(Vector3(-42,48,0),Vector3(42,48,0),Vector3(42,-48,0),Vector3(-42,-48,0),0)
	uv=PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN])
	attach(root,"Landscape",Vector3(0,32,-12),mesh_resource(terrain_map(s)))
	for side in [-1,1]:
		for i in 10:
			var y=i*5.5-8.0
			var x=side*rng.randf_range(7.8,11.2)
			var h=rng.randf_range(2.4,7.4)
			var a=rng.randf_range(-0.38,0.38)
			match s:
				4:
					for j in 4:rng.randf()
				5:
					# Keep the next sector's seeded layout stable.
					for j in 5:rng.randf()
				7:
					if i%2==0:
						block(Vector3(x,y,1),Vector3(2,5,1.8),8,a)
						block(Vector3(x,y,1.8),Vector3(9,1.2,0.35),10,a)
						for j in [-1,1]:
							block(Vector3(x+j*3.1,y,2),Vector3(0.7,2.5,0.7),9,a)
							block(Vector3(x+j*3.1,y-1.4,2),Vector3(0.6,0.5,0.55),11,a)
		if s==7:
			attach(root,"West" if side<0 else "East",Vector3.ZERO,mesh_resource(atlas))
	if s==4:sunken_towers(root)
	if s==7:
		var ring=wheel(2,20)
		attach(root,"AerialGate",Vector3(-7,13,0),ring)
		attach(root,"Relay",Vector3(8,34,0),ring)
	var scene=PackedScene.new()
	assert(scene.pack(root)==OK)
	assert(ResourceSaver.save(scene,OUT+"sector_%d.tscn"%s)==OK)
	root.free()

# Bake small, sunlit crowns into the ground so they scroll at terrain depth.
func paint_forest(img):
	var trees=RandomNumberGenerator.new()
	trees.seed=5091
	var ground=img.duplicate()
	var shades=[Color("207244"),Color("408e3e"),Color("70a63c"),Color("217e59")]
	for i in 5200:
		var x=trees.randi_range(0,255)
		var y=trees.randi_range(0,255)
		if n(x*0.36,y*0.36)<trees.randf_range(0.15,0.59):continue
		var r=trees.randf_range(1.25,3.15)
		var leaf=shades[trees.randi_range(0,3)]*trees.randf_range(0.75,1.08)
		for dy in range(-3,6):
			for dx in range(-3,6):
				var u=x+dx
				var v=y+dy
				if u<0 or v<0 or u>=256 or v>=256:continue
				var base=ground.get_pixel(u,v)
				if base.b>base.g:continue
				var d=Vector2(dx,dy).length()/r
				if d<0.88+0.25*n(u*7,v*7):
					var light=1.15-0.38*d-0.32*(dx+dy)/r
					img.set_pixel(u,v,leaf*light*trees.randf_range(0.88,1.12))
				elif Vector2(dx-1,dy-1.5).length()<r:
					img.set_pixel(u,v,img.get_pixel(u,v).lerp(Color("072720"),0.55))

func briefings():
	var img=Image.load_from_file("res://assets/briefings.png")
	img.convert(Image.FORMAT_RGB8)
	img.resize(256,256,Image.INTERPOLATE_LANCZOS)
	var mat=material(img,"briefings")
	var root=Node3D.new()
	root.name="Briefings"
	# At a distance of 24 the camera sees 32 x 24 units (10 pixels per unit).
	for i in 8:
		face(Vector3(-16,12,0),Vector3(16,12,0),Vector3(16,-4,0),Vector3(-16,-4,0),0)
		var u=(i%2)*128
		var v=(i/2)*64
		uv=PackedVector2Array([Vector2(u+1,v+1)/256,Vector2(u+127,v+1)/256,
			Vector2(u+127,v+63)/256,Vector2(u+1,v+63)/256])
		attach(root,"Radio%d"%i,Vector3(i*48,-128,-4),mesh_resource(mat))
	var scene=PackedScene.new()
	assert(scene.pack(root)==OK)
	assert(ResourceSaver.save(scene,OUT+"briefings.tscn")==OK)
	root.free()

func _initialize():
	rng.seed=1014
	noise.seed=903
	noise.frequency=0.055
	noise.fractal_octaves=5
	if "--briefings" in OS.get_cmdline_user_args():
		briefings()
		quit()
		return
	if "--ruins" in OS.get_cmdline_user_args():
		terrain_sector(4)
		quit()
		return
	if "--city" in OS.get_cmdline_user_args():
		terrain_sector(2)
		quit()
		return
	if "--forest" in OS.get_cmdline_user_args():
		terrain_sector(5)
		quit()
		return
	desert()
	if "--desert" in OS.get_cmdline_user_args():
		quit()
		return
	atlas=hull_map()
	briefings()
	for s in [0,1,3]:sector(s)
	for s in [2,4,5,7]:
		# Preserve the existing city and forest layouts from the original bake.
		if s==4:
			for i in 60:rng.randf()
		terrain_sector(s)
	quit()
