# Monta uma pessoa realista a partir dos dados CC0 do MakeHuman (malha base, alvos,
# esqueleto "game_engine", roupas/cabelo .mhclo) e exporta um .glb com esqueleto.
# Uso: python mhbuild.py config.json saida.glb
import sys, os, json, gzip, math
import numpy as np
import bpy
from PIL import Image

MPFB = "/tmp/cc0/mpfb2/src/mpfb/data"
MHA = "/tmp/cc0/mhassets/base"
EYES = "/tmp/cc0/mheyes"

cfg = json.load(open(sys.argv[1]))
OUT = sys.argv[2]
TEXDIR = cfg.get("texdir", os.path.join(os.path.dirname(OUT), "tex"))
MANIFEST = {}
os.makedirs(TEXDIR, exist_ok=True)
TEXSIZE = cfg.get("texsize", 1024)

# ---------------- malha base ----------------
V = []; VT = []; F = []; FT = []; FG = []
groups = {}
cur = None
for line in open(os.path.join(MPFB, "3dobjs/base.obj")):
    if line.startswith("v "):
        V.append([float(x) for x in line.split()[1:4]])
    elif line.startswith("vt "):
        VT.append([float(x) for x in line.split()[1:3]])
    elif line.startswith("g "):
        cur = line.split()[1]
    elif line.startswith("f "):
        vs = []; ts = []
        for p in line.split()[1:]:
            a = p.split("/")
            vs.append(int(a[0]) - 1); ts.append(int(a[1]) - 1 if len(a) > 1 and a[1] else -1)
        F.append(vs); FT.append(ts); FG.append(cur)
        groups.setdefault(cur, set()).update(vs)
V = np.array(V, dtype=np.float64)
NV = len(V)

# ---------------- alvos (macro) ----------------
def two(v, lo, mid, hi):
    if v < 0.5:
        a = max(0.0, 1 - v * 2); return {lo: a, mid: 1 - a, hi: 0.0}
    b = max(0.0, v * 2 - 1); return {lo: 0.0, mid: 1 - b, hi: b}

def factors(c):
    f = {"universal": 1.0}
    g = c["gender"]; f["female"] = 1 - g; f["male"] = g
    age = c["age"]
    if age < 0.5:
        old = 0.0; baby = max(0.0, 1 - age * 5.333); young = max(0.0, (age - 0.1875) * 3.2)
        child = max(0.0, min(1.0, 5.333 * age) - young)
    else:
        child = baby = 0.0; old = max(0.0, age * 2 - 1); young = 1 - old
    f.update(baby=baby, child=child, young=young, old=old)
    f.update(two(c.get("muscle", 0.5), "minmuscle", "averagemuscle", "maxmuscle"))
    f.update(two(c.get("weight", 0.5), "minweight", "averageweight", "maxweight"))
    f.update(two(c.get("cup", 0.5), "mincup", "averagecup", "maxcup"))
    fi = c.get("firmness", 0.5); f["minfirmness"] = 1 - fi; f["maxfirmness"] = fi
    h = c.get("height", 0.5)
    f["minheight"] = max(0.0, (0.5 - h) * 2); f["maxheight"] = max(0.0, (h - 0.5) * 2)
    p = c.get("proportions", 0.5)
    f["idealproportions"] = max(0.0, (p - 0.5) * 2); f["uncommonproportions"] = max(0.0, (0.5 - p) * 2)
    r = c.get("race", {"african": 1/3, "asian": 1/3, "caucasian": 1/3})
    f.update(r)
    return f

def load_target(path):
    d = np.zeros((NV, 3))
    for line in gzip.open(path, "rt"):
        if not line.strip() or line[0] == "#":
            continue
        a = line.split()
        d[int(a[0])] = [float(a[1]), float(a[2]), float(a[3])]
    return d

fac = factors(cfg)
TD = os.path.join(MPFB, "targets")
def apply_dir(sub, need_parts):
    global V
    dd = os.path.join(TD, sub)
    for fn in sorted(os.listdir(dd)):
        if not fn.endswith(".target.gz"):
            continue
        parts = fn[:-len(".target.gz")].split("-")
        if len(parts) != need_parts:
            continue
        w = 1.0
        for p in parts:
            w *= fac.get(p, 0.0)
        if w > 1e-4:
            V = V + w * load_target(os.path.join(dd, fn))
