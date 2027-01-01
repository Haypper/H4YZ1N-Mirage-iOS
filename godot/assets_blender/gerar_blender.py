# H4 Miragem - TODOS os sprites/modelos no Blender (headless, Cycles CPU).
# © H4YZ1N · @xzfelipezs. Modelos low-poly originais, renderizados com fundo
# transparente pros mesmos arquivos que o main.gd ja carrega (assets_pixel),
# + decor/props/casa/fonte/interior novos. Uso:
#   blender -b --factory-startup -noaudio --python gerar_blender.py [-- --so nome]
# Eevee exige libEGL (ausente nesta maquina): Cycles e o caminho.
import bpy, math, os, sys, random, json
from mathutils import Vector

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))  # godot/
OUT = os.path.join(ROOT, "assets_pixel")
SO = None
if "--so" in sys.argv:
    SO = sys.argv[sys.argv.index("--so") + 1]

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.engine = 'CYCLES'
scene.cycles.samples = 20
scene.cycles.device = 'CPU'
scene.cycles.use_denoising = True
scene.render.film_transparent = True
scene.render.image_settings.file_format = 'PNG'
scene.view_settings.view_transform = 'Standard'
scene.view_settings.look = 'Medium High Contrast'

cam_data = bpy.data.cameras.new("cam"); cam_data.type = 'ORTHO'
cam = bpy.data.objects.new("cam", cam_data); scene.collection.objects.link(cam)
scene.camera = cam
sun_data = bpy.data.lights.new("sun", 'SUN'); sun_data.energy = 3.4; sun_data.angle = 0.7
sun = bpy.data.objects.new("sun", sun_data); scene.collection.objects.link(sun)
sun.rotation_euler = (math.radians(48), math.radians(12), math.radians(-28))
fill_data = bpy.data.lights.new("fill", 'SUN'); fill_data.energy = 0.9
fill = bpy.data.objects.new("fill", fill_data); scene.collection.objects.link(fill)
fill.rotation_euler = (math.radians(70), 0, math.radians(140))
world = bpy.data.worlds.new("w"); scene.world = world; world.use_nodes = True
world.node_tree.nodes["Background"].inputs[0].default_value = (0.55, 0.62, 0.78, 1)
world.node_tree.nodes["Background"].inputs[1].default_value = 0.75

