"""Editor-only assembly sheets for the Blender source file.

Each placed object shares its Mesh with the corresponding part in 03. Model
assembly coordinates are copied from the game's rigs. The presentation parent
is scaled for legibility, especially for small bugs and large bosses.
"""
import json
from itertools import product
from math import pi, sin, cos, tau, radians

import bpy
from mathutils import Vector, Euler


ELEVATION = radians(39)
VIEW = Euler((pi / 2 - ELEVATION, 0, 0)).to_quaternion()
WIDTH = 14.0
HEIGHT = WIDTH * 10 / 16
X_STEP = WIDTH / 8
Y_STEP = HEIGHT / 4


def collection(scene, title):
    group = bpy.data.collections.new(title)
    scene.collection.children.link(group)
    return group


def display(style):
    style.light = 'STUDIO'
    style.studio_light = 'paint.sl'
    style.color_type = 'VERTEX'
    style.show_cavity = True
    style.cavity_type = 'BOTH'
    style.curvature_ridge_factor = 1.15
    style.curvature_valley_factor = 1.2
    style.show_specular_highlight = True
    style.show_object_outline = False
    style.background_type = 'WORLD'


def sheet(title):
    scene = bpy.data.scenes.new(title)
    scene.use_fake_user = True
    scene.unit_settings.system = 'METRIC'
    scene.world = bpy.data.worlds.new(title)
    scene.world.color = (0.008, 0.016, 0.027)
    scene.render.engine = 'BLENDER_WORKBENCH'
    scene.render.resolution_percentage = 100
    scene.render.resolution_x = 2560
    scene.render.resolution_y = 1600
    scene.render.film_transparent = False
    scene.view_settings.view_transform = 'Standard'
    display(scene.display.shading)
    camera = bpy.data.cameras.new(title)
    camera.type = 'ORTHO'
    camera.ortho_scale = WIDTH
    obj = bpy.data.objects.new(title + ' · Camera', camera)
    scene.collection.objects.link(obj)
    obj.location = VIEW @ Vector((0, 0, 22))
    obj.rotation_euler = VIEW.to_euler()
    scene.camera = obj
    return scene


class Rig:
    def __init__(self, group, label, yaw=0.56):
        self.group = group
        self.root = bpy.data.objects.new(label, None)
        self.root.empty_display_size = 0.11
        self.root.rotation_euler.z = yaw
        group.objects.link(self.root)
        self.corners = []

    def part(self, name, offset=(0, 0, 0), yaw=0.0, scale=1.0):
        obj = bpy.data.objects.new(self.root.name + ' · ' + name, bpy.data.meshes[name])
        obj.parent = self.root
        obj.location = (offset[0], -offset[2], offset[1])
        obj.rotation_euler.z = yaw
        obj.scale = (scale,) * 3
        self.group.objects.link(obj)
        for corner in obj.bound_box:
            p = obj.location + obj.rotation_euler.to_matrix() @ Vector(corner) * scale
            self.corners.append(VIEW.inverted() @ (self.root.rotation_euler.to_matrix() @ p))

    def place(self, col, row, zoom=1.0, width=1, height=1):
        place_group([self], col, row, zoom, width, height)


def place_group(items, col, row, zoom=1.0, width=1, height=1):
    # Align each row on a shared base so parts can be compared at equal scale.
    points = [point for item in items for point in item.corners]
    low = Vector([min(a) for a in zip(*points)])
    high = Vector([max(a) for a in zip(*points)])
    span = high - low
    fit = min(zoom, (X_STEP * width - 0.15) / span.x, (Y_STEP * height - 0.14) / span.y)
    anchor = (low + high) * (0.5 * fit)
    for j, item in enumerate(items):
        item.root.scale = (fit,) * 3
        item.root.location = VIEW @ Vector(((col + j - 3.5) * X_STEP - anchor.x,
                                            (1.5 - row) * Y_STEP - anchor.y, 0))


def build_unit(config, group, key, col, row, skills=()):
    names, rigs = config
    label = names['units'][key]['name']
    if skills:
        label += ' · ' + ' + '.join(names['skills'][k]['name'] for k in skills)
    rig = Rig(group, label)
    rig.part(key)
    if skills:
        rig.part('grade10')
    if 'offset' in rigs[key]:
        yaw = 0.24 if key in names['branches'] and key != 'quake' else 0.0
        scale = 1.0675 if skills else 1.0
        rig.part(key + '-top', rigs[key]['offset'], yaw, scale)
        for skill in skills:
            rig.part('mod-' + skill, rigs[key]['offset'], yaw, scale)
    if key == 'repair':
        for j in range(3):
            angle = tau * j / 3
            rig.part('medic', (0.335 * sin(angle), 0.473, 0.335 * cos(angle)), angle, 0.79)
    if key == 'depot':
        rig.part('cargo-ammo')
    if not skills:
        rig.place(col, row, zoom=1.15)
    return rig


