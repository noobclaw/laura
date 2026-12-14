"""Bake via Unity's own YAML/Prefab resolver and FBX SDK in an isolated temporary project.
Python 3.12, numpy, Pillow, scipy, meshoptimizer, Unity 2022.3.62f3c1. No project scripts imported.
"""
import hashlib, base64, concurrent.futures, io, json, os, re, subprocess, sys, tarfile
from pathlib import Path
from urllib.parse import quote
import numpy as np
from PIL import Image

tmp = Path('/tmp/catunity')
project = tmp / 'project'
out = Path(__file__).resolve().parents[1] / 'src/render/unity_scenes'
repo = 'Unity-Technologies/Unity-Atrio-Demo'
scenes = dict(city='Assets/ithappy/Cartoon_City_Free/Scenes/Built-In_Scenes/Demonstration.unity',
              platformer='Assets/POLY STYLE - Platformer Starter Pack/Platformer Starter Pack_URP/Scene/DemoScene.unity',
              tinycity='Assets/Tiny_Toony_City_Demo/Scenes/Demo_Scene.unity',
              atrio='Assets/Scenes/Atrio.unity')

def download(path, url):
    if path.exists() and path.stat().st_size: return
    path.parent.mkdir(parents=True,exist_ok=True)
    part = path.with_suffix(path.suffix+'.part')
    subprocess.run(['curl','-fsSL','--max-time','110','--retry','3','--retry-all-errors',url,'-o',str(part)],check=True)
    part.replace(path)

def atrio():
    tree=tmp/'tree.json'
    download(tree,f'https://api.github.com/repos/{repo}/git/trees/main?recursive=1')
    def fetch(item):
        name=item['path']
        if '..' in Path(name).parts or not name.startswith(('Assets/Environment/',scenes['atrio'])): return
        base=name.removesuffix('.meta').lower()
        if not (base.endswith(('.unity','.prefab','.mat','.asset','.fbx')) or
                ('basecolor' in base and base.endswith(('.png','.tga','.psd')))): return
        lfs=item.get('size',0) in range(125,140) and not name.endswith('.meta')
        host='media.githubusercontent.com/media' if lfs else 'raw.githubusercontent.com'
        download(tmp/'remote'/name,f'https://{host}/{repo}/main/{quote(name)}')
    with concurrent.futures.ThreadPoolExecutor(6) as pool:
        list(pool.map(fetch,json.loads(tree.read_text())['tree']))

def unpack():
    for prefix in ('Cartoon City FREE','POLY STYLE - Platformer','Toony Tiny City Demo'):
        pkg,=Path.home().glob('Library/Unity/Asset Store-5.x/*/*/'+prefix+'*.unitypackage')
        with tarfile.open(pkg,'r:gz') as tf:
            blobs={}
            for m in tf:
                if not m.isfile() or '/' not in m.name: continue
                key,kind=m.name.split('/')[-2:]
                if kind in ('asset','asset.meta'): blobs[key,kind]=tf.extractfile(m).read()
                if kind!='pathname': continue
                path=Path(tf.extractfile(m).read().decode().splitlines()[0])
                if path.parts[0]!='Assets': continue
                if '..' in path.parts: raise ValueError(path)
                if path.suffix.lower() not in ('.fbx','.mat','.prefab','.unity','.png','.tga','.jpg','.asset'): continue
                target=project/path
                target.parent.mkdir(parents=True,exist_ok=True)
                for k,suffix in [('asset',''),('asset.meta','.meta')]:
                    Path(str(target)+suffix).write_bytes(blobs[key,k])

