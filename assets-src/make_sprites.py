# H4 Miragem - sprites 3D originais modelados/renderizados no Blender (headless)
# Personagens, inimigos e itens low-poly proprios, fundo transparente.
import bpy, math, os
from mathutils import Vector

OUT = os.path.expanduser("~/workspace/h4-miragem/assets-src/sprites")
os.makedirs(OUT, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.engine = 'CYCLES'  # Eevee exige libEGL (ausente nesta maquina)
scene.cycles.samples = 24
scene.cycles.device = 'CPU'
scene.cycles.use_denoising = True
scene.render.resolution_x = 192
scene.render.resolution_y = 192
scene.render.film_transparent = True
scene.render.image_settings.file_format = 'PNG'
scene.view_settings.view_transform = 'Standard'

# camera ortografica frontal levemente de cima (estilo tile RPG)
cam_data = bpy.data.cameras.new("cam"); cam_data.type = 'ORTHO'; cam_data.ortho_scale = 2.6
cam = bpy.data.objects.new("cam", cam_data); scene.collection.objects.link(cam)
cam.location = (0, -9, 2.6)
cam.rotation_euler = (math.radians(78), 0, 0)
scene.camera = cam
# luz
sun_data = bpy.data.lights.new("sun", 'SUN'); sun_data.energy = 3.2; sun_data.angle = 0.6
sun = bpy.data.objects.new("sun", sun_data); scene.collection.objects.link(sun)
sun.rotation_euler = (math.radians(50), math.radians(15), math.radians(-25))
world = bpy.data.worlds.new("w"); scene.world = world
world.use_nodes = True
world.node_tree.nodes["Background"].inputs[0].default_value = (0.55, 0.6, 0.75, 1)
world.node_tree.nodes["Background"].inputs[1].default_value = 0.85

MATS = {}
def mat(name, rgb, rough=0.55, metal=0.0, emit=0.0):
    if name in MATS: return MATS[name]
    m = bpy.data.materials.new(name); m.use_nodes = True
    bsdf = m.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*rgb, 1)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    if emit:
        bsdf.inputs["Emission Color"].default_value = (*rgb, 1)
        bsdf.inputs["Emission Strength"].default_value = emit
    MATS[name] = m; return m

CUR = [None]
def add(obj, material):
    if material: obj.data.materials.append(material)
    for c in list(obj.users_collection): c.objects.unlink(obj)
    CUR[0].objects.link(obj)
    return obj
def box(loc, scale, material, rot=(0,0,0)):
    bpy.ops.mesh.primitive_cube_add(location=loc, rotation=rot)
    o = bpy.context.object; o.scale = scale
    bpy.ops.object.transform_apply(scale=True)
    # bevel leve pra nao parecer caixa crua
    mod = o.modifiers.new("b", 'BEVEL'); mod.width = min(scale)*0.35; mod.segments = 2
    return add(o, material)
def sph(loc, scale, material, rot=(0,0,0)):
    bpy.ops.mesh.primitive_uv_sphere_add(location=loc, rotation=rot, segments=24, ring_count=16)
    o = bpy.context.object; o.scale = scale
    bpy.ops.object.transform_apply(scale=True)
    for p in o.data.polygons: p.use_smooth = True
    return add(o, material)
def cone(loc, r1, r2, depth, material, rot=(0,0,0), scale=(1,1,1)):
    bpy.ops.mesh.primitive_cone_add(location=loc, rotation=rot, radius1=r1, radius2=r2, depth=depth, vertices=20)
    o = bpy.context.object; o.scale = scale
    bpy.ops.object.transform_apply(scale=True)
    for p in o.data.polygons: p.use_smooth = True
    return add(o, material)
def cyl(loc, r, depth, material, rot=(0,0,0)):
    bpy.ops.mesh.primitive_cylinder_add(location=loc, rotation=rot, radius=r, depth=depth, vertices=18)
    o = bpy.context.object
    for p in o.data.polygons: p.use_smooth = True
    return add(o, material)
def torus(loc, R, r, material, rot=(0,0,0), scale=(1,1,1)):
    bpy.ops.mesh.primitive_torus_add(location=loc, rotation=rot, major_radius=R, minor_radius=r, major_segments=28, minor_segments=10)
    o = bpy.context.object; o.scale = scale
    bpy.ops.object.transform_apply(scale=True)
    for p in o.data.polygons: p.use_smooth = True
    return add(o, material)

