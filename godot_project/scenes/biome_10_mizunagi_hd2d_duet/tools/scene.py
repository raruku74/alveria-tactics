"""Writes biome_10_mizunagi_hd2d_duet.tscn with one parent node per replaceable prop (tripo_slot_*).
python3 tools/scene.py <bake_dir>      Attention: this overwrites the scene file, so props you have already swapped in are lost."""
import json, os, sys

HOME = os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."); RES = "res://scenes/biome_10_mizunagi_hd2d_duet/"
slots = json.load(open(os.path.join(sys.argv[1], "stage.json"), encoding="utf-8"))["slots"]
out = ["[gd_scene load_steps=%d format=3]" % (len(slots) + 3), "", '[ext_resource type="Script" path="%sbiome_10_mizunagi_hd2d_duet.gd" id="1"]' % RES]
for i, k in enumerate(slots): out.append('[ext_resource type="ArrayMesh" path="%sres/slot_%s.res" id="%d"]' % (RES, k, i + 2))
out += ["", '[sub_resource type="StandardMaterial3D" id="preview"]', "vertex_color_use_as_albedo = true", "vertex_color_is_srgb = true", "", '[node name="Biome10MizunagiHd2dDuet" type="Node"]', 'script = ExtResource("1")', "",
        '[node name="TripoSlots" type="Node3D" parent="."]', 'editor_description = "差し替え用の親ノード。原点は底面の中心、1単位=1m。glb を子に入れると、起動時に placeholder は隠れます。"', ""]
for i, (k, v) in enumerate(slots.items()):
    x, y, z = v["origin"]
    out += ['[node name="tripo_slot_%s" type="Node3D" parent="TripoSlots"]' % k, "transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, %g, %g, %g)" % (x, y, z), 'editor_description = "%s"' % v["note"], "",
            '[node name="placeholder" type="MeshInstance3D" parent="TripoSlots/tripo_slot_%s"]' % k, 'material_override = SubResource("preview")', 'mesh = ExtResource("%d")' % (i + 2), ""]
open(os.path.join(HOME, "biome_10_mizunagi_hd2d_duet.tscn"), "w", encoding="utf-8", newline="\n").write("\n".join(out))
print("slots", len(slots))
