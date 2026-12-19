using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.Rendering.Universal;
using UnityEditor;
using UnityEditor.SceneManagement;
using static UnityEngine.Mathf;

namespace Frontier.Tools
{
    public static class FirstValley
    {
        const string Root = "Assets/FrontierStart/";
        const string Menu = "Frontier/01  Create First Valley";
        static float Ease(float a,float b,float x) => SmoothStep(0,1,InverseLerp(a,b,x));
        static float River(float z) => 12+9*Sin(.072f*z)+3*Sin(.18f*z);
        static float Road(float z) => -9+5*Sin(.094f*z+2.4f);
        static float Elevation(float x,float z)
        {
            float d=Abs(x-River(z));
            float ridge=Ease(16,66,Abs(x))*(11+6*Sin(z*.09f+x*.06f));
            float noise=PerlinNoise(18+x*.035f,9+z*.033f);
            float hill=17*(1-Ease(-50,-9,z))*(1-Ease(-6,15,x));
            float far=Ease(25,64,z)*(3+6*PerlinNoise(37+x*.052f,z*.035f));
            return 2.5f+Ease(3,8,d)*(3.6f+ridge+noise*2.4f+hill+far+.26f*Sin(x*.44f+z*.16f));
        }
        static TerrainLayer Layer(string dir,string name,string ca,string cb)
        {
            ColorUtility.TryParseHtmlString("#"+ca,out var a);
            ColorUtility.TryParseHtmlString("#"+cb,out var b);
            var tex=new Texture2D(128,128,TextureFormat.RGBA32,true);
            var px=new Color[128*128];
            for(int i=0;i<px.Length;i++){
                float x=(i%128)*PI/64,z=(i/128)*PI/64;
                px[i]=Color.Lerp(a,b,.5f+.16f*Sin(2*x+Sin(z*3))+.12f*Sin(z*5+x)+.15f*Sin(z*23-3*x)+.08f*Cos(37*x+z*32));
            }
            tex.SetPixels(px);tex.Apply();
            AssetDatabase.CreateAsset(tex,dir+"/"+name+".asset");
            var l=new TerrainLayer{diffuseTexture=tex,tileSize=new Vector2(9,9),smoothness=0};
            AssetDatabase.CreateAsset(l,dir+"/"+name+".terrainlayer");
            return l;
        }
        static void Landscape(string dir,Shader lit,Shader water)
        {
            const int N=257;
            var data=new TerrainData{heightmapResolution=N,size=new Vector3(128,64,128),alphamapResolution=256};
            AssetDatabase.CreateAsset(data,dir+"/Valley.asset");
            var h=new float[N,N];
            for(int z=0;z<N;z++) for(int x=0;x<N;x++)
                h[z,x]=Elevation(x*.5f-64,z*.5f-64)/64;
            data.SetHeights(0,0,h);
            data.terrainLayers=new[]{Layer(dir,"Sage","53804A","9AAC50"),Layer(dir,"Rye","AFAC48","E4CE76"),Layer(dir,"Ochre","BE9564","F8D49A")};
            var weights=new float[256,256,3];
            for(int j=0;j<256;j++) for(int i=0;i<256;i++){
                float x=i*.5f-64,z=j*.5f-64;
                float trail=(1-Ease(.55f,1.55f,Abs(x-Road(z))))*(1-Ease(1,22,z));
                float sand=Max(trail,1-Ease(5.5f,7,Abs(x-River(z))));
                float grass=Ease(.24f,.74f,PerlinNoise(14+x*.064f,32+z*.061f));
                weights[j,i,0]=(1-sand)*grass;weights[j,i,1]=(1-sand)*(1-grass);weights[j,i,2]=sand;
            }
            data.SetAlphamaps(0,0,weights);
            var land=Terrain.CreateTerrainGameObject(data);
            land.name="01   Meadow   ·   128 m";
            land.transform.position=new Vector3(-64,0,-64);
            var terrain=land.GetComponent<Terrain>();
            terrain.materialTemplate=Mat(dir,"Meadow",lit);
            terrain.heightmapPixelError=2;
            terrain.Flush();
            var stream=GameObject.CreatePrimitive(PrimitiveType.Plane);
            stream.name="02   Stream";
            Object.DestroyImmediate(stream.GetComponent<Collider>());
            stream.transform.position=new Vector3(0,5,0);
            stream.transform.localScale=new Vector3(12.8f,1,12.8f);
            stream.GetComponent<Renderer>().sharedMaterial=Mat(dir,"Stream",water);
        }
        static Material Mat(string dir,string name,Shader s)
        {
            var m=new Material(s);
            AssetDatabase.CreateAsset(m,dir+"/"+name+".mat");
            return m;
        }
        [MenuItem(Menu,true)] static bool Ready()=>!EditorApplication.isPlayingOrWillChangePlaymode;
        [MenuItem(Menu)] static void Build()
        {
            var skyShader=AssetDatabase.LoadAssetAtPath<Shader>(Root+"Highlands.shader");
            var water=AssetDatabase.LoadAssetAtPath<Shader>(Root+"Stream.shader");
            var sky=AssetDatabase.LoadAssetAtPath<Texture2D>(Root+"Sky.png");
            var terrain=Shader.Find("Universal Render Pipeline/Terrain/Lit");
            if(!(GraphicsSettings.currentRenderPipeline is UniversalRenderPipelineAsset)||!terrain||!sky||!skyShader||!water||
                ShaderUtil.ShaderHasError(skyShader)||ShaderUtil.ShaderHasError(water)){
                EditorUtility.DisplayDialog("Frontier","Check active URP, Console and Assets/FrontierStart. No scene changed.","OK");return;
            }
            if(!EditorSceneManager.SaveCurrentModifiedScenesIfUserWantsTo()) return;
            var dir=AssetDatabase.GUIDToAssetPath(AssetDatabase.CreateFolder("Assets","FrontierValley"));
            if(string.IsNullOrEmpty(dir))return;
            var scene=EditorSceneManager.NewScene(NewSceneSetup.EmptyScene,NewSceneMode.Single);
            var skyMat=Mat(dir,"Highlands",skyShader);
            skyMat.mainTexture=sky;
            RenderSettings.skybox=skyMat;
            RenderSettings.ambientMode=AmbientMode.Trilight;
            RenderSettings.ambientSkyColor=new Color(.69f,.8f,.97f);
            RenderSettings.ambientEquatorColor=new Color(.57f,.65f,.73f);
            RenderSettings.ambientGroundColor=new Color(.4f,.39f,.35f);
            RenderSettings.fog=true;
            RenderSettings.fogMode=FogMode.Linear;
            RenderSettings.fogStartDistance=28;
            RenderSettings.fogEndDistance=146;
            RenderSettings.fogColor=new Color(.72f,.84f,.92f);
            var sun=new GameObject("03   Afternoon").AddComponent<Light>();
            sun.type=LightType.Directional;
            sun.transform.rotation=Quaternion.Euler(34,116,0);
            sun.color=new Color(1,.91f,.76f);
            sun.intensity=1.4f;
            sun.shadows=LightShadows.Soft;
            RenderSettings.sun=sun;
            Landscape(dir,terrain,water);
            var cam=new GameObject("Main Camera").AddComponent<Camera>();
            cam.tag="MainCamera";
            cam.gameObject.AddComponent<AudioListener>();
            cam.clearFlags=CameraClearFlags.Skybox;
            cam.fieldOfView=52; cam.nearClipPlane=.1f;cam.farClipPlane=450;
            cam.allowHDR=true;
            cam.GetUniversalAdditionalCameraData().renderPostProcessing=true;
            cam.transform.SetPositionAndRotation(new Vector3(-10,27,-48),Quaternion.Euler(8,12,0));
            var volume=new GameObject("04   Color").AddComponent<Volume>();
            var profile=ScriptableObject.CreateInstance<VolumeProfile>();
            AssetDatabase.CreateAsset(profile,dir+"/Daylight.asset");
            var bloom=profile.Add<Bloom>();
            bloom.threshold.Override(1.02f);bloom.intensity.Override(.16f);
            var grade=profile.Add<ColorAdjustments>();
            grade.saturation.Override(6);grade.contrast.Override(5);
            foreach(var component in profile.components) AssetDatabase.AddObjectToAsset(component,profile);
            EditorUtility.SetDirty(profile);
            volume.isGlobal=true;volume.sharedProfile=profile;
            AssetDatabase.SaveAssets();
            if(!EditorSceneManager.SaveScene(scene,dir+"/FirstValley.unity")){
                Debug.LogError("Frontier: save the current scene manually.");return;
            }
            Selection.activeObject=cam.gameObject;
            if(SceneView.lastActiveSceneView!=null) SceneView.lastActiveSceneView.AlignViewToObject(cam.transform);
            Debug.Log("Frontier | "+scene.path+" | Open Game view at 16:9.");
        }
    }
}