D = math.radians
SKIN = mat("skin", (0.92, 0.68, 0.5), 0.6)
DARK = mat("dark", (0.08, 0.07, 0.1), 0.5)
GOLD = mat("gold", (0.95, 0.68, 0.12), 0.28, 0.85)
STEEL = mat("steel", (0.75, 0.8, 0.88), 0.22, 0.9)
WOOD = mat("wood", (0.42, 0.26, 0.13), 0.8)
WHITE = mat("white", (0.93, 0.93, 0.9), 0.6)

def eyes(z=1.62, dx=0.09, y=-0.21, r=0.028):
    sph((-dx, y, z), (r, r, r*1.3), DARK); sph((dx, y, z), (r, r, r*1.3), DARK)

def humanoid(robe, trim, hair=None, hood=None, skin=SKIN, bulky=1.0):
    robe_m = mat("r"+str(robe), robe, 0.7); trim_m = mat("t"+str(trim), trim, 0.45, 0.25)
    # pernas/botas
    box((-0.14, 0, 0.22), (0.11, 0.12, 0.24), mat("pants", (0.22, 0.18, 0.28), 0.8))
    box((0.14, 0, 0.22), (0.11, 0.12, 0.24), mat("pants", (0.22, 0.18, 0.28), 0.8))
    box((-0.14, -0.05, 0.05), (0.12, 0.17, 0.06), DARK); box((0.14, -0.05, 0.05), (0.12, 0.17, 0.06), DARK)
    # tronco (cone truncado = tunica/armadura)
    cone((0, 0, 0.92), 0.34*bulky, 0.24*bulky, 0.85, robe_m, scale=(1, 0.78, 1))
    cyl((0, 0, 0.82), 0.30*bulky, 0.10, trim_m)  # cinto
    box((0, -0.27*bulky, 0.82), (0.09, 0.03, 0.07), GOLD)
    sph((0, 0, 1.28), (0.30*bulky, 0.22, 0.16), robe_m)  # ombros
    # bracos
    cyl((-0.38*bulky, -0.03, 1.02), 0.085, 0.55, robe_m, rot=(D(12), 0, D(18)))
    cyl((0.38*bulky, -0.03, 1.02), 0.085, 0.55, robe_m, rot=(D(12), 0, D(-18)))
    sph((-0.47*bulky, -0.10, 0.76), (0.085,)*3, skin); sph((0.47*bulky, -0.10, 0.76), (0.085,)*3, skin)
    # cabeca
    sph((0, 0, 1.60), (0.23, 0.22, 0.25), skin)
    eyes()
    sph((0, -0.22, 1.52), (0.035, 0.03, 0.045), skin)  # nariz
    if hair:
        sph((0, 0.05, 1.72), (0.25, 0.24, 0.20), mat("h"+str(hair), hair, 0.85))
        sph((0, 0.16, 1.45), (0.24, 0.13, 0.30), mat("h"+str(hair), hair, 0.85))
    if hood:
        hm = mat("hood"+str(hood), hood, 0.8)
        cone((0, 0.06, 1.66), 0.30, 0.05, 0.55, hm, rot=(D(-12), 0, 0))
        torus((0, -0.05, 1.60), 0.24, 0.055, hm, rot=(D(90), 0, 0))
    return robe_m, trim_m

def sword(x, y, z, rz=0, s=1.0):
    g = []
    g.append(box((x, y, z+0.42*s), (0.045*s, 0.02*s, 0.42*s), STEEL, rot=(0, 0, rz)))
    g.append(box((x-math.sin(rz)*0.88*s, y, z+0.88*s), (0.042*s, 0.02*s, 0.042*s), STEEL, rot=(0, rz+D(45), 0)))
    g.append(box((x+math.sin(rz)*0.02, y, z), (0.16*s, 0.035*s, 0.035*s), GOLD, rot=(0, 0, rz)))
    g.append(cyl((x+math.sin(rz)*0.12*s, y, z-0.12*s), 0.035*s, 0.20*s, WOOD, rot=(0, rz, 0)))
    return g
def shield(x, y, z, c1, c2):
    sph((x, y, z), (0.26, 0.07, 0.34), mat("sh"+str(c1), c1, 0.35, 0.6))
    sph((x, y-0.045, z), (0.19, 0.05, 0.26), mat("sh"+str(c2), c2, 0.35, 0.6))
    sph((x, y-0.10, z), (0.07, 0.05, 0.07), GOLD)