apply_dir("macrodetails", 5)   # universal-g-a-m-w
apply_dir("macrodetails", 3)   # raca-g-a
apply_dir("macrodetails/height", 5)
apply_dir("macrodetails/proportions", 5)
if cfg["gender"] < 0.5:
    apply_dir("breast", 6)
for t, w in cfg.get("targets", {}).items():
    V = V + w * load_target(os.path.join(TD, t + ".target.gz"))

# chão no zero (pés)
body_idx = np.array(sorted(groups["body"]))
miny = V[body_idx, 1].min()
V[:, 1] -= miny

def to_bl(p):  # MakeHuman (dm, y para cima) -> Blender (m, z para cima)
    return (p[0] * 0.1, -p[2] * 0.1, p[1] * 0.1)

# ---------------- cena ----------------
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

# ---------------- esqueleto ----------------
rig = json.load(open(os.path.join(MPFB, "rigs/standard/rig.game_engine.json")))
weights = json.load(open(os.path.join(MPFB, "rigs/standard/weights.game_engine.json")))["weights"]

def joint_pos(spec):
    if spec["strategy"] == "CUBE":
        idx = sorted(groups[spec["cube_name"]])
    else:
        idx = spec["vertex_indices"]
    return V[idx].mean(axis=0)

arm_data = bpy.data.armatures.new("Armature")
arm_obj = bpy.data.objects.new("Armature", arm_data)
scene.collection.objects.link(arm_obj)
bpy.context.view_layer.objects.active = arm_obj
arm_obj.select_set(True)
bpy.ops.object.mode_set(mode="EDIT")
ebs = {}
for name, b in rig.items():
    eb = arm_data.edit_bones.new(name)
    eb.head = to_bl(joint_pos(b["head"]))
    eb.tail = to_bl(joint_pos(b["tail"]))
    if (eb.tail - eb.head).length < 1e-4:
        eb.tail = (eb.head[0], eb.head[1], eb.head[2] + 0.02)
    eb.roll = b.get("roll", 0)
    ebs[name] = eb
for name, b in rig.items():
    if b["parent"]:
        ebs[name].parent = ebs[b["parent"]]
        ebs[name].use_connect = False
bpy.ops.object.mode_set(mode="OBJECT")

# pesos por vértice da malha base
VW = [dict() for _ in range(NV)]
for bone, lst in weights.items():
    for vi, w in lst:
        VW[vi][bone] = VW[vi].get(bone, 0) + w

