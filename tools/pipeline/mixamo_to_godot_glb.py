#!/usr/bin/env python3
"""Blender 5.3 Mixamo FBX Multi-Clip Merger -> Godot 4.7.2 Skeleton3D GLB Exporter.

Safe for Live Blender MCP (NEVER calls bpy.ops.wm.read_factory_settings!).
Usage (inside Blender 5.3 MCP or headless Blender CLI):
  blender --background --python tools/pipeline/mixamo_to_godot_glb.py -- \
    --base C:\\ChienTruongTayNam77_FPS\\_staging\\mixamo\\soldier_tpose.fbx \
    --anims C:\\ChienTruongTayNam77_FPS\\_staging\\mixamo\\anims \
    --out C:\\ChienTruongTayNam77_FPS\\assets\\models\\characters\\soldier_vn_rigged.glb
"""

import argparse
import os
import sys
import bpy


def clear_scene_safely():
    for obj in list(bpy.data.objects):
        if obj.type in ("MESH", "ARMATURE", "EMPTY"):
            bpy.data.objects.remove(obj, do_unlink=True)
    for act in list(bpy.data.actions):
        if act.users == 0:
            bpy.data.actions.remove(act)


def merge_mixamo_to_glb(base_fbx: str, anims_dir: str, out_glb: str):
    clear_scene_safely()

    bpy.ops.import_scene.fbx(filepath=base_fbx, automatic_bone_orientation=True)
    armatures = [o for o in bpy.data.objects if o.type == "ARMATURE"]
    if not armatures:
        raise RuntimeError(f"No Armature found in base Mixamo FBX: {base_fbx}")
    base_arm = armatures[0]
    base_arm.name = "SoldierRig"

    # Collect existing action if base FBX contains one
    if base_arm.animation_data and base_arm.animation_data.action:
        base_arm.animation_data.action.name = "tpose"

    if not base_arm.animation_data:
        base_arm.animation_data_create()

    imported_clips = []
    if anims_dir and os.path.isdir(anims_dir):
        for fn in sorted(os.listdir(anims_dir)):
            if not fn.lower().endswith(".fbx"):
                continue
            clip_name = os.path.splitext(fn)[0].lower().replace(" ", "_")
            before_objs = set(bpy.data.objects)
            before_acts = set(bpy.data.actions)
            bpy.ops.import_scene.fbx(filepath=os.path.join(anims_dir, fn), automatic_bone_orientation=True)
            new_acts = [a for a in bpy.data.actions if a not in before_acts]
            if new_acts:
                act = new_acts[0]
                act.name = clip_name
                act.use_fake_user = True
                track = base_arm.animation_data.nla_tracks.new()
                track.name = clip_name
                start_f = int(act.frame_range[0])
                track.strips.new(clip_name, start_f, act)
                imported_clips.append(clip_name)
            # Remove temporary duplicate objects from animation-only FBX
            for o in list(bpy.data.objects):
                if o not in before_objs:
                    bpy.data.objects.remove(o, do_unlink=True)

    # Select base armature + its skinned meshes and export clean Godot Y-up GLB with NLA animations!
    bpy.ops.object.select_all(action="DESELECT")
    base_arm.select_set(True)
    for o in bpy.data.objects:
        if o.type == "MESH" and (o.parent == base_arm or any(m.type == "ARMATURE" and m.object == base_arm for m in o.modifiers)):
            o.select_set(True)
    bpy.context.view_layer.objects.active = base_arm

    os.makedirs(os.path.dirname(os.path.abspath(out_glb)), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=out_glb,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_animations=True,
        export_nla_strips=True,
        export_nla_strips_merged_animation_name="Animations",
        export_image_format="AUTO",
    )
    print(f"[Mixamo->Godot] Exported {out_glb} with {len(imported_clips)} animation clip(s): {imported_clips}")


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    parser = argparse.ArgumentParser()
    parser.add_argument("--base", required=True)
    parser.add_argument("--anims", default="")
    parser.add_argument("--out", required=True)
    args = parser.parse_args(argv)
    merge_mixamo_to_glb(args.base, args.anims, args.out)


if __name__ == "__main__":
    main()
