# Una sola immagine con tutti i modelli indicati, visti da due lati: build/modelli.png. La lancia modelli.sh.
import math
import os
import sys

import bpy
from mathutils import Vector

CELL = 1.5
model_ids = sys.argv[sys.argv.index("--") + 1 :]
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
for row, turn in enumerate((0.6, -0.6)):
    for column, model_id in enumerate(model_ids):
        path = os.path.abspath(f"blender/{model_id}.blend")
        with bpy.data.libraries.load(path) as (source, target):
            target.objects = source.objects
        root = bpy.data.objects.new("Root", None)
        scene.collection.objects.link(root)
        meshes = [item for item in target.objects if item.type == "MESH"]
        points = []
        for item in meshes:
            scene.collection.objects.link(item)
            points += [item.matrix_basis @ vertex.co for vertex in item.data.vertices]
            item.parent = root
            for material in item.data.materials:
                shader = next(n for n in material.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
                material.diffuse_color = shader.inputs["Base Color"].default_value
        low = Vector([min(p[axis] for p in points) for axis in range(3)])
        high = Vector([max(p[axis] for p in points) for axis in range(3)])
        # Tutti grandi uguali: le misure vere le stampa controlla-modello.py.
        scale = 1 / (high - low).length
        root.scale = (scale, scale, scale)
        root.rotation_euler = (0, 0, math.pi + turn)
        center = (low + high) / 2 * scale
        root.location = Vector((column * CELL, 0, -row * CELL)) - Vector((0, 0, center.z))

columns = len(model_ids)
camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
scene.collection.objects.link(camera)
scene.camera = camera
camera.data.type = "ORTHO"
camera.data.ortho_scale = max(columns, 2) * CELL
direction = Vector((0, -1, 0.22)).normalized()
camera.location = Vector(((columns - 1) * CELL / 2, 0, -CELL / 2)) + direction * 20
camera.rotation_euler = (-direction).to_track_quat("-Z", "Y").to_euler()
scene.render.engine = "BLENDER_WORKBENCH"
scene.render.resolution_x = min(1400, 350 * max(columns, 2))
scene.render.resolution_y = round(scene.render.resolution_x * 2 / max(columns, 2))
scene.display.shading.color_type = "MATERIAL"
# Come in Roblox: le facce girate al contrario non si vedono.
scene.display.shading.show_backface_culling = True
scene.render.filepath = os.path.abspath("build/modelli.png")
bpy.ops.render.render(write_still=True)
