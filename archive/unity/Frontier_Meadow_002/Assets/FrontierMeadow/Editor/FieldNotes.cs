using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.SceneManagement;
using System.Collections.Generic;
using static UnityEngine.Mathf;

namespace Frontier.Tools {
 public static class FieldNotes {
  const string Root="Assets/FrontierMeadow/";
  const string Menu="Frontier/02  Create Meadow Copy";
  static float River(float z)=>12+9*Sin(.072f*z)+3*Sin(.18f*z);
  static float Road(float z)=>-9+5*Sin(.094f*z+2.4f);
  sealed class Batch {
   public List<Vector3> pos=new List<Vector3>();
   public List<Vector2> uv=new List<Vector2>();
   public List<Vector4> attr=new List<Vector4>();
   public List<int> ids=new List<int>();
   public void Quad(Vector3 a,Vector3 b,Vector3 c,Vector3 d,Vector4 data,bool flip=false){
    int k=pos.Count;
    pos.Add(a);pos.Add(b);pos.Add(c);pos.Add(d);
    int u=flip?1:0;
    uv.Add(new Vector2(u,0));uv.Add(new Vector2(1-u,0));uv.Add(new Vector2(1-u,1));uv.Add(new Vector2(u,1));
    for(int i=0;i<4;i++)attr.Add(data);
    ids.Add(k);ids.Add(k+1);ids.Add(k+2);ids.Add(k);ids.Add(k+2);ids.Add(k+3);
   }
   public void Store(Transform root,Material mat,string dir,string name){
    if(pos.Count==0)return;
    var m=new Mesh{name=name,indexFormat=IndexFormat.UInt32};
    m.SetVertices(pos);m.SetUVs(0,uv);m.SetUVs(1,attr);m.SetTriangles(ids,0);m.RecalculateBounds();
    AssetDatabase.CreateAsset(m,dir+"/"+name+".asset");
    var go=new GameObject(name);go.transform.SetParent(root,false);
    go.AddComponent<MeshFilter>().sharedMesh=m;
    var rend=go.AddComponent<MeshRenderer>();rend.sharedMaterial=mat;
    rend.shadowCastingMode=ShadowCastingMode.Off;rend.receiveShadows=false;
   }
  }
  static void Populate(Terrain land,Camera cam,Material leaf,Material shade,string dir) {
   var rng=new System.Random(5351);
   float R(float a,float b)=>Lerp(a,b,(float)rng.NextDouble());
   Vector3 Ground(float x,float z)=>new Vector3(x,land.SampleHeight(new Vector3(x,0,z))+land.transform.position.y,z);
   var group=new GameObject("05   Summer meadow");
   var trees=new Batch();var blooms=new Batch();var grass=new Batch();var shadows=new Batch();
   var centers=new List<Vector3>();
   void Plant(float x,float z,int type,float h){
    var p=Ground(x,z);
    bool tree=type<2;
    var right=Vector3.Cross(Vector3.up,p-cam.transform.position).normalized;
    float w=h*R(.84f,1.17f);
    bool flip=R(0,1)<.5f;
    float pivot=tree?(type==0 ? 0.28f:.36f):.5f;
    if(flip)pivot=1-pivot;
    var a=p-right*w*pivot-Vector3.up*h*(tree ? 0.046f:.125f);
    var b=a+right*w;
    var up=Vector3.up*h;
    var data=new Vector4(type%2,tree?1:0,R(.73f,1.1f),h*(tree ? 0.009f:.185f));
    (tree?trees:type==3?blooms:grass).Quad(a,b,b+up,a+up,data,flip);
    if(!tree)return;
    centers.Add(p);
    const int n=7;
    int start=shadows.pos.Count;
    for(int j=0;j<=n;j++)for(int i=0;i<=n;i++){
     float u=(float)i/n,v=(float)j/n;
     var s=Ground(x+(u-.34f)*w*.94f,z+(v-.56f)*w*.69f);
     shadows.pos.Add(s+Vector3.up*.078f);shadows.uv.Add(new Vector2(u,v));shadows.attr.Add(Vector4.zero);
     if(i*j==0)continue;
     int k=start+j*(n+1)+i;
     shadows.ids.AddRange(new[]{k,k-1,k-n-2,k,k-n-2,k-n-1});
    }
   }
   for(int i=0;i<1450;i++){
    float x=R(-56,56),z=R(-37,57);
    float d=Abs(x-River(z));
    if(d<8 || (z<18 && Abs(x-Road(z))<3.4f))continue;
    if(z<6 && x> -19 && x<12)continue;
    if(z< -23 && x> -26 && x<16)continue;
    if(z<36 && d>13 && Abs(x)<28 && R(0,1)<.97f)continue;
    if(PerlinNoise(40+x*.066f,53+z*.066f)<.47f)continue;
    var p=Ground(x,z);
    if(centers.Exists(t=>(p-t).sqrMagnitude<16))continue;
    Plant(x,z,R(0,1)<(z>25 ? 0.66f:.27f)?1:0,R(3.6f,7.9f));
   }
   for(int i=0;i<31500;i++){
    bool near=i<11000;
    float z=near?R(-48,-18):R(-48,56);
    float x=near?R(-37,24):R(-58,58);
    float bank=Abs(x-River(z));
    if(bank<6.4f || (z<17&&Abs(x-Road(z))<R(.75f,1.55f)))continue;
    float mask=PerlinNoise(15+x*.14f,12+z*.14f);
    if(bank>9 && mask<R(.04f,.65f))continue;
    bool flower=mask>.54f && R(0,1)<.19f;
    Plant(x,z,flower?3:2,R(.26f,.76f)*(bank<9?1.6f:1f));
   }
   trees.Store(group.transform,leaf,dir,"Trees");grass.Store(group.transform,leaf,dir,"Grasses");
   blooms.Store(group.transform,leaf,dir,"Flowers");shadows.Store(group.transform,shade,dir,"CanopyShade");
   Debug.Log($"Frontier 02 | {centers.Count} trees, {(grass.pos.Count+blooms.pos.Count)/4} tufts");
  }
  [MenuItem(Menu,true)] static bool CanCreate()=>!EditorApplication.isPlayingOrWillChangePlaymode;
  [MenuItem(Menu)] static void Create(){
   var scene=SceneManager.GetActiveScene();
   var leaf=AssetDatabase.LoadAssetAtPath<Shader>(Root+"Leaves.shader");
   var shade=AssetDatabase.LoadAssetAtPath<Shader>(Root+"Shade.shader");
   var atlas=AssetDatabase.LoadAssetAtPath<Texture2D>(Root+"Grove.png");
   if(scene.name!="FirstValley" || SceneManager.sceneCount!=1 || !Camera.main || !Terrain.activeTerrain ||
    !leaf||!shade||!atlas||ShaderUtil.ShaderHasError(leaf)||ShaderUtil.ShaderHasError(shade)){
    EditorUtility.DisplayDialog("Frontier","Open FirstValley alone in Edit mode. Check the Camera, Terrain and FrontierMeadow imports.","OK");return;
   }
   if(!EditorSceneManager.SaveCurrentModifiedScenesIfUserWantsTo())return;
   var dir=AssetDatabase.GUIDToAssetPath(AssetDatabase.CreateFolder("Assets","FrontierField"));
   if(string.IsNullOrEmpty(dir))return;
   string path=dir+"/Meadow.unity";
   if(!EditorSceneManager.SaveScene(scene,path,true))return;
   var copy=EditorSceneManager.OpenScene(path,OpenSceneMode.Single);
   var terrain=Terrain.activeTerrain;
   var cam=Camera.main;
   if(!terrain||!cam||cam.gameObject.scene!=copy||terrain.gameObject.scene!=copy){
    Debug.LogError("Frontier: check camera and terrain in copy.");return;
   }
   var mat=new Material(leaf);mat.SetTexture("_MainTex",atlas);
   var dark=new Material(shade);
   AssetDatabase.CreateAsset(mat,dir+"/Leaves.mat");AssetDatabase.CreateAsset(dark,dir+"/Shade.mat");
   RenderSettings.fog=true;RenderSettings.fogMode=FogMode.Linear;
   RenderSettings.fogStartDistance=47;RenderSettings.fogEndDistance=181;
   RenderSettings.fogColor=new Color(.62f,.79f,.91f);
   cam.transform.SetPositionAndRotation(new Vector3(-10,26,-48),Quaternion.Euler(10,14,0));
   cam.fieldOfView=53;
   Populate(terrain,cam,mat,dark,dir);
   EditorSceneManager.MarkSceneDirty(copy);AssetDatabase.SaveAssets();
   if(EditorSceneManager.SaveScene(copy))Debug.Log("Frontier 02 | "+path);
  }
 }
}
