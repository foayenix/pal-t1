"""Renders the steel on the website: the weight stack and its pin, the loaded
bars and the four machines.

    pip install bpy==5.3.1 numpy pillow
    python3 -I tool/build_steel.py

bpy is Blender without its window. It needs Python 3.13. Everything together
takes a quarter of an hour on four cores, so name what you changed:

    python3 -I tool/build_steel.py pin bars

All shapes are boxes, tubes and balls that this script puts together. There is
no model, texture or photo by anyone else in them.

This file alone is under the MIT licence (https://spdx.org/licenses/MIT).
Blender asks for a licence that fits its own, the GPL, when a script that uses
its module is published. That does not reach the pictures.
"""

import math
import sys
import tempfile
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector
from PIL import Image

OUT = Path(__file__).resolve().parent.parent / 'server/public/img'

# grain is (scale, strength, depth) of a rough surface, stains is (scale,
# amount) of uneven shine, worn is (colour, width) of bare metal at the edges.
SURFACES = {
    # The stack and the bars, where one unit is 100 mm.
    'plate': dict(colour='#212427', rough=0.4, grain=(34, 0.1, 0.01), stains=(8, 0.07), worn=('#aab0b4', 0.01)),
    'steel': dict(colour='#dfe2e4', rough=0.13, metal=1, stains=(18, 0.05)),
    'hole': dict(colour='#030303', rough=1),
    'satin': dict(colour='#b9bfc3', rough=0.3, metal=0.25, coat=0.6),
    'knob': dict(colour='#ff4a00', rough=0.22, coat=1),
    'disc': dict(colour='#1d2022', rough=0.55, grain=(30, 0.12, 0.008)),
    'small disc': dict(colour='#2a2e31', rough=0.42, grain=(30, 0.1, 0.008), worn=('#9aa0a4', 0.01)),
    'hub': dict(colour='#c9cdd0', rough=0.25, metal=1),
    # The machines, where one unit is a metre.
    'frame': dict(colour='#eef1f1', rough=0.42, coat=0.15, grain=(260, 0.05, 0.001)),
    'chrome': dict(colour='#d5d8da', rough=0.16, metal=1),
    'dull': dict(colour='#9a9fa3', rough=0.35, metal=1),
    'black': dict(colour='#17191b', rough=0.5, grain=(140, 0.1, 0.001)),
    'rubber': dict(colour='#1b1d1f', rough=0.75, grain=(220, 0.18, 0.001)),
    'pad': dict(colour='#22262a', rough=0.55, grain=(320, 0.1, 0.0012)),
    'orange': dict(colour='#ff4d0d', rough=0.3, coat=0.5),
    'knurl': dict(colour='#a9adb0', rough=0.38, metal=1, grain=(900, 0.25, 0.0006)),
    'iron': dict(colour='#26292c', rough=0.5, grain=(120, 0.14, 0.001)),
    'floor': dict(colour='#c9ced1', rough=0.8),
}

TO_FRONT = (math.pi / 2, 0, 0)
SIDEWAYS = (0, math.pi / 2, 0)


def start(view='AgX'):
    """An empty scene with nothing behind it."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = 'CYCLES'
    scene.cycles.denoiser = 'OPENIMAGEDENOISE'
    scene.cycles.use_denoising = True
    scene.cycles.use_adaptive_sampling = True
    scene.cycles.adaptive_threshold = 0.02
    scene.cycles.max_bounces = 8
    scene.cycles.diffuse_bounces = scene.cycles.glossy_bounces = 4
    scene.view_settings.view_transform = view
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = 'PNG'
    scene.render.image_settings.color_mode = 'RGBA'


def render(width, height, samples, exposure=0.0):
    scene = bpy.context.scene
    scene.render.resolution_x, scene.render.resolution_y = width, height
    scene.render.resolution_percentage = 100
    scene.cycles.samples = samples
    scene.view_settings.exposure = exposure
    with tempfile.TemporaryDirectory() as folder:
        scene.render.filepath = f'{folder}/picture.png'
        bpy.ops.render.render(write_still=True)
        with Image.open(scene.render.filepath) as picture:
            return picture.convert('RGBA')


def save(picture, name, quality=82):
    file = OUT / f'{name}.webp'
    picture.save(file, quality=quality, alpha_quality=92, method=6)
    print(f'{file.name}: {picture.width} x {picture.height}, {file.stat().st_size // 1024} KB', flush=True)


def linear(colour):
    """#rrggbb the way Blender counts light."""
    parts = [int(colour[i : i + 2], 16) / 255 for i in (1, 3, 5)]
    return [part / 12.92 if part <= 0.04045 else ((part + 0.055) / 1.055) ** 2.4 for part in parts]


