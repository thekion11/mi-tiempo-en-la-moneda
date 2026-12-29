"""Vehículos de la inauguración (RecorridoVehiculo): Metro, tren de cercanías, tranvía y bus articulado.

Genera vehiculos.blend (el modelo original, en esta carpeta) y game/modelos/vehiculos.glb (lo que carga el juego).
Se corre con el paquete oficial bpy de Blender (pip install bpy==5.3.1, Python 3.13):

    python -I recursos/modelos_3d/vehiculos/vehiculos.py

Cada tipo tiene cuatro objetos: <tipo>_cabeza (coche con frente; el último coche es el mismo girado) y <tipo>_medio, cada uno
en versión cercana y liviana (<tipo>_cabeza_liviana, <tipo>_medio_liviana). Las medidas siguen las proporciones del juego
(ancho 1; largo y alto como en RecorridoVehiculo.FORMAS, que dibuja coches cortos y bajos para que se lean desde lejos).
El frente mira a +Y en Blender (-Z en Godot). La franja usa el material «linea», que el juego pinta del color de la línea.
Aspecto: Línea 7 real (Alstom Metropolis AS-22-UTO: acero inoxidable, frente negro, cuatro puertas por lado); el resto es
inventado y verosímil (ver recursos/modelos_3d/vehiculos/material-rodante.md).
"""

# ruff: noqa: I001 (bpy va primero: es el que carga bmesh y mathutils)
import math
import os

import bpy
import bmesh
import mathutils

AQUI = os.path.dirname(os.path.abspath(__file__))
RAIZ = os.path.normpath(os.path.join(AQUI, "..", "..", ".."))

# Largo y alto en proporción al ancho con que el juego dibuja el vehículo de cerca (ANCHO_NUEVA × ANCHO_TREN = 0,357 unidades):
# largo de RecorridoVehiculo.FORMAS / 0,357; alto de FORMAS / ancho × ALTO (algo aplanado: la cámara casi siempre va arriba).
ANCHO_JUEGO = 0.42 * 0.85
ALTO = 0.75
FORMAS = {
    "metro": {"largo": 1.2 / ANCHO_JUEGO, "alto": 0.7 / 0.9 * ALTO, "puertas": 4, "ventanas": 3, "caja": "inox", "frente": "negro",
              "pantografo": False, "faldon": False, "ruedas": False, "nariz": 0.10, "hueco": 0.1},
    "tren": {"largo": 1.45 / ANCHO_JUEGO, "alto": 0.85 * ALTO, "puertas": 2, "ventanas": 4, "caja": "blanco", "frente": "blanco",
             "pantografo": True, "faldon": True, "ruedas": False, "nariz": 0.16, "hueco": 0.12},
    "tranvia": {"largo": 0.95 / ANCHO_JUEGO, "alto": 0.7 / 0.8 * ALTO, "puertas": 2, "ventanas": 2, "caja": "blanco", "frente": "linea",
                "pantografo": True, "faldon": False, "ruedas": False, "nariz": 0.08, "ventana_alta": True, "hueco": 0.06},
    "bus": {"largo": 0.62 / ANCHO_JUEGO, "alto": 0.62 / 0.6 * ALTO, "puertas": 2, "ventanas": 2, "caja": "blanco", "frente": "blanco",
            "pantografo": False, "faldon": False, "ruedas": True, "nariz": 0.02, "ventana_alta": True, "hueco": 0.03},
}

COLORES = {  # tonos de la paleta del juego (Tema): CREMA, TINTA, GRIS_CLARO y sus mezclas
    "inox": (0.80, 0.82, 0.84), "blanco": (0.93, 0.93, 0.91), "negro": (0.09, 0.09, 0.10), "vidrio": (0.13, 0.17, 0.21),
    "oscuro": (0.10, 0.10, 0.11), "techo": (0.66, 0.68, 0.70), "puerta": (0.55, 0.57, 0.60), "luz": (1.0, 0.97, 0.85),
    "cola": (0.76, 0.23, 0.18), "linea": (1.0, 1.0, 1.0),
}


def material(nombre):
    m = bpy.data.materials.get(nombre)
    if m is None:
        m = bpy.data.materials.new(nombre)
        m.use_nodes = True
        bsdf = m.node_tree.nodes.get("Principled BSDF")
        r, g, b = COLORES[nombre]
        bsdf.inputs["Base Color"].default_value = (r, g, b, 1.0)
        bsdf.inputs["Roughness"].default_value = 0.35 if nombre in ("vidrio", "inox") else 0.6
        bsdf.inputs["Metallic"].default_value = 0.5 if nombre == "inox" else 0.0
        if nombre in ("luz", "cola"):
            bsdf.inputs["Emission Color"].default_value = (r, g, b, 1.0)
            bsdf.inputs["Emission Strength"].default_value = 2.0
    return m