def staff(x, y, crystal):
    cyl((x, y, 0.85), 0.035, 1.7, WOOD)
    sph((x, y, 1.84), (0.13, 0.13, 0.17), mat("cr"+str(crystal), crystal, 0.15, 0.1, 1.6))
    torus((x, y, 1.68), 0.11, 0.025, GOLD, rot=(D(90), 0, 0))

SPRITES = {}
def sprite(name):
    col = bpy.data.collections.new(name); scene.collection.children.link(col)
    CUR[0] = col; SPRITES[name] = col
    return col

# ---------- PERSONAGENS ----------
sprite("heroi"); humanoid((0.05, 0.45, 0.55), (0.95, 0.68, 0.12), hair=(0.16, 0.1, 0.06))
box((0, 0.24, 1.0), (0.30, 0.035, 0.55), mat("cape", (0.55, 0.08, 0.18), 0.85), rot=(D(8), 0, 0))
sword(0.55, -0.16, 0.82, rz=D(-24)); shield(-0.52, -0.16, 0.95, (0.1, 0.35, 0.7), (0.95, 0.68, 0.12))
torus((0, -0.02, 1.86), 0.17, 0.035, GOLD, rot=(D(90), 0, 0))  # coroa/tiara H4

sprite("ancia"); humanoid((0.38, 0.2, 0.62), (0.8, 0.65, 1.0), hood=(0.3, 0.15, 0.5),
                             skin=mat("skin2", (0.88, 0.7, 0.58), 0.65))
staff(0.52, -0.12, (0.65, 0.4, 1.0))
sph((0, -0.16, 1.38), (0.13, 0.08, 0.16), mat("beardw", (0.9, 0.9, 0.92), 0.9))

sprite("ferreiro"); humanoid((0.55, 0.3, 0.12), (0.35, 0.2, 0.1), hair=(0.35, 0.16, 0.05), bulky=1.18)
sph((0, -0.17, 1.40), (0.17, 0.09, 0.20), mat("beard", (0.4, 0.2, 0.07), 0.9))  # barba
box((0, -0.24, 1.0), (0.24, 0.04, 0.34), mat("apron", (0.3, 0.2, 0.14), 0.85))  # avental
cyl((0.55, -0.16, 0.95), 0.04, 0.55, WOOD, rot=(0, D(20), 0))  # martelo
box((0.66, -0.16, 1.24), (0.17, 0.09, 0.09), STEEL)

sprite("curandeira"); humanoid((0.15, 0.6, 0.3), (0.95, 0.95, 0.9), hair=(0.85, 0.65, 0.25))
staff(0.52, -0.12, (0.3, 1.0, 0.45))
box((0, -0.26, 1.12), (0.05, 0.02, 0.16), WHITE); box((0, -0.26, 1.12), (0.16, 0.02, 0.05), WHITE)

sprite("guarda"); humanoid((0.25, 0.35, 0.65), (0.75, 0.8, 0.88), bulky=1.08)
sph((0, 0.02, 1.68), (0.26, 0.25, 0.24), STEEL)  # elmo
box((0, -0.20, 1.66), (0.20, 0.05, 0.06), STEEL)
cone((0, 0.05, 1.95), 0.05, 0.01, 0.22, mat("plume", (0.8, 0.12, 0.2), 0.8), rot=(D(20), 0, 0))
sph((-0.34, 0, 1.32), (0.16,)*3, STEEL); sph((0.34, 0, 1.32), (0.16,)*3, STEEL)
cyl((0.55, -0.14, 1.05), 0.03, 2.0, WOOD); cone((0.55, -0.14, 2.18), 0.06, 0.0, 0.28, STEEL)
shield(-0.52, -0.16, 0.95, (0.25, 0.35, 0.65), (0.9, 0.9, 0.92))

# ---------- INIMIGOS ----------
sprite("slime")
sph((0, 0, 0.42), (0.52, 0.48, 0.44), mat("slime", (0.2, 0.85, 0.3), 0.18))
sph((0, 0, 0.78), (0.30, 0.28, 0.22), mat("slime2", (0.35, 0.95, 0.42), 0.18))
eyes(z=0.52, dx=0.17, y=-0.44, r=0.055)
sph((-0.2, -0.38, 0.72), (0.09, 0.05, 0.06), mat("shine", (0.85, 1, 0.88), 0.1, 0, 0.5))
torus((0, -0.45, 0.34), 0.09, 0.022, DARK, rot=(D(90), 0, 0))