def surface(name):
    """The material for a name in SURFACES. Every scene makes its own."""
    return bpy.data.materials.get(name) or make_surface(name, **SURFACES[name])


def make_surface(name, colour, rough, metal=0.0, coat=0.0, grain=None, stains=None, worn=None):
    made = bpy.data.materials.new(name)
    made.use_nodes = True
    nodes, links = made.node_tree.nodes, made.node_tree.links

    def set_input(socket, value):
        if isinstance(value, bpy.types.NodeSocket):
            links.new(value, socket)
        else:
            socket.default_value = value

    def add(kind, result, *values, **named):
        """A node with its inputs, by place or by name. Returns one output."""
        node = nodes.new(f'ShaderNode{kind}')
        for key in ('operation', 'data_type'):
            if key in named:
                setattr(node, key, named.pop(key))
        for place, value in enumerate(values):
            set_input(node.inputs[place], value)
        for key, value in named.items():
            set_input(node.inputs[key.replace('_', ' ')], value)
        return node.outputs[result]

    base = nodes['Principled BSDF'].inputs
    plain = (*linear(colour), 1)
    set_input(base['Base Color'], plain)
    set_input(base['Roughness'], rough)
    set_input(base['Metallic'], metal)
    set_input(base['Coat Weight'], coat)
    set_input(base['Coat Roughness'], 0.12)
    where = add('TexCoord', 'Object')
    if grain:
        scale, strength, depth = grain
        noise = add('TexNoise', 'Fac', Vector=where, Scale=scale, Detail=4)
        set_input(base['Normal'], add('Bump', 'Normal', Height=noise, Strength=strength, Distance=depth))
    if stains:
        scale, amount = stains
        noise = add('TexNoise', 'Fac', Vector=where, Scale=scale, Detail=6)
        low, high = max(0, rough - amount), min(1, rough + amount)
        shine = add('MapRange', 'Result', Value=noise, From_Min=0.3, From_Max=0.7, To_Min=low, To_Max=high)
        set_input(base['Roughness'], shine)
    if worn:
        bare, width = worn
        # Close to an edge, the rounded direction differs from the real one.
        round_edge = add('Bevel', 'Normal', Radius=width)
        flat = add('NewGeometry', 'Normal')
        same = add('VectorMath', 'Value', round_edge, flat, operation='DOT_PRODUCT')
        edge = add('MapRange', 'Result', Value=same, From_Min=0.995, From_Max=0.9)
        noise = add('TexNoise', 'Fac', Vector=where, Scale=60)
        part = add('Math', 'Value', edge, noise, operation='MULTIPLY')
        mixed = add('Mix', 'Result', data_type='RGBA', Factor=part, A=plain, B=(*linear(bare), 1))
        set_input(base['Base Color'], mixed)
    return made


def finish(name, bevel=0.0, segments=3, sharp=40):
    """Gives the shape that was just added a surface, soft edges and shading."""
    shape = bpy.context.object
    if bevel:
        edge = shape.modifiers.new('bevel', 'BEVEL')
        edge.width, edge.segments, edge.limit_method, edge.harden_normals = bevel, segments, 'ANGLE', True
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(sharp))
    shape.data.materials.append(surface(name))
    return shape


def box(size, place, name, bevel=0.02, segments=3, turn=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=place, rotation=turn)
    bpy.context.object.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return finish(name, bevel, segments)


def disc(radius, length, place, name, turn=(0, 0, 0), sides=64, bevel=0.0):
    bpy.ops.mesh.primitive_cylinder_add(vertices=sides, radius=radius, depth=length, location=place, rotation=turn)
    return finish(name, bevel)


def ball(radius, place, name, sides=64):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=sides, ring_count=sides // 2, radius=radius, location=place)
    return finish(name, sharp=180)