class Pieza:
    """Junta cajas, cilindros y cuerpos redondeados en una malla, con un material por cara."""

    def __init__(self):
        self.bm = bmesh.new()
        self.mats = []

    def _mat(self, nombre):
        if nombre not in self.mats:
            self.mats.append(nombre)
        return self.mats.index(nombre)

    def caja(self, centro, tam, mat):
        nuevo = bmesh.ops.create_cube(self.bm, size=1.0)["verts"]
        bmesh.ops.scale(self.bm, vec=tam, verts=nuevo)
        bmesh.ops.translate(self.bm, vec=centro, verts=nuevo)
        i = self._mat(mat)
        for f in {f for v in nuevo for f in v.link_faces}:
            f.material_index = i

    def cilindro(self, centro, radio, largo, eje, mat, lados=10):
        nuevo = bmesh.ops.create_cone(self.bm, cap_ends=True, segments=lados, radius1=radio, radius2=radio, depth=largo)["verts"]
        if eje == "x":
            bmesh.ops.rotate(self.bm, cent=(0, 0, 0), matrix=mathutils.Matrix.Rotation(math.pi / 2, 3, "Y"), verts=nuevo)
        bmesh.ops.translate(self.bm, vec=centro, verts=nuevo)
        i = self._mat(mat)
        for f in {f for v in nuevo for f in v.link_faces}:
            f.material_index = i

    def cuerpo(self, ancho, alto, largo, y, z0, mat, nariz=0.0, techo=0.18):
        """Caja de sección redondeada arriba (techo curvo); con frente_y, el extremo +Y se inclina hacia atrás (parabrisas)."""
        hombro = z0 + alto * (1.0 - techo)  # sección: costados rectos hasta el hombro y techo en arco bajo
        perfil = [(ancho * 0.5, z0)]
        for k in range(7):
            t = math.pi * k / 6.0
            perfil.append((math.cos(t) * ancho * 0.5, hombro + techo * alto * math.sin(t)))
        perfil.append((-ancho * 0.5, z0))
        anillos = []
        for yy in (y - largo * 0.5, y + largo * 0.5):
            anillos.append([self.bm.verts.new((x, yy, z)) for x, z in perfil])
        if nariz > 0.0:
            for v in anillos[1]:  # la parte alta del frente se va hacia atrás: parabrisas inclinado
                v.co.y -= nariz * max(0.0, (v.co.z - z0) / alto) ** 1.5
        i = self._mat(mat)
        n = len(perfil)
        for k in range(n):
            f = self.bm.faces.new((anillos[0][k], anillos[0][(k + 1) % n], anillos[1][(k + 1) % n], anillos[1][k]))
            f.material_index = i
        for anillo in anillos:
            f = self.bm.faces.new(anillo)
            f.material_index = i

    def objeto(self, nombre):
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        malla = bpy.data.meshes.new(nombre)
        self.bm.to_mesh(malla)
        self.bm.free()
        for m in self.mats:
            malla.materials.append(material(m))
        for p in malla.polygons:
            p.use_smooth = False
        obj = bpy.data.objects.new(nombre, malla)
        bpy.context.scene.collection.objects.link(obj)
        return obj


