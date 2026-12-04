"""Build the Vanguard armor on the supplied component rig in its bind pose."""
import json
import math
import struct
from collections import defaultdict
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
source = (ROOT / "characters/enemies/player_robot_animated.glb").read_bytes()
json_end = 20 + struct.unpack_from("<I", source, 12)[0]
g = json.loads(source[20:json_end])
binary = bytearray(source[json_end + 8:])
parts = defaultdict(lambda: defaultdict(list))
plate_uvs = defaultdict(lambda: defaultdict(list))
IRON, BRASS, STEEL, BRONZE, IVORY, RED, FIRE, GOLD, RUBBER = range(9)


def unit(v):
    return v / np.linalg.norm(v)


def profile(anchor, start, end, rings, materials, sides=24, depth=1):
    """Turn a sequence of radii along a limb or body axis, in model space."""
    start, end = np.array(start), np.array(end)
    axis = unit(end - start)
    right = unit(np.array([1., 0., 0.]) - axis[0] * axis)
    forward = np.cross(right, axis)
    bands = []
    for t, radius in rings:
        bands.append([start + (end - start) * t + radius * (
            right * math.cos(i * math.tau / sides) +
            forward * depth * math.sin(i * math.tau / sides)) for i in range(sides)])
    for j, material in enumerate(materials):
        for i in range(sides):
            k = (i + 1) % sides
            a, b, c, d = bands[j][i], bands[j+1][i], bands[j+1][k], bands[j][k]
            parts[anchor][material].extend([(a,b,c), (a,c,d)])
            # Keep the engraved lines and paint chips attached to each moving shell.
            lo, hi = rings[j][0], rings[j+1][0]
            u, v = i / sides, (i + 1) / sides
            plate_uvs[anchor][material].extend([[(u,lo),(u,hi),(v,hi)], [(u,lo),(v,hi),(v,lo)]])


def shell(anchor, start, end, radius, depth=1, paint=IVORY):
    profile(anchor, start, end,
            [(0,.36*radius),(.08,.76*radius),(.16,.94*radius),(.23,radius),
             (.63,radius),(.84,.86*radius),(.96,.55*radius),(1,0)],
            [IRON, BRASS, BRONZE, paint, paint, paint, paint], depth=depth)


def pos(anchor):
    return np.array(g["nodes"][anchor + 1]["translation"])


# Smooth helmet shell, recessed dark face and the single upright optic.
shell(57,(0,1.54,-.012),(0,1.82,-.012),.116,.90)
shell(57,(0,1.548,.042),(0,1.75,.047),.098,.83,IRON)
shell(57,(0,1.56,.119),(0,1.693,.134),.018,.48,FIRE)
shell(57,(0,1.677,.047),(0,1.802,.018),.097,.99)
# The arched brass helmet band reads over the crown in rear and side views.
arch = [(math.cos(t)*.115, 1.670+math.sin(t)*.145, -.026)
        for t in np.linspace(0, math.pi, 15)]
for a,b in zip(arch,arch[1:]):
    profile(57,a,b,[(0,.014),(1,.014)],[BRASS],sides=8)
for sign in [-1,1]:
    # Axles run almost horizontally; the small vertical cant defines their rim.
    profile(57,(sign*.095,1.661,-.01),(sign*.123,1.663,-.01),
            [(0,.069),(.3,.072),(.6,.063),(.88,.05),(1,.034),(1.01,0)],
            [IRON,BRASS,BRONZE,GOLD,IRON])
    shell(57,(sign*.055,1.652,.108),(sign*.061,1.676,.107),.009,.55,FIRE)

# Taper the pectoral plates into the narrow, exposed mechanical waist.
shell(39,(0,1.167,.018),(0,1.49,0),.194,.69)
shell(39,(0,1.205,-.101),(0,1.452,-.095),.102,.63,BRONZE)
for i in range(3):
    y=1.266+i*.053
    shell(39,(0,y,-.162),(0,y+.028,-.162),.044,.27,FIRE)
for sign in [-1,1]:
    shell(39,(sign*.064,1.23,.096),(sign*.1,1.32,.102),.017,.65,FIRE)
    shoulder, thigh, shin, toe = (65,12,16,20) if sign < 0 else (86,27,31,35)
    x,y,z = pos(shoulder)
    shell(shoulder,(x*1.05,y-.084,z),(x*1.13,y+.092,z),.100,.98)
    profile(shoulder,(x+sign*.091,y+.018,z),(x+sign*.124,y+.020,z),
            [(0,.047),(.5,.043),(.85,.036),(1,.026),(1,.015),(1,0)],
            [BRONZE,GOLD,IRON,BRASS,IRON])
    p=pos(thigh)
    shell(thigh,p+[sign*.025,-.285,.02],p+[0,.023,0],.081,.90)
    p=pos(shin)
    shell(shin,p+[sign*.016,-.278,-.046],p+[0,.005,.014],.068,.94)
    shell(shin,p+[sign*.012,-.14,.045],p+[0,-.045,.077],.015,.48,FIRE)
    knee = 14 if sign < 0 else 29
    p=pos(knee)
    shell(knee,p+[0,-.046,.043],p+[sign*.006,.041,.053],.047,.67,BRASS)
    p=pos(toe)
    shell(toe,p+[0,.013,.008],p+[0,.09,.036],.074,1.51)

