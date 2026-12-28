"""Procedural instrument chassis, ready for Blender 4.4 background mode.
Run blender --background --factory-startup --python-exit-code 1 -P pipeline/tablet_foundry.py
The two cameras are registered to the static full-resolution Godot display cutouts.
"""
from pathlib import Path
from math import cos, pi, sin
import bpy
from mathutils import Vector

if not bpy.app.background:
    raise RuntimeError("Use an isolated background session for this build.")

ROOT = Path(__file__).resolve().parent
DEST = ROOT.parent / 'assets' / 'hud' / 'tablet'
DEST.mkdir(exist_ok=True, parents=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version = 0
S = .01
mats = {}


def material(name, tint, rough=.37, metal=.72, glow=0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    rgb = [pow(b / 255, 2.2) for b in bytes.fromhex(tint)]
    p = m.node_tree.nodes.get("Principled BSDF")
    p.inputs['Base Color'].default_value = (*rgb, 1)
    p.inputs['Metallic'].default_value = metal
    p.inputs['Roughness'].default_value = rough
    if glow:
        p.inputs['Emission Color'].default_value = (*rgb, 1)
        p.inputs['Emission Strength'].default_value = glow
    m.diffuse_color = (*rgb,1)
    mats[name] = m


material('Titanium', '546a7d', .30, .8)
material('Aluminium', '9aafbf', .27, .86)
material('Anodized', '253f56', .29, .73)
material('Graphite', '1e2937', .41, .45)
material('Gasket', '101925', .53, .12)
material('Polymer', '303b45', .44, .25)
material('Slot', '030713', .6, .08)
material('Glass', '0e2335', .155, .32)
material('Optics', '0c3571', .125, .64)
material('Copper', 'ec8738', .31, .46)
material('Ice', '29dbf8', .22, .14, 2.5)
material('Core', 'b2faff', .21, .07, 3.7)
material('Amber', 'ff8837', .3, .17, 2.1)
material('Engraved', '93acc1', .53, .45)

# The centre is overdrawn with live glass and needs no ray-traced specular.
# Use a uniform insert to keep the baked texture lossless and compact.
screen = bpy.data.materials.new("Display insert")
screen.use_nodes = True
nt = screen.node_tree
lamp = nt.nodes.new("ShaderNodeEmission")
lamp.inputs['Color'].default_value = (0.002,0.0085,0.016,1)
nt.links.new(lamp.outputs[0],nt.nodes.get("Material Output").inputs[0])
mats["Display"] = screen


def add(name, data, x=0, y=0, z=0):
    ob = bpy.data.objects.new(name, data)
    section.objects.link(ob)
    ob.location = (x*S, y*S, z*S)
    return ob


def slab(name, loop, z, height, mat, radius=0):
    verts = [(S*x, S*y, S*(z+d)) for d in [-height, 0] for x,y in loop]
    n = len(loop)
    faces = [tuple(reversed(range(n))), tuple(range(n, 2*n))]
    faces.extend((i, (i+1)%n, n+(i+1)%n, n+i) for i in range(n))
    data = bpy.data.meshes.new(name)
    data.from_pydata(verts, [], faces)
    data.materials.append(mats[mat])
    ob = add(name, data)
    if radius:
        bevel = ob.modifiers.new('Milled edge', 'BEVEL')
        bevel.width = radius*S
        bevel.segments = 4
        bevel.harden_normals = True
        bevel.limit_method = 'ANGLE'
        weight = ob.modifiers.new('Face normals','WEIGHTED_NORMAL')
        weight.keep_sharp = True
    return ob


def box(name, x, y, w, h, z, height, mat, r=0, cut=0):
    a,b = w*.5,h*.5
    path = [(-a,-b),(a,-b),(a,b),(-a,b)]
    if cut:
        k = min(cut,a*.997,b*.997)
        path = [(-a+k,-b),(a-k,-b),(a,-b+k),(a,b-k),(a-k,b),(-a+k,b),(-a,b-k),(-a,-b+k)]
    return slab(name,[(x+i,y+j) for i,j in path],z,height,mat,r)


def disc(name, x, y, z, r, mat, bevel=.32, sides=40):
    vs=[(x+r*cos(2*i*pi/sides), y+r*sin(2*i*pi/sides)) for i in range(sides)]
    return slab(name,vs,z,1.5,mat,bevel)


def bolt(x,y,z):
    disc('Bolt seat',x,y,z,5.2,'Slot')
    disc('Flush head',x,y,z+.15,4.25,'Titanium',.46)
    disc('Hex socket',x,y,z+.30,2.45,'Slot',.09,6)


def marking(text, x,y, z, size):
    data=bpy.data.curves.new('Laser etch','FONT')
    data.body=text
    data.size=size*S
    data.space_character=1.18
    data.align_x='CENTER'
    data.align_y='CENTER'
    data.materials.append(mats['Engraved'])
    return add('Laser etch',data,x,y,z)


def component(name):
    global section
    section = bpy.data.collections.new(name)
    scene.collection.children.link(section)


def housing(W,H,dx,dy):
    x,y=W/2,H/2
    w,h=W-2*dx,H-2*dy
    component('01  Chassis and display seat')
    box('Rear overmould',0,-2,W-19,H-18,-14,13,'Gasket',5,36)
    box('Fairing',0,-2,W-14,H-15,-9,8,'Titanium',3.2,33)
    box('Seam',0,-1,W-12,H-15,-7,4,'Slot',1.5,34)
    box('Outer shoulder',0,0,W-14,H-15,-4,5,'Aluminium',1.8,34)
    box('Front frame',0,0,W-16,H-17,0,6,'Anodized',2.1,36)
    box('Dielectric standoff',0,0,W-24,H-25,2,4,'Graphite',1.5,31)
    box('Inner bezel',0,0,w+31,h+31,3,4,'Titanium',1.8,25)
    box('Black glass',0,0,w+28,h+27,4,3,'Glass',1.3,24)
    box('Compression seal',0,0,w+13,h+12,5,2,'Slot',.8,19)
    box('Cyan backlight diffuser',0,0,w+5,h+5,5.7,1.2,'Ice',.40,16)
    box('Screen lip',0,0,w+3,h+3,6.25,1,'Graphite',.28,15)
    box('Screen bed',0,0,w,h,6.65,1,'Display',.28,14)
    component('02  Impact protection and structural fixings')
    for sx in [-1,1]:
        for sy in [-1,1]:
            def edge(name,path,z,d,mat,b):
                points=[(sx*(x-u),sy*(y-v)) for u,v in path]
                if sx*sy<0:
                    points.reverse()
                slab(name,points,z,d,mat,b)
            top,side=dy-11,dx-12
            edge('Shore 82 corner boot',[(33,4),(139,4),(116,top),(side+19,top),(side,top+19),(side,105),
                  (side-14,121),(5,121),(5,32)],5.8,24,'Gasket',3)
            edge('Corner shield',[(37,6),(127,6),(127-(top-15),top-3),(side+16,top-3),(side-3,top+16),
                  (side-3,97),(side-15,110),(8,110),(8,35)],8,7,'Titanium',1.9)
            edge('Stepped bumper',[(40,9),(108,9),(108-(top-17),top-7),(side+12,top-7),(side-7,top+12),
                  (side-7,92),(side-17,103),(11,103),(11,38)],9.5,4,'Polymer',1.15)
            bolt(sx*(x-side+6),sy*(y-top-2),9.78)
            u=side+28
            for j in range(3):
                v=u+j*8
                edge('Diagonal tracer',[(v+4,12),(v+9,12),(v+4,top-9),(v-1,top-9)],10.1,1.4,'Copper',.35)
            if side>=30:
                box('Corner relief',sx*(x-18),sy*(y-73),6,35,10,1,'Slot',.48,1.8)
                box('Orientation lamp',sx*(x-18),sy*(y-66),3.5,14,10.45,.8,'Ice',.38,1.4)
            if x>450:
                bolt(sx*(x-155),sy*(y-16),3.1)
    component('03  Grips and vents')
    for sx in [-1,1]:
        grip_h=min(339, H*.46)
        face_x=sx*(x-16)
        box('Grip spine',face_x,0,26,grip_h+12,4,15,'Gasket',2,11)
        box('Grip inlay',face_x,0,22,grip_h,6,4,'Titanium',1.4,8)
        box('Grippy rubber',face_x,0,18,grip_h-12,8,4,'Graphite',1.35,7)
        for j in range(-13,14):
            yn=j*8.7
            box('Cross knurl',face_x,yn,12.5,4,8.7,1.6,'Polymer',.61,1.6)
        for sy in [-1,1]:
            bolt(face_x,sy*(grip_h/2-24),8.3)
            vent_y=sy*(y-168)
            box('Intake rim',face_x,vent_y,14,62,2.8,2,'Graphite',.55,5)
            for i in range(-4,5):
                box('Vent',face_x,vent_y+i*6,8.6,2.65,3.25,1.3,'Slot',.32,1.28)
        for sign in [-1,1]:
            box('Grip light track',face_x,sign*(grip_h/2-11),11,3.2,8.85,1.6,'Ice',.36,1.42)
    component('04  Camera and instrument panel')
    top_y=y-20
    box('Optics - socket',0,top_y,121,19,5.1,6,'Slot',1.1,8)
    box('Optics - carrier',0,top_y,118,16,5.8,2,'Graphite',.7,7)
    disc('Optics - rim',0,top_y,6.3,7.3,'Aluminium')
    disc('Optics - well',0,top_y,6.5,6.1,'Slot')
    disc('Optics - filter',0,top_y,6.7,4.2,'Optics')
    disc('Optics - pupil',0,top_y,7,2.45,'Slot')
    disc('Optics - reflection',-1.7,top_y+1.4,7.3,1.1,'Ice',.09)
    disc('Microphone',-17,top_y,6.2,2.25,'Slot')
    disc('Ready',17,top_y,6.2,1.89,'Ice',.18)
    for sx in [-1,1]:
        for i in range(7):
            box('Speaker slot',sx*(26+i*4.1),top_y,2.25,5.6,6.3,1.25,'Slot',.25,.99)
    bottom_y=-y+19
    box('Navigation - recess',0,bottom_y,154,12,4.6,4,'Slot',.95,5.5)
    box('Navigation - glass',0,bottom_y,148,9,5.25,1.6,'Glass',.6,4.4)
    box('Navigation - indicator',0,bottom_y,106,2.4,5.75,1,'Ice',.3,1.1)
    for sx in [-1,1]:
        box('Aux key frame',sx*107,bottom_y,30,10,5.25,4,'Graphite',.85,4)
        box('Aux key',sx*107,bottom_y,26,8,6.3,3,'Titanium',1,3)
    if x>450:
        marking('A S H E N   O R B I T',-x+250,top_y,4.35,11.2)
        marking('AO   /   07',x-210,bottom_y,4.35,11.2)
        for j in range(5):
            box('Signal',x-204-10*j,top_y,5,6+j*.7,4.3,3,'Ice' if j<3 else 'Titanium',.6,1)
        for i in range(13):
            box('Speaker', -x+193+i*5.6,bottom_y,2.9,9,4.3,3,'Slot',.61,1.25)
    box('Protected switch',x-9,y-235,13,52,3.4,17,'Gasket',1.9,4)
    box('Wake key',x-6,y-235,8,44,5.5,5,'Copper',1.6,3)
    box('Wake strip',x-6,y-235,2,25,5.8,1,'Amber',.28,1)


def softbox(name, position, width, length, watts, color):
    data=bpy.data.lights.new(name,'AREA')
    data.shape='RECTANGLE'
    data.size=width
    data.size_y=length
    data.energy=watts
    data.color=color
    ob=add(name,data)
    ob.location=position
    ob.rotation_euler=(-Vector(position)).to_track_quat('-Z','Y').to_euler()


def make_rig(w,h,name):
    component('05  Photometric rig')
    data=bpy.data.cameras.new('Registration camera')
    data.type='ORTHO'
    data.ortho_scale=max(w,h)*S
    cam=add('Chassis view',data)
    cam.location=(0,-.77,28)
    cam.rotation_euler=(Vector((0,0,0))-cam.location).to_track_quat('-Z','Y').to_euler()
    scene.camera=cam
    scene.world=bpy.data.worlds.new('Soft ambient')
    scene.world.color=(.24,.31,.4)
    softbox('Key',(-5,6,9),9,3,1500,(.78,.91,1))
    softbox('Top strip',(3,8,2),12,1.5,840,(.43,.76,1))
    softbox('Blue edge',(7,1,5),1.2,9,770,(.23,.58,1))
    softbox('Floor fill',(-3,-8,6),7,2.2,520,(.62,.77,1))
    softbox('Warm edge',(7,-6,1.4),2,3,220,(1,.47,.22))
    scene.render.engine='CYCLES'
    scene.cycles.device='CPU'
    scene.cycles.samples=40
    scene.cycles.adaptive_threshold=.025
    scene.cycles.sample_clamp_indirect=1.8
    scene.cycles.max_bounces=3
    scene.cycles.use_denoising=False
    scene.render.film_transparent=True
    scene.render.dither_intensity=0.0
    scene.render.image_settings.file_format='PNG'
    scene.render.image_settings.color_mode='RGBA'
    scene.render.resolution_x=w*2
    scene.render.resolution_y=h*2
    scene.render.resolution_percentage=100
    scene.view_settings.view_transform='AgX'
    scene.view_settings.look='AgX - Medium High Contrast'
    scene.render.filepath=str(DEST/(name+'.png'))


for n,(name,W,H,dx,dy) in enumerate([('console',1360,842,48,40),('handheld',624,1220,37,40)]):
    scene=bpy.context.scene if not n else bpy.data.scenes.new(name)
    scene.name=name
    housing(W,H,dx,dy)
    make_rig(W,H,name)
    print('ASSEMBLY',name,len(scene.objects),'components',flush=True)
    bpy.ops.render.render(write_still=True,scene=scene.name)
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/'FieldTerminal.blend'),compress=True)
print('PASS baked two terminal cases')
