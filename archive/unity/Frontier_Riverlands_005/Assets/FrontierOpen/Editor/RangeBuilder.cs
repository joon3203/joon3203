using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.SceneManagement;
using UnityEngine.Rendering;
using System.Collections.Generic;
using static UnityEngine.Mathf;

namespace Frontier.Hike {
 public static class RangeBuilder {
  const string command="Frontier/05  Open the Valley";
  static readonly Vector3 U=Vector3.up;
  static readonly Vector3 north=new Vector3(-23,14,109), east=new Vector3(92,17,54);
  static readonly Vector3 watch=new Vector3(167,37,148), ruins=new Vector3(-157,30,-75), port=new Vector3(108,11,-154);
  static readonly Vector3 westBank=new Vector3(-3,10.5f,1),eastBank=new Vector3(33,10.5f,1);
  static readonly Vector3[] route={new Vector3(-14,0,-43),new Vector3(-5,0,-13),westBank,eastBank,east,watch,new Vector3(37,0,151),new Vector3(-10,0,151),north,new Vector3(-91,0,64),ruins,new Vector3(-75,0,-152),new Vector3(-24,0,-165),new Vector3(42,0,-165),port,new Vector3(86,0,-66),eastBank};
  static readonly Vector3[] pads={east, north, watch, ruins, port, westBank,eastBank,new Vector3(-24,12,-165),new Vector3(42,12,-165),new Vector3(-10,14,151),new Vector3(37,14,151)};
  static float Ease(float a,float b,float t)=>SmoothStep(0,1,InverseLerp(a,b,t));
  static float River(float z)=>12+9*Sin(z*.072f)+3*Sin(z*.18f)+Ease(65,100,Abs(z))*14*Sin(z*.044f);
  static float Edge(float x,float z)=>Max(Abs(x),Abs(z));
  static float Trail(float x,float z){
   float best=10000;
   for(int i=1;i<route.Length;i++){
    Vector3 a=route[i-1],b=route[i];
    float dx=b.x-a.x,dz=b.z-a.z;
    float u=Clamp01(((x-a.x)*dx+(z-a.z)*dz)/(dx*dx+dz*dz));
    float vx=x-a.x-u*dx,vz=z-a.z-u*dz;
    best=Min(best,vx*vx+vz*vz);
   }
   return Sqrt(best);
  }
  static float Height(float x,float z,float old){
   float e=Edge(x,z),river=Abs(x-River(z));
   float h=old;
   if(e>60){
    float n=PerlinNoise(x*.012f+20,z*.012f+20);
    float outer=9+19*n+3*Sin(x*.06f+z*.027f)+1.1f*Sin(z*.18f)*Cos(.11f*x);
    outer+=18*Ease(60,170,-x)*Ease(-110,30,z)+20*Ease(56,165,x)*Ease(60,135,z);
    outer+=Ease(204,255,e)*(8+19*n);
    outer=Lerp(2.5f,outer,Ease(3,Max(13,(outer-2)*1.85f),river));
    h=Lerp(h,outer,Ease(60,84,e));
   }
   foreach(var p in pads){
    float d=Edge(x-p.x,z-p.z);
    if(d>42)continue;
    float a=p.y>25?9:5;
    float b=p.y>25?40:19;
    float weight=1-Ease(a,b,d);
    if(river<9)weight*=Ease(5,9,river);
    h=Lerp(h,p.y,weight);
   }
   if(z>25&&z<61&&x>20&&x<92){
    float t=InverseLerp(22,92,x),dz=Abs(z-Lerp(33,54,t));
    h=Min(h,Lerp(Lerp(33.5f,17,t)-.8f*(1-Ease(.88f,1,t)),60,Ease(3,15,dz)));
   }
   if(z>45&&z<109&&Abs(x+23)<13){
    float t=InverseLerp(43.52f,109,z);
    h=Min(h,Lerp(Lerp(33.5f,14,t)-.7f*(1-Ease(.9f,1,t)),58,Ease(3,13,Abs(x+23))));
   }
   if(Abs(z-1)<8&&x>=-3&&x<=33)h=Min(h,Lerp(10.5f,55,Ease(3,8,Abs(z-1))));
   if((Abs(z+165)<7&&x>=-24&&x<=42)||(Abs(z-151)<7&&x>=-10&&x<=37))h=Min(h,Lerp(Abs(z+165)<7?12:14,58,Ease(3,7,Min(Abs(z+165),Abs(z-151)))));
   return Clamp(h,0,63);
  }
  static void Land(Terrain land,Renderer stream,Shader riverShader,string dir){
   var old=land.terrainData;var saved=old.GetHeights(0,0,257,257);
   var data=new TerrainData{heightmapResolution=1025,size=new Vector3(512,64,512),alphamapResolution=1024};
   AssetDatabase.CreateAsset(data,dir+"/Range.asset");
   data.terrainLayers=old.terrainLayers;
   var h=new float[1025,1025];var map=new float[1024,1024,3];var depth=new Color32[1024*1024];
   var original=old.GetAlphamaps(0,0,256,256);
   for(int j=0;j<=1024;j++)for(int i=0;i<=1024;i++){
    float x=i*.5f-256,z=j*.5f-256;
    int a=Clamp(i-384,0,256),b=Clamp(j-384,0,256);
    float y=Height(x,z,saved[b,a]*64);
    h[j,i]=y/64;
    if(i==1024||j==1024)continue;
    byte value=(byte)RoundToInt(255*Clamp01((5-y)/2.5f));
    depth[1024*j+i]=new Color32(value,value,value,255);
    float inner=1-Ease(57,64,Edge(x,z));
    float tint=Ease(.19f,.78f,PerlinNoise(x*.043f+20,z*.043f+20)+.12f*Sin(.037f*x));
    float sand=Max(1-Ease(5.8f,9,Abs(x-River(z))),1-Ease(.98f,2,Trail(x,z)));
    float yellow=Lerp(tint,original[Min(b,255),Min(a,255),1],inner);
    sand=Max(sand,inner*original[Min(b,255),Min(a,255),2]);
    map[j,i,0]=(1-sand)*(1-yellow);map[j,i,1]=yellow*(1-sand);map[j,i,2]=sand;
   }
   data.SetHeights(0,0,h);data.SetAlphamaps(0,0,map);
   land.terrainData=data;land.GetComponent<TerrainCollider>().terrainData=data;
   land.transform.position=new Vector3(-256,0,-256);land.name="01   Riverlands 512 m";land.Flush();
   var tex=new Texture2D(1024,1024,TextureFormat.RGBA32,false,true){wrapMode=TextureWrapMode.Clamp};
   tex.SetPixels32(depth);tex.Apply(false,false);AssetDatabase.CreateAsset(tex,dir+"/RiverDepth.asset");
   var mat=new Material(riverShader);mat.SetTexture("_MainTex",tex);mat.SetTexture("_SkyArt",stream.sharedMaterial.GetTexture("_SkyArt"));
   AssetDatabase.CreateAsset(mat,dir+"/River.mat");stream.sharedMaterial=mat;
   stream.transform.localScale=Vector3.one*51.2f;
  }
  // One mesh for the timber, tile, trim and trail markers. Separate smooth colliders for the deck.
  sealed class Carpentry {
   public Transform root; public Terrain land;
   List<Vector3> v=new List<Vector3>();List<Color32> c=new List<Color32>();List<int> ids=new List<int>();
   public Color32 wood=new Color32(154,91,50,255),ink=new Color32(65,49,49,255),brass=new Color32(243,179,64,255),jade=new Color32(35,130,136,255),red=new Color32(207,58,34,255);
   public float Floor(Vector3 p)=>land.SampleHeight(p);
   public void Box(Vector3 p,Vector3 size,Quaternion q){
    var child=new GameObject("Walkable");child.transform.SetParent(root,false);child.transform.SetPositionAndRotation(p,q);
    child.AddComponent<BoxCollider>().size=size;
   }
   void Face(Vector3 a,Vector3 b,Vector3 d,Vector3 e,Color32 color){
    int k=v.Count;v.Add(a);v.Add(b);v.Add(d);v.Add(e);
    for(int i=0;i<4;i++)c.Add(color);
    ids.AddRange(new[]{k,k+1,k+2,k,k+2,k+3});
   }
   public void Beam(Vector3 a,Vector3 b,float w,float h,Color32 color){
    var dir=b-a;if(dir.sqrMagnitude<.00001f)return;
    var q=Quaternion.LookRotation(dir,Abs(dir.normalized.y)>.99f?Vector3.forward:U);
    var x=q*Vector3.right*w*.5f;var y=q*U*h*.5f;
    Face(a-x+y,a+x+y,b+x+y,b-x+y,color);
    Color32 dark=(Color)color*.78f;
    Face(a-x-y,a+x-y,b+x-y,b-x-y,dark);
    foreach(int s in new[]{-1,1})Face(a+x*s-y,b+x*s-y,b+x*s+y,a+x*s+y,dark);
    foreach(var o in new[]{a,b})Face(o-x-y,o+x-y,o+x+y,o-x+y,dark);
   }
   public void Deck(Vector3 a,Vector3 b,float width,bool legs=true){
    Vector3 dir=(b-a).normalized;float length=Vector3.Distance(a,b);
    var q=Quaternion.LookRotation(dir);var right=q*Vector3.right;var up=q*U;
    Box((a+b)/2-up*.14f,new Vector3(width,.28f,length+.11f),q);
    int n=CeilToInt(length/.57f);
    for(int i=0;i<n;i++){
     var mid=Vector3.Lerp(a,b,(i+.5f)/n)-up*.09f;
     Beam(mid-dir*(length/n*.5f),mid+dir*(length/n*.5f),width,.17f,i%3==1?new Color32(178,111,64,255):wood);
    }
    if(!legs)return;
    foreach(int sign in new[]{-1,1}){
     var side=right*sign*(width*.5f-.10f);
     Beam(a+side-U*.32f,b+side-U*.32f,.27f,.46f,ink);
     var a1=a+dir*1.7f+side;var b1=b-dir*1.7f+side;
     Beam(a1+U,b1+U,.14f,.13f,red);Beam(a1+U*.46f,b1+U*.46f,.08f,.08f,ink);
     Box((a1+b1)*.5f+U*.49f,new Vector3(.16f,1.05f,length-3.4f),q);
     int count=CeilToInt(length/3.2f);
     for(int j=0;j<=count;j++){
      var p=Vector3.Lerp(a1,b1,j/(float)count);
      Beam(p-U*.24f,p+U*1.14f,.18f,.18f,ink);
      Beam(p+U*1.14f,p+U*1.27f,.23f,.23f,brass);
      if(j%2==0&&p.y-Floor(p)>.5f){
       var low=new Vector3(p.x,Floor(p)-.36f,p.z);
       Beam(low,p,.42f,.42f,wood);
       Box((low+p)*.5f-U*.21f,new Vector3(.38f,p.y-low.y,.38f),Quaternion.identity);
       Beam(Vector3.Lerp(low,p,.6f),p+dir*(j==count?-2:2)-U*.31f,.21f,.24f,wood);
      }
     }
    }
   }
   public void Signal(Vector3 p){
    Beam(p-U*.3f,p+U*4,.12f,.12f,ink);
    Beam(p+U*3.9f,p+U*4.24f,.18f,.18f,brass);
    for(int j=0;j<6;j++){
     Vector3 u=p+U*(3.77f+.13f*Sin(j))+Vector3.right*.29f*j;
     Vector3 w=p+U*(3.77f+.13f*Sin(j+1))+Vector3.right*.29f*(j+1);
     Face(u,w,w-U*(.76f-j*.103f),u-U*(.86f-j*.103f),red);
    }
   }
   public void Beacon(Vector3 p,int count,float radius){
    for(int i=0;i<count;i++){
     float a=2*PI*i/count;
     if(i==0||i==count/2)continue;
     var q=p+new Vector3(Sin(a),0,Cos(a))*radius;
     float height=3+1.6f*Sin(a*3+1);
     if(p.y>32)height=1.15f;
     Beam(q-U*.3f,q+U*height,.41f,.41f,jade);
     Beam(q+U*height,q+U*(height+.24f),.55f,.55f,brass);
     Box(q+U*height*.5f,new Vector3(.4f,height,.4f),Quaternion.identity);
    }
   }
   public void Finish(string dir,Material mat){
    var mesh=new Mesh{name="Paths",indexFormat=IndexFormat.UInt32};
    mesh.SetVertices(v);mesh.SetColors(c);mesh.SetTriangles(ids,0);mesh.RecalculateBounds();
    AssetDatabase.CreateAsset(mesh,dir+"/Paths.asset");
    root.gameObject.AddComponent<MeshFilter>().sharedMesh=mesh;
    var rend=root.gameObject.AddComponent<MeshRenderer>();rend.sharedMaterial=mat;rend.shadowCastingMode=ShadowCastingMode.Off;
   }
  }
  static bool ClearPath(Vector3 p)=>Trail(p.x,p.z)<3.4f ||
    (Abs(p.x+23)<3.7f&&p.z>42)||(p.x>13&&Abs(p.z-33-.3f*(p.x-22))<4.5f);
  static void Replant(Transform grove,Terrain land,string dir){
   var removed=new HashSet<int>();
   foreach(string id in new[]{"Trees","Flowers","Grasses","CanopyShade"}){
    var part=grove.Find(id);if(!part)continue;
    var filter=part.GetComponent<MeshFilter>();var src=filter.sharedMesh;
    if(!src.isReadable)continue;
    var v=src.vertices;var centers=new List<Vector4>();src.GetUVs(2,centers);
    bool shade=id=="CanopyShade";
    if(!shade&&(centers.Count!=v.Length||v.Length%4!=0))continue;
    var m=Object.Instantiate(src);
    if(shade){
     for(int i=0;i<v.Length;i++){
      var p=part.TransformPoint(v[i]);p.y=land.SampleHeight(p)+.078f;
      v[i]=part.InverseTransformPoint(p);
     }
    }else{
     for(int i=0;i<v.Length;i+=4){
      Vector3 p=part.TransformPoint((Vector3)centers[i]);
      if(id=="Trees"&&ClearPath(p))removed.Add(i/4);
      float dy=land.SampleHeight(p)-p.y;
      for(int j=i;j<i+4;j++){v[j]+=U*dy;centers[j]+=new Vector4(0,dy,0,0);}
     }
     m.SetUVs(2,centers);
    }
    m.vertices=v;
    if(shade||id=="Trees"){
     var ids=new List<int>(src.triangles);
     ids.RemoveAll(k=>removed.Contains(k/(shade?64:4)));
     m.SetTriangles(ids,0);
    }
    m.RecalculateBounds();var bounds=m.bounds;bounds.Expand(24);m.bounds=bounds;
    AssetDatabase.CreateAsset(m,dir+"/"+id+".asset");filter.sharedMesh=m;
   }
  }
  static void Forest(Terrain land,Transform root,Material mat,string dir){
   var rng=new System.Random(6221);
   float R(float a,float b)=>Lerp(a,b,(float)rng.NextDouble());
   for(int j=-4;j<4;j++)for(int i=-4;i<4;i++){
    if((j==-1||j==0)&&(i==-1||i==0))continue;
    var v=new List<Vector3>();var uv=new List<Vector2>();var attr=new List<Vector4>();var pivots=new List<Vector4>();var ids=new List<int>();
    var chunk=new GameObject($"Grove {i} {j}");chunk.transform.SetParent(root,false);
    for(int n=0;n<1450;n++){
     float x=i*64+R(.1f,63.9f),z=j*64+R(.1f,63.9f);
     bool tree=n<145;
     if(Edge(x,z)>250||Abs(x-River(z))<7||Trail(x,z)<(tree?4:1.22f))continue;
     if(Abs(x+23)<4&&z<112&&z>60||Abs(z-54)<14&&x<94&&x>61)continue;
     bool skip=false;
     foreach(var site in pads)if(Edge(x-site.x,z-site.z)<(tree?10:5)){skip=true;break;}
     if(skip)continue;
     float noise=PerlinNoise(x*.03f+17,z*.03f+10);
     if(tree&&noise<R(.29f,.83f)||!tree&&noise<.28f)continue;
     var ground=new Vector3(x,0,z);ground.y=land.SampleHeight(ground);
     if(ground.y<5.45f)continue;
     float h=tree?R(3.4f,9):R(.32f,.85f);
     float width=h*R(.88f,1.14f);
     int type=tree?(R(0,1)<(z>58 ? 0.69f:.28f)?1:0):(R(0,1)<.85f?0:1);
     float u=tree?(type==0 ? 0.28f:.36f):.5f;
     bool flip=R(0,1)<.5f;if(flip)u=1-u;
     var data=new Vector4(type,tree?1:0,R(.74f,1.14f),h*(tree ? 0.009f:.185f));
     int k=v.Count;
     for(int t=0;t<4;t++){
      int right=t==1||t==2?1:0;
      float off=(right-u)*width;
      v.Add(ground+Vector3.right*off+U*h*((t>1?1:0)-(tree ? 0.046f:.125f)));
      uv.Add(new Vector2(flip?1-right:right,t>1?1:0));attr.Add(data);
      pivots.Add(new Vector4(x,ground.y,z,off));
     }
     ids.AddRange(new[]{k,k+1,k+2,k,k+2,k+3});
     if(tree){
      var trunk=chunk.AddComponent<CapsuleCollider>();
      trunk.center=ground+U*1.36f;trunk.height=3.5f;trunk.radius=Clamp(width*.042f,.12f,.44f);
     }
    }
    if(v.Count==0){Object.DestroyImmediate(chunk);continue;}
    var mesh=new Mesh{name=chunk.name};
    mesh.SetVertices(v);mesh.SetUVs(0,uv);mesh.SetUVs(1,attr);mesh.SetUVs(2,pivots);mesh.SetTriangles(ids,0);
    mesh.RecalculateBounds();var bounds=mesh.bounds;bounds.Expand(23);mesh.bounds=bounds;
    AssetDatabase.CreateAsset(mesh,dir+"/"+chunk.name+".asset");
    chunk.AddComponent<MeshFilter>().sharedMesh=mesh;
    var renderer=chunk.AddComponent<MeshRenderer>();renderer.sharedMaterial=mat;renderer.shadowCastingMode=ShadowCastingMode.Off;
   }
  }
  static GameObject Find(Scene scene,string id){
   foreach(var g in scene.GetRootGameObjects())if(g.name==id)return g;
   return null;
  }
  static void Alert(string t)=>EditorUtility.DisplayDialog("Frontier 05",t,"OK");
  [MenuItem(command,true)]static bool Available()=>!EditorApplication.isPlayingOrWillChangePlaymode;
  [MenuItem(command)]static void Build(){
   var scene=SceneManager.GetActiveScene();
   var shader=AssetDatabase.LoadAssetAtPath<Shader>("Assets/FrontierOpen/Estuary.shader");
   if(scene.name!="SurveyWalk"||SceneManager.sceneCount!=1||!Find(scene,"08   Surveyor")||
     !Find(scene,"06   Waterworks")||!Find(scene,"05   Summer meadow")||!Find(scene,"02   Stream")){
    Alert("Open SurveyWalk.unity from step 04 alone, outside Play mode.");return;
   }
   if(!shader||ShaderUtil.ShaderHasError(shader)){Alert("Check Estuary.shader import in Console.");return;}
   var old=Find(scene,"08   Surveyor").GetComponent<SurveyorWalk>();
   if(!old||!old.land||old.land.terrainData.heightmapResolution!=257||old.land.terrainData.alphamapResolution!=256||
      old.land.terrainData.alphamapLayers!=3){Alert("Requires the original 128 m SurveyWalk terrain.");return;}
   if(!EditorSceneManager.SaveCurrentModifiedScenesIfUserWantsTo())return;
   var dir=AssetDatabase.GUIDToAssetPath(AssetDatabase.CreateFolder("Assets","FrontierRange"));
   if(string.IsNullOrEmpty(dir))return;
   string path=dir+"/Riverlands.unity";
   if(!EditorSceneManager.SaveScene(scene,path,true))return;
   var copy=EditorSceneManager.OpenScene(path,OpenSceneMode.Single);
   try{
    EditorUtility.DisplayProgressBar("Frontier 05","Building 512 m valley",.1f);
    old=Find(copy,"08   Surveyor").GetComponent<SurveyorWalk>();
    var land=old.land;var cam=old.view;
    var river=Find(copy,"02   Stream").GetComponent<Renderer>();
    Land(land,river,shader,dir);
    Physics.SyncTransforms();
    var grove=Find(copy,"05   Summer meadow").transform;
    Replant(grove,land,dir);
    var material=grove.Find("Trees").GetComponent<Renderer>().sharedMaterial;
    EditorUtility.DisplayProgressBar("Frontier 05","Connecting forest trails",.48f);
    Forest(land,new GameObject("09   Outer woods").transform,material,dir);
    EditorUtility.DisplayProgressBar("Frontier 05","Making crossings",.76f);
    var group=new GameObject("10   Crossings");
    var w=new Carpentry{root=group.transform,land=land};
    var sun=new Vector3(9,33.5f,29.44f);
    var junction=new Vector3(-23,33.5f,43.52f);
    var bend=new Vector3(22,33.5f,33);
    w.Deck(westBank,eastBank,4.6f);
    w.Deck(pads[7],pads[8],4.6f);
    w.Deck(pads[9],pads[10],4.6f);
    w.Deck(new Vector3(-54,33.5f,57.16f),new Vector3(15.7f,33.5f,26.492f),4.1f,false);
    w.Deck(junction,north,4.4f);
    w.Deck(new Vector3(13,33.5f,27.68f),bend,4.2f);
    w.Deck(bend,east,4.4f);
    foreach(var p in new[]{east,north,westBank,eastBank,pads[7],pads[8],pads[9],pads[10]})w.Signal(p+Vector3.right*2.7f+Vector3.forward*2.7f);
    // The original gables have no walkable floor; use the continuous beam above.
    foreach(float x in new[]{-34f,-12f})foreach(float a in new[]{-1.94f,1.94f})foreach(float b in new[]{-1.45f,1.45f})
     w.Box(new Vector3(x+a+.44f*b,34.68f,29-.44f*(x+a-10)+b),new Vector3(.34f,2.36f,.34f),Quaternion.identity);
    foreach(float x in new[]{-34f,-12f})w.Box(new Vector3(x,36.02f,29-.44f*(x-10)),new Vector3(5.6f,.38f,4.6f),Quaternion.Euler(0,23.75f,0));
    w.Beacon(ruins,16,7);w.Beacon(watch,10,6);w.Beacon(port,8,5);
    foreach(var p in new[]{ruins,watch,port}){
     w.Signal(p+new Vector3(2,0,1));
     for(int j=0;j<32;j++){
      float a=j*PI/16,b=(j+1)*PI/16;
      w.Beam(p+new Vector3(3*Cos(a),.065f,3*Sin(a)),p+new Vector3(3*Cos(b),.065f,3*Sin(b)),.16f,.055f,w.brass);
     }
    }
    // Detail from the existing pavilion is reused as a roof on the eastern pass.
    var works=Find(copy,"06   Waterworks").transform;
    var stone=works.Find("Stone").GetComponent<Renderer>().sharedMaterial;
    var source=works.Find("Sun").GetComponent<MeshFilter>().sharedMesh;
    if(source.isReadable){
     var sv=source.vertices;var sc=source.colors32;
     var d=new List<Vector3>();var c=new List<Color32>();var ids=new List<int>();
     for(int j=0;j+2<sv.Length;j+=3){
      if(sv[j].x< -19||sv[j].x> -5)continue;
      for(int k=j;k<j+3;k++){ids.Add(d.Count);d.Add((sv[k]-new Vector3(-12,33.31f,38.68f))*1.55f);c.Add(sc[k]);}
     }
     if(d.Count>0){
      var roof=new Mesh();roof.SetVertices(d);roof.SetColors(c);roof.SetTriangles(ids,0);
      AssetDatabase.CreateAsset(roof,dir+"/Lantern.asset");
      var lookout=new GameObject("East observatory");lookout.transform.position=watch;
      lookout.AddComponent<MeshFilter>().sharedMesh=roof;
      lookout.AddComponent<MeshRenderer>().sharedMaterial=stone;
      lookout.AddComponent<MeshCollider>().sharedMesh=roof;
     }
    }
    // A shallow collision floor permits crossings away from bridges.
    var ford=new GameObject("11   Wade");ford.transform.position=U*3.77f;
    ford.AddComponent<BoxCollider>().size=new Vector3(512,1,512);
    w.Finish(dir,stone);
    // Clear existing trunk colliders directly in the bridge approaches.
    var trunks=Find(copy,"07   Tree trunks");
    if(trunks)foreach(var t in trunks.GetComponents<CapsuleCollider>()){
     Vector3 p=trunks.transform.TransformPoint(t.center);
     if(ClearPath(p))Object.DestroyImmediate(t);
     else {p.y=land.SampleHeight(p)+1.25f;t.center=trunks.transform.InverseTransformPoint(p);}
    }
    var walk=old.gameObject.AddComponent<RangeWalk>();
    walk.land=land;walk.view=cam;walk.joints=old.joints;walk.footShade=old.footShade;
    walk.model=old.model;walk.sensitivity=old.sensitivity;
    walk.stations=new[]{old.transform.position,westBank,east,sun,new Vector3(-34,33.5f,48.36f),north,watch,ruins,port,new Vector3(21,33.5f,32.41f)};
    walk.road=route;
    Object.DestroyImmediate(old);
    cam.farClipPlane=680;
    RenderSettings.fogStartDistance=50;RenderSettings.fogEndDistance=238;
    EditorSceneManager.MarkSceneDirty(copy);AssetDatabase.SaveAssets();
    if(EditorSceneManager.SaveScene(copy))Debug.Log("FRONTIER 05 | "+path+" | M map, E record, G glide");
    else Alert("Save this scene manually as Riverlands.");
   }finally{EditorUtility.ClearProgressBar();}
  }
 }
}