# Unity resolves stripped Transforms, nested PrefabInstance overrides, LOD groups,
# importer scale/axis, triangulation, split UVs and material slots before export.
EDITOR = r"""
using UnityEngine;
using UnityEditor;
using UnityEditor.SceneManagement;
using System.Collections.Generic;
using System.IO;
using System.Linq;
public static class Bake {
 [System.Serializable] class Row {
    public string name, file, mesh;
    public string[] materials;
    public float[] world;
    public int id;
 }
 public static void Run() {
    foreach(string line in File.ReadAllLines("../list")){
      string[] pair=line.Split('|');
      var scene=EditorSceneManager.OpenScene(pair[1]);
      var ids=new Dictionary<Mesh,int>();
      var skip=new HashSet<Renderer>();
      var roots=scene.GetRootGameObjects();
      foreach(var lod in roots.SelectMany(o=>o.GetComponentsInChildren<LODGroup>()))
        foreach(var l in lod.GetLODs().Skip(1)) foreach(var r in l.renderers) skip.Add(r);
      using(var log=new StreamWriter("../"+pair[0]+".jsonl"))
      using(var w=new BinaryWriter(File.Create("../"+pair[0]+".bin"))){
        foreach(var r in roots.SelectMany(o=>o.GetComponentsInChildren<MeshRenderer>())){
          if(!r.enabled || skip.Contains(r) || r.shadowCastingMode==UnityEngine.Rendering.ShadowCastingMode.ShadowsOnly) continue;
          var f=r.GetComponent<MeshFilter>();
          if(!f||!f.sharedMesh){Debug.LogWarning("MissingMesh "+r.name); continue;}
          var m=f.sharedMesh;
          var row=new Row{name=r.name,file=AssetDatabase.GetAssetPath(m),mesh=m.name,
            world=Enumerable.Range(0,16).Select(i=>r.localToWorldMatrix[i]).ToArray(),
            materials=r.sharedMaterials.Select(x=>x?AssetDatabase.GetAssetPath(x):"").ToArray()};
          if(!ids.ContainsKey(m)){
            ids[m]=ids.Count;
            w.Write(m.vertexCount); w.Write(m.subMeshCount);
            foreach(var v in m.vertices){w.Write(v.x);w.Write(v.y);w.Write(v.z);}
            var ns=m.normals;
            foreach(var v in ns.Length>0?ns:new Vector3[m.vertexCount]){w.Write(v.x);w.Write(v.y);w.Write(v.z);}
            var uv=m.uv;
            foreach(var v in uv.Length>0?uv:new Vector2[m.vertexCount]){w.Write(v.x);w.Write(v.y);}
            for(int i=0;i<m.subMeshCount;i++){
              var tris=m.GetTriangles(i);w.Write(tris.Length); foreach(int t in tris)w.Write(t);
            }
          }
          row.id=ids[m];log.WriteLine(JsonUtility.ToJson(row));
        }
      }
      Debug.Log("Exported "+pair[0]+" "+ids.Count);
    }
 }
}
"""
def export(keys):
    editor=project/'Assets/Editor/Bake.cs'
    editor.parent.mkdir(exist_ok=True,parents=True)
    editor.write_text(EDITOR)
    (project/'Packages').mkdir(exist_ok=True)
    (project/'Packages/manifest.json').write_text('{"dependencies":{"com.unity.modules.physics":"1.0.0"}}')
    (project/'ProjectSettings').mkdir(exist_ok=True)
    (project/'ProjectSettings/ProjectVersion.txt').write_text('m_EditorVersion: 2022.3.62f3c1\n')
    (tmp/'list').write_text(''.join(k+'|'+scenes[k]+'\n' for k in keys))
    unity=os.getenv('UNITY','/Applications/Unity/Hub/Editor/2022.3.62f3c1/Unity.app/Contents/MacOS/Unity')
    subprocess.run([unity,'-batchmode','-nographics','-projectPath',str(project),'-executeMethod','Bake.Run',
                    '-quit','-logFile',str(tmp/'unity.log')],check=True)

def read(key):
    meshes=[]
    with (tmp/(key+'.bin')).open('rb') as f:
        def data(n,dtype='<f4'): return np.fromfile(f,dtype,n)
        while len(info:=data(2,'<i4')):
            n,groups=info
            meshes.append((data(n*3).reshape(-1,3),data(n*3).reshape(-1,3),data(n*2).reshape(-1,2),
                           [data(data(1,'<i4')[0],'<i4').reshape(-1,3) for i in range(groups)]))
    for line in (tmp/(key+'.jsonl')).read_text().splitlines():
        r=json.loads(line)
        if re.search('TT_Citizens|/Cat_',r['file'],re.I): continue
        pos,nor,uv,faces=meshes[r['id']]
        mat=np.array(r['world']).reshape(4,4).T
        mat[0]*=-1
        # Reflect X and reverse indices for negative determinants.
        flip=np.linalg.det(mat[:3,:3])<0
        sign=-1 if flip else 1
        yield r,pos@mat[:3,:3].T+mat[:3,3],nor@np.linalg.pinv(mat[:3,:3]),uv,[t[:,::sign] for t in faces]