sprite("esqueleto")
bone = mat("bone", (0.9, 0.88, 0.8), 0.7)
sph((0, 0, 1.62), (0.25, 0.24, 0.27), bone)
sph((-0.10, -0.20, 1.66), (0.065, 0.05, 0.08), DARK); sph((0.10, -0.20, 1.66), (0.065, 0.05, 0.08), DARK)
cone((0, -0.23, 1.54), 0.035, 0.0, 0.08, DARK, rot=(D(180), 0, 0))
box((0, -0.14, 1.36), (0.15, 0.10, 0.09), bone)
for i in range(4): torus((0, 0, 1.22-i*0.15), 0.24-i*0.015, 0.028, bone, rot=(D(90), 0, 0), scale=(1, 1, 0.75))
cyl((0, 0, 0.95), 0.04, 0.7, bone)
cyl((-0.36, -0.02, 1.05), 0.04, 0.6, bone, rot=(0, 0, D(22))); cyl((0.36, -0.02, 1.05), 0.04, 0.6, bone, rot=(0, 0, D(-22)))
cyl((-0.15, 0, 0.32), 0.05, 0.65, bone); cyl((0.15, 0, 0.32), 0.05, 0.65, bone)
sword(0.52, -0.14, 0.78, rz=D(-18), s=0.85)

sprite("orc")
orc_skin = mat("orcskin", (0.3, 0.58, 0.22), 0.65)
humanoid((0.4, 0.25, 0.14), (0.25, 0.16, 0.1), hair=(0.08, 0.08, 0.08), skin=orc_skin, bulky=1.3)
cone((-0.11, -0.22, 1.42), 0.04, 0.0, 0.16, WHITE); cone((0.11, -0.22, 1.42), 0.04, 0.0, 0.16, WHITE)
cone((-0.26, 0, 1.62), 0.06, 0.0, 0.22, orc_skin, rot=(0, 0, D(100))); cone((0.26, 0, 1.62), 0.06, 0.0, 0.22, orc_skin, rot=(0, 0, D(-100)))
sph((-0.36, 0, 1.36), (0.19,)*3, STEEL); sph((0.36, 0, 1.36), (0.19,)*3, STEEL)
cyl((0.62, -0.16, 1.0), 0.045, 0.85, WOOD, rot=(0, D(14), 0))  # machado
box((0.78, -0.16, 1.42), (0.06, 0.16, 0.24), STEEL, rot=(0, 0, D(-14)))

sprite("aranha")
sp = mat("spider", (0.16, 0.1, 0.24), 0.45)
sph((0, 0.22, 0.55), (0.46, 0.5, 0.4), sp); sph((0, -0.34, 0.5), (0.3, 0.3, 0.28), sp)
for sx in (-1, 1):
    for i in range(4):
        cyl((sx*0.55, -0.32+i*0.24, 0.42), 0.045, 0.85, sp, rot=(D(-30+i*20), 0, D(sx*62)))
eyes(z=0.60, dx=0.11, y=-0.60, r=0.05)
sph((-0.2, -0.58, 0.72), (0.035,)*3, mat("redeye", (1, 0.15, 0.15), 0.2, 0, 1.2))
sph((0.2, -0.58, 0.72), (0.035,)*3, mat("redeye", (1, 0.15, 0.15), 0.2, 0, 1.2))
cone((-0.09, -0.58, 0.36), 0.035, 0.0, 0.18, WHITE, rot=(D(180), 0, 0))
cone((0.09, -0.58, 0.36), 0.035, 0.0, 0.18, WHITE, rot=(D(180), 0, 0))
sph((0, 0.05, 0.92), (0.16, 0.2, 0.08), mat("spmark", (0.75, 0.12, 0.3), 0.5))