def ring(radius, thick, place, name, turn):
    bpy.ops.mesh.primitive_torus_add(
        major_radius=radius, minor_radius=thick, major_segments=96, minor_segments=32, location=place, rotation=turn
    )
    return finish(name, sharp=180)


def sheet(width, height, place, name, turn=(0, 0, 0)):
    """A flat surface that shows nothing but the shadows on it."""
    bpy.ops.mesh.primitive_plane_add(size=1, location=place, rotation=turn)
    shape = bpy.context.object
    shape.scale = (width, height, 1)
    shape.data.materials.append(surface(name))
    shape.is_shadow_catcher = True


def along(shape, line, axis='Z'):
    shape.rotation_mode = 'QUATERNION'
    shape.rotation_quaternion = line.to_track_quat(axis, 'Y')
    return shape


def pipe(start_at, end_at, radius, name, sides=48):
    a, b = Vector(start_at), Vector(end_at)
    return along(disc(radius, (b - a).length, (a + b) / 2, name, sides=sides), b - a)


def beam(start_at, end_at, width, height, name, bevel=0.006):
    a, b = Vector(start_at), Vector(end_at)
    return along(box((width, height, (b - a).length), (a + b) / 2, name, bevel), b - a)


def bent_pipe(points, radius, name):
    curve = bpy.data.curves.new('pipe', 'CURVE')
    curve.dimensions, curve.use_fill_caps = '3D', True
    curve.bevel_depth, curve.bevel_resolution, curve.resolution_u = radius, 8, 24
    line = curve.splines.new('BEZIER')
    line.bezier_points.add(len(points) - 1)
    for point, place in zip(line.bezier_points, points):
        point.co = place
        point.handle_left_type = point.handle_right_type = 'AUTO'
    curve.materials.append(surface(name))
    bpy.context.collection.objects.link(bpy.data.objects.new('pipe', curve))


def lamp(place, target, size, power, colour='#ffffff'):
    light = bpy.data.lights.new('lamp', 'AREA')
    light.energy, light.size, light.color = power, size, linear(colour)
    shape = bpy.data.objects.new('lamp', light)
    shape.location = place
    along(shape, Vector(target) - Vector(place), '-Z')
    bpy.context.collection.objects.link(shape)


def sky(colour, power):
    world = bpy.data.worlds.new('sky')
    bpy.context.scene.world = world
    world.use_nodes = True
    light = world.node_tree.nodes['Background'].inputs
    light[0].default_value, light[1].default_value = (*linear(colour), 1), power


def camera(place, target, lens=None, width=None):
    """With a width it sees everything at one size, as from very far away."""
    data = bpy.data.cameras.new('camera')
    if width:
        data.type, data.ortho_scale = 'ORTHO', width
    else:
        data.lens = lens
    data.clip_end = 1000
    shape = bpy.data.objects.new('camera', data)
    shape.location = place
    along(shape, Vector(target) - Vector(place), '-Z')
    bpy.context.collection.objects.link(shape)
    bpy.context.scene.camera = shape


# The weight stack. The style sheet counts in steps from one plate to the next,
# and the stack is 12 steps wide. The camera stands to the right but not higher,
# so rows stay level and the pictures of six plates and two steps of rod repeat.
STEP, WIDE, DEEP = 0.25, 2.9, 1.02
STACK_TURN = math.radians(32)
STEP_PIXELS = 176


def stack_picture(steps, samples, **settings):
    sky('#dfe8ee', 0.38)
    lamp((-5.5, -7.5, 7.5), (0, 0, 0), 3.4, 1650, '#fff8ef')
    lamp((9, -5, 1.5), (0, 0, 0), 4, 300, '#dfeaff')
    lamp((-8, -1.5, -3), (0, 0, 0), 3, 120)
    sin, cos = math.sin(STACK_TURN), math.cos(STACK_TURN)
    camera((30 * sin, -30 * cos, 0), (0, 0, 0), width=WIDE * cos + DEEP * sin)
    return render(12 * STEP_PIXELS, steps * STEP_PIXELS, samples, **settings)