# Horizontal crop applies to play only, never to the rendered skyline.
# The disconnected product showcases are separate from the streets.
config={
 'city':([6,-.1,-3],1,[-28,28,-28,28],[-1,-20]),
 'tinycity':([18,0,-10],1,[-19,19,-23,22],[0,16]),
 'platformer':([64,0,-2],.72,[-32,32,-14,14],[-28,-8]),
}

def raster(v,faces,grid,x0,z0,cell):
    # Orthographic depth pass. Sample the actual triangles, including holes in
    # a single multi-island FBX. Never use the parent mesh's bounding rectangle.
    tri=v[faces]
    a,b,c=tri.transpose(1,0,2)
    ns=np.cross(b-a,c-a)
    good=ns[:,1]>.55*np.linalg.norm(ns,axis=1)+1e-7
    tri=tri[good]
    low=np.ceil((tri.min(1)[:,[0,2]]-[x0,z0])/cell-.5).astype(int).clip([0,0],grid.shape)
    high=(np.floor((tri.max(1)[:,[0,2]]-[x0,z0])/cell-.5).astype(int)+1).clip([0,0],grid.shape)
    dx,dz=(high-low).clip(0).T
    counts=dx*dz
    k=np.repeat(np.arange(len(tri)),counts)
    if not len(k):return
    offs=np.arange(len(k))-np.repeat(counts.cumsum()-counts,counts)
    i,j=low[k].T
    i=i+offs//dz[k];j=j+offs%dz[k]
    a,b,c=tri[k].transpose(1,0,2)
    u,w=b-a,c-a
    x=x0+(i+.5)*cell-a[:,0];z=z0+(j+.5)*cell-a[:,2]
    det=u[:,0]*w[:,2]-w[:,0]*u[:,2]
    s=(x*w[:,2]-z*w[:,0])/det;t=(z*u[:,0]-x*u[:,2])/det
    hit=(s>=-1e-6)&(t>=-1e-6)&(s+t<=1.000001)
    y=a[:,1]+s*u[:,1]+t*w[:,1]
    np.maximum.at(grid,(i[hit],j[hit]),y[hit])

def rectangles(grid):
    g=grid.copy()
    for i,j in zip(*np.nonzero(g)):
        v=g[i,j]
        if not v:continue
        k=i+1
        while k<g.shape[0] and g[k,j]==v:k+=1
        l=j+1
        while l<g.shape[1] and np.all(g[i:k,l]==v):l+=1
        g[i:k,j:l]=0
        yield int(i),int(j),int(k),int(l),float(v)

