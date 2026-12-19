using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.SceneManagement;
using UnityEngine.Rendering;
using System.Collections.Generic;
namespace Frontier.Tools {
 public static class FrontierTrim {
  const string Command="Frontier/03  Make Meadow Lite";
  static Transform Group(Scene scene){
   foreach(var go in scene.GetRootGameObjects())
    if(go.name=="05   Summer meadow")return go.transform;
   return null;
  }
  static bool Valid(Transform group){
   if(!group)return false;
   foreach(string key in new[]{"Grasses","Flowers"}){
    var part=group.Find(key);
    if(!part||!part.GetComponent<MeshFilter>()||!part.GetComponent<MeshRenderer>())return false;
    var m=part.GetComponent<MeshFilter>().sharedMesh;
    if(!m||!m.isReadable||m.vertexCount%4!=0||m.uv.Length!=m.vertexCount)return false;
    var extra=new List<Vector4>();m.GetUVs(1,extra);
    if(extra.Count!=m.vertexCount)return false;
   }
   return true;
  }
  [MenuItem(Command,true)] static bool Enabled()=>!EditorApplication.isPlayingOrWillChangePlaymode;
  [MenuItem(Command)] static void Run(){
   var scene=SceneManager.GetActiveScene();
   if(scene.name!="Meadow"||SceneManager.sceneCount!=1||!Valid(Group(scene))||!Camera.main){
    EditorUtility.DisplayDialog("Frontier","Open the original Meadow.unity from step 02 alone. Check Grasses, Flowers and Main Camera.","OK");return;
   }
   if(!EditorSceneManager.SaveCurrentModifiedScenesIfUserWantsTo())return;
   string dir=AssetDatabase.GUIDToAssetPath(AssetDatabase.CreateFolder("Assets","FrontierLiteScene"));
   if(string.IsNullOrEmpty(dir))return;
   var path=dir+"/MeadowLite.unity";
   if(!EditorSceneManager.SaveScene(scene,path,true))return;
   var copy=EditorSceneManager.OpenScene(path,OpenSceneMode.Single);
   var root=Group(copy);
   if(!Valid(root)||!Camera.main)return;
   var meter=new GameObject("06   Performance").AddComponent<FrontierMeter>();
   meter.original=new GameObject("Original tufts");
   meter.trimmed=new GameObject("Lite tufts");
   meter.original.transform.SetParent(root,false);meter.trimmed.transform.SetParent(root,false);
   var cam=Camera.main.transform;
   foreach(string key in new[]{"Grasses","Flowers"}){
    var part=root.Find(key);
    part.SetParent(meter.original.transform,true);
    var src=part.GetComponent<MeshFilter>().sharedMesh;
    var v=src.vertices;var u=src.uv;var extra=new List<Vector4>();src.GetUVs(1,extra);
    var verts=new List<Vector3>();var uv=new List<Vector2>();var data=new List<Vector4>();var idx=new List<int>();
    var random=new System.Random(key=="Flowers"?446:787);
    var kept=new List<int>();
    meter.initialCount+=v.Length/4;
    for(int k=0;k<v.Length;k+=4){
     var p=part.TransformPoint((v[k]+v[k+1])*.5f);
     var offset=p-cam.position;float d=offset.magnitude;
     float forward=Vector3.Dot(cam.forward,offset);
     float side=Mathf.Abs(Vector3.Dot(cam.right,offset));
     if(d<3.8f||forward<0||side>forward*1.15f+2||d>72)continue;
     float chance=d<15 ? 0.31f:d<33 ? 0.37f:d<50 ? 0.18f:.065f;
     if(d<11&&side<forward*.38f)chance*=.38f;
     if(key=="Flowers")chance*=1.42f;
     if(random.NextDouble()<chance)kept.Add(k);
    }
    kept.Sort((a,b)=>(part.TransformPoint(v[a])-cam.position).sqrMagnitude.CompareTo((part.TransformPoint(v[b])-cam.position).sqrMagnitude));
    foreach(int k in kept){
     int j=verts.Count;
     var basePos=(v[k]+v[k+1])*.5f;
     var center=Vector3.Lerp(basePos,(v[k+2]+v[k+3])*.5f,.125f);
     float scale=Mathf.Lerp(.60f,.96f,Mathf.InverseLerp(4,24,Vector3.Distance(cam.position,part.TransformPoint(basePos))));
     for(int n=k;n<k+4;n++){
      verts.Add(meter.trimmed.transform.InverseTransformPoint(part.TransformPoint(center+(v[n]-center)*scale)));
      var attr=extra[n];attr.w*=scale;data.Add(attr);uv.Add(u[n]);
     }
     idx.AddRange(new[]{j,j+1,j+2,j,j+2,j+3});
    }
    meter.remaining+=kept.Count;
    var m=new Mesh{name=key+"Lite",indexFormat=verts.Count>65535?IndexFormat.UInt32:IndexFormat.UInt16};
    m.SetVertices(verts);m.SetUVs(0,uv);m.SetUVs(1,data);m.SetTriangles(idx,0);m.RecalculateBounds();
    AssetDatabase.CreateAsset(m,dir+"/"+m.name+".asset");
    var go=new GameObject(m.name);go.transform.SetParent(meter.trimmed.transform,false);
    go.AddComponent<MeshFilter>().sharedMesh=m;
    var r=go.AddComponent<MeshRenderer>();r.sharedMaterial=part.GetComponent<MeshRenderer>().sharedMaterial;
    r.shadowCastingMode=ShadowCastingMode.Off;r.receiveShadows=false;
   }
   meter.original.SetActive(false);EditorUtility.SetDirty(meter);
   AssetDatabase.SaveAssets();EditorSceneManager.MarkSceneDirty(copy);
   if(EditorSceneManager.SaveScene(copy))Debug.Log($"Frontier Lite | tufts {meter.initialCount} -> {meter.remaining} | {path}");
  }
 }
}