def plates():
    start()
    front = -DEEP / 2
    for i in range(-3, 9):
        z = (2.5 - i) * STEP
        box((WIDE, DEEP, STEP - 0.007), (0, 0, z), 'plate', bevel=0.016, segments=4)
        disc(0.062, 0.004, (0, front - 0.0006, z), 'hole', TO_FRONT)
        ring(0.064, 0.0075, (0, front - 0.0005, z), 'steel', TO_FRONT)
    # Keeps the light out of the gaps.
    box((WIDE - 0.03, DEEP - 0.03, 12 * STEP), (0, 0, 0), 'hole', bevel=0)
    save(stack_picture(6, 40), 'plates')


def rods():
    start()
    for x in (-0.95, 0.95):
        disc(0.095, 6, (x, 0, 0), 'steel', sides=96)
    disc(0.11, 6, (0, 0, 0), 'steel', sides=96)
    for i in range(-6, 7):
        disc(0.05, 0.004, (0, -0.1085, i * STEP), 'hole', TO_FRONT, sides=48)
    save(stack_picture(2, 24), 'rods')


def pin():
    """The pin with its shadow on the plates, and the ball alone for the chart."""
    start('Standard')
    front, radius, out = -DEEP / 2, 0.185, 0.78
    sheet(WIDE, 7, (0, front, 0), 'plate', TO_FRONT)
    pipe((0, front + 0.02, 0), (0, front - 0.62, 0), 0.05, 'satin')
    disc(0.088, 0.05, (0, front - 0.585, 0), 'satin', TO_FRONT, sides=96, bevel=0.012)
    ball(radius, (0, front - out, 0), 'knob', sides=128)
    # White cards that only show in the shine of the ball.
    for place, size, power in (
        ((-1, -6.5, 6.5), (7.5, 1.5), 1.5),
        ((7, -4.5, 0.6), (0.8, 8), 0.9),
        ((-6.5, -3.5, 0.5), (1.6, 6), 0.55),
    ):
        bpy.ops.mesh.primitive_plane_add(size=1, location=place)
        card = along(bpy.context.object, Vector((0, -1.2, 0)) - Vector(place), '-Z')
        card.scale = (*size, 1)
        card.visible_camera = card.visible_diffuse = card.visible_shadow = False
        glow = bpy.data.materials.new('card')
        glow.use_nodes = True
        nodes = glow.node_tree.nodes
        nodes.clear()
        light, result = nodes.new('ShaderNodeEmission'), nodes.new('ShaderNodeOutputMaterial')
        light.inputs['Strength'].default_value = power
        glow.node_tree.links.new(light.outputs[0], result.inputs[0])
        card.data.materials.append(glow)

    picture = np.asarray(stack_picture(7, 40, exposure=-0.12)).astype(float)
    height, width = picture.shape[:2]
    y, x = np.mgrid[0:height, 0:width]
    colour, cover = picture[..., :3], picture[..., 3]

    # The shadow runs out of the picture, so it ends softly at two sides.
    fade = np.clip((height - 1 - y) / (height * 0.22), 0, 1) * np.clip((width - 1 - x) / (width * 0.05), 0, 1)
    fade = fade * fade * (3 - 2 * fade)
    soft = np.where(cover > 250, cover, cover * fade)
    save(Image.fromarray(np.dstack([colour, soft]).round().astype('uint8')), 'pin', quality=84)

    size = radius / STEP * STEP_PIXELS
    middle = width / 2 + (front - out) * math.sin(STACK_TURN) / STEP * STEP_PIXELS, height / 2
    inside = np.clip(size - 0.5 - np.hypot(x + 0.5 - middle[0], y + 0.5 - middle[1]), 0, 1) * 255
    alone = Image.fromarray(np.dstack([colour, inside]).round().astype('uint8'))
    edges = [round(center + side * size) for side in (-1, 1) for center in middle]
    save(alone.crop(edges).resize((136, 136), Image.LANCZOS), 'knob', quality=90)


# A bar for a training day: big plates for compound lifts, small ones for the
# rest. The website asks for bar-<big>-<small>.webp.
BARS = [(2, 4), (2, 5), (3, 3)]