def collision(key,rows):
    _,scale,(x0,x1,z0,z1),pad=config[key]
    cell=.2
    size=(round((x1-x0)/cell),round((z1-z0)/cell))
    floor=np.full(size,-10.)
    boxes=[]
    def box(lo,hi,kind):
        if hi[0]<x0 or hi[2]<z0 or lo[0]>x1 or lo[2]>z1 or hi[1]<.05:return
        boxes.append([*np.round(lo,3),*np.round(hi,3),kind])
    def tiles(g,kind,base):
        for i,j,k,l,y in rectangles(g):
            box([x0+i*cell,base if base!=None else y-.16,z0+j*cell],[x0+k*cell,y,z0+l*cell],kind)
    for r,v,n,uv,groups in rows:
        m=r['mesh']
        lo,hi=v.min(0),v.max(0)
        if key=='platformer':
            for mat,f in zip(r['materials'],groups):
                name=Path(mat).stem
                # Floating pads use Props-6 even where they are part of Clone.
                if name.startswith(('Ground','Terrain')) or m.startswith('Bridge') or name=='Props-6' and m in ('Clone','C_Props_9','Props_12'):
                    if name=='Props-6':
                        mid=v[f].mean(1)
                        f=f[(mid[:,0]>5)&(mid[:,0]<19)&(mid[:,2]<-3)]
                    raster(v,f,floor,x0,z0,cell)
                if name in ('Tree-1','Tree-2','Tree-3') and m.startswith(('Tree','Clone')):
                    # Cluster the welded trunk triangles, excluding foliage slots.
                    from scipy.sparse.csgraph import connected_components
                    from scipy.sparse import coo_matrix
                    pts,inv=np.unique(v[f].reshape(-1,3).round(4),axis=0,return_inverse=True)
                    edges=inv.reshape(-1,3)
                    count,labels=connected_components(coo_matrix((np.ones(edges.size),
                        (edges.ravel(),np.roll(edges,1,axis=1).ravel())),shape=(len(pts),)*2),directed=False)
                    for i in range(count):
                        trunk=pts[labels==i]
                        if np.ptp(trunk[:,1])<.42:continue
                        foot=trunk[trunk[:,1]<trunk[:,1].min()+.38]
                        a,b=foot.min(0),foot.max(0)
                        b[1]=min(a[1]+1.7,trunk[:,1].max())
                        if max((b-a)[[0,2]])<1.2:box(a,b,'slender')
            continue
        if key=='atrio':continue
        if m.startswith(('road_','Set_B','Sidewalk','Asphalt')):
            f=np.concatenate(groups)
            raster(v,f[v[f,1].max(1)<.26],floor,x0,z0,cell)
        elif 'Building' in m or m.startswith(('Bock','Box','Dumpster','Fountain','Stairs')):
            # Vertical slices separate setbacks, joined town blocks and roof steps.
            g=np.zeros(size)
            raster(v,np.concatenate(groups),g,x0,z0,cell)
            if 'Building' in m or m.startswith('Bock'):
                from scipy.ndimage import binary_fill_holes
                # intersect the street facade at chest height
                from PIL import ImageDraw
                mask=Image.new('1',size)
                draw=ImageDraw.Draw(mask)
                for tri in v[np.concatenate(groups)]:
                    if tri[:,1].min()>=1 or tri[:,1].max()<1:continue
                    pts=[]
                    for a,b in zip(tri,tri[[1,2,0]]):
                        if (a[1]<1)!=(b[1]<1):
                            p=a+(b-a)*((1-a[1])/(b[1]-a[1]))
                            pts.append(((p[0]-x0)/cell,(p[2]-z0)/cell))
                    draw.line(pts,fill=1,width=1)
                solid=binary_fill_holes(np.array(mask).T)
                roof=np.maximum(3.1,np.round(g/1.5)*1.5)
                tiles(np.where(solid,roof,0),'building',0)
            else:
                tiles(np.where(g>.26,np.round(g*5)/5,0),'prop',.15 if key=='tinycity' else 0)
        elif re.match(r'Car_\d+$|Futuristic_Car_1$|Van$|Car2_Body',m):
            split=hi[1]*.60
            cab=v[v[:,1]>split+.07]
            box([lo[0],0,lo[2]],[hi[0],split,hi[2]],'car')
            box([cab[:,0].min(),split,cab[:,2].min()],[cab[:,0].max(),hi[1],cab[:,2].max()],'car')
        elif m.startswith(('Palm','Spotlight','traffic','Signboard','Bush','Trash')):
            foot=v[v[:,1]<lo[1]+.5]
            a,b=foot.min(0),foot.max(0)
            b[1]=min(hi[1],2.2)
            box(a,b,'slender' if not m.startswith('Trash') else 'prop')
        elif m.startswith('Bus'):
            box([lo[0],hi[1]-.16,lo[2]],hi,'canopy')
    if key=='atrio':
        atrio_collision(rows,floor,box,tiles,x0,z0,cell)
    elif key=='platformer':
        floor[floor<.55]=-10
        floor=np.round(floor*10)/10
        tiles(np.maximum(floor,0),'island',-2)
    else:
        floor=np.round(floor*20)/20
        tiles(np.maximum(floor,0),'curb',-.2)
    # Seal open ends of disconnected street meshes, keeping the original outline.
    if key=='tinycity':
        tiles(np.where(floor<-.5,12.,0.),'limit',-2)
    return dict(bounds=dict(x0=x0,x1=x1,z0=z0,z1=z1),seed=pad,boxes=boxes)

