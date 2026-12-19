using System.IO;
using System.Collections.Generic;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.SceneManagement;
using UnityEngine.Rendering;

namespace Frontier.Hike {
 public static class HikeBuilder {
  const string MenuPath="Frontier/04  Create Surveyor Walk";
  const string Root="Assets/FrontierSurvey/";
  static readonly string[] Names={"Hip","Coat","Neck","L Thigh","L Shin","L Boot","L Shoulder","L Elbow","L Palm","R Thigh","R Shin","R Boot","R Shoulder","R Elbow","R Palm","Ribbon 1","Ribbon 2","Ribbon 3","Ribbon 4","Ribbon 5","Ribbon 6"};
  static GameObject Find(Scene s,string name){
   foreach(GameObject go in s.GetRootGameObjects())if(go.name==name)return go;
   return null;
  }
  static Vector3 Read3(BinaryReader r)=>new Vector3(r.ReadSingle(),r.ReadSingle(),r.ReadSingle());
  static void Rig(SurveyorWalk walk,TextAsset file,Material ink,string dir){
   var player=walk.transform;
   var visual=new GameObject("Indigo · rigged surveyor");
   visual.transform.SetParent(player,false);
   var skin=visual.AddComponent<SkinnedMeshRenderer>();walk.model=skin;
   using(var r=new BinaryReader(new MemoryStream(file.bytes))){
    int nb=r.ReadInt32(),nv=r.ReadInt32(),nt=r.ReadInt32();
    if(nb!=Names.Length||nv!=13896||nt!=22764)throw new InvalidDataException("Surveyor mesh version mismatch");
    var bones=new Transform[nb];var bind=new Matrix4x4[nb];
    for(int i=0;i<nb;i++){
     int parent=r.ReadInt32();var pos=Read3(r);
     var b=new GameObject(Names[i]).transform;
     b.SetParent(parent<0?player:bones[parent],false);
     b.position=player.TransformPoint(pos);
     bones[i]=b;bind[i]=b.worldToLocalMatrix*visual.transform.localToWorldMatrix;
    }
    var v=new Vector3[nv];var colors=new Color32[nv];var weights=new BoneWeight[nv];
    for(int i=0;i<nv;i++){
     v[i]=Read3(r);colors[i]=new Color32(r.ReadByte(),r.ReadByte(),r.ReadByte(),r.ReadByte());
     int a=r.ReadByte(),b=r.ReadByte();float w=r.ReadSingle();
     weights[i]=w>.5f?new BoneWeight{boneIndex0=b,weight0=w,boneIndex1=a,weight1=1-w}:
                       new BoneWeight{boneIndex0=a,weight0=1-w,boneIndex1=b,weight1=w};
    }
    var idx=new int[nt*3];for(int i=0;i<idx.Length;i++)idx[i]=r.ReadInt32();
    var m=new Mesh{name="Surveyor"};
    m.vertices=v;m.colors32=colors;m.triangles=idx;m.bindposes=bind;m.boneWeights=weights;
    m.RecalculateNormals();m.RecalculateBounds();
    AssetDatabase.CreateAsset(m,dir+"/Surveyor.asset");
    skin.sharedMesh=m;skin.bones=bones;skin.rootBone=bones[0];
    skin.localBounds=new Bounds(Vector3.zero,new Vector3(3,4,3));
    skin.quality=SkinQuality.Bone2;skin.sharedMaterial=ink;
    skin.shadowCastingMode=ShadowCastingMode.Off;
    walk.joints=bones;
   }
  }
  static void Shade(SurveyorWalk walk,Material mat,string dir){
   var o=new GameObject("Contact shade");
   var m=new Mesh{name="Footprint"};
   m.vertices=new[]{new Vector3(-.48f,0,-.34f),new Vector3(.48f,0,-.34f),new Vector3(.48f,0,.34f),new Vector3(-.48f,0,.34f)};
   m.uv=new[]{Vector2.zero,Vector2.right,Vector2.one,Vector2.up};m.triangles=new[]{0,1,2,0,2,3};
   AssetDatabase.CreateAsset(m,dir+"/Shadow.asset");
   o.AddComponent<MeshFilter>().sharedMesh=m;var rr=o.AddComponent<MeshRenderer>();
   rr.sharedMaterial=mat;rr.shadowCastingMode=ShadowCastingMode.Off;
   walk.footShade=o.transform;o.transform.position=walk.transform.position+Vector3.up*.04f;
  }
  static void Grove(Transform group,Material mat,string dir,Transform walls){
   foreach(var name in new[]{"Trees","Grasses","Flowers"}){
    var part=group.Find(name);
    if(!part)continue;
    var filter=part.GetComponent<MeshFilter>();
    var original=filter.sharedMesh;
    if(!original.isReadable||original.vertexCount%4!=0)continue;
    var m=Object.Instantiate(original);
    var v=m.vertices;var uv=m.uv;var extra=new List<Vector4>();m.GetUVs(1,extra);
    if(extra.Count!=v.Length)continue;
    var centers=new List<Vector4>(v.Length);
    for(int i=0;i<v.Length;i+=4){
     var axis=v[i+1]-v[i];float width=axis.magnitude;
     var h=v[i+3]-v[i];
     bool tree=name=="Trees";
     float pivot=tree?(extra[i].x<.5f ? 0.28f:.36f):.5f;
     if(uv[i].x>.5f)pivot=1-pivot;
     var p=v[i]+axis*pivot+h*(tree ? 0.046f:.125f);
     for(int k=0;k<4;k++){
      float signed=((k==1||k==2)?1-pivot:-pivot)*width;
      centers.Add(new Vector4(p.x,p.y,p.z,signed));
     }
     if(tree){
      var col=walls.gameObject.AddComponent<CapsuleCollider>();
      col.center=walls.InverseTransformPoint(part.TransformPoint(p+Vector3.up*1.25f));
      col.height=3.4f;col.radius=Mathf.Clamp(width*.046f,.13f,.45f);
     }
    }
    m.SetUVs(2,centers);
    var bounds=m.bounds;bounds.Expand(24);m.bounds=bounds;
    AssetDatabase.CreateAsset(m,dir+"/"+name+"Orbit.asset");
    filter.sharedMesh=m;part.GetComponent<MeshRenderer>().sharedMaterial=mat;
   }
  }
  static void Alert(string msg)=>EditorUtility.DisplayDialog("Frontier 04",msg,"OK");
  [MenuItem(MenuPath,true)] static bool CanBuild()=>!EditorApplication.isPlayingOrWillChangePlaymode;
  [MenuItem(MenuPath)] static void Create(){
   var scene=SceneManager.GetActiveScene();
   if(scene.name!="Waterworks"||SceneManager.sceneCount!=1||!Find(scene,"06   Waterworks")||
    !Find(scene,"05   Summer meadow")||!Find(scene,"01   Meadow   ·   128 m")||!Find(scene,"Main Camera")){
    Alert("Open Waterworks.unity alone, outside Play mode. Do not rename the scene objects.");return;
   }
   var file=AssetDatabase.LoadAssetAtPath<TextAsset>(Root+"Surveyor.bytes");
   var atlas=AssetDatabase.LoadAssetAtPath<Texture2D>("Assets/FrontierMeadow/Grove.png");
   if(!file||!atlas){Alert("Check Surveyor.bytes and the step 02 Grove texture.");return;}
   string[] names={"Ink","Footfall","Orbit"};var shaders=new Shader[3];
   for(int i=0;i<3;i++){
    shaders[i]=AssetDatabase.LoadAssetAtPath<Shader>(Root+names[i]+".shader");
    if(!shaders[i]||ShaderUtil.ShaderHasError(shaders[i])){Alert("Check Console: "+names[i]);return;}
   }
   if(!EditorSceneManager.SaveCurrentModifiedScenesIfUserWantsTo())return;
   string dir=AssetDatabase.GUIDToAssetPath(AssetDatabase.CreateFolder("Assets","FrontierWalk"));
   if(string.IsNullOrEmpty(dir))return;
   string path=dir+"/SurveyWalk.unity";
   if(!EditorSceneManager.SaveScene(scene,path,true))return;
   var copy=EditorSceneManager.OpenScene(path,OpenSceneMode.Single);
   var cam=Find(copy,"Main Camera").GetComponent<Camera>();
   var land=Find(copy,"01   Meadow   ·   128 m").GetComponent<Terrain>();
   if(!cam||!land||!land.GetComponent<TerrainCollider>()){Alert("Missing TerrainCollider or Camera");return;}
   var materials=new Material[3];
   for(int i=0;i<3;i++){
    materials[i]=new Material(shaders[i]);
    if(i==2)materials[i].SetTexture("_MainTex",atlas);
    AssetDatabase.CreateAsset(materials[i],dir+"/"+names[i]+".mat");
   }
   var walls=new GameObject("07   Tree trunks");
   Grove(Find(copy,"05   Summer meadow").transform,materials[2],dir,walls.transform);
   var works=Find(copy,"06   Waterworks");
   foreach(var name in new[]{"Stone","Crags"}){
    var t=works.transform.Find(name);
    if(!t||t.GetComponent<Collider>())continue;
    var mesh=t.GetComponent<MeshFilter>().sharedMesh;
    t.gameObject.AddComponent<MeshCollider>().sharedMesh=mesh;
   }
   var avatar=new GameObject("08   Surveyor");
   const float z=-43f;
   var pos=new Vector3(-9+5*Mathf.Sin(.094f*z+2.4f),0,z);
   pos.y=land.SampleHeight(pos)+land.transform.position.y+.08f;
   avatar.transform.position=pos;
   var cc=avatar.AddComponent<CharacterController>();
   cc.height=1.84f;cc.center=new Vector3(0,.92f,0);cc.radius=.295f;
   cc.skinWidth=.032f;cc.stepOffset=.28f;cc.slopeLimit=49;cc.minMoveDistance=0;
   var walk=avatar.AddComponent<SurveyorWalk>();walk.view=cam;walk.land=land;
   cam.nearClipPlane=.075f;
   Rig(walk,file,materials[0],dir);Shade(walk,materials[1],dir);
   EditorSceneManager.MarkSceneDirty(copy);
   AssetDatabase.SaveAssets();
   if(EditorSceneManager.SaveScene(copy)){
    Selection.activeGameObject=avatar;
    Debug.Log("FRONTIER 04 | "+path+" | Play, click Game. WASD / Shift / Space / V / R / Esc");
   } else Alert("Save the SurveyWalk scene manually.");
  }
 }
}
