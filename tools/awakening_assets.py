"""Offline build inputs from CC0 sources. Run once before importing Godot."""
from pathlib import Path
import tempfile, base64, json, struct, hashlib
import requests
import numpy as np

out = Path(__file__).resolve().parents[1]/'awakening'
cache = Path(tempfile.gettempdir())
def fetch(name,url,digest):
    p=cache/name
    if not p.exists():
        r=requests.get(url,headers={'User-Agent':'GenesisOfflineGame/1.0'},timeout=90)
        r.raise_for_status()
        p.write_bytes(r.content)
    data=p.read_bytes()
    assert hashlib.new('sha256' if len(digest)==64 else 'md5',data).hexdigest()==digest
    return data

def pack(name,d,b):
    d['buffers']=[{'byteLength':len(b)}]
    j=json.dumps(d,separators=(',',':')).encode()
    j+=b' '*(-len(j)%4)
    b+=bytes(-len(b)%4)
    (out/name).write_bytes(struct.pack('<4s4I',b'glTF',2,len(j)+len(b)+28,len(j),0x4e4f534a)+j+struct.pack('<II',len(b),0x004e4942)+b)

d=json.loads(fetch('h.gltf','https://raw.githubusercontent.com/GodotVR/godot-xr-tools/6fc5361db295c12b5e51ee5b9fee09751a4458e7/addons/godot-xr-tools/hands/model/hand_r.gltf','eb8d9765dcb7dcb67928f90e5fbad6ae1f7705043ab900dbe4a43b68a2721d37'))
b=bytearray(base64.b64decode(d['buffers'][0]['uri'].split(',')[1]))
pos=np.frombuffer(b,'<f4',count=1764*3).reshape(-1,3)
# Lengthen the wrist cuff along the arm axis and taper toward the wrist.
f=np.clip((pos[:,2]-.003)/.021,0,1)
pos[:,:2]*=(1+f[:,None]*.72)
pos[:,2]+=f*.285
d['accessors'][0]['max']=pos.max(axis=0).tolist()
d['accessors'][0]['min']=pos.min(axis=0).tolist()
pack('Forearm.glb',d,b)

b=fetch('deer.glb','https://static.poly.pizza/4b6c2a41-43c7-404c-ae37-e8c4645ff93b.glb','fabf360b22eaccccd056ee99d698a9562d15aa245821f96e4fbad6db3751604e')
end=20+struct.unpack('<I',b[12:16])[0]
d=json.loads(b[20:end])
d['animations']=[a for a in d['animations'] if a['name'] in ['Eating','Idle','Idle_Headlow']]
for m in d['materials']:
    p=m['pbrMetallicRoughness']
    p.update(metallicFactor=0,roughnessFactor=.96)
    if m['name']=='Main': p['baseColorFactor']=[.32,.155,.058,1]
pack('Stag.glb',d,b[end+8:])

meta=requests.get('https://api.polyhaven.com/files/rock_moss_set_01',headers={'User-Agent':'GenesisOfflineGame/1.0'}).json()['gltf']['1k']['gltf']
def rock(src):
    return fetch(src['url'].split('/')[-1],src['url'],src['md5'])
d=json.loads(rock(meta))
b=bytearray(rock(meta['include'][d['buffers'][0]['uri']]))
for image in d['images']:
    data=rock(meta['include'][image.pop('uri')])
    b+=bytes(-len(b)%4)
    image.update(bufferView=len(d['bufferViews']),mimeType='image/jpeg')
    d['bufferViews'].append(dict(buffer=0,byteOffset=len(b),byteLength=len(data)))
    b+=data
pack('Schist.glb',d,b)
print([n.get('name') for n in d['nodes']])


# Matched fracture paths in projected space keep the mask sealed at any relief depth.
rng=np.random.default_rng(951)
d=dict(asset=dict(version='2.0'),scene=0,scenes=[dict(nodes=list(range(10)))],nodes=[],meshes=[],accessors=[],bufferViews=[])
b=bytearray()
def attr(a):
    a=np.asarray(a,dtype='<f4')
    i=len(d['accessors'])
    d['accessors'].append(dict(bufferView=i,componentType=5126,count=len(a),type='VEC'+str(a.shape[1]),min=a.min(axis=0).tolist(),max=a.max(axis=0).tolist()))
    d['bufferViews'].append(dict(buffer=0,byteOffset=len(b),byteLength=a.nbytes))
    b.extend(a.tobytes())
    return i
paths=[]
for i in range(10):
    angle=i*np.pi/5+rng.uniform(-.18,.18)
    u=np.array([np.cos(angle),np.sin(angle)])
    v=np.array([-u[1],u[0]])
    paths.append([u*r+v*min(r*.22,.012)*rng.uniform(-1,1) for r in np.geomspace(.003,.31,35)])
def point(p,back=0):
    x,y=p
    z=.135-.012*np.cos(37*x+16*y)+.003*np.sin(255*x)*np.sin(172*y)+back
    return np.array([x*z/.135,y*z/.135,-z])
for i in range(10):
    a,border=paths[i],paths[(i+1)%10]
    triangles=[]
    def tri(a,b,c):
        triangles.append([a,b,c])
    def quad(a,b,c,d):
        tri(a,b,c)
        tri(a,c,d)
    prev=None
    for j,(p,q) in enumerate(zip(a,border)):
        row=[point(p*(1-t)+q*t) for t in np.linspace(0,1,9)]
        if prev is None:
            for k in range(8):tri(point((0,0)),row[k],row[k+1])
        else:
            for k in range(8):quad(prev[k],row[k],row[k+1],prev[k+1])
        prev=row
        for side,path in enumerate([a,border]):
            r=path[j-1] if j else np.zeros(2)
            s=path[j]
            if side:r,s=s,r
            quad(point(r),point(r,.023),point(s,.023),point(s))
        if j:quad(point(a[j-1],.023),point(border[j-1],.023),point(q,.023),point(p,.023))
        else:tri(point((0,0),.023),point(q,.023),point(p,.023))
    quad(point(p),point(p,.023),point(q,.023),point(q))
    t=np.array(triangles)
    n=np.cross(t[:,1]-t[:,0],t[:,2]-t[:,0])
    n/=np.linalg.norm(n,axis=1)[:,None]
    center=(a[-1]+border[-1])*.18
    origin=np.r_[center,-.14]
    verts=t.reshape(-1,3)
    uv=(verts[:,:2]+verts[:,2:]*.57)*6
    d['nodes'].append(dict(name='Shard%02d'%i,mesh=i,translation=origin.tolist()))
    d['meshes'].append(dict(primitives=[dict(attributes=dict(POSITION=attr(verts-origin),NORMAL=attr(n.repeat(3,axis=0)),TEXCOORD_0=attr(uv)))]))
pack('Carapace.glb',d,b)


for key,digest in [('diff','220c637db6056b45e7c0a17e6ed8514e'),('nor_gl','0d244b69a346db78f06c7b76510bb640')]:
    name='rock_face_'+key+'_1k.jpg'
    (out/name).write_bytes(fetch(name,'https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/rock_face/'+name,digest))