def material(path,guids):
    if not path or not (project/path).is_file():return None,[1]*3,[1,1,0,0]
    s=(project/path).read_text()
    parent=re.search(r'm_Parent: .*guid: (\w+)',s)
    if parent and parent[1] in guids:s+='\n'+guids[parent[1]].read_text()
    matches=re.findall(r'- (\S+):\s+m_Texture: \{.*?guid: (\w+).*?\}\s+m_Scale: \{x: (.*?), y: (.*?)\}\s+m_Offset: \{x: (.*?), y: (.*?)\}',s)
    color=re.search(r'- _(?:BaseColor|Color): \{r: (.*?), g: (.*?), b: (.*?),',s)
    rgb=list(map(float,color.groups())) if color else [1]*3
    if 'AlphaWeightedVertexBlend' in path:matches.sort(key=lambda m:m[0]!='_Layer1ColorMap')
    for field,guid,*st in matches:
        if guid in guids and (field in ('_BaseMap','_MainTex','_BaseColorMap') or 'BaseColor' in guids[guid].name):
            return guids[guid],rgb,list(map(float,st))
    return None,rgb,[1,1,0,0]

def enc(a):return base64.b64encode(a.tobytes()).decode()
def write(key,rows,plan):
    guids={}
    for f in (project/'Assets').rglob('*.meta'):
        src=f.with_suffix('')
        if src.is_file() and src.suffix.lower() in ('.png','.tga','.jpg','.psd','.mat'):
            guids[re.search(r'guid: (\w+)',f.read_text())[1]]=src
    mats={m:material(m,guids) for r,*_ in rows for m in r['materials']}
    images=list(dict.fromkeys([None]+[a[0] for a in mats.values()]))
    side=int(np.ceil(np.sqrt(len(images))))
    res=1024 if side<=4 else 512
    atlas=Image.new('RGBA',(side*res,side*res),'white')
    for i,img in enumerate(images[1:],1):
        with Image.open(img) as tex:
            tex=tex.convert('RGBA')
            if not re.search('leaf|tree|creeper|plant|graffiti',img.name,re.I):tex.putalpha(255)
            atlas.paste(tex.resize((res,res),Image.Resampling.LANCZOS),(i%side*res,i//side*res))
    buf=io.BytesIO();atlas.save(buf,'WEBP',quality=93,method=4)
    parts=[];idx=[];chunks=[];offset=0;start=0
    for r,v,n,uv,groups in rows:
        for j,f in enumerate(groups):
            if not len(f):continue
            mat=r['materials'][min(j,len(r['materials'])-1)] if r['materials'] else ''
            img,rgb,st=mats.get(mat,(None,[1]*3,[1,1,0,0]))
            used,local=np.unique(f,return_inverse=True)
            pos=v[used];normal=n[used];tex=uv[used]*st[:2]+st[2:]
            local=local.reshape(-1,3)
            if key=='atrio':
                pos,normal,tex,local=reduce_mesh(r,j,pos,normal,tex,local)
            if not len(local):continue
            a,b,c=pos[local].transpose(1,0,2)
            cross=np.cross(b-a,c-a)
            wrong=(cross*normal[local].sum(1)).sum(1)<0
            local[wrong]=local[wrong,::-1]
            normal=normal/np.maximum(1e-8,np.linalg.norm(normal,axis=1,keepdims=True))
            parts.append(np.column_stack([pos,normal,tex,np.tile([*rgb,images.index(img)],(len(pos),1))]))
            idx.append(local+offset);offset+=len(pos)
            chunks.append([start,start+local.size,*pos.min(0).round(3),*pos.max(0).round(3)])
            start+=local.size
    p=np.concatenate(parts)
    sources=sorted({r['file'] for r,*_ in rows if r['file'].lower().endswith('.fbx')})
    binary=0
    for src in sources:
        with (project/src).open('rb') as f:header=f.read(24)
        if header.startswith(b'Kaydara FBX Binary'):binary+=1
        elif not header.startswith(b'; FBX'):raise ValueError('Invalid FBX '+src)
    scene_hash=hashlib.sha256((project/scenes[key]).read_bytes()).hexdigest()
    data=dict(plan,source=scenes[key],sceneHash=scene_hash,binary=binary,prefabs=(project/scenes[key]).read_text().count('\nPrefabInstance:'),
              meshes=len(rows),fbx=[Path(src).name for src in sources],
              textures=[i.name for i in images[1:]],triangles=start//3)
    print(key,{k:v for k,v in data.items() if k not in ('boxes','fbx')},'boxes',len(plan['boxes']))
    (tmp/(key+'.plan')).write_text(json.dumps(data))
    pack=dict(atlas='data:image/webp;base64,'+enc(np.frombuffer(buf.getvalue(),np.uint8)),side=side,
              xyz=enc(np.rint(p[:,:3]*1000).astype('<i4')),normals=enc(np.rint(p[:,3:6]*127).astype('i1')),
              uv=enc(p[:,6:8].astype('<f4')),tint=enc(np.column_stack([np.round(np.clip(p[:,8:11],0,1)*255),p[:,11]]).astype('u1')),
              faces=enc(np.concatenate(idx).astype('<u4')),chunks=chunks)
    (out/(key+'.js')).write_text('SG.unityPacks.'+key+'='+json.dumps(pack,separators=(',',':'))+';\n')

def bake(key):
    center,scale,*_=config[key]
    rows=[]
    for r,v,n,u,f in read(key):
        if 'shadowcaster' in r['mesh'].lower() or not any(r['materials']) and key=='atrio':continue
        if key=='city' and v[:,0].max()<-80:continue
        if key=='tinycity' and v[:,1].min()>10 and (v[:,0].min()>48 or v[:,2].max()<-60):continue
        rows.append((r,(v-center)*scale,n,u,f))
    out.mkdir(exist_ok=True)
    write(key,rows,collision(key,rows))

def plans(keys):
    obj=','.join(json.dumps(k)+':'+(tmp/(k+'.plan')).read_text() for k in keys)
    (out/'plans.js').write_text('(typeof module==="object"?module.exports:window.SG).layouts={'+obj+'};\n')

def stage_atrio():
    import shutil
    for src in (tmp/'remote/Assets').rglob('*'):
        if src.is_file() and src.suffix!='.part':
            dst=project/src.relative_to(tmp/'remote')
            dst.parent.mkdir(parents=True,exist_ok=True)
            shutil.copyfile(src,dst)

config['atrio']=([0,0,0],1,[-11.25,11.25,-12.5,12.5],[0,8])
def atrio_collision(rows,floor,box,tiles,x0,z0,cell):
    for r,v,n,u,f in rows:
        m=r['mesh'].lower()
        lo,hi=v.min(0),v.max(0)
        if lo[1]>5:continue
        if m=='geo_floorsegment' and abs(hi[1])<.02:
            raster(v,np.concatenate(f),floor,x0,z0,cell)
        elif m=='geo_staircase_03' and lo[1]<1:
            # Sample at the middle of each tread to avoid handrail geometry.
            steps=np.zeros((26,1))
            raster(v,np.concatenate(f),steps,lo[0],(lo[2]+hi[2])/2,.2)
            for i,h in enumerate(steps[:,0]):
                if .1<h<4.1:
                    box([lo[0]+.2*i,0,lo[2]],[lo[0]+.2*(i+1),round(h*3)/3,hi[2]],'stair')
        elif 'floor' in m and 3.9<hi[1]<4.1 and lo[1]>3:
            box(lo,hi,'deck')
        elif 'wallsegment' in m or 'apartmentdoor_door' in m or 'entrancedoor' in m:
            box(lo,hi,'building')
        elif m in ('geo_column_low','geo_column','geo_pillar_01'):
            # Separate the narrow posts underneath the arch.
            lower=v[v[:,1]<lo[1]+1.6]
            axis=0 if hi[0]-lo[0]>hi[2]-lo[2] else 2
            for side in [-1,1]:
                part=lower[(lower[:,axis]-(hi[axis]+lo[axis])/2)*side>=0]
                if len(part):
                    a,b=part.min(0),part.max(0);b[1]=hi[1];box(a,b,'building')
        elif re.match('geo_(pot0|stool|sidetable|box0|fountainstatue|easel)',m):
            box(lo,hi,'prop' if hi[1]<2.25 else 'slender')
        elif 'bannistertoprail' in m and hi[1]<5.25:
            lo[1]=4;box(lo,hi,'rail')

    # No invisible walking surface beyond the lower floor. Keep the +4 m deck clear.
    tiles(np.where(floor<-.5,3.7,0.),'limit',-2)

def reduce_mesh(r,j,pos,nor,uv,faces):
    import meshoptimizer as simp
    name=r['mesh'].lower()
    # Preserve the complete roof, gallery and stairs, including their undersides.
    if re.search('roof|bannister|rail|balluster|beam|wood|stair|floor|arch',name):
        return pos,nor,uv,faces

    # Only known foliage cards may use the area-based fallback below.
    if not re.fullmatch(r'moss|blob|leaf(?:_v\d+)?|ivycreeper_\d+|geo_creeper\d+(?:_creeper_\d+_\d+)?',name):
        # Keep source indices across UV/normal seams and lock open edges so
        # adjacent material groups cannot pull apart. The target is a soft limit.
        target=max(10,int(np.ceil(len(faces)*.55)))
        if len(faces)<=target:return pos,nor,uv,faces
        indices=faces.astype(np.uint32).ravel()
        dest=np.empty_like(indices)
        count=simp.simplify(dest,indices,pos.astype('f'),target_index_count=target*3,
                            target_error=.012,options=simp.SIMPLIFY_LOCK_BORDER)
        if count<target*3 or count==len(indices):return pos,nor,uv,faces
        used,local=np.unique(dest[:count],return_inverse=True)
        return pos[used],nor[used],uv[used],local.reshape(-1,3)

    ratio=.058 if name.startswith('ivycreeper') else .048 if name.startswith('leaf') else .021
    target=max(10,int(len(faces)*ratio))
    if len(faces)<=target:return pos,nor,uv,faces

    # Quadric-error reduction on welded positions. Transfer UVs from the
    # closest matching source corners, preferring the same normal at seams.
    from scipy.spatial import cKDTree
    welded,inv=np.unique(pos.round(5),axis=0,return_inverse=True)
    vertices=welded
    indices=inv.ravel()[faces].astype(np.uint32).ravel()
    dest=np.empty_like(indices)
    count=simp.simplify(dest,indices,welded.astype('f'),target_index_count=target*3,target_error=.012)
    tri=dest[:count].reshape(-1,3)
    if len(tri)<3:vertices,tri=pos,faces
    if len(tri)>target*1.3:
        # Disconnected leaf cards resist edge collapse.
        a,b,c=vertices[tri].transpose(1,0,2)
        area=np.linalg.norm(np.cross(b-a,c-a),axis=1)
        tri=tri[np.argsort(area)[-target:]]
    a,b,c=vertices[tri].transpose(1,0,2)
    normal=np.cross(b-a,c-a)
    normal/=np.maximum(np.linalg.norm(normal,axis=1,keepdims=True),1e-9)
    pts=vertices[tri.ravel()]
    ns=np.repeat(normal,3,axis=0)
    unit=nor/np.maximum(np.linalg.norm(nor,axis=1,keepdims=True),1e-9)
    _,ids=cKDTree(np.column_stack((pos,unit*.07))).query(np.column_stack((pts,ns*.07)))
    return pts,ns,uv[ids],np.arange(len(pts)).reshape(-1,3)

if __name__=='__main__':
    keys=list(scenes)
    if '--bake-only' not in sys.argv:
        unpack()
        atrio()
        stage_atrio()
        export(keys)
    for key in keys:bake(key)
    plans(keys)