sprite("lobo")
wolf = mat("wolf", (0.45, 0.48, 0.55), 0.85); wolfd = mat("wolfd", (0.3, 0.32, 0.4), 0.85)
sph((0, 0.18, 0.62), (0.34, 0.55, 0.34), wolf)
sph((0, -0.42, 0.88), (0.27, 0.27, 0.26), wolf)
box((0, -0.68, 0.76), (0.13, 0.16, 0.11), wolfd); sph((0, -0.84, 0.82), (0.06,)*3, DARK)
eyes(z=0.98, dx=0.11, y=-0.64, r=0.04)
cone((-0.16, -0.36, 1.16), 0.09, 0.0, 0.24, wolfd); cone((0.16, -0.36, 1.16), 0.09, 0.0, 0.24, wolfd)
for lx, ly in ((-0.2, -0.28), (0.2, -0.28), (-0.2, 0.5), (0.2, 0.5)):
    cyl((lx, ly, 0.24), 0.075, 0.5, wolfd)
cone((0, 0.82, 0.78), 0.11, 0.02, 0.55, wolf, rot=(D(55), 0, 0))
sph((0, -0.3, 0.55), (0.24, 0.2, 0.24), WHITE)

sprite("escorpiao")
sc = mat("scorp", (0.85, 0.45, 0.1), 0.4); scd = mat("scorpd", (0.6, 0.28, 0.06), 0.45)
sph((0, 0.05, 0.42), (0.36, 0.52, 0.26), sc)
for i in range(4): sph((0, 0.42+i*0.13, 0.55+i*0.20), (0.15-i*0.02,)*3, scd)  # cauda
cone((0, 0.82, 1.42), 0.09, 0.0, 0.3, DARK, rot=(D(35), 0, 0))  # ferrao
for sx in (-1, 1):
    cyl((sx*0.42, -0.42, 0.45), 0.07, 0.5, scd, rot=(D(50), 0, D(sx*45)))
    sph((sx*0.62, -0.62, 0.5), (0.17, 0.2, 0.14), sc)
    cone((sx*0.72, -0.82, 0.55), 0.08, 0.0, 0.26, scd, rot=(D(95), 0, D(sx*-18)))
    for i in range(3):
        cyl((sx*0.48, -0.15+i*0.26, 0.3), 0.04, 0.7, scd, rot=(0, 0, D(sx*65)))
eyes(z=0.55, dx=0.12, y=-0.46, r=0.045)

sprite("fantasma")
gh = mat("ghost", (0.88, 0.92, 1.0), 0.35, 0, 0.35)
sph((0, 0, 1.05), (0.42, 0.38, 0.52), gh)
cone((0, 0, 0.55), 0.40, 0.30, 0.75, gh)
for i in range(5): sph((-0.32+i*0.16, 0, 0.22-(i % 2)*0.1), (0.11, 0.11, 0.14), gh)
sph((-0.14, -0.34, 1.18), (0.065, 0.04, 0.10), DARK); sph((0.14, -0.34, 1.18), (0.065, 0.04, 0.10), DARK)
sph((0, -0.36, 0.92), (0.07, 0.04, 0.10), DARK)
cyl((-0.48, -0.05, 0.95), 0.09, 0.5, gh, rot=(0, 0, D(35))); cyl((0.48, -0.05, 0.95), 0.09, 0.5, gh, rot=(0, 0, D(-35)))

sprite("dragao")
dr = mat("dragon", (0.72, 0.16, 0.12), 0.5); drd = mat("dragond", (0.45, 0.08, 0.14), 0.55)
belly = mat("belly", (0.95, 0.75, 0.45), 0.65)
sph((0, 0.1, 0.72), (0.48, 0.5, 0.55), dr); sph((0, -0.3, 0.68), (0.32, 0.2, 0.42), belly)
cyl((0, -0.28, 1.35), 0.2, 0.65, dr, rot=(D(18), 0, 0))
sph((0, -0.42, 1.72), (0.30, 0.3, 0.27), dr)
box((0, -0.72, 1.60), (0.17, 0.18, 0.13), drd)
sph((-0.08, -0.90, 1.66), (0.035,)*3, DARK); sph((0.08, -0.90, 1.66), (0.035,)*3, DARK)
for i in range(4): cone((-0.12+i*0.08, -0.82, 1.46), 0.03, 0.0, 0.12, WHITE, rot=(D(180), 0, 0))
eyes(z=1.84, dx=0.15, y=-0.66, r=0.05)
cone((-0.2, -0.25, 2.02), 0.07, 0.0, 0.34, belly, rot=(D(-25), 0, D(18)))
cone((0.2, -0.25, 2.02), 0.07, 0.0, 0.34, belly, rot=(D(-25), 0, D(-18)))
for sx in (-1, 1):  # asas
    cone((sx*0.72, 0.28, 1.35), 0.55, 0.02, 1.15, drd, rot=(0, 0, D(sx*-72)), scale=(1, 0.16, 1))
    cyl((sx*0.42, -0.18, 0.95), 0.11, 0.6, dr, rot=(D(15), 0, D(sx*28)))
    cyl((sx*0.34, 0.25, 0.3), 0.15, 0.6, dr)
    for i in range(3): cone((sx*0.34-0.1+i*0.1, -0.02, 0.06), 0.04, 0.0, 0.16, WHITE, rot=(D(95), 0, 0))
