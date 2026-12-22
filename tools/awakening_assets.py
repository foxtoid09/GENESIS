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
# A second UV set follows bind-space length, independent of the stretched wrist cuff.
uv=np.column_stack((pos[:,0]+.39*pos[:,1],pos[:,2]+.23*pos[:,1]))*2.45+1
del pos
d['meshes'][0]['primitives'][0]['attributes']['TEXCOORD_1']=len(d['accessors'])
d['accessors'].append(dict(bufferView=len(d['bufferViews']),componentType=5126,count=len(uv),type='VEC2'))
d['bufferViews'].append(dict(buffer=0,byteOffset=len(b),byteLength=uv.nbytes))
b.extend(uv.astype('<f4').tobytes())
pack('Forearm.glb',d,b)

b=fetch('deer.glb','https://static.poly.pizza/4b6c2a41-43c7-404c-ae37-e8c4645ff93b.glb','fabf360b22eaccccd056ee99d698a9562d15aa245821f96e4fbad6db3751604e')
end=20+struct.unpack('<I',b[12:16])[0]
d=json.loads(b[20:end])
d['animations']=[a for a in d['animations'] if a['name'] in ['Eating','Idle','Idle_Headlow','Walk','Gallop']]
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
# Two independently clipped Voronoi partitions meet along one sinuous fault.
sites=np.array([[-.16,.052],[-.085,.013],[-.052,.084],[-.137,-.077],[-.047,-.055],
                [-.017,.013],[-.001,.061],[.008,-.033],[.072,.022],[.166,-.087]])
def clip(poly,n,d):
    result=[]
    for a,b in zip(poly,poly[1:]+poly[:1]):
        fa,fb=a@n-d,b@n-d
        if fa<=0: result.append(a)
        if fa*fb<0: result.append(a+(b-a)*fa/(fa-fb))
    return result

fault=-.026
cells=[]
for i,a in enumerate(sites):
    x0,x1=(-.32,fault) if i<5 else (fault,.32)
    poly=list(np.array([[x0,-.14],[x1,-.14],[x1,.14],[x0,.14]]))
    for other in sites[:5] if i<5 else sites[5:]:
        poly=clip(poly,other-a,(other@other-a@a)*.5)
    cells.append(poly)
knots=sorted({round(float(x[1]),9) for poly in cells for x in poly if abs(x[0]-fault)<1e-7})
def point(p,back=0):
    x,y=p
    x+=.249*y+.009*np.sin(52*y)+.004*np.sin(144*y+2)+.0018*np.sin(427*y)+.00081*np.sin(1160*y)
    y+=.004*np.sin(84*x)+.0012*np.sin(285*x)+.0006*np.cos(813*x)
    z=.135-.008*np.cos(41*x+19*y)+.0017*np.sin(176*x)*np.sin(154*y)+back
    return np.array([x*z/.135,y*z/.135,-z])
for i,poly in enumerate(cells):
    triangles=[]
    def tri(a,b,c):
        triangles.append([a,b,c])
    def quad(a,b,c,d):
        tri(a,b,c)
        tri(a,c,d)
    center=sites[i]
    for a,q in zip(poly,poly[1:]+poly[:1]):
        line=[a,q]
        if max(abs(a[0]-fault),abs(q[0]-fault))<1e-7:
            ys=[y for y in knots if min(a[1],q[1])+1e-7<y<max(a[1],q[1])-1e-7]
            line[1:1]=[np.array([fault,y]) for y in sorted(ys,reverse=a[1]>q[1])]
        for u,v in zip(line,line[1:]):
            steps=int(np.ceil(np.linalg.norm(v-u)/.0026))
            seq=np.linspace(u,v,steps+1)
            for l,r in zip(seq,seq[1:]):
                last=None
                for ratio in [.25,.5,.75,1.]:
                    row=[point(center+(x-center)*ratio) for x in [l,r]]
                    if last is None: tri(point(center),*row)
                    else: quad(last[0],row[0],row[1],last[1])
                    last=row
                quad(point(l),point(l,.014),point(r,.014),point(r))
                tri(point(center,.014),point(r,.014),point(l,.014))
    t=np.array(triangles)
    n=np.cross(t[:,1]-t[:,0],t[:,2]-t[:,0])
    n/=np.linalg.norm(n,axis=1)[:,None]
    center=point(center)[:2]
    origin=np.r_[center,-.14]
    verts=t.reshape(-1,3)
    uv=(verts[:,:2]+verts[:,2:]*.57)*6
    d['nodes'].append(dict(name='Shard%02d'%i,mesh=i,translation=origin.tolist()))
    d['meshes'].append(dict(primitives=[dict(attributes=dict(POSITION=attr(verts-origin),NORMAL=attr(n.repeat(3,axis=0)),TEXCOORD_0=attr(uv)))]))
pack('Carapace.glb',d,b)


for key,digest in [('diff','220c637db6056b45e7c0a17e6ed8514e'),('nor_gl','0d244b69a346db78f06c7b76510bb640')]:
    name='rock_face_'+key+'_1k.jpg'
    (out/name).write_bytes(fetch(name,'https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/rock_face/'+name,digest))

# Tileable material channels, broad mineral coverage and distance to a fracture.
from PIL import Image
rng=np.random.default_rng(531)
n=512
grid=np.fft.fftfreq(n)
r=grid[:,None]**2+grid[None,:]**2
def cloud(freq):
    a=np.fft.ifft2(np.fft.fft2(rng.normal(size=(n,n)))*np.exp(-r*(n/freq)**2)).real
    return a/a.std()
density=cloud(7)+.57*cloud(19)+.39*cloud(41)+.26*cloud(76)+.1*cloud(134)
y,x=np.mgrid[:n,:n]/n
x=x+.006*cloud(21)+.002*cloud(100)
y=y+.006*cloud(24)+.002*cloud(96)
closest=np.ones((n,n))
second=closest.copy()
for a,b0 in rng.random((118,2)):
    d=np.hypot((x-a+.5)%1-.5,(y-b0+.5)%1-.5)
    second=np.minimum(second,np.maximum(closest,d))
    closest=np.minimum(closest,d)
image=np.stack([.5+.145*density,(second-closest)*19,.5+cloud(14)*.2],axis=-1)
Image.fromarray(np.uint8(np.clip(image,0,1)*255)).save(out/'mineral.png')