MATS = {}
def mat(rgb, rough=0.6, metal=0.0, emit=0.0, alpha=1.0):
    key = (tuple(round(c, 3) for c in rgb), rough, metal, emit, alpha)
    if key in MATS: return MATS[key]
    m = bpy.data.materials.new("m%d" % len(MATS)); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    lin = tuple(c ** 2.2 for c in rgb)  # entrada em sRGB, Principled quer linear
    b.inputs["Base Color"].default_value = (*lin, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    b.inputs["Alpha"].default_value = alpha
    if emit:
        b.inputs["Emission Color"].default_value = (*lin, 1)
        b.inputs["Emission Strength"].default_value = emit
    if alpha < 1.0:
        m.surface_render_method = 'DITHERED'
    MATS[key] = m; return m

CUR = [None]   # empty raiz do modelo atual (gira/balanca junto)
def _add(o, material):
    if material: o.data.materials.append(material)
    if CUR[0] is not None and o is not CUR[0]:
        o.parent = CUR[0]
    return o
def box(loc, scale, material, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(location=loc, rotation=rot)
    o = bpy.context.object; o.scale = scale
    return _add(o, material)
def sph(loc, scale, material, rot=(0, 0, 0)):
    if isinstance(scale, (int, float)): scale = (scale, scale, scale)
    bpy.ops.mesh.primitive_uv_sphere_add(radius=1, segments=20, ring_count=14,
                                         location=loc, rotation=rot)
    o = bpy.context.object; o.scale = scale
    for p in o.data.polygons: p.use_smooth = True
    return _add(o, material)
def ico(loc, scale, material, rot=(0, 0, 0), subdiv=1):
    if isinstance(scale, (int, float)): scale = (scale, scale, scale)
    bpy.ops.mesh.primitive_ico_sphere_add(radius=1, subdivisions=subdiv,
                                          location=loc, rotation=rot)
    o = bpy.context.object; o.scale = scale
    return _add(o, material)
def cyl(loc, r, depth, material, rot=(0, 0, 0), r2=None, verts=18):
    bpy.ops.mesh.primitive_cone_add(radius1=r, radius2=r if r2 is None else r2,
        depth=depth, vertices=verts, location=loc, rotation=rot)
    o = bpy.context.object
    for p in o.data.polygons: p.use_smooth = True
    return _add(o, material)
def cone(loc, r, depth, material, rot=(0, 0, 0), verts=18):
    return cyl(loc, r, depth, material, rot, r2=0.001, verts=verts)
def torus(loc, major, minor, material, rot=(0, 0, 0), scale=(1, 1, 1)):
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor,
        major_segments=24, minor_segments=10, location=loc, rotation=rot)
    o = bpy.context.object; o.scale = scale
    for p in o.data.polygons: p.use_smooth = True
    return _add(o, material)

D = math.radians
PELE = (0.96, 0.76, 0.60); PELE2 = (0.82, 0.58, 0.42)
PRETO = (0.08, 0.07, 0.09); BRANCO = (0.96, 0.95, 0.92)
OURO = (0.98, 0.78, 0.25); ACO = (0.78, 0.82, 0.88); ACO_ESC = (0.42, 0.46, 0.54)
MADEIRA = (0.48, 0.32, 0.18); MADEIRA_CL = (0.66, 0.47, 0.28)
PEDRA = (0.58, 0.57, 0.54); PEDRA_ESC = (0.42, 0.41, 0.40)

def olhos(z=1.50, y=-0.245, dx=0.10, r=0.032, cor=PRETO, emit=0.0):
    for s in (-1, 1):
        sph((s * dx, y, z), r, mat(cor, emit=emit))

def arma(tipo, lado=1, z=0.78, fase=0.0):
    x = lado * 0.46
    if tipo == "espada":
        box((x, -0.05, z + 0.34), (0.035, 0.012, 0.34), mat(ACO, 0.25, 0.9),
            rot=(D(-18 + fase * 30), 0, D(lado * -8)))
        box((x, -0.02, z + 0.02), (0.11, 0.03, 0.03), mat(OURO, 0.35, 0.7))
        cyl((x, 0, z - 0.08), 0.028, 0.16, mat(MADEIRA))
    elif tipo == "adaga":
        box((x, -0.06, z + 0.16), (0.03, 0.01, 0.17), mat(ACO, 0.25, 0.9),
            rot=(D(-30), 0, 0))
        cyl((x, 0, z - 0.02), 0.025, 0.12, mat(MADEIRA))
    elif tipo == "machado":
        cyl((x, 0, z + 0.18), 0.03, 0.62, mat(MADEIRA))
        box((x + lado * 0.10, 0, z + 0.42), (0.13, 0.025, 0.16), mat(ACO_ESC, 0.35, 0.8))
    elif tipo == "martelo":
        cyl((x, 0, z + 0.16), 0.032, 0.58, mat(MADEIRA))
        box((x, 0, z + 0.46), (0.20, 0.11, 0.13), mat(ACO_ESC, 0.4, 0.7))
    elif tipo == "cajado":
        cyl((x, 0, z + 0.28), 0.028, 1.05, mat(MADEIRA), rot=(D(6), 0, D(lado * 4)))
        sph((x - lado * 0.04, -0.05, z + 0.86), 0.085, mat((0.45, 0.75, 1.0), 0.2, emit=0.9))
        torus((x - lado * 0.04, -0.05, z + 0.86), 0.11, 0.018, mat(OURO, 0.35, 0.7),
              rot=(D(90), 0, 0))
    elif tipo == "arco":
        torus((x, -0.10, z + 0.18), 0.34, 0.025, mat(MADEIRA), rot=(0, D(90), 0),
              scale=(1, 1, 1))
    elif tipo == "escudo":
        cyl((x, -0.10, z + 0.05), 0.30, 0.06, mat((0.25, 0.40, 0.85), 0.4, 0.3),
            rot=(D(90), 0, 0))
        cyl((x, -0.14, z + 0.05), 0.10, 0.05, mat(OURO, 0.35, 0.7), rot=(D(90), 0, 0))

def pessoa(roupa, calca, cabelo, pele=PELE, chapeu=None, capa=None, arma_tipo=None,
           escudo=False, barba=None, vestido=False, fase=0.0, ataque=False,
           orelhas=0.0, chifres=None, asas=None, rabo=None, olhos_cor=PRETO,
           olhos_emit=0.0, gordo=1.0, capuz=None, coroa=False, presas=False,
           cinto=MADEIRA, detalhe=None):
    """Humanoide low-poly de frente (-Y), altura ~1.75. fase = passo -1..1."""
    swing = fase * 0.55
    for s in (-1, 1):  # pernas + botas
        rot_x = swing if s < 0 else -swing
        cyl((s * 0.14 * gordo, math.sin(rot_x) * 0.18, 0.30), 0.095 * gordo, 0.56,
            mat(calca), rot=(rot_x, 0, 0))
        box((s * 0.14 * gordo, math.sin(rot_x) * 0.34 - 0.05, 0.055),
            (0.10, 0.16, 0.055), mat((0.30, 0.20, 0.12)))
    if vestido:
        cyl((0, 0, 0.52), 0.42 * gordo, 0.85, mat(roupa), r2=0.24 * gordo)
    # tronco
    cyl((0, 0, 0.92), 0.30 * gordo, 0.62, mat(roupa), r2=0.36 * gordo)
    sph((0, 0, 1.18), (0.37 * gordo, 0.28, 0.20), mat(roupa))  # ombros
    torus((0, 0, 0.68), 0.30 * gordo, 0.045, mat(cinto), scale=(1, 0.85, 1))
    box((0, -0.30 * gordo, 0.68), (0.07, 0.03, 0.06), mat(OURO, 0.35, 0.7))
    if detalhe:  # faixa/peitoral
        box((0, -0.27 * gordo, 1.00), (0.20 * gordo, 0.06, 0.26), mat(detalhe, 0.4, 0.4))
    if capa:
        box((0, 0.30, 0.95), (0.36 * gordo, 0.05, 0.55), mat(capa), rot=(D(10), 0, 0))
        box((0, 0.38, 0.45), (0.40 * gordo, 0.05, 0.30), mat(capa), rot=(D(18), 0, 0))
    for s in (-1, 1):  # bracos
        if ataque and s > 0:
            rot = (D(-150), 0, D(-25)); pos = (s * 0.44 * gordo, -0.10, 1.22)
        else:
            a_swing = -swing if s < 0 else swing
            rot = (a_swing, 0, D(s * 14)); pos = (s * 0.42 * gordo,
                   math.sin(a_swing) * 0.22, 0.92)
        cyl(pos, 0.085 * gordo, 0.52, mat(roupa), rot=rot)
        sph((pos[0] + s * 0.07, pos[1] - 0.02, pos[2] - (0.30 if not (ataque and s > 0)
             else -0.28)), 0.085, mat(pele))
    # cabeca
    sph((0, 0, 1.50), (0.27, 0.25, 0.28), mat(pele))
    olhos(1.53, -0.235, 0.10, 0.034, olhos_cor, olhos_emit)
    sph((0, -0.255, 1.45), 0.035, mat(pele))  # nariz
    box((0, -0.245, 1.36), (0.07, 0.02, 0.018), mat((0.55, 0.30, 0.28)))  # boca
    if presas:
        for s in (-1, 1):
            cone((s * 0.07, -0.25, 1.33), 0.022, 0.09, mat(BRANCO), rot=(D(180), 0, 0))
    if orelhas:
        for s in (-1, 1):
            cone((s * 0.34, 0, 1.56), 0.07, orelhas, mat(pele), rot=(0, D(s * 105), 0))
    if chifres:
        for s in (-1, 1):
            cone((s * 0.20, 0.02, 1.78), 0.07, 0.34, mat(chifres),
                 rot=(D(-15), D(s * 35), 0))
    if barba:
        cone((0, -0.16, 1.18), 0.20, 0.52, mat(barba), rot=(D(180), 0, 0))
        sph((0, -0.20, 1.38), (0.16, 0.10, 0.09), mat(barba))
    # cabelo / chapeu / capuz
    if capuz:
        sph((0, 0.07, 1.56), (0.32, 0.30, 0.34), mat(capuz))
        sph((0, -0.10, 1.50), (0.24, 0.20, 0.26), mat(pele))
        olhos(1.53, -0.285, 0.10, 0.034, olhos_cor, olhos_emit)
    elif chapeu == "mago":
        cyl((0, 0, 1.72), 0.34, 0.05, mat(roupa))
        cone((0.03, 0, 2.02), 0.24, 0.62, mat(roupa), rot=(0, D(10), 0))
        torus((0, 0, 1.76), 0.25, 0.035, mat(OURO, 0.4, 0.5))
    elif chapeu == "elmo":
        sph((0, 0.02, 1.58), (0.30, 0.28, 0.28), mat(ACO, 0.3, 0.85))
        box((0, -0.26, 1.52), (0.05, 0.03, 0.20), mat(ACO_ESC, 0.3, 0.85))
        box((0, 0.02, 1.90), (0.035, 0.30, 0.12), mat((0.85, 0.22, 0.20)))  # pluma
    elif chapeu == "coque":
        sph((0, 0.06, 1.62), (0.28, 0.26, 0.24), mat(cabelo))
        sph((0, 0.16, 1.82), 0.13, mat(cabelo))
    elif chapeu == "bandana":
        sph((0, 0.04, 1.64), (0.29, 0.27, 0.20), mat(cabelo))
        box((0.24, 0.16, 1.52), (0.05, 0.05, 0.16), mat(cabelo), rot=(0, 0, D(20)))
    elif cabelo:
        sph((0, 0.07, 1.63), (0.285, 0.26, 0.24), mat(cabelo))
        box((0, 0.20, 1.42), (0.26, 0.08, 0.30), mat(cabelo))  # cabelo atras
    if coroa:
        cyl((0, 0, 1.82), 0.20, 0.14, mat(OURO, 0.3, 0.8), r2=0.23)
        for i in range(6):
            a = i * math.tau / 6
            cone((math.cos(a) * 0.20, math.sin(a) * 0.20, 1.96), 0.045, 0.16,
                 mat(OURO, 0.3, 0.8))
    if asas:
        for s in (-1, 1):
            flap = fase * 0.35
            sph((s * 0.55, 0.30, 1.25), (0.55, 0.07, 0.30), mat(asas, alpha=0.92),
                rot=(0, D(s * -18), D(s * (28 + flap * 40))))
            sph((s * 0.78, 0.38, 0.95), (0.42, 0.06, 0.24), mat(asas, alpha=0.92),
                rot=(0, D(s * -18), D(s * (48 + flap * 40))))
    if rabo:
        cyl((0, 0.45, 0.55), 0.06, 0.70, mat(rabo), rot=(D(55 + fase * 20), 0, 0))
        cone((0, 0.72, 0.38), 0.10, 0.22, mat(rabo), rot=(D(120), 0, 0))
    if arma_tipo: arma(arma_tipo, 1, 0.72 if not ataque else 1.30, fase)
    if escudo: arma("escudo", -1, 0.78)

# ---------- monstros ----------
def quadrupede(cor, cor2, fase=0.0, chifres=False, juba=None, manchas=None,
               focinho=0.30, orelha=0.16, rabo_longo=False, presas=False,
               baixo=0.0, olhos_cor=PRETO, olhos_emit=0.0, casco=False):
    z = 0.62 - baixo
    sph((0, 0.05, z), (0.34, 0.52, 0.30), mat(cor))               # corpo
    sph((0, -0.08, z - 0.10), (0.28, 0.40, 0.22), mat(cor2))      # barriga
    if juba:
        sph((0, -0.38, z + 0.18), (0.36, 0.24, 0.36), mat(juba))
    sph((0, -0.52, z + 0.16), (0.27, 0.26, 0.25), mat(cor))       # cabeca
    sph((0, -0.52 - focinho * 0.55, z + 0.05), (0.16, focinho * 0.62, 0.14),
        mat(cor2))                                                 # focinho
    sph((0, -0.55 - focinho, z + 0.10), 0.055, mat(PRETO))        # nariz
    olhos(z + 0.26, -0.72, 0.13, 0.038, olhos_cor, olhos_emit)
    for s in (-1, 1):
        cone((s * 0.17, -0.46, z + 0.44), 0.085, orelha * 1.6, mat(cor),
             rot=(0, D(s * 18), 0))
        if chifres:
            cone((s * 0.24, -0.42, z + 0.42), 0.06, 0.34, mat((0.92, 0.88, 0.78)),
                 rot=(D(-20), D(s * 40), 0))
        if presas:
            cone((s * 0.10, -0.55 - focinho * 0.7, z - 0.06), 0.028, 0.13,
                 mat(BRANCO), rot=(D(180), 0, 0))
    for sx in (-1, 1):
        for sy, frente in ((-0.34, True), (0.36, False)):
            sw = fase * 0.5 * (1 if (sx < 0) == frente else -1)
            cyl((sx * 0.22, sy + math.sin(sw) * 0.14, 0.24 - baixo * 0.5),
                0.085, 0.48 - baixo, mat(cor), rot=(sw, 0, 0))
            sph((sx * 0.22, sy + math.sin(sw) * 0.26 - 0.04, 0.06), (0.09, 0.12, 0.06),
                mat(cor2 if not casco else PRETO))
    cyl((0, 0.62, z + 0.12), 0.055, 0.62 if rabo_longo else 0.42, mat(cor),
        rot=(D(50 + fase * 18), 0, D(fase * 24)))
    sph((0, 0.86, z + 0.36), 0.09, mat(cor2))
    if manchas:
        rng = random.Random(7)
        for i in range(9):
            sph((rng.uniform(-0.28, 0.28), rng.uniform(-0.35, 0.45),
                 z + rng.uniform(0.12, 0.28)), rng.uniform(0.05, 0.10), mat(manchas))

def aranha(cor, cor2, fase=0.0, olhos_emit=0.0):
    sph((0, 0.18, 0.48), (0.42, 0.48, 0.36), mat(cor))
    sph((0, -0.34, 0.46), (0.28, 0.26, 0.25), mat(cor2))
    for i, dx in enumerate((-0.16, -0.06, 0.06, 0.16)):
        sph((dx, -0.56, 0.56 - abs(dx) * 0.3), 0.045,
            mat((1, 0.2, 0.15), emit=olhos_emit))
    for s in (-1, 1):
        cone((s * 0.12, -0.58, 0.34), 0.035, 0.16, mat(BRANCO), rot=(D(160), 0, 0))
        for i in range(4):
            y = -0.30 + i * 0.24
            lift = math.sin(fase * 3 + i * 1.6 + (0 if s < 0 else 3.1)) * 0.10
            cyl((s * 0.55, y, 0.55 + lift), 0.045, 0.75, mat(cor),
                rot=(D((i - 1.5) * 16), D(s * 62), 0))
            cyl((s * 0.88, y + (i - 1.5) * 0.10, 0.28 + lift), 0.035, 0.62, mat(cor2),
                rot=(D((i - 1.5) * 10), D(s * -28), 0))
    sph((0, 0.30, 0.78), (0.20, 0.26, 0.12), mat(cor2))  # marca nas costas

def escorpiao(fase=0.0):
    cor, cor2 = (0.72, 0.48, 0.22), (0.52, 0.33, 0.14)
    sph((0, 0.05, 0.42), (0.34, 0.52, 0.24), mat(cor))
    for i in range(4):
        torus((0, -0.28 + i * 0.22, 0.44), 0.30 - i * 0.02, 0.035, mat(cor2),
              rot=(D(90), 0, 0), scale=(1, 1, 0.75))
    olhos(0.58, -0.50, 0.12, 0.04, (1, 0.2, 0.15), 0.6)
    for s in (-1, 1):  # garras
        cyl((s * 0.42, -0.48, 0.42), 0.07, 0.45, mat(cor), rot=(D(55), 0, D(s * 35)))
        sph((s * 0.58, -0.72, 0.42), (0.17, 0.22, 0.14), mat(cor2))
        cone((s * 0.50, -0.95, 0.42), 0.07, 0.26, mat(cor2), rot=(D(-95), 0, D(s * 18)))
        cone((s * 0.68, -0.93, 0.42), 0.06, 0.22, mat(cor2), rot=(D(-95), 0, D(s * -18)))
        for i in range(3):
            cyl((s * 0.48, -0.18 + i * 0.26, 0.30), 0.04, 0.62, mat(cor2),
                rot=(0, D(s * 58), 0))
    for i in range(5):  # rabo curvado + ferrao
        a = i / 4
        sph((0, 0.55 + math.sin(a * 2.2) * 0.34, 0.55 + a * 0.85), 0.13 - i * 0.012,
            mat(cor))
    cone((0, 0.52, 1.52), 0.07, 0.30, mat((0.25, 0.15, 0.08)), rot=(D(155), 0, 0))

def cobra(cor, cor2, fase=0.0):
    for i in range(7):
        a = i / 6
        sph((math.sin(a * 4.2 + fase) * 0.30, 0.45 - a * 0.75, 0.16 + a * a * 0.75),
            0.20 - a * 0.045, mat(cor if i % 2 else cor2))
    sph((math.sin(4.2 + fase) * 0.30, -0.38, 1.02), (0.20, 0.26, 0.16), mat(cor))
    olhos(1.10, -0.60, 0.10, 0.04, (1, 0.85, 0.2), 0.5)
    box((math.sin(4.2 + fase) * 0.30, -0.72, 0.96), (0.018, 0.14, 0.012),
        mat((0.9, 0.2, 0.3), emit=0.3))
    for s in (-1, 1):
        cone((math.sin(4.2 + fase) * 0.30 + s * 0.08, -0.58, 0.90), 0.025, 0.12,
             mat(BRANCO), rot=(D(180), 0, 0))

def morcego(fase=0.0):
    cor = (0.30, 0.24, 0.42)
    sph((0, 0, 0.95), (0.26, 0.24, 0.34), mat(cor))
    sph((0, -0.05, 1.32), (0.24, 0.22, 0.22), mat(cor))
    olhos(1.38, -0.24, 0.10, 0.045, (1, 0.25, 0.2), 0.8)
    for s in (-1, 1):
        cone((s * 0.15, 0, 1.60), 0.09, 0.30, mat(cor), rot=(0, D(s * 15), 0))
        cone((s * 0.07, -0.24, 1.20), 0.028, 0.13, mat(BRANCO), rot=(D(180), 0, 0))
        flap = fase * 0.5
        sph((s * 0.62, 0.08, 1.18 + flap * 0.22), (0.58, 0.05, 0.30),
            mat((0.42, 0.32, 0.58), alpha=0.95), rot=(0, 0, D(s * (18 + flap * 45))))
        sph((s * 0.95, 0.14, 0.92 + flap * 0.34), (0.42, 0.045, 0.24),
            mat((0.36, 0.27, 0.50), alpha=0.95), rot=(0, 0, D(s * (42 + flap * 45))))
        cyl((s * 0.12, 0, 0.58), 0.04, 0.22, mat(cor))

def dragao(cor, cor2, fase=0.0, chifre=OURO, emit=0.0):
    sph((0, 0.08, 0.78), (0.40, 0.52, 0.42), mat(cor))
    sph((0, -0.16, 0.66), (0.30, 0.34, 0.34), mat(cor2))  # barriga
    cyl((0, -0.42, 1.12), 0.20, 0.55, mat(cor), rot=(D(38), 0, 0))  # pescoco
    sph((0, -0.62, 1.42), (0.30, 0.32, 0.27), mat(cor))
    box((0, -0.92, 1.32), (0.19, 0.24, 0.13), mat(cor))    # focinho
    box((0, -0.90, 1.18), (0.16, 0.20, 0.06), mat(cor2))   # mandibula
    for s in (-1, 1):
        sph((s * 0.09, -1.08, 1.40), 0.035, mat(PRETO))
        cone((s * 0.12, -0.98, 1.22), 0.03, 0.14, mat(BRANCO), rot=(D(180), 0, 0))
        cone((s * 0.20, -0.42, 1.72), 0.07, 0.42, mat(chifre), rot=(D(-38), D(s * 28), 0))
        cone((s * 0.30, -0.48, 1.46), 0.09, 0.26, mat(cor2), rot=(0, D(s * 80), 0))
    olhos(1.52, -0.88, 0.16, 0.05, (1, 0.75, 0.15), 1.0)
    for i in range(5):  # espinhos nas costas
        cone((0, -0.30 + i * 0.24, 1.22 - i * 0.05), 0.09, 0.30, mat(cor2),
             rot=(D(24), 0, 0))
    for s in (-1, 1):  # asas
        flap = fase * 0.45
        membrana = tuple(c * 0.72 for c in cor)
        sph((s * 0.62, 0.24, 1.40 + flap * 0.22), (0.54, 0.05, 0.30),
            mat(membrana, alpha=0.96, emit=emit), rot=(0, D(s * -14), D(s * (24 + flap * 42))))
        sph((s * 0.92, 0.44, 1.10 + flap * 0.34), (0.40, 0.045, 0.24),
            mat(membrana, alpha=0.96, emit=emit), rot=(0, D(s * -14), D(s * (46 + flap * 42))))
        cyl((s * 0.34, -0.30, 0.34), 0.11, 0.62, mat(cor), rot=(fase * 0.3, 0, D(s * 8)))
        cyl((s * 0.36, 0.38, 0.32), 0.13, 0.58, mat(cor), rot=(-fase * 0.3, 0, D(s * 8)))
        for dx in (-0.07, 0.07):
            cone((s * 0.34 + dx, -0.46, 0.06), 0.032, 0.14, mat(BRANCO),
                 rot=(D(-100), 0, 0))
    cyl((0, 0.78, 0.62), 0.11, 0.85, mat(cor), rot=(D(62 + fase * 14), 0, D(fase * 20)),
        r2=0.03)
    cone((0, 1.10, 0.42), 0.16, 0.30, mat(cor2), rot=(D(115), 0, 0))

def elemental(cor, cor2, fase=0.0, emit=0.5):
    bob = fase * 0.08
    ico((0, 0, 1.02 + bob), (0.42, 0.38, 0.48), mat(cor, 0.35, emit=emit * 0.5),
        rot=(D(12), D(20), 0))
    ico((0, -0.05, 1.62 + bob), (0.28, 0.26, 0.30), mat(cor, 0.35, emit=emit * 0.5),
        rot=(D(-8), D(35), 0))
    olhos(1.66 + bob, -0.28, 0.11, 0.05, BRANCO, 1.6)
    for s in (-1, 1):
        ico((s * 0.62, -0.05, 0.95 + bob + fase * s * 0.10), (0.20, 0.18, 0.34),
            mat(cor2, 0.35, emit=emit * 0.4), rot=(0, 0, D(s * 30)))
        ico((s * 0.26, 0.05, 0.34 + bob), (0.18, 0.17, 0.30),
            mat(cor2, 0.35, emit=emit * 0.4), rot=(D(10), 0, D(s * -12)))
        cone((s * 0.18, 0.05, 2.02 + bob), 0.09, 0.38, mat(cor2, emit=emit),
             rot=(0, D(s * 22), 0))
    cone((0, 0.10, 2.10 + bob), 0.11, 0.48, mat(cor2, emit=emit), rot=(D(-10), 0, 0))
    for i in range(5):  # fragmentos orbitando
        a = i * math.tau / 5 + fase * 1.4
        ico((math.cos(a) * 0.72, math.sin(a) * 0.55, 1.15 + math.sin(a * 2) * 0.30),
            0.09, mat(cor2, emit=emit))

def fantasma(fase=0.0):
    cor = (0.82, 0.90, 1.0)
    bob = fase * 0.09
    sph((0, 0, 1.05 + bob), (0.40, 0.36, 0.52), mat(cor, 0.3, emit=0.35, alpha=0.88))
    for i in range(5):
        x = -0.32 + i * 0.16
        cone((x, 0, 0.42 + bob + (0.08 if i % 2 else 0)), 0.11, 0.42,
             mat(cor, 0.3, emit=0.3, alpha=0.85), rot=(D(180), 0, 0))
    olhos(1.22 + bob, -0.33, 0.14, 0.06, (0.10, 0.16, 0.35))
    sph((0, -0.35, 1.02 + bob), (0.07, 0.04, 0.10), mat((0.10, 0.16, 0.35)))
    for s in (-1, 1):
        sph((s * 0.50, -0.08, 1.02 + bob + fase * s * 0.08), (0.22, 0.10, 0.12),
            mat(cor, 0.3, emit=0.3, alpha=0.85), rot=(0, 0, D(s * 35)))

def sapo(fase=0.0):
    cor, cor2 = (0.30, 0.62, 0.30), (0.78, 0.88, 0.55)
    sph((0, 0.05, 0.42), (0.48, 0.44, 0.34), mat(cor))
    sph((0, -0.18, 0.30), (0.36, 0.30, 0.24), mat(cor2))
    for s in (-1, 1):
        sph((s * 0.22, -0.28, 0.78), 0.13, mat(cor))
        sph((s * 0.22, -0.38, 0.82), 0.075, mat(BRANCO))
        sph((s * 0.22, -0.45, 0.82), 0.04, mat(PRETO))
        sph((s * 0.52, 0.28, 0.30), (0.20, 0.34, 0.22), mat(cor), rot=(0, 0, D(s * 20)))
        cyl((s * 0.34, -0.34, 0.18), 0.07, 0.34, mat(cor), rot=(fase * 0.3, 0, D(s * 12)))
        for dx in (-0.08, 0, 0.08):
            sph((s * 0.34 + dx, -0.52, 0.05), 0.045, mat(cor2))
    torus((0, -0.44, 0.48), 0.20, 0.025, mat((0.16, 0.36, 0.16)),
          rot=(D(75), 0, 0), scale=(1, 1, 0.55))
    rng = random.Random(3)
    for i in range(8):
        sph((rng.uniform(-0.36, 0.36), rng.uniform(-0.2, 0.4), rng.uniform(0.55, 0.72)),
            rng.uniform(0.04, 0.08), mat((0.16, 0.42, 0.18)))

def monstro(mid, fase=0.0):
    """36 monstros do sistemas1024 + dragao generico. fase 0 ou 1 (frame B)."""
    f = 1.0 if fase else 0.0
    if CUR[0]:
        CUR[0].location.z = 0.05 * f
        esc = {"lobo": 1.5, "lobo_branco": 1.5, "rato": 1.55, "crocodilo": 1.5,
               "lagarto_fogo": 1.5, "cobra": 1.45, "sapo_venenoso": 1.3,
               "aranha": 1.18, "aranha_caverna": 1.18, "escorpiao": 1.2}.get(mid, 1.0)
        CUR[0].scale = (esc, esc, esc)
    if mid == "lobo": quadrupede((0.45, 0.42, 0.46), (0.72, 0.70, 0.68), f, juba=(0.34, 0.32, 0.36))
    elif mid == "lobo_branco": quadrupede((0.92, 0.93, 0.96), (0.78, 0.82, 0.90), f, juba=(0.80, 0.84, 0.92), olhos_cor=(0.3, 0.6, 1), olhos_emit=0.6)
    elif mid == "rato": quadrupede((0.55, 0.48, 0.44), (0.85, 0.72, 0.68), f, focinho=0.42, orelha=0.24, rabo_longo=True)
    elif mid == "crocodilo": quadrupede((0.28, 0.48, 0.30), (0.72, 0.78, 0.52), f, focinho=0.62, orelha=0.05, baixo=0.30, presas=True, manchas=(0.18, 0.36, 0.20))
    elif mid == "aranha": aranha((0.22, 0.18, 0.28), (0.45, 0.20, 0.55), f, 0.7)
    elif mid == "aranha_caverna": aranha((0.16, 0.30, 0.38), (0.25, 0.65, 0.75), f, 1.0)
    elif mid == "escorpiao": escorpiao(f)
    elif mid == "cobra": cobra((0.25, 0.58, 0.28), (0.85, 0.78, 0.35), f)
    elif mid == "morcego": morcego(f)
    elif mid == "sapo_venenoso": sapo(f)
    elif mid in ("dragao", "dragao_jovem"): dragao((0.30, 0.62, 0.38), (0.85, 0.80, 0.50), f)
    elif mid == "dragao_lava": dragao((0.55, 0.18, 0.12), (1.0, 0.48, 0.12), f, chifre=(0.2, 0.12, 0.1), emit=0.5)
    elif mid == "dragao_anciao": dragao((0.42, 0.30, 0.62), (0.78, 0.68, 0.95), f, emit=0.25)
    elif mid == "guardiao_miragem": dragao((0.18, 0.35, 0.75), (0.55, 0.85, 1.0), f, emit=0.6)
    elif mid == "elemental_lava": elemental((0.45, 0.22, 0.16), (1.0, 0.45, 0.10), f, 0.9)
    elif mid == "elemental_gelo": elemental((0.62, 0.85, 1.0), (0.85, 0.95, 1.0), f, 0.35)
    elif mid == "elemental_maior": elemental((0.45, 0.30, 0.85), (0.85, 0.55, 1.0), f, 0.8)
    elif mid == "golem_cristal": elemental((0.45, 0.48, 0.55), (0.45, 0.90, 1.0), f, 0.55)
    elif mid == "fantasma": fantasma(f)
    elif mid == "lagarto_fogo":
        quadrupede((0.80, 0.35, 0.16), (1.0, 0.72, 0.30), f, focinho=0.40, baixo=0.22,
                   manchas=(1.0, 0.55, 0.15))
        for i in range(5):
            cone((0, -0.35 + i * 0.22, 0.78), 0.08, 0.26, mat((1, 0.5, 0.12), emit=0.7),
                 rot=(D(20), 0, 0))
    elif mid == "bandido":
        pessoa((0.38, 0.30, 0.24), (0.25, 0.22, 0.20), None, capuz=(0.30, 0.24, 0.20),
               arma_tipo="adaga", fase=f * 0.6, detalhe=(0.55, 0.42, 0.26))
    elif mid == "bandido_gelo":
        pessoa((0.75, 0.85, 0.95), (0.45, 0.55, 0.70), None, capuz=(0.85, 0.92, 1.0),
               arma_tipo="adaga", fase=f * 0.6, detalhe=(0.55, 0.75, 0.95))
    elif mid == "bruxa":
        pessoa((0.32, 0.18, 0.48), (0.25, 0.14, 0.38), (0.15, 0.12, 0.18),
               chapeu="mago", vestido=True, arma_tipo="cajado", fase=f * 0.4,
               olhos_cor=(0.6, 1, 0.4), olhos_emit=0.7)
    elif mid == "mumia":
        pessoa((0.85, 0.78, 0.62), (0.78, 0.70, 0.54), None, pele=(0.80, 0.72, 0.56),
               fase=f * 0.5, olhos_cor=(1, 0.85, 0.3), olhos_emit=0.8)
        for i, z in enumerate((0.55, 0.80, 1.05, 1.30, 1.58)):
            torus((0, 0, z), 0.33 - (0.06 if z > 1.4 else 0), 0.045,
                  mat((0.70, 0.62, 0.46)), rot=(D(8 if i % 2 else -8), 0, 0),
                  scale=(1, 0.85, 1))
    elif mid == "esqueleto":
        pessoa(BRANCO, (0.88, 0.86, 0.80), None, pele=(0.94, 0.92, 0.86),
               arma_tipo="espada", escudo=True, fase=f * 0.6,
               olhos_cor=(0.05, 0.05, 0.08))
        for i, z in enumerate((0.82, 0.97, 1.12)):
            torus((0, 0, z), 0.30, 0.035, mat((0.80, 0.78, 0.72)), scale=(1, 0.8, 1))
        sph((0, -0.20, 1.44), (0.09, 0.06, 0.07), mat((0.30, 0.28, 0.26)))  # buraco nariz
    elif mid == "goblin_mineiro":
        pessoa((0.55, 0.42, 0.26), (0.38, 0.30, 0.22), (0.20, 0.16, 0.12),
               pele=(0.45, 0.72, 0.35), orelhas=0.42, arma_tipo="martelo",
               fase=f * 0.7, olhos_cor=(1, 0.8, 0.2), olhos_emit=0.5, gordo=0.9)
    elif mid in ("orc_guerreiro", "orc_xama"):
        xama = mid == "orc_xama"
        pessoa((0.45, 0.30, 0.55) if xama else (0.42, 0.32, 0.24),
               (0.30, 0.24, 0.20), (0.12, 0.10, 0.10), pele=(0.38, 0.62, 0.32),
               arma_tipo="cajado" if xama else "machado", escudo=not xama,
               fase=f * 0.5, presas=True, gordo=1.25,
               olhos_cor=(1, 0.3, 0.2), olhos_emit=0.6,
               detalhe=(0.65, 0.50, 0.30))
    elif mid == "troll":
        pessoa((0.40, 0.48, 0.38), (0.34, 0.30, 0.26), (0.16, 0.20, 0.14),
               pele=(0.52, 0.64, 0.48), arma_tipo="martelo", fase=f * 0.5,
               presas=True, gordo=1.45, orelhas=0.30)
    elif mid == "yeti":
        pessoa((0.92, 0.94, 0.98), (0.85, 0.88, 0.94), (0.95, 0.96, 1.0),
               pele=(0.62, 0.72, 0.88), fase=f * 0.5, gordo=1.5, presas=True,
               olhos_cor=(0.3, 0.7, 1), olhos_emit=0.8, cinto=(0.85, 0.88, 0.94))
    elif mid == "minotauro":
        pessoa((0.48, 0.34, 0.24), (0.36, 0.26, 0.20), None, pele=(0.55, 0.38, 0.26),
               arma_tipo="machado", fase=f * 0.5, gordo=1.35,
               chifres=(0.92, 0.88, 0.78), olhos_cor=(1, 0.35, 0.2), olhos_emit=0.6)
        sph((0, -0.30, 1.40), (0.17, 0.14, 0.14), mat((0.68, 0.50, 0.38)))  # focinho
        torus((0, -0.40, 1.34), 0.09, 0.022, mat(OURO, 0.3, 0.8), rot=(D(90), 0, 0))
    elif mid == "cavaleiro_morto_vivo":
        pessoa((0.30, 0.32, 0.40), (0.24, 0.26, 0.34), None, pele=(0.72, 0.78, 0.82),
               chapeu="elmo", capa=(0.16, 0.14, 0.28), arma_tipo="espada", escudo=True,
               fase=f * 0.5, olhos_cor=(0.45, 0.9, 1), olhos_emit=1.2,
               detalhe=(0.45, 0.50, 0.62))
    elif mid == "zumbi":
        pessoa((0.42, 0.52, 0.38), (0.32, 0.36, 0.42), (0.20, 0.24, 0.18),
               pele=(0.58, 0.72, 0.50), fase=f * 0.6, olhos_cor=(0.9, 0.9, 0.6),
               olhos_emit=0.4)
    elif mid == "vampiro":
        pessoa((0.16, 0.14, 0.24), (0.12, 0.11, 0.18), (0.08, 0.07, 0.10),
               pele=(0.92, 0.86, 0.82), capa=(0.55, 0.10, 0.16), fase=f * 0.4,
               presas=True, olhos_cor=(1, 0.15, 0.15), olhos_emit=0.9,
               detalhe=(0.85, 0.82, 0.78))
    elif mid == "lich_menor":
        pessoa((0.24, 0.20, 0.42), (0.18, 0.16, 0.34), None, pele=(0.88, 0.90, 0.92),
               vestido=True, capa=(0.14, 0.12, 0.30), arma_tipo="cajado", coroa=True,
               fase=f * 0.35, olhos_cor=(0.45, 0.95, 1), olhos_emit=1.4)
    elif mid == "demonio_fogo":
        pessoa((0.62, 0.20, 0.14), (0.40, 0.14, 0.12), None, pele=(0.78, 0.30, 0.20),
               chifres=(0.25, 0.16, 0.12), asas=(0.45, 0.14, 0.12),
               rabo=(0.62, 0.20, 0.14), arma_tipo="machado", fase=f,
               olhos_cor=(1, 0.75, 0.15), olhos_emit=1.2, gordo=1.2)
    else:
        pessoa((0.5, 0.5, 0.55), (0.35, 0.35, 0.4), (0.2, 0.2, 0.2), fase=f * 0.5)

# ---------- icones ----------
def icone(nome):
    if nome == "espada":
        box((0, 0, 0.28), (0.075, 0.028, 0.50), mat(ACO, 0.22, 0.9))
        box((0, -0.02, 0.28), (0.022, 0.012, 0.48), mat((0.55, 0.62, 0.72), 0.3, 0.9))
        cone((0, 0, 0.88), 0.075, 0.24, mat(ACO, 0.22, 0.9))
        box((0, 0, -0.26), (0.24, 0.055, 0.05), mat(OURO, 0.3, 0.8))
        cyl((0, 0, -0.46), 0.055, 0.32, mat(MADEIRA))
        sph((0, 0, -0.68), 0.085, mat(OURO, 0.3, 0.8))
    elif nome == "escudo":
        cyl((0, 0, 0.05), 0.52, 0.10, mat((0.25, 0.42, 0.88), 0.35, 0.4), rot=(D(90), 0, 0))
        torus((0, -0.06, 0.05), 0.46, 0.045, mat(OURO, 0.3, 0.8), rot=(0, 0, 0))
        box((0, -0.08, 0.05), (0.09, 0.03, 0.42), mat(OURO, 0.3, 0.8))
        box((0, -0.08, 0.05), (0.42, 0.03, 0.09), mat(OURO, 0.3, 0.8))
        sph((0, -0.12, 0.05), 0.11, mat((0.9, 0.25, 0.3), 0.25, emit=0.3))
    elif nome == "cajado":
        cyl((-0.08, 0, -0.05), 0.045, 1.35, mat(MADEIRA), rot=(0, 0, D(14)))
        sph((0.10, 0, 0.62), 0.17, mat((0.45, 0.75, 1.0), 0.18, emit=1.0))
        torus((0.10, 0, 0.62), 0.24, 0.032, mat(OURO, 0.3, 0.8), rot=(D(70), D(20), 0))
    elif nome == "chave":
        torus((-0.32, 0, 0.32), 0.24, 0.06, mat(OURO, 0.28, 0.85))
        cyl((0.12, 0, -0.12), 0.055, 0.85, mat(OURO, 0.28, 0.85), rot=(0, D(45), 0))
        box((0.42, 0, -0.30), (0.05, 0.05, 0.17), mat(OURO, 0.28, 0.85))
        box((0.30, 0, -0.48), (0.05, 0.05, 0.14), mat(OURO, 0.28, 0.85))
    elif nome == "mochila":
        box((0, 0, -0.02), (0.44, 0.26, 0.52), mat((0.55, 0.38, 0.22)))
        box((0, -0.10, 0.34), (0.46, 0.22, 0.20), mat((0.68, 0.48, 0.28)))
        box((0, -0.28, -0.18), (0.28, 0.06, 0.24), mat((0.62, 0.44, 0.26)))
        for s in (-1, 1):
            box((s * 0.24, -0.27, 0.05), (0.06, 0.03, 0.42), mat(MADEIRA))
            box((s * 0.24, -0.30, 0.02), (0.09, 0.03, 0.09), mat(OURO, 0.3, 0.8))
        torus((0, 0, 0.58), 0.16, 0.035, mat(MADEIRA))
    elif nome == "ouro":
        for i, (x, z) in enumerate(((-0.28, -0.30), (0.05, -0.38), (0.34, -0.26),
                                    (-0.12, -0.08), (0.20, -0.02), (0.02, 0.24))):
            cyl((x, 0, z), 0.24, 0.07, mat(OURO, 0.25, 0.85), rot=(D(90), 0, 0))
            torus((x, -0.045, z), 0.16, 0.025, mat((0.85, 0.62, 0.15), 0.3, 0.8))
    elif nome in ("pocao_vida", "pocao_mana"):
        cor = (0.92, 0.18, 0.22) if nome == "pocao_vida" else (0.20, 0.45, 1.0)
        sph((0, 0, -0.22), (0.42, 0.36, 0.42), mat(cor, 0.15, emit=0.45))
        cyl((0, 0, 0.28), 0.13, 0.38, mat((0.80, 0.90, 0.95), 0.15, alpha=0.75))
        cyl((0, 0, 0.55), 0.15, 0.14, mat((0.72, 0.55, 0.34)))  # rolha
        sph((-0.16, -0.30, -0.05), 0.09, mat(BRANCO, emit=0.5))
        sph((0.14, -0.32, -0.38), 0.06, mat(BRANCO, emit=0.4))
    elif nome == "vida":
        cor = (0.92, 0.20, 0.28)
        sph((-0.22, 0, 0.24), 0.30, mat(cor, 0.35, emit=0.25))
        sph((0.22, 0, 0.24), 0.30, mat(cor, 0.35, emit=0.25))
        cone((0, 0, -0.22), 0.44, 0.72, mat(cor, 0.35, emit=0.25), rot=(D(180), 0, 0))
        sph((-0.24, -0.24, 0.38), 0.09, mat(BRANCO, emit=0.5))
    elif nome == "mana":
        cone((0, 0, 0.28), 0.34, 0.85, mat((0.30, 0.62, 1.0), 0.18, emit=0.7), verts=6)
        cone((0, 0, -0.32), 0.34, 0.55, mat((0.20, 0.45, 0.92), 0.18, emit=0.5),
             rot=(D(180), 0, 0), verts=6)
        cone((-0.38, 0, -0.05), 0.16, 0.55, mat((0.55, 0.82, 1.0), 0.18, emit=0.6),
             rot=(0, D(18), 0), verts=6)
        cone((0.38, 0, -0.12), 0.13, 0.45, mat((0.55, 0.82, 1.0), 0.18, emit=0.6),
             rot=(0, D(-18), 0), verts=6)

# ---------- tiles (camera de cima, placa 2x2) ----------
def tile(nome):
    rng = random.Random(hash(nome) & 0xffff)
    base = {
        "agua": (0.13, 0.42, 0.88), "grama": (0.30, 0.62, 0.28),
        "areia": (0.92, 0.80, 0.52), "neve": (0.93, 0.95, 0.99),
        "pantano": (0.32, 0.45, 0.30), "lava": (0.55, 0.16, 0.08),
        "cristal": (0.35, 0.42, 0.62), "pedra_cidade": (0.62, 0.60, 0.56),
        "madeira": (0.58, 0.42, 0.26), "caverna": (0.36, 0.34, 0.38),
        "parede_pedra": (0.50, 0.48, 0.46), "terra_estrada": (0.62, 0.48, 0.32),
        "telhado": (0.72, 0.28, 0.18), "parede_casa": (0.92, 0.85, 0.70),
        "montanha": (0.48, 0.47, 0.50), "arvore": (0.30, 0.62, 0.28),
        "escada": (0.55, 0.53, 0.50), "rocha": (0.50, 0.49, 0.48),
        "muralha": (0.56, 0.54, 0.51), "ponte": (0.60, 0.44, 0.28),
        "gelo": (0.72, 0.88, 0.98),
    }
    chave = nome[:-2] if nome.endswith(("_a", "_b")) else nome
    if chave.startswith("escada"): chave = "escada"
    cor = base.get(chave, (0.5, 0.5, 0.5))
    var = 0.06 if nome.endswith("_b") else 0.0
    cor = tuple(min(1, c + var) for c in cor)
    box((0, 0, -0.06), (1.0, 1.0, 0.06), mat(cor, 0.85))
    esc = tuple(c * 0.78 for c in cor); cla = tuple(min(1, c * 1.18) for c in cor)
    def scatter(n, fn):
        for i in range(n):
            fn(rng.uniform(-0.88, 0.88), rng.uniform(-0.88, 0.88))
    if chave == "grama" or chave == "arvore":
        scatter(60, lambda x, y: cone((x, y, 0.09), 0.055, 0.22,
                mat(cla if rng.random() < 0.5 else esc), rot=(D(rng.uniform(-14, 14)), 0, 0)))
        scatter(7, lambda x, y: sph((x, y, 0.05), (0.07, 0.07, 0.035),
                mat(rng.choice([(1, 0.6, 0.7), (1, 0.88, 0.35), BRANCO]))))
        if chave == "arvore":
            cyl((0, 0, 0.30), 0.13, 0.62, mat(MADEIRA))
            sph((0, 0, 0.95), (0.78, 0.78, 0.62), mat((0.18, 0.50, 0.22)))
            sph((-0.42, -0.25, 0.78), (0.48, 0.48, 0.42), mat((0.24, 0.60, 0.26)))
            sph((0.44, 0.22, 0.82), (0.50, 0.50, 0.44), mat((0.15, 0.44, 0.20)))
            sph((0.05, -0.42, 1.08), (0.44, 0.44, 0.38), mat((0.30, 0.66, 0.28)))
            scatter(8, lambda x, y: sph((x * 0.8, y * 0.8, 1.02), 0.055,
                    mat((0.92, 0.30, 0.25))))
    elif chave == "agua":
        for i in range(6):
            y = -0.8 + i * 0.32
            for j in range(3):
                torus((-0.62 + j * 0.62 + (0.18 if i % 2 else 0), y, 0.015),
                      0.17, 0.022, mat((0.65, 0.86, 1.0), 0.3, emit=0.25),
                      scale=(1, 0.55, 0.4))
        scatter(10, lambda x, y: sph((x, y, 0.02), (0.09, 0.05, 0.02), mat(cla)))
    elif chave == "lava":
        scatter(14, lambda x, y: sph((x, y, 0.02), (rng.uniform(0.12, 0.3),
                rng.uniform(0.08, 0.2), 0.035),
                mat(rng.choice([(1, 0.45, 0.10), (1, 0.68, 0.16), (0.92, 0.28, 0.08)]),
                    emit=0.85)))
        scatter(8, lambda x, y: ico((x, y, 0.05), rng.uniform(0.08, 0.18), mat(esc)))
    elif chave in ("pedra_cidade", "parede_pedra", "muralha", "caverna", "rocha",
                   "montanha", "escada"):
        for ix in range(4):
            for iy in range(4):
                c = cla if (ix + iy) % 2 else cor
                if chave in ("caverna", "rocha", "montanha"):
                    c = esc if rng.random() < 0.5 else cor
                box((-0.75 + ix * 0.5, -0.75 + iy * 0.5, 0.015), (0.235, 0.235, 0.03),
                    mat(c, 0.9), rot=(0, 0, D(rng.uniform(-2, 2))))
        if chave == "montanha":
            cone((0, 0.1, 0.62), 0.85, 1.25, mat((0.52, 0.51, 0.55), 0.9), verts=7)
            cone((0, 0.1, 1.12), 0.34, 0.42, mat(BRANCO, 0.8), verts=7)
            cone((-0.62, 0.55, 0.34), 0.45, 0.68, mat(esc, 0.9), verts=7)
            cone((0.66, 0.5, 0.30), 0.40, 0.60, mat(esc, 0.9), verts=7)
        if chave == "escada":
            for i in range(5):
                box((0, -0.72 + i * 0.36, 0.06 + i * 0.09), (0.85, 0.17, 0.06 + i * 0.045),
                    mat(cla if i % 2 else cor, 0.9))
            cone((0, 0.62, 0.62), 0.20, 0.34, mat((1, 0.85, 0.3), emit=0.4),
                 rot=(D(90), 0, 0))
        if chave == "muralha":
            for i in range(4):
                box((-0.75 + i * 0.5, -0.82, 0.22), (0.20, 0.16, 0.22), mat(cla, 0.9))
        scatter(12, lambda x, y: ico((x, y, 0.04), rng.uniform(0.04, 0.10), mat(esc)))
    elif chave in ("madeira", "ponte"):
        for i in range(5):
            box((0, -0.8 + i * 0.4, 0.02), (1.0, 0.185, 0.035),
                mat(cla if i % 2 else cor, 0.85))
            for sx in (-0.85, 0.85):
                sph((sx, -0.8 + i * 0.4, 0.06), 0.035, mat(PEDRA_ESC, 0.4, 0.6))
        if chave == "ponte":
            for s in (-1, 1):
                box((s * 0.92, 0, 0.16), (0.06, 1.0, 0.05), mat(MADEIRA))
                for i in range(3):
                    box((s * 0.92, -0.8 + i * 0.8, 0.10), (0.07, 0.07, 0.16), mat(MADEIRA))
    elif chave == "telhado":
        for i in range(6):
            cyl((0, -0.83 + i * 0.33, 0.03), 0.13, 2.0, mat(cla if i % 2 else cor, 0.8),
                rot=(0, D(90), 0), verts=12)
        for i in range(5):
            box((-0.8 + i * 0.4, 0, 0.10), (0.025, 1.0, 0.05), mat(esc, 0.85))
    elif chave == "parede_casa":
        box((0, 0, 0.03), (1.0, 1.0, 0.05), mat(cor, 0.9))
        for x in (-0.95, 0, 0.95):
            box((x, 0, 0.09), (0.07, 1.0, 0.05), mat(MADEIRA))
        box((0, -0.95, 0.09), (1.0, 0.07, 0.05), mat(MADEIRA))
        box((0, 0.95, 0.09), (1.0, 0.07, 0.05), mat(MADEIRA))
        box((-0.48, 0.48, 0.09), (0.07, 0.55, 0.05), mat(MADEIRA), rot=(0, 0, D(38)))
        box((0.48, 0.48, 0.09), (0.07, 0.55, 0.05), mat(MADEIRA), rot=(0, 0, D(-38)))
        box((0, -0.45, 0.08), (0.34, 0.40, 0.04), mat((0.55, 0.78, 0.95), 0.25, emit=0.35))
        box((0, -0.45, 0.11), (0.035, 0.40, 0.03), mat(MADEIRA))
        box((0, -0.45, 0.11), (0.34, 0.035, 0.03), mat(MADEIRA))
    elif chave == "cristal":
        scatter(16, lambda x, y: cone((x, y, rng.uniform(0.10, 0.30)),
                rng.uniform(0.06, 0.14), rng.uniform(0.25, 0.65),
                mat(rng.choice([(0.45, 0.85, 1.0), (0.65, 0.55, 1.0), (0.5, 1.0, 0.9)]),
                    0.2, emit=0.55), rot=(D(rng.uniform(-16, 16)), D(rng.uniform(-16, 16)), 0),
                verts=6))
    elif chave == "pantano":
        scatter(12, lambda x, y: sph((x, y, 0.02), (rng.uniform(0.14, 0.3),
                rng.uniform(0.10, 0.22), 0.03), mat((0.20, 0.42, 0.38), 0.35)))
        scatter(26, lambda x, y: cone((x, y, 0.10), 0.03, 0.24, mat(esc),
                rot=(D(rng.uniform(-12, 12)), 0, 0)))
        scatter(5, lambda x, y: sph((x, y, 0.05), (0.11, 0.11, 0.03),
                mat((0.28, 0.60, 0.32))))
    elif chave in ("areia", "neve", "gelo", "terra_estrada"):
        scatter(16, lambda x, y: sph((x, y, 0.015), (rng.uniform(0.14, 0.34),
                rng.uniform(0.08, 0.18), 0.03), mat(cla if rng.random() < 0.6 else esc, 0.9)))
        if chave == "terra_estrada":
            scatter(20, lambda x, y: ico((x, y, 0.04), rng.uniform(0.04, 0.09), mat(esc)))
            for s in (-1, 1):
                box((s * 0.55, 0, 0.012), (0.16, 1.0, 0.015), mat(esc, 0.95))
        if chave == "gelo":
            for i in range(5):
                box((rng.uniform(-0.6, 0.6), rng.uniform(-0.6, 0.6), 0.03),
                    (rng.uniform(0.3, 0.7), 0.025, 0.015), mat(BRANCO, 0.3),
                    rot=(0, 0, D(rng.uniform(0, 180))))

# ---------- decor / props / casa / interior ----------
def decor(nome):
    if nome == "flor":
        cyl((0, 0, 0.22), 0.035, 0.45, mat((0.22, 0.55, 0.25)))
        sph((0.14, 0, 0.22), (0.16, 0.05, 0.07), mat((0.28, 0.62, 0.28)), rot=(0, 0, D(25)))
        for i in range(6):
            a = i * math.tau / 6
            sph((math.cos(a) * 0.20, math.sin(a) * 0.20, 0.52), (0.15, 0.15, 0.07),
                mat(BRANCO))
        sph((0, 0, 0.56), 0.13, mat((1, 0.82, 0.25), emit=0.2))
    elif nome == "tufo":
        rng = random.Random(5)
        for i in range(14):
            cone((rng.uniform(-0.32, 0.32), rng.uniform(-0.25, 0.25), 0.26),
                 0.045, rng.uniform(0.4, 0.62),
                 mat(rng.choice([(0.24, 0.58, 0.26), (0.34, 0.68, 0.30), (0.18, 0.46, 0.22)])),
                 rot=(D(rng.uniform(-18, 18)), D(rng.uniform(-18, 18)), 0))
    elif nome == "pedra":
        ico((0, 0, 0.26), (0.46, 0.40, 0.32), mat(PEDRA, 0.9), rot=(D(10), D(24), 0))
        ico((0.34, -0.18, 0.16), (0.26, 0.24, 0.20), mat(PEDRA_ESC, 0.9), rot=(0, D(40), 0))
        ico((-0.36, 0.14, 0.13), (0.20, 0.18, 0.15), mat((0.68, 0.67, 0.64), 0.9))
    elif nome in ("arbusto", "arbusto_fruta"):
        sph((0, 0, 0.42), (0.52, 0.46, 0.42), mat((0.18, 0.48, 0.22)))
        sph((-0.36, -0.14, 0.32), (0.34, 0.30, 0.30), mat((0.24, 0.58, 0.26)))
        sph((0.38, 0.10, 0.34), (0.36, 0.32, 0.32), mat((0.15, 0.42, 0.20)))
        sph((0.02, -0.30, 0.62), (0.34, 0.30, 0.28), mat((0.30, 0.64, 0.28)))
        if nome == "arbusto_fruta":
            rng = random.Random(9)
            for i in range(12):
                sph((rng.uniform(-0.5, 0.5), rng.uniform(-0.45, 0.1),
                     rng.uniform(0.25, 0.75)), 0.065, mat((0.94, 0.30, 0.26), emit=0.15))
    elif nome == "cogumelo":
        cyl((0, 0, 0.24), 0.14, 0.48, mat((0.94, 0.90, 0.80)), r2=0.10)
        sph((0, 0, 0.52), (0.44, 0.40, 0.26), mat((0.85, 0.26, 0.20)))
        for x, y, z in ((-0.2, -0.28, 0.62), (0.16, -0.30, 0.58), (0.02, -0.36, 0.72)):
            sph((x, y, z), 0.07, mat(BRANCO))
        cyl((0.42, 0.12, 0.14), 0.08, 0.28, mat((0.94, 0.90, 0.80)))
        sph((0.42, 0.12, 0.32), (0.24, 0.22, 0.15), mat((0.90, 0.45, 0.22)))
    elif nome == "cristal_decor":
        for x, h, r in ((0, 0.95, 0.20), (-0.34, 0.62, 0.14), (0.36, 0.52, 0.12)):
            cone((x, 0, h / 2), r, h, mat((0.50, 0.88, 1.0), 0.18, emit=0.6),
                 rot=(0, D(x * 40), 0), verts=6)
        ico((0, 0.1, 0.10), (0.5, 0.4, 0.16), mat(PEDRA_ESC, 0.9))
    elif nome == "caixa":
        box((0, 0, 0.34), (0.46, 0.40, 0.34), mat(MADEIRA_CL))
        for z in (0.06, 0.34, 0.62):
            box((0, -0.41, z), (0.47, 0.02, 0.07), mat(MADEIRA))
        box((0, -0.41, 0.34), (0.08, 0.02, 0.34), mat(MADEIRA))
    elif nome == "tronco":
        cyl((0, 0, 0.26), 0.26, 1.25, mat(MADEIRA), rot=(0, D(90), 0))
        for s in (-1, 1):
            cyl((s * 0.64, 0, 0.26), 0.24, 0.04, mat((0.80, 0.64, 0.42)), rot=(0, D(90), 0))
            torus((s * 0.67, 0, 0.26), 0.13, 0.025, mat(MADEIRA_CL), rot=(0, D(90), 0))
        sph((-0.2, -0.1, 0.52), (0.22, 0.16, 0.10), mat((0.30, 0.60, 0.28)))
    elif nome == "barril":
        cyl((0, 0, 0.42), 0.36, 0.84, mat((0.56, 0.39, 0.22)), r2=0.36)
        sph((0, 0, 0.42), (0.40, 0.40, 0.40), mat((0.60, 0.42, 0.24)))
        for z in (0.14, 0.42, 0.70):
            torus((0, 0, z), 0.385, 0.032, mat(ACO_ESC, 0.4, 0.7))
        cyl((0, 0, 0.86), 0.33, 0.05, mat(MADEIRA_CL))
    elif nome == "arvore":
        cyl((0, 0, 0.55), 0.17, 1.1, mat(MADEIRA), r2=0.12)
        for s in (-1, 1):
            cyl((s * 0.30, 0, 1.05), 0.07, 0.62, mat(MADEIRA), rot=(0, D(s * 48), 0))
        sph((0, 0, 1.62), (0.92, 0.85, 0.78), mat((0.18, 0.52, 0.24)))
        sph((-0.58, -0.22, 1.32), (0.56, 0.52, 0.48), mat((0.25, 0.62, 0.28)))
        sph((0.60, 0.16, 1.38), (0.58, 0.54, 0.50), mat((0.15, 0.45, 0.21)))
        sph((0.06, -0.48, 1.78), (0.54, 0.48, 0.46), mat((0.32, 0.68, 0.30)))
        rng = random.Random(11)
        for i in range(10):
            sph((rng.uniform(-0.85, 0.85), rng.uniform(-0.8, -0.2),
                 rng.uniform(1.15, 2.05)), 0.07, mat((0.94, 0.32, 0.26), emit=0.12))
    elif nome == "pinheiro":
        cyl((0, 0, 0.35), 0.14, 0.7, mat(MADEIRA))
        for i, (z, r) in enumerate(((0.95, 0.85), (1.45, 0.64), (1.92, 0.42))):
            cone((0, 0, z), r, 0.95, mat((0.14, 0.42, 0.26) if i % 2 else (0.18, 0.50, 0.30)),
                 verts=14)
        cone((0, 0, 2.28), 0.20, 0.36, mat(BRANCO), verts=12)
    elif nome == "poste":
        cyl((0, 0, 0.95), 0.07, 1.9, mat((0.24, 0.22, 0.26), 0.5, 0.5))
        cyl((0, 0, 0.08), 0.20, 0.16, mat(PEDRA_ESC))
        box((0, 0, 2.02), (0.20, 0.20, 0.26), mat((0.24, 0.22, 0.26), 0.5, 0.5))
        sph((0, 0, 2.02), 0.15, mat((1, 0.82, 0.42), emit=1.6))
        cone((0, 0, 2.32), 0.30, 0.24, mat((0.24, 0.22, 0.26), 0.5, 0.5), verts=4)
    elif nome == "banco":
        for i in range(3):
            box((0, -0.22 + i * 0.22, 0.46), (0.85, 0.09, 0.045), mat(MADEIRA_CL))
            box((0, 0.30, 0.72 + i * 0.20), (0.85, 0.045, 0.09), mat(MADEIRA_CL),
                rot=(D(-12), 0, 0))
        for s in (-1, 1):
            box((s * 0.72, 0, 0.22), (0.07, 0.34, 0.22), mat((0.24, 0.24, 0.28), 0.5, 0.5))
            box((s * 0.72, 0.34, 0.62), (0.07, 0.06, 0.48), mat((0.24, 0.24, 0.28), 0.5, 0.5))
    elif nome == "estandarte":
        cyl((0, 0, 1.05), 0.045, 2.1, mat(MADEIRA))
        sph((0, 0, 2.16), 0.09, mat(OURO, 0.3, 0.8))
        box((0, 0, 1.98), (0.52, 0.04, 0.045), mat(MADEIRA))
        box((0, -0.03, 1.48), (0.44, 0.03, 0.52), mat((0.16, 0.30, 0.78)))
        cone((0, -0.03, 0.86), 0.44, 0.34, mat((0.16, 0.30, 0.78)), rot=(D(180), 0, D(45)),
             verts=4)
        box((0, -0.07, 1.48), (0.09, 0.02, 0.42), mat(OURO, 0.35, 0.6, emit=0.2))
        box((0, -0.07, 1.58), (0.30, 0.02, 0.09), mat(OURO, 0.35, 0.6, emit=0.2))
    elif nome == "fonte":
        cyl((0, 0, 0.22), 1.55, 0.44, mat(PEDRA, 0.85), verts=24)
        torus((0, 0, 0.46), 1.45, 0.14, mat((0.68, 0.66, 0.62), 0.85))
        cyl((0, 0, 0.40), 1.34, 0.10, mat((0.16, 0.48, 0.95), 0.18, emit=0.35), verts=24)
        cyl((0, 0, 0.78), 0.34, 0.72, mat(PEDRA, 0.85), verts=16)
        cyl((0, 0, 1.22), 0.62, 0.16, mat((0.68, 0.66, 0.62), 0.85), verts=20)
        cyl((0, 0, 1.32), 0.50, 0.08, mat((0.30, 0.62, 1.0), 0.18, emit=0.4), verts=20)
        sph((0, 0, 1.72), (0.26, 0.24, 0.34), mat((0.72, 0.70, 0.66), 0.7))  # estatua
        sph((0, 0, 2.14), 0.17, mat((0.72, 0.70, 0.66), 0.7))
        for s in (-1, 1):
            sph((s * 0.42, 0.10, 1.86), (0.42, 0.07, 0.20), mat((0.66, 0.64, 0.60), 0.7),
                rot=(0, 0, D(s * 32)))
            cyl((s * 0.34, -0.12, 1.58), 0.07, 0.44, mat((0.72, 0.70, 0.66), 0.7),
                rot=(D(24), 0, D(s * 30)))
        sph((0, -0.30, 1.52), 0.10, mat((0.45, 0.85, 1.0), emit=0.9))
    elif nome == "barraca":
        box((0, 0, 0.42), (1.05, 0.55, 0.42), mat(MADEIRA_CL))
        box((0, -0.58, 0.62), (1.08, 0.05, 0.24), mat(MADEIRA))
        rng = random.Random(4)
        for i in range(9):
            sph((-0.85 + i * 0.21, rng.uniform(-0.45, -0.1), 0.92), 0.11,
                mat(rng.choice([(0.95, 0.55, 0.20), (0.88, 0.26, 0.26),
                                (0.48, 0.82, 0.36), (0.98, 0.86, 0.35)])))
        for sx in (-1, 1):
            for sy in (-1, 1):
                cyl((sx * 1.02, sy * 0.52, 0.95), 0.055, 1.9, mat(MADEIRA))
        for i in range(6):  # toldo listrado (tint no jogo muda a cor)
            box((-0.92 + i * 0.37, 0, 1.98), (0.185, 0.78, 0.05),
                mat((0.94, 0.94, 0.94) if i % 2 == 0 else (0.72, 0.72, 0.74)), rot=(D(14), 0, 0))
    elif nome == "poco":
        cyl((0, 0, 0.34), 0.62, 0.68, mat(PEDRA, 0.9), verts=18)
        cyl((0, 0, 0.66), 0.48, 0.08, mat((0.10, 0.30, 0.62), 0.2), verts=18)
        torus((0, 0, 0.70), 0.56, 0.08, mat((0.68, 0.66, 0.62), 0.9))
        for s in (-1, 1):
            box((s * 0.66, 0, 0.95), (0.08, 0.08, 0.95), mat(MADEIRA))
        cyl((0, 0, 1.78), 0.06, 1.45, mat(MADEIRA), rot=(0, D(90), 0))
        box((0, 0, 2.02), (0.85, 0.62, 0.07), mat((0.72, 0.30, 0.22)), rot=(D(16), 0, 0))
        box((0, 0.30, 2.02), (0.85, 0.62, 0.07), mat((0.66, 0.26, 0.20)), rot=(D(-16), 0, 0))
        cyl((0, 0, 1.30), 0.018, 0.85, mat((0.75, 0.68, 0.52)))
        cyl((0, 0, 0.86), 0.16, 0.24, mat(MADEIRA_CL), r2=0.12)
    elif nome == "placa":
        box((0, 0, 0.55), (0.07, 0.07, 0.55), mat(MADEIRA))
        box((0, -0.04, 1.28), (0.72, 0.05, 0.34), mat(MADEIRA_CL))
        box((0, -0.08, 1.28), (0.62, 0.02, 0.25), mat((0.80, 0.64, 0.42)))
        cone((0, 0, 1.74), 0.55, 0.26, mat((0.72, 0.30, 0.22)), rot=(0, 0, D(45)), verts=4)
    elif nome == "cerca":
        for x in (-0.8, 0, 0.8):
            box((x, 0, 0.42), (0.09, 0.09, 0.42), mat(MADEIRA))
            cone((x, 0, 0.92), 0.11, 0.18, mat(MADEIRA_CL), verts=4)
        for z in (0.30, 0.62):
            box((0, 0, z), (1.0, 0.05, 0.08), mat(MADEIRA_CL))
    elif nome == "canteiro":
        box((0, 0, 0.16), (0.95, 0.60, 0.16), mat((0.40, 0.28, 0.17)))
        box((0, 0, 0.34), (0.88, 0.53, 0.05), mat((0.30, 0.20, 0.13)))
        rng = random.Random(6)
        for i in range(14):
            x, y = rng.uniform(-0.8, 0.8), rng.uniform(-0.42, 0.42)
            sph((x, y, 0.48), (0.14, 0.13, 0.12), mat((0.24, 0.58, 0.27)))
            sph((x, y - 0.06, 0.60), 0.075,
                mat(rng.choice([(1, 0.55, 0.65), (1, 0.86, 0.32), (0.80, 0.58, 1.0),
                                (0.95, 0.35, 0.30)]), emit=0.15))

def casa():
    # casa inteira 7x5 tiles: parede enxaimel, telhado de duas aguas, porta sul
    box((0, 0.25, 0.85), (3.3, 2.05, 0.85), mat((0.93, 0.86, 0.71), 0.9))
    box((0, 0.25, 0.14), (3.38, 2.12, 0.14), mat(PEDRA, 0.9))  # base pedra
    for x in (-3.28, -1.65, 0, 1.65, 3.28):
        box((x, -1.83, 0.92), (0.11, 0.06, 0.80), mat(MADEIRA))
    box((0, -1.83, 1.62), (3.32, 0.06, 0.11), mat(MADEIRA))
    box((0, -1.83, 0.30), (3.32, 0.06, 0.11), mat(MADEIRA))
    for s in (-1, 1):  # telhado
        box((0, 0.25 + s * 1.22, 2.42), (3.62, 1.62, 0.14),
            mat((0.74, 0.29, 0.19), 0.8), rot=(D(s * 38), 0, 0))
        for i in range(9):  # fileiras de telha
            box((-3.2 + i * 0.8, 0.25 + s * 1.22, 2.50), (0.035, 1.55, 0.05),
                mat((0.62, 0.23, 0.15), 0.85), rot=(D(s * 38), 0, 0))
    cyl((0, 0.25, 3.28), 0.16, 7.3, mat((0.62, 0.23, 0.15), 0.85), rot=(0, D(90), 0))
    box((2.35, 0.75, 3.05), (0.34, 0.34, 0.62), mat((0.62, 0.48, 0.42), 0.9))  # chamine
    box((2.35, 0.75, 3.70), (0.42, 0.42, 0.09), mat(PEDRA_ESC, 0.9))
    # porta sul + degrau + macaneta
    box((0, -1.86, 0.78), (0.52, 0.07, 0.78), mat((0.42, 0.27, 0.15)))
    box((0, -1.92, 0.78), (0.40, 0.04, 0.64), mat((0.52, 0.34, 0.19)))
    sph((0.34, -1.98, 0.80), 0.06, mat(OURO, 0.3, 0.8))
    box((0, -2.10, 0.07), (0.72, 0.30, 0.07), mat(PEDRA, 0.9))
    torus((0, -1.98, 1.72), 0.30, 0.05, mat((0.25, 0.55, 0.28)))  # guirlanda
    for x in (-2.45, -1.25, 1.25, 2.45):  # janelas acesas + floreira
        box((x, -1.87, 1.02), (0.34, 0.05, 0.38), mat((1, 0.80, 0.42), 0.3, emit=0.45))
        box((x, -1.91, 1.02), (0.045, 0.03, 0.46), mat(MADEIRA))
        box((x, -1.91, 1.02), (0.42, 0.03, 0.045), mat(MADEIRA))
        box((x, -1.98, 0.50), (0.48, 0.14, 0.10), mat(MADEIRA_CL))
        for dx in (-0.3, 0, 0.3):
            sph((x + dx, -2.02, 0.64), 0.09, mat((0.30, 0.62, 0.30)))
            sph((x + dx, -2.08, 0.72), 0.055,
                mat((0.95, 0.40, 0.45) if dx else (1, 0.85, 0.35), emit=0.15))

def interior(nome):
    if nome == "cama":
        box((0, 0, 0.30), (0.55, 0.85, 0.30), mat(MADEIRA))
        box((0, 0.80, 0.48), (0.55, 0.08, 0.42), mat(MADEIRA))
        box((0, -0.05, 0.52), (0.48, 0.72, 0.14), mat((0.28, 0.48, 0.88)))
        box((0, 0.52, 0.60), (0.40, 0.24, 0.12), mat(BRANCO))
        box((0, -0.35, 0.60), (0.48, 0.30, 0.08), mat((0.85, 0.55, 0.25)))
    elif nome == "bau":
        box((0, 0, 0.34), (0.62, 0.42, 0.34), mat((0.52, 0.35, 0.19)))
        cyl((0, 0, 0.68), 0.42, 1.24, mat((0.62, 0.42, 0.23)), rot=(0, D(90), 0))
        for x in (-0.45, 0, 0.45):
            box((x, -0.43, 0.42), (0.07, 0.03, 0.42), mat(ACO_ESC, 0.4, 0.7))
        box((0, -0.46, 0.55), (0.14, 0.05, 0.20), mat(OURO, 0.3, 0.8))
        sph((0, -0.50, 0.55), 0.05, mat(PRETO))
    elif nome == "lareira":
        box((0, 0.15, 0.62), (0.62, 0.42, 0.62), mat(PEDRA, 0.9))
        box((0, -0.30, 0.48), (0.40, 0.10, 0.40), mat((0.12, 0.08, 0.06)))
        box((0, 0.05, 1.32), (0.72, 0.52, 0.09), mat(MADEIRA_CL))
        for dx in (-0.16, 0.14):
            cyl((dx, -0.30, 0.24), 0.07, 0.55, mat(MADEIRA), rot=(0, D(90), D(12)))
        cone((-0.10, -0.34, 0.52), 0.17, 0.52, mat((1, 0.48, 0.12), emit=1.4))
        cone((0.13, -0.34, 0.46), 0.13, 0.42, mat((1, 0.72, 0.20), emit=1.5))
        cone((0.01, -0.36, 0.42), 0.09, 0.32, mat((1, 0.90, 0.45), emit=1.6))
    elif nome == "mesa":
        cyl((0, 0, 0.72), 0.62, 0.09, mat(MADEIRA_CL), verts=20)
        cyl((0, 0, 0.36), 0.10, 0.68, mat(MADEIRA))
        cyl((0, 0, 0.05), 0.34, 0.08, mat(MADEIRA), verts=16)
        cyl((-0.22, -0.15, 0.80), 0.20, 0.04, mat(BRANCO), verts=16)
        sph((-0.22, -0.15, 0.86), (0.13, 0.13, 0.07), mat((0.88, 0.62, 0.32)))
        cyl((0.30, 0.10, 0.86), 0.09, 0.20, mat((0.55, 0.38, 0.22)))
        sph((0.30, 0.10, 0.98), (0.085, 0.085, 0.04), mat((0.98, 0.88, 0.65)))
    elif nome == "prateleira":
        box((0, 0.18, 0.75), (0.95, 0.06, 0.75), mat(MADEIRA))
        for z in (0.18, 0.75, 1.32):
            box((0, 0, z), (0.92, 0.26, 0.05), mat(MADEIRA_CL))
        rng = random.Random(8)
        cores = [(0.82, 0.30, 0.26), (0.30, 0.55, 0.88), (0.36, 0.72, 0.42),
                 (0.92, 0.76, 0.32), (0.66, 0.42, 0.86), (0.90, 0.55, 0.28)]
        for z in (0.18, 0.75, 1.32):
            x = -0.78
            while x < 0.72:
                w = rng.uniform(0.09, 0.15)
                box((x + w / 2, -0.02, z + 0.26), (w / 2, 0.16, 0.24),
                    mat(rng.choice(cores)))
                x += w + 0.025
    elif nome == "tapete":
        box((0, 0, 0.03), (1.15, 0.80, 0.03), mat((0.58, 0.18, 0.24), 0.95))
        box((0, 0, 0.055), (0.98, 0.64, 0.02), mat((0.72, 0.30, 0.30), 0.95))
        box((0, 0, 0.075), (0.55, 0.38, 0.015), mat((0.88, 0.70, 0.38), 0.95),
            rot=(0, 0, D(45)))

# ---------- driver de render ----------
def limpar():
    for o in list(bpy.data.objects):
        if o.name not in ("cam", "sun", "fill"):
            bpy.data.objects.remove(o, do_unlink=True)
    root = bpy.data.objects.new("modelo", None)
    scene.collection.objects.link(root)
    CUR[0] = root
    return root

def render(rel, w, h, build, ortho=2.45, centro_z=0.88, vista="sprite", rotz=0.0, roty=0.0):
    if SO and SO not in rel:
        return
    root = limpar()
    build()
    if rotz:
        root.rotation_euler.z = D(rotz)
    if roty:
        root.rotation_euler.y = D(roty)
    if vista == "topo":
        cam.location = (0, 0, 10); cam.rotation_euler = (0, 0, 0)
    elif vista == "frente":
        cam.location = (0, -10, centro_z); cam.rotation_euler = (D(90), 0, 0)
    else:  # sprite: frontal levemente de cima (estilo tile RPG)
        cam.location = (0, -9.5, centro_z + 2.05)
        cam.rotation_euler = (D(78), 0, 0)
    cam_data.ortho_scale = ortho
    scene.render.resolution_x = w; scene.render.resolution_y = h
    dest = os.path.join(OUT, rel)
    os.makedirs(os.path.dirname(dest), exist_ok=True)
    scene.render.filepath = dest
    bpy.ops.render.render(write_still=True)
    print("OK", rel, flush=True)

JOGADOR = dict(roupa=(0.16, 0.38, 0.88), calca=(0.20, 0.24, 0.42),
               cabelo=(0.20, 0.13, 0.08), capa=(0.12, 0.24, 0.72),
               arma_tipo="espada", escudo=True, detalhe=(0.55, 0.62, 0.72))
PERSONAGENS = {
    "jogador_capa_azul": JOGADOR,
    "npc_aldeao": dict(roupa=(0.34, 0.58, 0.30), calca=(0.42, 0.34, 0.24),
                       cabelo=(0.30, 0.20, 0.12)),
    "npc_aldeia": dict(roupa=(0.88, 0.45, 0.55), calca=(0.70, 0.35, 0.45),
                       cabelo=(0.42, 0.26, 0.14), chapeu="coque", vestido=True),
    "npc_anciao": dict(roupa=(0.45, 0.38, 0.72), calca=(0.36, 0.30, 0.55),
                       cabelo=(0.92, 0.92, 0.94), barba=(0.92, 0.92, 0.94),
                       arma_tipo="cajado", vestido=True),
    "npc_curandeira": dict(roupa=(0.94, 0.94, 0.90), calca=(0.30, 0.62, 0.42),
                           cabelo=(0.85, 0.68, 0.35), chapeu="coque", vestido=True,
                           detalhe=(0.88, 0.28, 0.30)),
    "npc_ferreiro": dict(roupa=(0.48, 0.36, 0.28), calca=(0.34, 0.28, 0.24),
                         cabelo=(0.16, 0.12, 0.10), barba=(0.30, 0.20, 0.14),
                         arma_tipo="martelo", detalhe=(0.36, 0.30, 0.28), gordo=1.18),
    "npc_guarda": dict(roupa=(0.36, 0.44, 0.62), calca=(0.30, 0.34, 0.48),
                       cabelo=None, chapeu="elmo", capa=(0.62, 0.18, 0.20),
                       arma_tipo="espada", escudo=True, detalhe=(0.62, 0.68, 0.78)),
    "npc_mago": dict(roupa=(0.38, 0.24, 0.72), calca=(0.30, 0.20, 0.55),
                     cabelo=(0.88, 0.88, 0.90), barba=(0.88, 0.88, 0.90),
                     chapeu="mago", vestido=True, arma_tipo="cajado"),
    "npc_mercador": dict(roupa=(0.16, 0.62, 0.62), calca=(0.50, 0.38, 0.24),
                         cabelo=(0.82, 0.55, 0.20), chapeu="bandana", gordo=1.12,
                         detalhe=(0.92, 0.72, 0.30)),
}
for nome, cfg in PERSONAGENS.items():
    render("personagens/%s.png" % nome, 144, 192,
           lambda cfg=cfg: pessoa(**cfg))

# jogador: 4 direcoes x 4 frames + idle + attack (modelo gira no Blender)
for direcao, rotz in (("down", 0), ("up", 180), ("left", -90), ("right", 90)):
    for i in range(4):
        fase = math.sin(i * math.tau / 4)
        render("jogador/%s_%d.png" % (direcao, i), 144, 192,
               lambda fase=fase: pessoa(fase=fase, **JOGADOR), rotz=rotz)
render("jogador/idle.png", 144, 192, lambda: pessoa(**JOGADOR))
render("jogador/attack.png", 160, 192,
       lambda: pessoa(fase=0.4, ataque=True, **JOGADOR), ortho=2.7)

MONSTROS = ["lobo", "aranha", "bandido", "escorpiao", "cobra", "mumia",
            "lobo_branco", "yeti", "bandido_gelo", "sapo_venenoso", "crocodilo",
            "bruxa", "lagarto_fogo", "elemental_lava", "rato", "morcego",
            "esqueleto", "goblin_mineiro", "aranha_caverna", "orc_guerreiro",
            "orc_xama", "troll", "minotauro", "cavaleiro_morto_vivo", "zumbi",
            "fantasma", "vampiro", "lich_menor", "golem_cristal",
            "elemental_gelo", "dragao_jovem", "demonio_fogo", "elemental_maior",
            "dragao_lava", "dragao_anciao", "guardiao_miragem", "dragao"]
GRANDES = {"dragao", "dragao_jovem", "dragao_lava", "dragao_anciao",
           "guardiao_miragem", "elemental_maior", "minotauro", "troll", "yeti"}
for mid in MONSTROS:
    ortho = 3.3 if mid in GRANDES else 2.55
    render("monstros/%s.png" % mid, 192, 192,
           lambda mid=mid: monstro(mid, 0), ortho=ortho)
    render("monstros/%s_b.png" % mid, 192, 192,
           lambda mid=mid: monstro(mid, 1), ortho=ortho)

for nome in ("espada", "escudo", "cajado", "chave", "mochila", "ouro",
             "pocao_vida", "pocao_mana", "vida", "mana"):
    render("icones/%s.png" % nome, 128, 128, lambda nome=nome: icone(nome),
           ortho=1.95, centro_z=0.05, vista="frente",
           roty=32 if nome == "espada" else 0)

TILES = ["agua_a", "agua_b", "grama_a", "grama_b", "areia_a", "areia_b",
         "neve_a", "neve_b", "pantano_a", "pantano_b", "lava_a", "lava_b",
         "cristal_a", "cristal_b", "pedra_cidade_a", "pedra_cidade_b",
         "madeira", "caverna_a", "caverna_b", "parede_pedra", "terra_estrada",
         "telhado", "parede_casa", "montanha", "arvore", "escada_sobe",
         "rocha", "muralha", "ponte", "gelo"]
for nome in TILES:
    render("tiles/%s.png" % nome, 128, 128, lambda nome=nome: tile(nome),
           ortho=2.02, vista="topo")

DECOR = ["flor", "tufo", "pedra", "arbusto", "arbusto_fruta", "cogumelo",
         "cristal_decor", "caixa", "tronco", "barril", "arvore", "pinheiro",
         "poste", "banco", "estandarte", "canteiro", "cerca", "placa"]
for nome in DECOR:
    alto = nome in ("arvore", "pinheiro", "poste", "estandarte")
    render("decor/%s.png" % nome, 160, 224 if alto else 160,
           lambda nome=nome: decor(nome), ortho=2.9 if alto else 2.1,
           centro_z=1.05 if alto else 0.45)
render("decor/fonte.png", 384, 320, lambda: decor("fonte"), ortho=4.3, centro_z=0.95)
render("decor/barraca.png", 384, 256, lambda: decor("barraca"), ortho=3.4, centro_z=0.95)
render("decor/poco.png", 256, 288, lambda: decor("poco"), ortho=3.1, centro_z=1.0)
render("decor/casa.png", 896, 640, casa, ortho=8.6, centro_z=1.55)
for nome in ("cama", "bau", "lareira", "mesa", "prateleira", "tapete"):
    render("decor/%s.png" % nome, 192, 192, lambda nome=nome: interior(nome),
           ortho=2.3, centro_z=0.62)

# cena-vitrine salva como .blend (modelos de verdade, nao so PNG)
if not SO:
    limpar()
    amostras = [("jogador", lambda: pessoa(**JOGADOR)),
                ("dragao", lambda: monstro("dragao_anciao", 0)),
                ("casa", casa), ("fonte", lambda: decor("fonte")),
                ("arvore", lambda: decor("arvore")),
                ("esqueleto", lambda: monstro("esqueleto", 0))]
    # cada amostra numa colecao deslocada no eixo X
    objetos = []
    for i, (nome, build) in enumerate(amostras):
        root = bpy.data.objects.new(nome, None)
        scene.collection.objects.link(root); CUR[0] = root
        build()
        root.location.x = (i - 2.5) * 9.0
        objetos.append(root)
    bpy.ops.wm.save_as_mainfile(
        filepath=os.path.join(ROOT, "assets_blender", "h4-miragem-modelos.blend"))
    print("BLEND salvo", flush=True)
print("FIM gerar_blender", flush=True)
