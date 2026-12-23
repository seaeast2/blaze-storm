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
func terrain_map(s):
	var img=Image.create(256,256,false,Image.FORMAT_RGB8)
	for y in 256:
		for x in 256:
			var f=n(x,y)
			var p=n(2*x,2*y)
			var c=Color("15253f")
			match s:
				2,4:
					var road=x%20<4 or y%24<4
					var lamp=Color("ff9135") if s==4 else Color("32ceff")
					c=Color("172236") if road else Color("36516b")*(0.52+0.6*p)
					if x%20==2 or y%24==2:c+=lamp*(0.28+0.45*p)
					if not road and (x%5==0 or y%6==0):c*=0.48
					if s==4:
						c=c.lerp(Color("663933")*p,0.67)
						if f>0.58:c+=Color("fe5521")*(f-0.58)*2.8
				5:
					c=Color("072224").lerp(Color("6ec133"),pow(p,2)*f*1.9)
					if abs(x-126-13*sin(y*0.042)-12*f)<5:c=Color("138998")*(0.55+0.55*p)
				7:
					c=Color("1648a4").lerp(Color("74cbff"),float(y)/256)
					c=c.lerp(Color("e0f7ff"),clampf((f+0.3*p-0.55)*3.7,0,1))*0.78
			img.set_pixel(x,y,c)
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
				2,4:
					if s==4:h*=0.35
					else:a=0
					var k=0 if s==2 else 4
					block(Vector3(x,y,h/2-2),Vector3(3.6,4.4,h+4),k+2,a)
					block(Vector3(x,y,h),Vector3(3.8,4.6,0.28),k,a)
					if s==2:
						block(Vector3(x,y,h+0.25),Vector3(2.9,3.6,0.22),k+1)
						block(Vector3(x+side,y,h+1),Vector3(0.12,0.12,2),k+3)
					else:
						for j in 4:
							block(Vector3(x+side*1.45,y+j-1.5,h+0.8),Vector3(0.4,0.5,rng.randf_range(1.5,4)),k+1,a)
						block(Vector3(x-side*3,y,-1),Vector3(2.4,1.8,2.4),k,a*2)
				5:
					for j in 5:
						var pos=Vector3(x+side*(j%3-0.5)*2,y+(j%2)*2,h*0.55+rng.randf_range(-1,1))
						block(pos-Vector3.BACK*2,Vector3(0.45,0.45,4),5)
						for b in 2:
							var w=2.8-b*1.2
							block(pos+Vector3.BACK*b,Vector3(w,w,1.65),8+b,a+0.6*b)
				7:
					if i%2==0:
						block(Vector3(x,y,1),Vector3(2,5,1.8),8,a)
						block(Vector3(x,y,1.8),Vector3(9,1.2,0.35),10,a)
						for j in [-1,1]:
							block(Vector3(x+j*3.1,y,2),Vector3(0.7,2.5,0.7),9,a)
							block(Vector3(x+j*3.1,y-1.4,2),Vector3(0.6,0.5,0.55),11,a)
			# Preserve the tree order, but cull distant groups independently.
			if s==5 and i in [2,5,9]:
				var label=("West" if side<0 else "East")+str(i)
				attach(root,label,Vector3.ZERO,mesh_resource(foliage))
		if s!=5:
			attach(root,"West" if side<0 else "East",Vector3.ZERO,mesh_resource(atlas))
	if s==7:
		var ring=wheel(2,20)
		attach(root,"AerialGate",Vector3(-7,13,0),ring)
		attach(root,"Relay",Vector3(8,34,0),ring)
	var scene=PackedScene.new()
	assert(scene.pack(root)==OK)
	assert(ResourceSaver.save(scene,OUT+"sector_%d.tscn"%s)==OK)
	root.free()

var foliage
func forest_map():
	var img=Image.create(256,256,false,Image.FORMAT_RGB8)
	for y in 256:
		for x in 256:
			var k=(x>>6)+4*(y>>6)
			var c=Color("643c23") if k==5 else Color("1c673f") if k==8 else Color("60ab36")
			img.set_pixel(x,y,c*(0.42+1.0*n(4*x,4*y)))
	return material(img,"canopy")

func _initialize():
	rng.seed=1014
	noise.seed=903
	noise.frequency=0.055
	noise.fractal_octaves=5
	desert()
	if "--desert" in OS.get_cmdline_user_args():
		quit()
		return
	atlas=hull_map()
	for s in [0,1,3]:sector(s)
	foliage=forest_map()
	for s in [2,4,5,7]:
		# Preserve the existing city and forest layouts from the original bake.
		if s==4:
			for i in 60:rng.randf()
		terrain_sector(s)
	quit()
