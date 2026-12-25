"""Writes the scene file from res/stage: python tools/scene.py <work_dir>/bin/stage.json"""
import json, os, sys
HOME = "res://scenes/biome_02_valgant_hd2d_claude/"; slots = json.load(open(sys.argv[1], encoding="utf-8"))["slots"]
o = ["[gd_scene load_steps=%d format=3]" % (len(slots) + 3), "", '[ext_resource type="Script" path="%sbiome_02_valgant_hd2d_claude.gd" id="1"]' % HOME]
for i, n in enumerate(slots): o.append('[ext_resource type="ArrayMesh" path="%sres/slot_%s.res" id="%d"]' % (HOME, n, i + 2))
o += ["", '[sub_resource type="StandardMaterial3D" id="preview"]', "vertex_color_use_as_albedo = true", "vertex_color_is_srgb = true", "", '[node name="Biome02ValgantHd2dClaude" type="Node"]', 'script = ExtResource("1")', "", '[node name="TripoSlots" type="Node3D" parent="."]', 'editor_description = "差し替え用の親ノード。原点は底面の中心、1単位=1m、南(+Z)が正面。glb を子に入れると、起動時に placeholder は隠れます。"', ""]
for i, (n, s) in enumerate(slots.items()):
    p = "tripo_slot_" + n; o += ['[node name="%s" type="Node3D" parent="TripoSlots"]' % p, "transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, %g, %g, %g)" % tuple(s["origin"]), 'editor_description = "%s"' % s["note"], "", '[node name="placeholder" type="MeshInstance3D" parent="TripoSlots/%s"]' % p, 'material_override = SubResource("preview")', 'mesh = ExtResource("%d")' % (i + 2), ""]
open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../biome_02_valgant_hd2d_claude.tscn"), "w", encoding="utf-8", newline="\n").write("\n".join(o))