def coche(tipo, cabeza, liviana, cola=False):
    f = FORMAS[tipo]
    w, h, l = 1.0, f["alto"], f["largo"]
    z0 = h * 0.18  # bajo la caja: bogies o ruedas
    hc = h - z0
    p = Pieza()
    nariz = f["nariz"] * l if cabeza else 0.0
    cara = f["frente"]
    # caja: el coche de cabeza lleva el frente aparte (otro color) en su último 12 %
    largo_caja = l * (0.88 if cabeza else 0.96)
    y_caja = -l * 0.06 if cabeza else 0.0
    p.cuerpo(w * 0.96, hc, largo_caja, y_caja, z0, f["caja"])
    if cabeza:
        largo_f = l * 0.12
        p.cuerpo(w * 0.96, hc, largo_f, l * 0.5 - largo_f * 0.5, z0, cara, nariz=nariz)
        yf = l * 0.5 - nariz * 0.55
        p.caja((0, yf + 0.004, z0 + hc * 0.62), (w * 0.72, 0.01, hc * 0.34), "vidrio")  # parabrisas
        p.caja((0, l * 0.5 + 0.002, z0 + hc * 0.22), (w * 0.5, 0.008, hc * 0.06), "linea")  # letrero bajo del color de la línea
        for lado in (-1, 1):
            p.caja((lado * w * 0.32, l * 0.5 + 0.004, z0 + hc * 0.12), (w * 0.13, 0.01, hc * 0.06), "luz")
    if liviana:  # solo banda de ventanas y franja
        p.caja((0, y_caja, z0 + hc * 0.55), (w * 0.975, largo_caja * 0.94, hc * 0.3), "vidrio")
        p.caja((0, y_caja, z0 + hc * 0.22), (w * 0.978, largo_caja * 0.98, hc * 0.08), "linea")
        return p.objeto(f"{tipo}_{'cabeza' if cabeza else ('cola' if cola else 'medio')}_liviana")
    alta = f.get("ventana_alta", False)
    v_z, v_h = (z0 + hc * 0.58, hc * 0.42) if alta else (z0 + hc * 0.56, hc * 0.3)
    puertas = f["puertas"]
    tramos = puertas + 1
    for lado in (-1, 1):
        x = lado * w * 0.485
        for i in range(puertas):  # puertas con su ventana
            yp = y_caja - largo_caja * 0.5 + largo_caja * (i + 1) / tramos
            p.caja((x, yp, z0 + hc * 0.42), (0.012, l * 0.07, hc * 0.78), "puerta")
            p.caja((x + lado * 0.004, yp, z0 + hc * 0.58), (0.01, l * 0.05, hc * 0.32), "vidrio")
        for i in range(tramos):  # ventanas entre puertas, separadas por montantes
            y0 = y_caja - largo_caja * 0.5 + largo_caja * i / tramos + l * 0.045
            y1 = y_caja - largo_caja * 0.5 + largo_caja * (i + 1) / tramos - l * 0.045
            n = max(1, f["ventanas"] // (2 if tramos > 3 else 1))
            paso = (y1 - y0) / n
            for k in range(n):
                p.caja((x, y0 + paso * (k + 0.5), v_z), (0.01, paso * 0.86, v_h), "vidrio")
        p.caja((x, y_caja, z0 + hc * 0.22), (0.008, largo_caja * 0.99, hc * 0.08), "linea")  # franja
        if f["faldon"]:
            p.caja((x, y_caja, z0 + hc * 0.08), (0.008, largo_caja * 0.99, hc * 0.12), "linea")
    for yc in (-0.25, 0.25):  # equipos de aire acondicionado
        p.caja((0, y_caja + largo_caja * yc, z0 + hc + h * 0.04), (w * 0.44, largo_caja * 0.18, h * 0.08), "techo")
    if f["ruedas"]:
        for yr in (-0.32, 0.32):
            for lado in (-1, 1):
                p.cilindro((lado * w * 0.45, y_caja + largo_caja * yr, z0 * 0.9), z0 * 0.95, w * 0.12, "x", "oscuro")
    else:
        p.caja((0, y_caja, z0 * 0.7), (w * 0.8, largo_caja * 0.9, z0 * 0.6), "oscuro")  # bajos
        for yr in (-0.34, 0.34):  # bogies de dos ejes
            p.caja((0, y_caja + largo_caja * yr, z0 * 0.45), (w * 0.86, l * 0.16, z0 * 0.5), "oscuro")
            for e in (-0.05, 0.05):
                for lado in (-1, 1):
                    p.cilindro((lado * w * 0.4, y_caja + largo_caja * yr + l * e, z0 * 0.45), z0 * 0.42, w * 0.05, "x", "oscuro", 8)
    if f["pantografo"] and (cabeza or tipo == "tranvia"):
        yp = y_caja + largo_caja * 0.1
        zt = z0 + hc
        p.caja((0, yp, zt + h * 0.03), (w * 0.3, l * 0.08, h * 0.04), "oscuro")  # base
        p.caja((0, yp + l * 0.03, zt + h * 0.22), (w * 0.02, 0.008, h * 0.36), "oscuro")  # brazo
        p.caja((0, yp + l * 0.05, zt + h * 0.4), (w * 0.55, l * 0.02, h * 0.02), "oscuro")  # mesilla de contacto
    hueco = f["hueco"] / ANCHO_JUEGO  # fuelle hasta el coche siguiente (-Y; en el juego, +Z), del largo del hueco entre coches
    if cola:  # el último cuerpo del bus: sin fuelle, con luces traseras
        for lado in (-1, 1):
            p.caja((lado * w * 0.32, -l * 0.5 - 0.004, z0 + hc * 0.2), (w * 0.13, 0.01, hc * 0.08), "cola")
        p.caja((0, -l * 0.5 - 0.004, z0 + hc * 0.68), (w * 0.5, 0.01, hc * 0.16), "vidrio")
    else:
        p.caja((0, -l * 0.5 - hueco * 0.5, z0 + hc * 0.46), (w * 0.8, hueco * 1.1, hc * 0.84), "oscuro")
    return p.objeto(f"{tipo}_{'cabeza' if cabeza else ('cola' if cola else 'medio')}")


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for tipo in FORMAS:
        for cabeza in (True, False):
            for liviana in (False, True):
                coche(tipo, cabeza, liviana)
    for liviana in (False, True):  # el bus no termina en otro frente: su último cuerpo tiene la cola
        coche("bus", False, liviana, cola=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(AQUI, "vehiculos.blend"))
    destino = os.path.join(RAIZ, "game", "modelos", "vehiculos.glb")
    os.makedirs(os.path.dirname(destino), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=destino, export_format="GLB", export_apply=True, export_yup=True)
    caras = sum(len(o.data.polygons) for o in bpy.data.objects)
    print("vehiculos.glb:", len(bpy.data.objects), "objetos,", caras, "caras")
    for o in bpy.data.objects:
        print(f"  {o.name}: {len(o.data.polygons)} caras, {len(o.data.materials)} materiales")


main()