cone((0, 0.85, 0.45), 0.16, 0.02, 0.9, dr, rot=(D(78), 0, 0))
cone((0, 1.28, 0.62), 0.14, 0.0, 0.3, GOLD, rot=(D(60), 0, 0))

# ---------- ITENS ----------
sprite("item_espada"); sword(0, 0, 0.55, rz=D(-16), s=1.15)
sprite("item_escudo"); shield(0, 0, 0.95, (0.1, 0.35, 0.7), (0.95, 0.68, 0.12))
sprite("item_pocao")
sph((0, 0, 0.62), (0.42, 0.42, 0.46), mat("potion", (0.85, 0.1, 0.25), 0.12, 0, 0.55))
cyl((0, 0, 1.22), 0.14, 0.34, mat("glass", (0.75, 0.88, 1.0), 0.08, 0.2))
cyl((0, 0, 1.46), 0.16, 0.18, WOOD)
sph((-0.16, -0.34, 0.82), (0.1, 0.05, 0.16), mat("shine2", (1, 0.9, 0.92), 0.1, 0, 0.8))
sprite("item_ouro")
for i, (x, y, z) in enumerate([(0, 0, 0.14), (-0.28, 0.1, 0.14), (0.28, 0.12, 0.14), (-0.14, -0.05, 0.34), (0.16, 0.0, 0.34), (0, 0.05, 0.54)]):
    cyl((x, y, z), 0.24, 0.09, GOLD, rot=(D(6*(i % 3-1)), D(5*(i % 2)), 0))
sph((0.35, -0.25, 0.75), (0.09,)*3, mat("gem", (0.2, 0.9, 0.95), 0.1, 0.2, 0.9))
sprite("item_armadura")
cone((0, 0, 0.95), 0.42, 0.32, 0.95, STEEL, scale=(1, 0.72, 1))
sph((-0.42, 0, 1.38), (0.21,)*3, STEEL); sph((0.42, 0, 1.38), (0.21,)*3, STEEL)
box((0, -0.30, 1.05), (0.16, 0.04, 0.3), GOLD)
cyl((0, 0, 0.52), 0.40, 0.12, GOLD)
sprite("item_cajado"); staff(0, 0, (0.95, 0.45, 0.1))
sprite("item_bau")
box((0, 0, 0.45), (0.55, 0.4, 0.38), WOOD)
sph((0, 0, 0.85), (0.56, 0.41, 0.26), mat("chestlid", (0.52, 0.33, 0.17), 0.75))
box((-0.35, -0.40, 0.62), (0.07, 0.03, 0.42), STEEL); box((0.35, -0.40, 0.62), (0.07, 0.03, 0.42), STEEL)
box((0, -0.42, 0.72), (0.14, 0.04, 0.18), GOLD); sph((0, -0.47, 0.72), (0.05,)*3, DARK)
sprite("item_chave")
torus((-0.32, 0, 1.25), 0.24, 0.065, GOLD, rot=(D(90), 0, 0))
cyl((0.12, 0, 1.0), 0.06, 0.95, GOLD, rot=(0, D(55), 0))
box((0.42, 0, 0.68), (0.16, 0.05, 0.07), GOLD, rot=(0, 0, D(-35)))
box((0.30, 0, 0.52), (0.13, 0.05, 0.07), GOLD, rot=(0, 0, D(-35)))

# ---------- RENDER ----------
for name, col in SPRITES.items():
    for n2, c2 in SPRITES.items():
        c2.hide_render = (n2 != name)
    scene.render.filepath = os.path.join(OUT, name + ".png")
    bpy.ops.render.render(write_still=True)
    print("SPRITE", name)
print("TOTAL", len(SPRITES))
