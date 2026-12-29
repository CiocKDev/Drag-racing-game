# Controlla un modello di Vector e lo pulisce prima dell'esportazione. Lo lancia modelli.sh.
# Stampa misure, triangoli e colori da confrontare con la richiesta. Non cambia mai la forma: aggiunge un
# oggetto vuoto <Pezzo>Pivot dove un pezzo ha un'origine sua, segna i pezzi luminosi e toglie i percorsi
# del computer, perché la repo è pubblica.
import math
import os
import tempfile

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

# Un pezzo è luminoso se il suo nome contiene una di queste parole.
GLOWING_WORDS = ("Neon", "Window", "Lantern", "Interior", "Needle")
VIEW_COUNT = 60
RAYS_PER_SIDE = 75

meshes = [item for item in bpy.data.objects if item.type == "MESH"]
model_id = os.path.splitext(os.path.basename(bpy.data.filepath))[0]
corners, polygons, owners = [], [], []
triangle_count = 0
for item in meshes:
    first = len(corners)
    points = [item.matrix_world @ vertex.co for vertex in item.data.vertices]
    corners += points
    for polygon in item.data.polygons:
        polygons.append([first + index for index in polygon.vertices])
        owners.append(item.name)
    item.data.calc_loop_triangles()
    triangles = len(item.data.loop_triangles)
    triangle_count += triangles
    low = [round(min(p[axis] for p in points), 1) for axis in range(3)]
    high = [round(max(p[axis] for p in points), 1) for axis in range(3)]
    origin = [round(value, 1) for value in item.matrix_world.translation]
    print(f"MODELLO   {item.name}: {triangles} triangoli, da {low} a {high}, origine {origin}")
    if item.modifiers or item.parent or any(abs(v - 1) > 0.001 for v in item.scale):
        print(f"MODELLO   ATTENZIONE {item.name}: modificatori, genitore o scala non applicati")
    if any(abs(value) > 0.001 for value in item.rotation_euler):
        print(f"MODELLO   ATTENZIONE {item.name}: rotazione non applicata")
    if len(item.data.materials) != 1:
        print(f"MODELLO   ATTENZIONE {item.name}: serve un solo colore per oggetto")

low = Vector([min(p[axis] for p in corners) for axis in range(3)])
high = Vector([max(p[axis] for p in corners) for axis in range(3)])
size = [round(value, 1) for value in high - low]
print(f"MODELLO {model_id}: {len(meshes)} pezzi, {triangle_count} triangoli, misure {size}")

# Facce girate al contrario: in Roblox sono invisibili. Si guarda solo da sopra il terreno, perché sotto
# le basi sono aperte apposta. Si segnalano soltanto: girarle da soli può rovinare quelle giuste.
tree = BVHTree.FromPolygons(corners, polygons)
center, radius = (low + high) / 2, (high - low).length / 2
wrong_faces = {}
for view in range(VIEW_COUNT):
    height = 1 - (view + 0.5) / VIEW_COUNT
    angle, flat = view * 2.39996, math.sqrt(1 - height * height)
    direction = -Vector((flat * math.cos(angle), flat * math.sin(angle), height))
    right = direction.orthogonal().normalized()
    up = direction.cross(right)
    for i in range(-RAYS_PER_SIDE, RAYS_PER_SIDE + 1):
        for j in range(-RAYS_PER_SIDE, RAYS_PER_SIDE + 1):
            start = center - direction * radius * 3 + (right * i + up * j) * radius / RAYS_PER_SIDE
            _, normal, face, _ = tree.ray_cast(start, direction)
            if face is not None and normal.dot(direction) > 0.02:
                wrong_faces.setdefault(owners[face], set()).add(face)
for name, faces in wrong_faces.items():
    print(f"MODELLO   ATTENZIONE {name}: {len(faces)} facce girate al contrario")

for item in meshes:
    if any(word in item.name for word in GLOWING_WORDS):
        item["Neon"] = True
    pivot_name = item.name + "Pivot"
    if item.matrix_world.translation.length > 0.01 and pivot_name not in bpy.data.objects:
        pivot = bpy.data.objects.new(pivot_name, None)
        pivot.location = item.matrix_world.translation
        bpy.context.scene.collection.objects.link(pivot)

for screen in bpy.data.screens:
    for area in screen.areas:
        for space in area.spaces:
            if space.type == "FILE_BROWSER" and space.params:
                # Prima si riempie: una cartella più corta lascerebbe nel file il resto di quella vecchia.
                space.params.directory = b"/" * 250
                space.params.directory = b"//"
bpy.context.scene.render.filepath = "//"
bpy.context.preferences.filepaths.save_version = 0

user_name = os.path.basename(os.path.expanduser("~")).encode()
with tempfile.TemporaryDirectory() as folder:
    # Non compresso, altrimenti il nome non si può cercare.
    copy_path = os.path.join(folder, "copia.blend")
    bpy.ops.wm.save_as_mainfile(filepath=copy_path, copy=True, compress=False, relative_remap=False)
    with open(copy_path, "rb") as file:
        # Il percorso della copia stessa finisce nel file: non conta.
        content = file.read().replace(copy_path.encode(), b"")
if user_name.lower() in content.lower():
    print(f"MODELLO   ATTENZIONE {model_id}: nel file c'è ancora il nome utente del computer")
bpy.ops.wm.save_mainfile(compress=True)