def core(scene):
    home = Rig(collection(scene, '01 · 反应堆与运输机'), '核心', yaw=0.42)
    home.part('reactor')
    home.part('plasma', (0, 1.842, 0))
    home.part('gyro', (0, 1.386, 0))
    home.part('matrixRail', (0, 1.633, 0))
    for j in range(5):
        angle = j * tau / 5
        home.part('matrixSocket', (sin(angle) * 0.85, 1.637, cos(angle) * 0.85), angle)
    for angle in (1.23, 1.23 + pi):
        home.part('drone', (sin(angle) * 2.26, 1.38, cos(angle) * 2.26), angle + pi / 2)
    home.place(0.5, 0.5, zoom=1.02, width=2, height=2)


def make_views(here):
    models = bpy.context.scene
    models.name = '03 · 拆件与地表'
    models.use_fake_user = True
    names = json.loads((here.parent / 'assets/data/catalog.json').read_text('utf-8'))
    rigs = json.loads((here.parent / 'assets/data/rigs.json').read_text('utf-8'))
    config = names, rigs['units']
    assembly = sheet('01 · 基地与虫群')
    core(assembly)
    science = collection(assembly, '02 · 生产与支援')
    units = ['mine', 'ammo', 'power', 'foundry', 'depot', 'wall', 'repair', 'charge', 'beacon']
    for j, key in enumerate(units):
        build_unit(config, science, key, 3 + j % 5, j // 5)
    fire = collection(assembly, '03 · 防御塔')
    for col, key in enumerate(names['branches']):
        build_unit(config, fire, key, col if col < 5 else 2, 2 if col < 5 else 1)
    landscape = collection(assembly, '04 · 据点与矿脉')
    for j, key in enumerate(['deposit-iron', 'deposit-crystal', 'deposit-titanium', 'nest', 'cache']):
        rig = Rig(landscape, key + ' · 地表')
        rig.part(key)
        rig.place(5 + j if j < 3 else (7 if j == 3 else 2), 2 if j < 3 else (1 if j == 3 else 0), zoom=1.15)
    bugs = collection(assembly, '05 · 虫群')
    shelf = sheet('04 · 极昼冰岸')
    sea = collection(shelf, '01 · 海兽')
    for col, (key, spec) in enumerate(names['enemies'].items()):
        rig = Rig(bugs if col < 8 else sea, spec['name'], yaw=0.6)
        rig.root['game_size'] = spec['size']
        rig.part('bug-' + key, (0, 0.022, 0))
        for sign in (-1, 1):
            rig.part('leg' + str(sign) + key, (0, 0.013, 0))
        if col < 8:
            rig.place(col, 3, zoom=1.42 + spec['size'] * 0.15)
        elif key == 'leviathan':
            rig.place(5.5, .5, width=4, height=2, zoom=2.84)
        else:
            rig.place((col - 8) % 4, .5, zoom=1.55)

    props = collection(shelf, '02 · 冰岸与残骸')
    for col in range(4):
        for row, name in enumerate(['serac', 'plow']):
            rig = Rig(props, name + str(col) + ' · 冰岸')
            rig.part(name + str(col))
            rig.place(col, 2 + row, zoom=1.3)
    cooling = collection(shelf, '03 · 速冻机')
    for col in range(4):
        variants = [('permafrost', 'supercool', 'diamond'), ('brittle', 'nitrogen', 'hail'),
                    ('permafrost', 'nitrogen', 'diamond'), ('brittle', 'supercool', 'hail')]
        unit = build_unit(config, cooling, 'cryo', 4 + col, 2, variants[col])
        unit.place(4 + col, 2, zoom=1.25)
        rig = Rig(props, '碎冰 ' + str(col))
        rig.part('floe' + str(col))
        rig.place(4 + col, 3, zoom=1.4)

    variants = sheet('02 · 炮塔特化')
    rows = len(names['branches'])
    variants.render.resolution_y = rows * 400
    variants.camera.data.ortho_scale = max(WIDTH, rows * Y_STEP)
    keys = set()
    for row, (key, branches) in enumerate(names['branches'].items()):
        group = collection(variants, f"{row + 1:02} · {names['units'][key]['name']} · Lv.10")
        tier = []
        for col, skills in enumerate(product(*branches)):
            keys.add('-'.join(skills))
            tier.append(build_unit(config, group, key, col, row, skills))
        place_group(tier, 0, row - (rows - 4) / 2, zoom=1.15)
    assert keys == {k for k in rigs['previewKeys'] if k.count('-') == 2}
    if bpy.context.window:
        bpy.context.window.scene = assembly
    if bpy.context.screen:
        for area in bpy.context.screen.areas:
            if area.type != 'VIEW_3D':
                continue
            space = area.spaces.active
            display(space.shading)
            space.overlay.show_overlays = False
            region = space.region_3d
            region.view_perspective = 'ORTHO'
            region.view_rotation = VIEW
            region.view_location = (0, 0, 0)
            region.view_distance = 9.6
    print('ASSEMBLY', len(rigs['units']), 'units', len(names['enemies']), 'species',
          len(keys), 'max-level variants', len(bpy.data.meshes), 'shared meshes')