# Layered muzzle, glowing chamber and dark outer barrel with two machined lips.
p=pos(93)
tip=pos(105)
profile(93,p,tip+(tip-p)*.10,
        [(0,.055),(.09,.086),(.20,.089),(.24,.077),(.33,.074),
         (.40,.081),(.48,.080),(.51,.070),(.66,.071),(.70,.079),
         (.85,.079),(.89,.085),(.98,.084),(1,.066),(1,.047),(1,.031),(1,0)],
        [IRON,BRASS,GOLD,IRON,FIRE,BRASS,BRONZE,IRON,STEEL,IRON,BRASS,BRONZE,GOLD,IRON,FIRE,FIRE])
for base in (77,80,83):
    # Each phalanx follows its own trajectory in Grapple_Launch_Retract.
    for j,r in enumerate([.028,.025,.021]):
        start=pos(base+j)
        d=pos(base+j+1)-start if j<2 else unit(start-pos(base+j-1))*.057
        profile(base+j,start,start+d,[(0,r*.64),(.14,r),(.70,r*.80),(1,r*(.58 if j<2 else .03))],
                [IRON,BRASS,GOLD],sides=8)

# A raised chest medallion. The P is cast backwards here because the source
# rig is mirrored at display time to put the cannon on the anatomical right.
badge_y=1.353
profile(39,(0,badge_y,.131),(0,badge_y,.168),
        [(0,.071),(.3,.074),(.76,.069),(.92,.063),(1,.058),(1,0)],
        [IRON,BRONZE,GOLD,BRASS,IRON])
letter=[(.022,-.034),(.010,.031),(-.009,.031),(-.023,.023),(-.021,.010),(-.011,.003),(.014,.003)]
for a,b in zip(letter,letter[1:]):
    profile(39,(a[0],badge_y+a[1],.170),(b[0],badge_y+b[1],.1704),
            [(0,.0058),(1,.0058)],[GOLD],sides=8)


def accessor(values, kind):
    while len(binary)%4:
        binary.append(0)
    array=np.asarray(values,dtype="<f4")
    start=len(binary)
    binary.extend(array.tobytes())
    view=len(g["bufferViews"])
    g["bufferViews"].append(dict(buffer=0,byteOffset=start,byteLength=array.nbytes,target=34962))
    g["accessors"].append(dict(bufferView=view,componentType=5126,count=len(array),
                               type=kind,min=array.min(axis=0).tolist(),max=array.max(axis=0).tolist()))
    return len(g["accessors"])-1


for index, surfaces in parts.items():
    parent=g["nodes"][index+1]
    x,y,z,w=parent["rotation"]
    rotation=np.array([[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],
                       [2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],
                       [2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]])
    basis=rotation @ np.diag(parent["scale"])
    primitives=[]
    for mat,triangles in surfaces.items():
        triangles=np.array(triangles)
        normals=np.cross(triangles[:,1]-triangles[:,0],triangles[:,2]-triangles[:,0])
        keep=np.linalg.norm(normals,axis=1)>1e-10
        local_normals=normals[keep] @ basis
        local_normals/=np.linalg.norm(local_normals,axis=1)[:,None]
        vertices=(triangles[keep].reshape(-1,3)-pos(index)) @ np.linalg.inv(basis).T
        primitives.append(dict(material=mat,attributes=dict(POSITION=accessor(vertices,"VEC3"),
                                      TEXCOORD_0=accessor(np.array(plate_uvs[index][mat])[keep].reshape(-1,2),"VEC2"),
                                      NORMAL=accessor(local_normals.repeat(3,axis=0),"VEC3"))))
    parent.setdefault("children",[]).append(len(g["nodes"]))
    g["nodes"].append(dict(name="Vanguard_"+parent["name"],mesh=len(g["meshes"])))
    g["meshes"].append(dict(primitives=primitives))

for m,hex_color in zip(g["materials"],["242128","b9823b","45404a","90612f","f5dfb8","ee4420","ff3b0c","ffd077","38313a"]):
    srgb=np.array(list(bytes.fromhex(hex_color)))/255
    linear=np.where(srgb<=.04045,srgb/12.92,((srgb+.055)/1.055)**2.4)
    m["pbrMetallicRoughness"]["baseColorFactor"]=linear.tolist()+[1.]
    if m is g["materials"][FIRE]:
        m["emissiveFactor"]=[1.,.067,.004]
g["buffers"][0]["byteLength"]=len(binary)
header=json.dumps(g,separators=(",",":")).encode()
header+=b" "*(-len(header)%4)
binary.extend(bytes(-len(binary)%4))
output = struct.pack("<4sIIII",b"glTF",2,28+len(header)+len(binary),len(header),0x4e4f534a)
(ROOT / "characters/player/vanguard.glb").write_bytes(output+header+struct.pack("<I4s",len(binary),b"BIN\0")+binary)