# ---------------- materiais ----------------
def tex_copy(src, maxsize=TEXSIZE, keep_alpha=False, gray=False):
    base = os.path.splitext(os.path.basename(src))[0]
    im = Image.open(src)
    has_a = im.mode in ("RGBA", "LA") or (im.mode == "P" and "transparency" in im.info)
    if has_a:
        has_a = im.convert("RGBA").getchannel("A").getextrema()[0] < 200
    keep_alpha = keep_alpha or has_a
    if im.width > maxsize:
        im = im.resize((maxsize, maxsize * im.height // im.width), Image.LANCZOS)
    if gray:
        rgba = im.convert("RGBA"); a = rgba.getchannel("A")
        L = rgba.convert("L"); arr = np.asarray(L).astype(np.float32)
        am = np.asarray(a) > 128
        mean = arr[am].mean() if am.any() else arr.mean()
        arr = np.clip(arr * (190.0 / max(mean, 1.0)), 0, 255).astype(np.uint8)
        g = Image.fromarray(arr, "L")
        im = Image.merge("RGBA", (g, g, g, a)) if has_a else g.convert("RGB")
        base = base + "_g"
    if keep_alpha and has_a:
        out = os.path.join(TEXDIR, base + ".png"); im.convert("RGBA").save(out, optimize=True)
    else:
        out = os.path.join(TEXDIR, base + ".jpg"); im.convert("RGB").save(out, quality=88)
    return out

def make_mat(name, diffuse=None, normal=None, alpha=False, rough=0.6, tint=None, spec=0.4, gray=False):
    m = bpy.data.materials.new(name)
    info = MANIFEST.setdefault(name, {"rough": rough})
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    bsdf.inputs["Roughness"].default_value = rough
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = spec
    if tint:
        bsdf.inputs["Base Color"].default_value = (*tint, 1)
    if diffuse:
        tp = tex_copy(diffuse, keep_alpha=alpha, gray=gray)
        alpha = alpha or tp.endswith(".png")
        info["albedo"] = os.path.basename(tp); info["alpha"] = alpha
        img = bpy.data.images.load(tp)
        tn = nt.nodes.new("ShaderNodeTexImage"); tn.image = img
        nt.links.new(tn.outputs["Color"], bsdf.inputs["Base Color"])
        if alpha:
            nt.links.new(tn.outputs["Alpha"], bsdf.inputs["Alpha"])
            try:
                m.surface_render_method = "DITHERED"
            except Exception:
                pass
    if normal and os.path.exists(normal):
        tpn = tex_copy(normal); info["normal"] = os.path.basename(tpn)
        img = bpy.data.images.load(tpn); img.colorspace_settings.name = "Non-Color"
        tn = nt.nodes.new("ShaderNodeTexImage"); tn.image = img
        nm = nt.nodes.new("ShaderNodeNormalMap")
        nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    return m

def read_mhmat(path):
    d = {}
    for line in open(path):
        a = line.strip().split(None, 1)
        if len(a) == 2 and not a[0].startswith("#"):
            d[a[0]] = a[1]
    return d

# ---------------- função p/ criar objeto com malha e pesos ----------------
def build_obj(name, verts_mh, faces, uvs_per_face, vweights, mat):
    me = bpy.data.meshes.new(name)
    vb = [to_bl(p) for p in verts_mh]
    me.from_pydata(vb, [], faces)
    me.update()
    if uvs_per_face is not None:
        uvl = me.uv_layers.new(name="UVMap")
        li = 0
        for poly, fuv in zip(me.polygons, uvs_per_face):
            for k, loop_index in enumerate(poly.loop_indices):
                uvl.data[loop_index].uv = fuv[k]
    for poly in me.polygons:
        poly.use_smooth = True
    ob = bpy.data.objects.new(name, me)
    scene.collection.objects.link(ob)
    ob.data.materials.append(mat)
    vgs = {}
    for vi, wd in enumerate(vweights):
        tot = sum(wd.values())
        if tot <= 0:
            continue
        # no máximo 4 ossos
        top = sorted(wd.items(), key=lambda x: -x[1])[:4]
        t4 = sum(w for _, w in top)
        for b, w in top:
            if b not in vgs:
                vgs[b] = ob.vertex_groups.new(name=b)
            vgs[b].add([vi], w / t4, "REPLACE")
    ob.parent = arm_obj
    mod = ob.modifiers.new("Armature", "ARMATURE"); mod.object = arm_obj
    return ob

# ---------------- proxies (.mhclo) ----------------
def parse_mhclo(path):
    info = {"verts": [], "delete": [], "scale": {}, "obj": None, "mat": None}
    mode = None
    for line in open(path):
        s = line.strip()
        if not s or s.startswith("#"):
            continue
        a = s.split()
        if a[0] in ("x_scale", "y_scale", "z_scale"):
            info["scale"][a[0][0]] = (int(a[1]), int(a[2]), float(a[3])); continue
        if a[0] == "obj_file":
            info["obj"] = a[1]; continue
        if a[0] == "material":
            info["mat"] = a[1]; continue
        if a[0] == "verts":
            mode = "v"; continue
        if a[0] == "delete_verts":
            mode = "d"; continue
        if not (a[0][0].isdigit() or a[0][0] in "-."):
            continue
        if mode == "v":
            info["verts"].append([float(x) for x in a])
        elif mode == "d":
            i = 0
            try:
                while i < len(a):
                    if i + 2 < len(a) and a[i + 1] == "-":
                        info["delete"].extend(range(int(a[i]), int(a[i + 2]) + 1)); i += 3
                    else:
                        info["delete"].append(int(a[i])); i += 1
            except ValueError:
                mode = None
    return info

def read_obj(path):
    vs = []; vts = []; fs = []; fts = []
    for line in open(path):
        if line.startswith("v "):
            vs.append([float(x) for x in line.split()[1:4]])
        elif line.startswith("vt "):
            vts.append([float(x) for x in line.split()[1:3]])
        elif line.startswith("f "):
            a = [p.split("/") for p in line.split()[1:]]
            fs.append([int(p[0]) - 1 for p in a])
            fts.append([int(p[1]) - 1 if len(p) > 1 and p[1] else 0 for p in a])
    return vs, vts, fs, fts

deleted = set()

outfit_dels = []

def add_proxy(mhclo_path, name, mat_override=None, alpha=False, rough=0.7, tint=None, offset_scale=1.0, dmode="always", gray=False):
    info = parse_mhclo(mhclo_path)
    d = os.path.dirname(mhclo_path)
    sc = {}
    for ax, (a, b, ref) in info["scale"].items():
        k = {"x": 0, "y": 1, "z": 2}[ax]
        sc[k] = abs(V[a][k] - V[b][k]) / ref
    pv = []; pw = []
    for nums in info["verts"]:
        if len(nums) == 1:
            i = int(nums[0]); pv.append(V[i].copy()); pw.append(dict(VW[i]))
        else:
            i1, i2, i3 = int(nums[0]), int(nums[1]), int(nums[2])
            w1, w2, w3 = nums[3], nums[4], nums[5]
            off = np.array([nums[6] * sc.get(0, 1), nums[7] * sc.get(1, 1), nums[8] * sc.get(2, 1)]) * offset_scale
            pv.append(w1 * V[i1] + w2 * V[i2] + w3 * V[i3] + off)
            wd = {}
            for i, w in ((i1, w1), (i2, w2), (i3, w3)):
                for b, bw in VW[i].items():
                    wd[b] = wd.get(b, 0) + bw * w
            pw.append(wd)
    vs, vts, fs, fts = read_obj(os.path.join(d, info["obj"]))
    assert len(vs) == len(pv), (name, len(vs), len(pv))
    if dmode == "always":
        deleted.update(info["delete"])
    elif dmode == "outfit":
        outfit_dels.append((name, set(info["delete"])))
    uvs = [[vts[t] for t in ft] for ft in fts]
    if mat_override is None:
        mm = read_mhmat(os.path.join(d, info["mat"]))
        md = os.path.dirname(os.path.join(d, info["mat"]))
        dif = os.path.join(md, mm["diffuseTexture"]) if "diffuseTexture" in mm else None
        nor = os.path.join(md, mm["normalmapTexture"]) if "normalmapTexture" in mm else None
        mat_override = make_mat(name, dif, nor, alpha=alpha, rough=rough, tint=tint, gray=gray)
    return build_obj(name, pv, fs, uvs, pw, mat_override)

# ---------------- corpo ----------------
for item in cfg.get("proxies", []):
    pass  # (processados depois do corpo para pegar delete_verts primeiro)

proxy_objs = []
for item in cfg.get("proxies", []):
    path = os.path.join(MHA, item["path"]) if not item["path"].startswith("/") else item["path"]
    mat = None
    if "material" in item:
        mm = read_mhmat(item["material"])
        md = os.path.dirname(item["material"])
        mat = make_mat(item["name"], os.path.join(md, mm["diffuseTexture"]), None,
                       alpha=item.get("alpha", False), rough=item.get("rough", 0.5))
    proxy_objs.append(add_proxy(path, item["name"], mat, alpha=item.get("alpha", False),
                                rough=item.get("rough", 0.7), offset_scale=item.get("offset_scale", 1.0),
                                dmode=item.get("delete", "always"), gray=item.get("gray", False)))

skin_mat = make_mat("Skin", os.path.join(MHA, "skins/textures", cfg["skin"]), None, rough=0.55, spec=0.35)
used = [i for i, g in enumerate(FG) if g == "body"]
def make_body(bname, dels):
    faces_keep = [i for i in used if not any(v in dels for v in F[i])]
    vmap = {}
    bverts = []; bw = []
    bf = []; buv = []
    for fi in faces_keep:
        nf = []
        for v in F[fi]:
            if v not in vmap:
                vmap[v] = len(bverts); bverts.append(V[v]); bw.append(VW[v])
            nf.append(vmap[v])
        bf.append(nf); buv.append([VT[t] for t in FT[fi]])
    build_obj(bname, bverts, bf, buv, bw, skin_mat)
    return len(bverts)
if outfit_dels:
    for oname, od in outfit_dels:
        nb = make_body("Body_" + oname.split("_", 1)[1], deleted | od)
else:
    nb = make_body("Body", deleted)
bverts = range(nb)

# ---------------- exportar ----------------
bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", use_selection=False,
                          export_animations=False, export_skins=True, export_yup=True,
                          export_image_format="NONE", export_apply=False)
h = (V[body_idx, 1].max()) * 0.1
json.dump(MANIFEST, open(OUT.replace(".glb", ".json"), "w"), indent=1)
print("OK", OUT, "altura %.2f m" % h, "verts corpo", len(bverts), "deletados", len(deleted))