def bars():
    for big, small in BARS:
        start()
        pipe((-1.2, 0, 0), (0.02, 0, 0), 0.145, 'steel')
        disc(0.36, 0.16, (0.06, 0, 0), 'steel', SIDEWAYS, sides=96, bevel=0.03)
        x = 0.15
        for radius, thick, name in [(2.05, 0.52, 'disc')] * big + [(1.05, 0.3, 'small disc')] * small:
            place = (x + thick / 2, 0, 0)
            disc(radius, thick, place, name, SIDEWAYS, sides=160, bevel=0.05)
            disc(radius * 0.74, thick + 0.03, place, name, SIDEWAYS, sides=128, bevel=0.02)
            disc(0.36, thick + 0.05, place, 'hub', SIDEWAYS, sides=96, bevel=0.02)
            x += thick + 0.035
        disc(0.4, 0.24, (x + 0.14, 0, 0), 'disc', SIDEWAYS, sides=96, bevel=0.05)
        pipe((0, 0, 0), (4.55, 0, 0), 0.25, 'steel')
        disc(0.25, 0.05, (4.56, 0, 0), 'steel', SIDEWAYS, sides=96, bevel=0.02)
        sky('#dfe8ee', 0.5)
        lamp((4, -9, 8), (1.5, 0, 0), 4, 1900, '#fff8ef')
        lamp((10, -4, 1), (2, 0, 0), 4, 420, '#dfeaff')
        lamp((-6, -6, 2), (1, 0, 0), 4, 260)
        turn = math.radians(34)
        camera((1.68 + 30 * math.sin(turn), -30 * math.cos(turn), 0), (1.68, 0, 0), width=5.9)
        save(render(826, 602, 40), f'bar-{big}-{small}')


# The machines. x runs along the floor, y away from the camera, z up.


def rail(start_at, end_at, width=0.06, height=0.06, name='frame'):
    return beam(start_at, end_at, width, height, name, bevel=0.008)


def cushion(size, place, tilt=0):
    return box(size, place, 'pad', bevel=0.026, segments=5, turn=(0, math.radians(tilt), 0))


def foot(x, y):
    box((0.09, 0.09, 0.012), (x, y, 0.006), 'black', bevel=0.004)


def weight_plate(place, turn, radius=0.225, thick=0.045):
    disc(radius, thick, place, 'rubber', turn, sides=96, bevel=0.008)
    disc(radius * 0.8, thick + 0.004, place, 'rubber', turn, sides=96, bevel=0.003)
    disc(radius * 0.3, thick + 0.01, place, 'iron', turn, bevel=0.004)
    disc(0.034, thick + 0.013, place, 'chrome', turn, sides=48, bevel=0.002)


def lat_pulldown():
    rail((0, 0.42, 0.03), (0, -1.02, 0.03))
    rail((-0.36, 0.42, 0.03), (0.36, 0.42, 0.03))
    rail((-0.3, -1, 0.03), (0.3, -1, 0.03))
    for side in (-1, 1):
        foot(side * 0.36, 0.42)
        foot(side * 0.3, -1)
        rail((side * 0.21, 0.34, 0.06), (side * 0.21, 0.34, 2.28))
        pipe((side * 0.1, 0.34, 0.08), (side * 0.1, 0.34, 2.24), 0.0125, 'chrome')
    rail((-0.24, 0.34, 2.28), (0.24, 0.34, 2.28))
    rail((0, 0.34, 2.28), (0, -0.66, 2.36))

    # A stack of 20 plates with the pin in the tenth: 50 kg here too.
    step, low, front = 0.0265, 0.12, 0.34 - 0.055
    for i in range(20):
        z = low + step * (i + 0.5)
        box((0.29, 0.11, step - 0.0012), (0, 0.34, z), 'black', bevel=0.002, segments=2)
        disc(0.0062, 0.002, (0, front - 0.0006, z), 'dull', TO_FRONT, sides=20)
    top = low + step * 20
    box((0.21, 0.077, 0.03), (0, 0.34, top + 0.016), 'black', bevel=0.004)
    pipe((0, 0.34, top), (0, 0.34, 2.14), 0.005, 'dull')
    disc(0.006, 0.06, (0, front - 0.03, top - step * 9.5), 'chrome', TO_FRONT, sides=24)
    ball(0.019, (0, front - 0.066, top - step * 9.5), 'orange', sides=32)

    for y, z in ((0.34, 2.2), (-0.6, 2.27)):
        disc(0.055, 0.022, (0, y, z), 'black', SIDEWAYS, bevel=0.004)
        disc(0.016, 0.03, (0, y, z), 'chrome', SIDEWAYS, sides=32)
    pipe((0, -0.655, 2.27), (0, -0.655, 1.9), 0.004, 'black')
    box((0.03, 0.018, 0.06), (0, -0.655, 1.885), 'chrome', bevel=0.004)
    half = [(0.6, 1.7), (0.5, 1.795), (0.36, 1.845)]
    bar = [(-x, z) for x, z in half] + [(0, 1.85)] + half[::-1]
    bent_pipe([(x, -0.655, z) for x, z in bar], 0.0145, 'chrome')
    for side in (-1, 1):
        pipe((side * 0.605, -0.655, 1.695), (side * 0.525, -0.655, 1.775), 0.0185, 'rubber')

    rail((0, -0.62, 0.06), (0, -0.62, 0.44))
    cushion((0.36, 0.34, 0.075), (0, -0.62, 0.485))
    rail((0, -0.22, 0.06), (0, -0.22, 0.7), 0.05, 0.05)
    rail((0, -0.22, 0.69), (0, -0.4, 0.69), 0.045, 0.045)
    pipe((-0.27, -0.42, 0.69), (0.27, -0.42, 0.69), 0.013, 'chrome')
    for side in (-1, 1):
        disc(0.062, 0.2, (side * 0.16, -0.42, 0.69), 'pad', SIDEWAYS, bevel=0.014)


