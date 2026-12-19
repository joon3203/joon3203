using System.IO;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.SceneManagement;

namespace Frontier.Tools
{
 public static class Waterworks
 {
  const string Menu="Frontier/03  Create Waterworks";
  const string Root="Assets/FrontierFalls/";
  static readonly string[] meshNames={"Stone","Sun","Crags","Plunge","Spray"};
  static readonly string[] shaderNames={"Masonry","Cascade","Mist","Watershed","Blades"};
  static GameObject FindRoot(Scene scene,string label){
   foreach(var o in scene.GetRootGameObjects())if(o.name==label)return o;
   return null;
  }
  static Mesh ReadMesh(TextAsset file){
   byte[] bytes=file.bytes;
   int count=bytes.Length/24;
   if(count<3||bytes.Length%72!=0||count>500000)throw new InvalidDataException(file.name);
   var v=new Vector3[count];var uv=new Vector2[count];var colors=new Color32[count];var ids=new int[count];
   using(var r=new BinaryReader(new MemoryStream(bytes))){
    for(int i=0;i<count;i++){
     v[i]=new Vector3(r.ReadSingle(),r.ReadSingle(),r.ReadSingle());
     uv[i]=new Vector2(r.ReadSingle(),r.ReadSingle());
     colors[i]=new Color32(r.ReadByte(),r.ReadByte(),r.ReadByte(),r.ReadByte());ids[i]=i;
    }
   }
   var m=new Mesh{name=file.name,indexFormat=count>65535?IndexFormat.UInt32:IndexFormat.UInt16};
   m.vertices=v;m.uv=uv;m.colors32=colors;m.triangles=ids;m.RecalculateBounds();
   return m;
  }
  static Texture2D Shore(Terrain terrain){
   const int n=512;
   var tex=new Texture2D(n,n,TextureFormat.RGBA32,false,true){name="Water Depth",wrapMode=TextureWrapMode.Clamp};
   var c=new Color32[n*n];
   var h=terrain.terrainData;
   for(int z=0;z<n;z++)for(int x=0;x<n;x++){
    float bed=h.GetInterpolatedHeight((x+.5f)/n,(z+.5f)/n)+terrain.transform.position.y;
    byte d=(byte)Mathf.RoundToInt(255*Mathf.Clamp01((5-bed)/2.5f));
    c[z*n+x]=new Color32(d,d,d,255);
   }
   tex.SetPixels32(c);tex.Apply(false,false);return tex;
  }
  // Only adjust the original camera-facing meadow cards on the new scene.
  static void OpenSightline(GameObject group,string dir,Vector3 eye){
   foreach(string s in new[]{"Grasses","Flowers"}){
    var part=group.transform.Find(s);
    if(!part||!part.TryGetComponent<MeshFilter>(out var filter))continue;
    var src=filter.sharedMesh;
    if(!src||!src.isReadable||src.vertexCount%4!=0||src.name!=s)continue;
    var clone=Object.Instantiate(src);
    var pts=clone.vertices;
    for(int i=0;i<pts.Length;i+=4){
     Vector3 foot=Vector3.Lerp(pts[i],pts[i+3],.125f);
     var pivot=(foot+Vector3.Lerp(pts[i+1],pts[i+2],.125f))*.5f;
     float dist=Vector3.Distance(pivot,eye);
     float scale=Mathf.Lerp(.42f,1f,Mathf.SmoothStep(0,1,Mathf.InverseLerp(3,17,dist)));
     for(int j=i;j<i+4;j++)pts[j]=pivot+(pts[j]-pivot)*scale;
    }
    clone.vertices=pts;clone.RecalculateBounds();clone.name=s+" View";
    AssetDatabase.CreateAsset(clone,dir+"/"+s+".asset");filter.sharedMesh=clone;
   }
  }
  static void Blades(Terrain land,Transform root,Material mat,string dir){
   var rng=new System.Random(3308);
   float Range(float a,float b)=>Mathf.Lerp(a,b,(float)rng.NextDouble());
   var v=new System.Collections.Generic.List<Vector3>();
   var colors=new System.Collections.Generic.List<Color32>();
   var indices=new System.Collections.Generic.List<int>();
   for(int patch=0;patch<1600;patch++){
    float z=Range(-46,-27),x=Range(-25,7);
    float trail=-9+5*Mathf.Sin(.094f*z+2.4f);
    if(Mathf.Abs(x-trail)<1.3f || Mathf.PerlinNoise(14+x*.27f,20+z*.27f)<.32f)continue;
    float height=Range(.19f,.45f);
    for(int leaf=0;leaf<9;leaf++){
     var q=new Vector3(x+Range(-.34f,.34f),0,z+Range(-.34f,.34f));
     q.y=land.SampleHeight(q)+land.transform.position.y-.045f;
     float a=Range(0,6.28318f),h=height*Range(.64f,1.2f);
     var width=new Vector3(Mathf.Cos(a),0,Mathf.Sin(a))*Range(.019f,.04f);
     var lean=new Vector3(-Mathf.Sin(a)+.35f,0,Mathf.Cos(a))*h*.54f;
     int k=v.Count;
     var mid=q+Vector3.up*h*.59f+lean*.34f;
     v.Add(q-width);v.Add(q+width);v.Add(mid-width*.74f);v.Add(mid+width*.74f);v.Add(q+lean+Vector3.up*h);
     var baseColor=new Color32(86,117,50,0);
     var midColor=new Color32(158,177,69,78);
     colors.Add(baseColor);colors.Add(baseColor);colors.Add(midColor);colors.Add(midColor);
     colors.Add(new Color32((byte)rng.Next(188,253),216,113,255));
     indices.AddRange(new[]{k,k+1,k+2,k+2,k+1,k+3,k+2,k+3,k+4});
    }
   }
   var mesh=new Mesh{name="Blade clusters",indexFormat=IndexFormat.UInt32};
   mesh.SetVertices(v);mesh.SetColors(colors);mesh.SetTriangles(indices,0);
   mesh.RecalculateBounds();AssetDatabase.CreateAsset(mesh,dir+"/Blades.asset");
   var go=new GameObject("Near grass");go.transform.SetParent(root,false);
   go.AddComponent<MeshFilter>().sharedMesh=mesh;
   var r=go.AddComponent<MeshRenderer>();r.sharedMaterial=mat;r.shadowCastingMode=ShadowCastingMode.Off;
  }
  static void Tell(string text){EditorUtility.DisplayDialog("Frontier 03",text,"OK");}
  [MenuItem(Menu,true)] static bool Enabled()=>!EditorApplication.isPlayingOrWillChangePlaymode;
  [MenuItem(Menu)] static void Build(){
   var scene=SceneManager.GetActiveScene();
   if(scene.name!="Meadow"||SceneManager.sceneCount!=1||
    !FindRoot(scene,"05   Summer meadow")||!FindRoot(scene,"02   Stream")||
    !FindRoot(scene,"Main Camera")||!FindRoot(scene,"01   Meadow   ·   128 m")){
    Tell("Open the original Meadow.unity (step 02) alone. Keep the original root names.");return;
   }
   var sky=AssetDatabase.LoadAssetAtPath<Texture2D>("Assets/FrontierStart/Sky.png");
   if(!sky){Tell("Missing Assets/FrontierStart/Sky.png");return;}
   var files=new TextAsset[meshNames.Length];var shaders=new Shader[shaderNames.Length];
   for(int i=0;i<files.Length;i++){
    files[i]=AssetDatabase.LoadAssetAtPath<TextAsset>(Root+meshNames[i]+".bytes");
    if(!files[i]||files[i].bytes.Length%72!=0){Tell("Missing or invalid geometry: "+meshNames[i]);return;}
   }
   for(int i=0;i<shaders.Length;i++){
    shaders[i]=AssetDatabase.LoadAssetAtPath<Shader>(Root+shaderNames[i]+".shader");
    if(!shaders[i]||ShaderUtil.ShaderHasError(shaders[i])){Tell("Check shader in Console: "+shaderNames[i]);return;}
   }
   if(!EditorSceneManager.SaveCurrentModifiedScenesIfUserWantsTo())return;
   string dir=AssetDatabase.GUIDToAssetPath(AssetDatabase.CreateFolder("Assets","FrontierWaterworks"));
   if(string.IsNullOrEmpty(dir))return;
   string path=dir+"/Waterworks.unity";
   if(!EditorSceneManager.SaveScene(scene,path,true))return;
   var copy=EditorSceneManager.OpenScene(path,OpenSceneMode.Single);
   var cam=FindRoot(copy,"Main Camera").GetComponent<Camera>();
   var land=FindRoot(copy,"01   Meadow   ·   128 m").GetComponent<Terrain>();
   var stream=FindRoot(copy,"02   Stream").GetComponent<Renderer>();
   if(!cam||!land||!stream){Tell("Missing camera, terrain or water renderer.");return;}
   var group=new GameObject("06   Waterworks");
   var materials=new Material[shaders.Length];
   for(int i=0;i<shaders.Length;i++){
    materials[i]=new Material(shaders[i]);
    AssetDatabase.CreateAsset(materials[i],dir+"/"+shaderNames[i]+".mat");
   }
   var texture=Shore(land);AssetDatabase.CreateAsset(texture,dir+"/Depth.asset");
   materials[3].SetTexture("_MainTex",texture);materials[3].SetTexture("_SkyArt",sky);
   EditorUtility.SetDirty(materials[3]);stream.sharedMaterial=materials[3];
   for(int i=0;i<files.Length;i++){
    var m=ReadMesh(files[i]);AssetDatabase.CreateAsset(m,dir+"/"+meshNames[i]+".asset");
    var o=new GameObject(meshNames[i]);o.transform.SetParent(group.transform,false);
    o.AddComponent<MeshFilter>().sharedMesh=m;
    var mr=o.AddComponent<MeshRenderer>();mr.sharedMaterial=materials[i<3?0:i-2];
    mr.shadowCastingMode=ShadowCastingMode.Off;mr.receiveShadows=false;
   }
   cam.transform.SetPositionAndRotation(new Vector3(-10,27,-48),Quaternion.Euler(6,4,0));
   cam.fieldOfView=53.13f;
   Blades(land,group.transform,materials[4],dir);
   OpenSightline(FindRoot(copy,"05   Summer meadow"),dir,cam.transform.position);
   EditorSceneManager.MarkSceneDirty(copy);AssetDatabase.SaveAssets();
   if(EditorSceneManager.SaveScene(copy))Debug.Log("FRONTIER 03 | "+path+" | Game view 16:9");
   else Tell("Save Waterworks manually.");
  }
 }
}
