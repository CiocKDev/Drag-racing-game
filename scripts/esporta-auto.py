# Esporta un'auto finita da Blender: build/<Id>.glb da importare in Studio e build/<Id>.json con nomi,
# misure e colori, che servono a prepara-auto.luau. Si lancia dalla cartella della repo:
#   blender --disable-autoexec -b blender/<Id>.blend --python-exit-code 1 -P scripts/esporta-auto.py
# Nel file: gli oggetti vuoti diventano Attachment; la proprietà Neon rende luminoso un pezzo, Glow gli
# fa anche illuminare l'asfalto.
import json
import os

import bpy


def to_roblox(point):
    # In Blender il davanti è +Y e l'alto è Z; in Roblox -Z e Y.
    return [point[0], point[2], -point[1]]


def get_color(material):
    shader = next(node for node in material.node_tree.nodes if node.type == "BSDF_PRINCIPLED")
    channels = shader.inputs["Base Color"].default_value[:3]
    srgb = [c * 12.92 if c <= 0.0031308 else 1.055 * c ** (1 / 2.4) - 0.055 for c in channels]
    return "".join(f"{round(c * 255):02X}" for c in srgb)


def is_see_through(material):
    shader = next(node for node in material.node_tree.nodes if node.type == "BSDF_PRINCIPLED")
    return shader.inputs["Alpha"].default_value < 0.99


car_id = os.path.splitext(os.path.basename(bpy.data.filepath))[0]
parts, points = {}, {}
for item in bpy.data.objects:
    if item.type == "EMPTY":
        points[item.name] = to_roblox(item.matrix_world.translation)
    elif item.type == "MESH":
        assert len(item.data.materials) == 1, f"{item.name}: serve un solo colore per oggetto"
        # Studio può usare il nome della mesh al posto di quello dell'oggetto.
        item.data.name = item.name
        corners = [to_roblox(item.matrix_world @ v.co) for v in item.data.vertices]
        low = [min(c[axis] for c in corners) for axis in range(3)]
        high = [max(c[axis] for c in corners) for axis in range(3)]
        parts[item.name] = {
            "center": [(a + b) / 2 for a, b in zip(low, high)],
            "size": [b - a for a, b in zip(low, high)],
            "color": get_color(item.data.materials[0]),
            "isNeon": bool(item.get("Neon")),
            "isSeeThrough": is_see_through(item.data.materials[0]),
            "isGlowing": bool(item.get("Glow")),
        }
        item.hide_set(False)
    item.select_set(item.type == "MESH")

os.makedirs("build", exist_ok=True)
with open(f"build/{car_id}.json", "w", encoding="utf-8") as file:
    json.dump({"parts": parts, "points": points}, file, indent=1)
bpy.ops.export_scene.gltf(
    filepath=os.path.abspath(f"build/{car_id}.glb"),
    export_format="GLB",
    use_selection=True,
    export_yup=True,
    export_animations=False,
)
print(f"{car_id}: {len(parts)} pezzi, {len(points)} punti")