def dumbbell(x, y, z, size):
    away = (0, math.pi / 2, math.pi / 2)
    for side in (-1, 1):
        head = disc(0.058 * size, 0.075 * size, (x, y + side * 0.098 * size, z), 'rubber', away, 6, 0.01 * size)
        for face in head.data.polygons:
            face.use_smooth = False
        disc(0.026 * size, 0.002, (x, y + side * 0.1365 * size, z), 'chrome', away, sides=48)
    pipe((x, y - 0.062 * size, z), (x, y + 0.062 * size, z), 0.0155 * size, 'knurl')


def dumbbell_rack():
    long = 1.7
    for x in (-long / 2, long / 2):
        rail((x, 0.3, 0.03), (x, -0.3, 0.03))
        rail((x, 0.2, 0.05), (x, 0.1, 1.02))
        foot(x, 0.3)
        foot(x, -0.3)
    for z, y, count, smallest, more in ((0.4, -0.04, 6, 1.12, 0.05), (0.88, 0.1, 7, 0.78, 0.045)):
        for off in (-0.1, 0.1):
            edge = y + off, z + off * 0.35
            rail((-long / 2, *edge), (long / 2, *edge), 0.035, 0.05, 'dull')
        for i in range(count):
            size = smallest + more * i
            dumbbell(long * ((i + 0.5) / count - 0.5), y, z + 0.058 * size + 0.012, size)


def leg_press():
    """Seen from the side. The sled goes up to the right."""
    slope, long = math.radians(42), 1.75
    right, up = math.cos(slope), math.sin(slope)

    def on_track(far, over=0.0):
        """A place along the track, and how far above it."""
        return -0.45 + right * far, 0.3 + up * far + over

    def across(point, y):
        return point[0], y, point[1]

    for y in (-0.3, 0.3):
        low, high = across(on_track(0), y), across(on_track(long), y)
        rail((-1.12, y, 0.03), (1.05, y, 0.03))
        rail(low, high)
        rail(high, (1, y, 0.05))
        rail(low, (-0.47, y, 0.05))
        pipe(across(on_track(0.1, 0.055), y * 0.72), across(on_track(long - 0.05, 0.055), y * 0.72), 0.016, 'chrome')
        foot(-1.1, y)
        foot(1.02, y)
    for far in (0.02, long):
        rail(across(on_track(far), -0.33), across(on_track(far), 0.33))
    for x in (-1.12, 1.05):
        rail((x, -0.3, 0.03), (x, 0.3, 0.03))

    sled = 1.02
    for y in (-0.22, 0.22):
        beam(across(on_track(sled - 0.2, 0.1), y), across(on_track(sled + 0.26, 0.1), y), 0.05, 0.05, 'black')
    x, z = on_track(sled - 0.22)
    push = x - up * 0.3, 0, z + right * 0.3
    box((0.62, 0.52, 0.028), push, 'black', bevel=0.008, turn=(0, slope - math.pi / 2 - math.radians(8), 0))
    beam(across(on_track(sled - 0.17, 0.1), 0), push, 0.07, 0.09, 'black')
    peg = on_track(sled + 0.18, 0.13)
    pipe(across(peg, -0.62), across(peg, 0.62), 0.025, 'chrome')
    for y in (-0.452, -0.4, 0.4, 0.452):
        weight_plate(across(peg, y), TO_FRONT)

    cushion((0.62, 0.44, 0.085), (-0.98, 0, 0.62), -128)
    cushion((0.4, 0.42, 0.085), (-0.62, 0, 0.335), -14)
    cushion((0.18, 0.26, 0.075), (-1.2, 0, 0.985), -120)
    rail((-1.05, 0, 0.06), (-1.02, 0, 0.52), 0.05, 0.05)
    rail((-0.7, 0, 0.06), (-0.66, 0, 0.28), 0.05, 0.05)
    for y in (-0.27, 0.27):
        pipe((-0.56, y, 0.36), (-0.44, y, 0.5), 0.016, 'rubber')


