"""Run via Blender --background --factory-startup --python-exit-code 1 -P model_foundry.py.
Procedural mesh modelling in Blender. All coordinates are in tiles. The authoring file
uses Blender axes, the game stream uses Godot's right-handed Y-up convention.
"""
from pathlib import Path
from runpy import run_path
import hashlib, json, struct, math
import bpy
import numpy as np

if not bpy.app.background:
    raise RuntimeError("Run with blender --background --factory-startup to protect the open scene.")

HERE = Path(__file__).resolve().parent
TEMP = HERE / 'tmp'
params = json.loads((TEMP / 'instructions.json').read_text('utf-8'))
templates = [(np.array(p).reshape(-1,3),np.array(n).reshape(-1,3)) for p,n in params['shapes']]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version = 0

def rotation_to_blender(v):
    return np.column_stack([v[:,0], -v[:,2], v[:,1]]).astype('f')

def rotation_to_game(v):
    return np.column_stack([v[:,0], v[:,2], -v[:,1]]).astype('f')

def loft(layers, caps):
    # Consecutive rings may have different centres, heights, tapers or bevels.
    points = []
    count = len(layers[0])
    for a,b in zip(layers,layers[1:]):
        for j in range(count):
            k=(j+1)%count
            points.extend((a[j],a[k],b[k],a[j],b[k],b[j]))
    if caps:
        a,b = layers[0],layers[-1]
        for j in range(1,count-1):
            points.extend((b[0],b[j],b[j+1],a[0],a[j+1],a[j]))
    return points

def annulus(x,y,z,r,R,h,count,start,span):
    def ring(radius,t,height):
        return (x+math.sin(t)*radius,y+height,z+math.cos(t)*radius)
    points = []
    def quad(a,b,c,d):
        points.extend((a,b,c,a,c,d))
    for j in range(count):
        a=start+span*j/count
        b=start+span*(j+1)/count
        A,B,C,D=[ring(rad,t,h/2) for rad,t in ((r,a),(R,a),(R,b),(r,b))]
        E,F,G,H=[ring(rad,t,-h/2) for rad,t in ((r,a),(R,a),(R,b),(r,b))]
        quad(A,B,C,D)
        quad(F,G,C,B)
        quad(H,E,A,D)
        quad(E,H,G,F)
        if span<math.tau and j==0:
            quad(E,F,B,A)
        if span<math.tau and j==count-1:
            quad(G,H,D,C)
    return points

def assemble(recipe):
    blocks = []
    for kind,transform,part,color,glow,*extra in recipe:
        mat=np.asarray(transform).reshape(4,4).T
        basis=mat[:3,:3]
        if kind=='stamp':
            verts,normals=templates[part]
            normals=normals @ np.linalg.inv(basis)
        elif kind=='loft':
            verts=loft(part,*extra)
        elif kind=='band':
            verts=annulus(*part)
        else:
            assert kind=='tri'
            verts=part
        p=np.asarray(verts) @ basis.T + mat[:3,3]
        if kind!='stamp':
            normals=np.cross(p[1::3]-p[::3],p[2::3]-p[::3]).repeat(3,axis=0)
        lengths=np.linalg.norm(normals,axis=1,keepdims=True)
        normals=normals/np.where(lengths>0,lengths,1.)
        block=np.empty((len(p),10),'f')
        block[:,:3]=p
        block[:,3:6]=normals
        color=int(color)
        block[:,6:9]=[((color>>i)&255)/255 for i in (16,8,0)]
        block[:,9]=glow
        blocks.append(block)
    return np.concatenate(blocks)

def blueprint_material():
    mat=bpy.data.materials.new('Orbit • Painted alloy')
    mat.use_nodes=True
    tree=mat.node_tree
    shader=next(n for n in tree.nodes if n.type=='BSDF_PRINCIPLED')
    shader.inputs['Metallic'].default_value=.35
    shader.inputs['Roughness'].default_value=.36
    color=tree.nodes.new('ShaderNodeVertexColor')
    color.layer_name='Paint'
    color.location=(-700,280)
    glow=tree.nodes.new('ShaderNodeAttribute')
    glow.attribute_name='Intensity'
    glow.location=(-700,-10)
    energy=tree.nodes.new('ShaderNodeMath')
    energy.operation='MAXIMUM'
    energy.inputs[1].default_value=0
    energy.location=(-480,-10)
    tree.links.new(color.outputs[0],shader.inputs['Base Color'])
    tree.links.new(color.outputs[0],shader.inputs['Emission Color'])
    tree.links.new(glow.outputs['Fac'],energy.inputs[0])
    tree.links.new(energy.outputs[0],shader.inputs['Emission Strength'])
    return mat