def squat_rack():
    wide, high, front, back = 0.56, 2.28, -0.32, 0.52
    for side in (-1, 1):
        x = side * wide
        for y in (front, back):
            rail((x, y, 0), (x, y, high), 0.075, 0.075)
        for i in range(28):
            disc(0.0125, 0.0006, (x, front - 0.0378, 0.34 + i * 0.064), 'black', TO_FRONT, sides=24)
        rail((x, -0.62, 0.035), (x, 0.6, 0.035), 0.07, 0.07)
        rail((x, -0.3, high - 0.04), (x, back, high - 0.04))
        rail((x, front, 0.62), (x, back, 0.62), 0.045, 0.07, 'black')
        for size, y, z in (
            ((0.055, 0.1, 0.05), -0.41, 1.35),
            ((0.055, 0.02, 0.075), -0.452, 1.38),
            ((0.085, 0.02, 0.17), -0.366, 1.39),
        ):
            box(size, (x, y, z), 'black', bevel=0.005)
    rail((-wide, back, high - 0.04), (wide, back, high - 0.04))
    rail((-wide, back, 0.2), (wide, back, 0.2))
    pipe((-wide, front, high - 0.02), (wide, front, high - 0.02), 0.017, 'knurl')

    y, z = -0.41, 1.4075
    pipe((-0.655, y, z), (0.655, y, z), 0.0145, 'knurl')
    for side in (-1, 1):
        pipe((side * 0.655, y, z), (side * 1.08, y, z), 0.025, 'chrome')
        disc(0.038, 0.03, (side * 0.665, y, z), 'chrome', SIDEWAYS, bevel=0.004)
        weight_plate((side * 0.705, y, z), SIDEWAYS)
        weight_plate((side * 0.757, y, z), SIDEWAYS)
        weight_plate((side * 0.803, y, z), SIDEWAYS, 0.16, 0.034)


def machines():
    start()
    for build, x in ((lat_pulldown, -3.86), (dumbbell_rack, -1.07), (leg_press, 1.9), (squat_rack, 4.56)):
        before = set(bpy.data.objects)
        build()
        for shape in set(bpy.data.objects) - before:
            shape.location.x += x
    sheet(120, 120, (0, 0, 0), 'floor')
    sky('#e9eef2', 0.75)
    lamp((-6, -7, 7.5), (0, 0, 0.6), 5, 1500, '#fff6ea')
    lamp((7, -5, 5), (1, 0, 0.8), 5, 600, '#e3edff')
    lamp((0, 5, 6), (0, 0, 1), 6, 500)
    camera((0.35, -17, 1.7), (0.35, 0, 1.16), lens=54)
    save(render(3000, 780, 40), 'machines')


PICTURES = {'plates': plates, 'rods': rods, 'pin': pin, 'bars': bars, 'machines': machines}


def main(*names):
    unknown = set(names) - PICTURES.keys()
    if unknown:
        sys.exit(f'No such picture: {sorted(unknown)}. There are {", ".join(PICTURES)}.')
    for name in names or PICTURES:
        PICTURES[name]()


if __name__ == '__main__':
    main(*sys.argv[1:])