paint=blueprint_material()
groups={}
summary={}
def make_mesh(name,recipe):
    raw=assemble(recipe['commands'])
    count=len(raw)
    assert count==recipe['triangles']*3
    # Split material and hard-normal boundaries. Only weld bit-identical records.
    points,indices=np.unique(raw,axis=0,return_inverse=True)
    indices=indices.reshape(-1).astype('i')
    size=len(points)
    geo=bpy.data.meshes.new(name)
    geo.vertices.add(size)
    geo.vertices.foreach_set('co',rotation_to_blender(points[:,:3]).ravel())
    geo.loops.add(count)
    geo.loops.foreach_set('vertex_index',indices)
    geo.polygons.add(count//3)
    geo.polygons.foreach_set('loop_start',np.arange(0,count,3,dtype='i'))
    geo.polygons.foreach_set('use_smooth',np.ones(count//3,dtype=bool))
    geo.update(calc_edges=True)
    geo.normals_split_custom_set_from_vertices(rotation_to_blender(points[:,3:6]))
    # Float attributes preserve the tool-space colour, explicit normals (including
    # hard edges) and signed intensity. Blender's display copy is linear.
    def attribute(key,kind,prop,array):
        layer=geo.attributes.new(key,kind,'POINT')
        layer.data.foreach_set(prop,np.ascontiguousarray(array,dtype='f').ravel())
    attribute('Alloy','FLOAT_VECTOR','vector',points[:,6:9])
    attribute('NormalExact','FLOAT_VECTOR','vector',rotation_to_blender(points[:,3:6]))
    attribute('Intensity','FLOAT','value',points[:,9])
    layer=geo.color_attributes.new(name='Paint',type='FLOAT_COLOR',domain='POINT')
    display=np.ones((size,4),'f')
    display[:,:3]=points[:,6:9]**2.2
    layer.data.foreach_set('color',display.ravel())
    geo.color_attributes.active_color=layer
    geo.materials.append(paint)
    obj=bpy.data.objects.new(name,geo)
    group=recipe['group']
    if group not in groups:
        coll=bpy.data.collections.new(group)
        bpy.context.scene.collection.children.link(coll)
        groups[group]=coll
    coll=groups[group]
    i=len(coll.objects)
    row=int(group[:2])-1
    obj.location=(i%9*3.65, -row*20.0-(i//9)*3.65, 0)
    if name=='skyline':
        obj.location=(56,0,0)
    elif name=='apron':
        obj.location=(52,-46,0)
    coll.objects.link(obj)
    # The native exporter reads the actual Blender mesh, then checks every corner
    # against the original design. No triangle decimation, LOD replacement or remesh.
    def read(group,prop,width):
        a=np.empty((size,width),'f')
        group.foreach_get(prop,a.ravel())
        return a
    pos=rotation_to_game(read(geo.vertices,'co',3))
    normal=rotation_to_game(read(geo.attributes['NormalExact'].data,'vector',3))
    rgb=read(geo.attributes['Alloy'].data,'vector',3)
    e=read(geo.attributes['Intensity'].data,'value',1)
    geo.loops.foreach_get('vertex_index',indices)
    ref=np.fromfile(TEMP/(name+'.oracle'),dtype='<f')
    errors={}
    offset=0
    for kind,a in zip(('positions','normals','paint','emission'),(pos,normal,rgb,e)):
        original=ref[offset:offset+count*a.shape[1]].reshape(count,-1)
        offset+=original.size
        err=float(np.max(np.abs(original-a[indices])))
        if err>1e-6:
            raise ValueError(f'{name}: {kind} max error {err}')
        errors[kind]=err
    # Freeze the actual serialized channels for a second audit after loading
    # Godot's ArrayMesh. Positions and custom data remain 32-bit floats, palette
    # entries are exact RGB bytes and indices have Godot's front face ordering.
    order=indices.reshape(-1,3)[:,[0,2,1]].astype('<i')
    digest=hashlib.sha256()
    for channel in (pos.astype('<f'), np.column_stack((normal,e)).astype('<f'),
                    np.rint(rgb*255).astype('u1'), order):
        digest.update(channel.tobytes())
    summary[name]={'group':group,'triangles':count//3,'vertices':size,'max_delta':errors,
                   'mesh_sha256':digest.hexdigest()}
    # Reverse vertex order once for Godot (clockwise front faces). No axis reflection.
    with (TEMP/(name+'.meshbin')).open('wb') as fp:
        fp.write(struct.pack('<II',size,count))
        for a in (pos,normal,rgb,e):
            fp.write(a.astype('<f').tobytes())
        fp.write(order.tobytes())

for name,recipe in params['objects'].items():
    make_mesh(name,recipe)
(HERE/'geometry_audit.json').write_text(json.dumps(summary,indent=2),'utf-8')
bpy.context.scene.unit_settings.system='METRIC'
bpy.context.scene.view_settings.view_transform='Standard'
run_path(str(HERE/'assembly_views.py'))['make_views'](HERE)
bpy.ops.wm.save_as_mainfile(filepath=str(HERE/'AshenOrbit.blend'),compress=True)
print('AUDIT',len(summary),'parts',sum(m['triangles'] for m in summary.values()),'triangles, max delta',max(max(m['max_delta'].values()) for m in summary.values()))
