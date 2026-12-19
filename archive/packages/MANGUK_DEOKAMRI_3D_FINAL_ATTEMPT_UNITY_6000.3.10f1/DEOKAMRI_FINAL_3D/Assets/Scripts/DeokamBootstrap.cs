using System;
using System.Collections.Generic;
using UnityEngine;
using Random = UnityEngine.Random;

namespace Deokamri
{
    [DefaultExecutionOrder(-100)]
    public sealed class DeokamBootstrap : MonoBehaviour
    {
        public static DeokamBootstrap Instance { get; private set; }
        public Transform Hero { get; private set; }
        public Camera SceneCamera { get; private set; }
        public DeokamAdventure Adventure { get; private set; }
        public readonly List<DeokamPoint> Points = new List<DeokamPoint>();
        private Dictionary<string, Material> materials;
        private readonly List<Transform> windObjects = new List<Transform>();
        private Transform world;
        private Material grass, earth, water, river, mud, gold, paper, black, road, mountain, cloud, reeds;
        public Transform cow, otak, girl, soldiers, sunsetTarget;
        public float lightFactor = 1f;
        private Light sun;
        private float t;
        private const float Size = 102f;

        public void Start()
        {
            Instance = this;
            QualitySettings.vSyncCount = 1;
            Application.targetFrameRate = 60;
            QualitySettings.shadowDistance = 110f;
            QualitySettings.shadows = ShadowQuality.All;
            QualitySettings.antiAliasing = 4;
            Random.InitState(1388);
            SetupPalette();
            SetupLight();
            world = new GameObject("덕암리 · 1388년 무진년 여름").transform;
            GenerateGround();
            GenerateVillage();
            GenerateVegetation();
            GenerateAtmosphere();
            SpawnHero();
            SpawnCamera();
            Adventure = gameObject.AddComponent<DeokamAdventure>();
            Adventure.Initialize(this);
        }

        private Material MakeMaterial(Color col, float smooth = .04f, string texture = null, bool transparent = false)
        {
            Shader shader = Shader.Find("Standard");
            if (shader == null) shader = Shader.Find("Universal Render Pipeline/Lit");
            Material mat = new Material(shader);
            mat.name = "덕암리 팔레트";
            if (mat.HasProperty("_Color")) mat.color = col;
            if (mat.HasProperty("_BaseColor")) mat.SetColor("_BaseColor", col);
            if (mat.HasProperty("_Glossiness")) mat.SetFloat("_Glossiness", smooth);
            if (mat.HasProperty("_Smoothness")) mat.SetFloat("_Smoothness", smooth);
            if (!string.IsNullOrEmpty(texture))
            {
                Texture2D textureAsset = Resources.Load<Texture2D>("Textures/" + texture);
                if (textureAsset != null)
                {
                    textureAsset.wrapMode = TextureWrapMode.Repeat;
                    if (mat.HasProperty("_MainTex")) mat.SetTexture("_MainTex", textureAsset);
                    if (mat.HasProperty("_BaseMap")) mat.SetTexture("_BaseMap", textureAsset);
                }
            }
            if (transparent)
            {
                if (mat.HasProperty("_Mode")) mat.SetFloat("_Mode", 3f);
                if (mat.HasProperty("_Surface")) mat.SetFloat("_Surface", 1f);
                mat.SetInt("_SrcBlend", (int)UnityEngine.Rendering.BlendMode.SrcAlpha);
                mat.SetInt("_DstBlend", (int)UnityEngine.Rendering.BlendMode.OneMinusSrcAlpha);
                mat.SetInt("_ZWrite", 0);
                mat.DisableKeyword("_ALPHATEST_ON");mat.EnableKeyword("_ALPHABLEND_ON");mat.EnableKeyword("_SURFACE_TYPE_TRANSPARENT");
                mat.renderQueue = 3000;
            }
            return mat;
        }

        private void SetupPalette()
        {
            materials = new Dictionary<string, Material>();
            // Every .OBJ contains material-group names matching these keys, applied after import.
            string[] table = {
                "wall|#B9AA89", "wallShadow|#897960", "wood|#4A3020", "woodLight|#6D4830", "woodDark|#281F1B",
                "stone|#676F67", "stoneLight|#8A9180", "stoneDark|#454E4C",
                "straw|#AA854B", "strawLight|#D0AD67", "strawDark|#795534", "roof|#404C51", "roofLight|#596567",
                "paper|#E1D7B6", "ink|#161F23", "foliage|#33563A", "foliageLight|#577749", "foliageDark|#24443C",
                "branch|#55412E", "clay|#735039", "clayLight|#8F6443", "rope|#998052",
                "water|#587F81", "waterLight|#91B1AB", "skin|#B89570", "skinShade|#8B6450", "hair|#1D2222",
                "robe|#3B5259", "robeLight|#5B7471", "robeShade|#293D43", "inner|#B0B0A1", "trim|#B69360",
                "trousers|#414441", "cow|#C9A35E", "cowLight|#DFBF7F", "cowDark|#7B543A", "eye|#1E1817",
                "rice|#9CB052", "riceGold|#D0B967", "ground|#4A5A3C", "road|#65523F", "bronze|#98713F",
                "clothRed|#853F33", "clothIndigo|#4D4C5F"
            };
            foreach (string line in table)
            {
                string[] part = line.Split('|');
                Color col; ColorUtility.TryParseHtmlString(part[1], out col);
                string tex = null;
                switch (part[0])
                {
                    case "wall":case "wallShadow": tex="wall";break;
                    case "wood":case "woodLight":case "woodDark":case "branch": tex="wood";break;
                    case "straw":case "strawLight":case "strawDark":case "rope": tex="straw";break;
                    case "roof":case "roofLight":tex="roof";break;
                    case "robe":case "robeLight":case "robeShade":case "inner":case "clothIndigo":tex="cloth";break;
                    case "stone":case "stoneLight":case "stoneDark":tex="stone";break;
                    case "rice":case "riceGold":tex="rice";break;
                }
                // Paint maps are neutral-value detail masks; colors come from the restrained historical palette.
                materials[part[0]] = MakeMaterial(col, .045f, tex);
            }
            grass = MakeMaterial(new Color(.84f,.87f,.79f),.03f,"grass");
            earth = MakeMaterial(new Color(1f,.94f,.89f),.02f,"earth");
            road = earth;
            water = MakeMaterial(new Color(.52f,.70f,.68f,.83f),.69f,"water",true);
            river = MakeMaterial(new Color(.35f,.54f,.57f,.84f),.7f,"water",true);
            mud = MakeMaterial(new Color(.37f,.34f,.27f));
            gold = MakeMaterial(new Color(.96f,.68f,.37f));
            paper = MakeMaterial(new Color(.78f,.71f,.51f));
            black = MakeMaterial(new Color(.16f,.19f,.18f));
            mountain = MakeMaterial(new Color(.37f,.45f,.43f));
            cloud = MakeMaterial(new Color(.88f,.82f,.71f,.30f),.05f,null,true);
            reeds = materials["rice"];
        }

        private void SetupLight()
        {
            RenderSettings.fog = true;
            RenderSettings.fogMode = FogMode.Linear;
            RenderSettings.fogStartDistance = 63f;
            RenderSettings.fogEndDistance = 176f;
            RenderSettings.fogColor = new Color(.67f,.72f,.69f);
            RenderSettings.ambientMode = UnityEngine.Rendering.AmbientMode.Trilight;
            RenderSettings.ambientSkyColor = new Color(.72f,.75f,.70f);
            RenderSettings.ambientEquatorColor = new Color(.57f,.61f,.53f);
            RenderSettings.ambientGroundColor = new Color(.39f,.36f,.31f);
            Shader skyShader = Shader.Find("Skybox/Procedural");
            if (skyShader != null)
            {
                Material sky = new Material(skyShader);
                sky.SetColor("_SkyTint", new Color(.49f,.59f,.58f));
                sky.SetColor("_GroundColor",new Color(.57f,.53f,.44f));
                sky.SetFloat("_AtmosphereThickness",1.22f);
                RenderSettings.skybox=sky;
            }
            GameObject lightObject = new GameObject("저녁 햇살 · 메인 디렉셔널");
            sun=lightObject.AddComponent<Light>(); sun.type=LightType.Directional;
            sun.intensity=1.63f;sun.color=new Color(1f,.77f,.56f);
            sun.shadows=LightShadows.Soft;sun.shadowStrength=.82f;
            lightObject.transform.rotation=Quaternion.Euler(31f,-38f,0);
            RenderSettings.sun=sun;
        }

        public static float GroundAt(float x,float z)
        {
            float core = Mathf.Max(Mathf.Abs(x)-27f,Mathf.Abs(z)-39f);
            float falloff=Mathf.SmoothStep(0,1,Mathf.Clamp01(core/15f));
            float p=Mathf.PerlinNoise(x*.055f+3.7f,z*.053f+2.3f)*3.0f + Mathf.PerlinNoise(x*.15f,z*.14f)*.64f;
            float baseH = Mathf.PerlinNoise(x*.045f+8f,z*.05f+4f)*.10f-.04f;
            return baseH+(p+Mathf.Max(0,core)*.38f)*falloff;
        }
        private void CreateMesh(string name, Mesh mesh, Material mat, bool collider = false, Transform parent = null)
        {
            GameObject go=new GameObject(name);
            go.transform.SetParent(parent==null?world:parent,false);
            go.AddComponent<MeshFilter>().sharedMesh=mesh;
            MeshRenderer renderer=go.AddComponent<MeshRenderer>();renderer.sharedMaterial=mat;
            renderer.shadowCastingMode=UnityEngine.Rendering.ShadowCastingMode.On;
            renderer.receiveShadows=true;
            if (collider) go.AddComponent<MeshCollider>();
        }

        private Mesh TerrainMesh(int nx,int nz,float xmin,float xmax,float zmin,float zmax)
        {
            Vector3[] v=new Vector3[(nx+1)*(nz+1)];Vector2[] uv=new Vector2[v.Length];
            int[] faces=new int[nx*nz*6];int k=0;
            for(int iz=0;iz<=nz;iz++)for(int ix=0;ix<=nx;ix++)
            {
                float x=Mathf.Lerp(xmin,xmax,(float)ix/nx),z=Mathf.Lerp(zmin,zmax,(float)iz/nz);
                int i=iz*(nx+1)+ix;v[i]=new Vector3(x,GroundAt(x,z),z);uv[i]=new Vector2(x*.12f,z*.12f);
            }
            for(int z=0;z<nz;z++)for(int x=0;x<nx;x++)
            {
                int i=z*(nx+1)+x;
                faces[k++]=i;faces[k++]=i+nx+1;faces[k++]=i+1;
                faces[k++]=i+1;faces[k++]=i+nx+1;faces[k++]=i+nx+2;
            }
            Mesh m=new Mesh();m.indexFormat=UnityEngine.Rendering.IndexFormat.UInt32;
            m.vertices=v;m.uv=uv;m.triangles=faces;m.RecalculateNormals();m.RecalculateBounds();return m;
        }
        private void GenerateGround()
        {
            CreateMesh("지형 · 실제 MeshCollider",TerrainMesh(124,124,-72,72,-72,72),grass,true);
            RoadStrip("마을로 향하는 흙길",new Vector3[]{new Vector3(-2,0,-43),new Vector3(-3,0,-31),new Vector3(-.5f,0,-21),new Vector3(-2,0,-10),new Vector3(0,0,0),new Vector3(2,0,12),new Vector3(4,0,23),new Vector3(1,0,39)},4.4f);
            RoadStrip("외양간으로 난 샛길",new Vector3[]{new Vector3(1,0,-5),new Vector3(6,0,0),new Vector3(11,0,8),new Vector3(15,0,14)},2.35f);
            RoadStrip("논과 개울 사이의 길",new Vector3[]{new Vector3(-1,0,6),new Vector3(-8,0,11),new Vector3(-20,0,17)},2.1f);
            // low-lying paddies and shimmering water are physical meshes, not a screenshot plane.
            for(int i=0;i<4;i++)Paddy(new Vector3(-22f,0,-9+i*10),10.0f,7.25f,i);
            MakeStream();
            MakeFarHills();
        }
        private void RoadStrip(string name,Vector3[] nodes,float width)
        {
            const int steps=14;
            List<Vector3> verts=new List<Vector3>();List<Vector2> uvs=new List<Vector2>();List<int> indices=new List<int>();
            float len=0f;
            for(int i=0;i<nodes.Length-1;i++)
            {
                for(int j=0;j<=steps;j++)
                {
                    if(i>0&&j==0)continue;
                    float t=(float)j/steps;
                    Vector3 p=Vector3.Lerp(nodes[i],nodes[i+1],t);
                    Vector3 d=(nodes[i+1]-nodes[i]).normalized;
                    Vector3 side=new Vector3(d.z,0,-d.x);
                    float w=width*(.94f+.06f*Mathf.Sin(i*3.3f+j*.74f));
                    float y=GroundAt(p.x,p.z)+.044f;
                    verts.Add(new Vector3(p.x+side.x*w*.5f,y,p.z+side.z*w*.5f));
                    verts.Add(new Vector3(p.x-side.x*w*.5f,y,p.z-side.z*w*.5f));
                    uvs.Add(new Vector2(0,len*.25f));uvs.Add(new Vector2(1.2f,len*.25f));
                    if(verts.Count>2)
                    {
                        int a=verts.Count-4;
                        indices.Add(a);indices.Add(a+2);indices.Add(a+1);
                        indices.Add(a+1);indices.Add(a+2);indices.Add(a+3);
                    }
                    len+=Vector3.Distance(nodes[i],nodes[i+1])/steps;
                }
            }
            Mesh m=new Mesh();m.SetVertices(verts);m.SetUVs(0,uvs);m.SetTriangles(indices,0);m.RecalculateNormals();
            CreateMesh(name,m,road);
        }
        private void Paddy(Vector3 center,float width,float depth,int index)
        {
            float x=center.x,z=center.z;
            AddCube("논두렁 동",new Vector3(x+width*.5f,.20f,z),new Vector3(.60f,.34f,depth),mud);
            AddCube("논두렁 서",new Vector3(x-width*.5f,.20f,z),new Vector3(.60f,.34f,depth),mud);
            AddCube("논두렁 남",new Vector3(x,.19f,z-depth*.5f),new Vector3(width,.34f,.58f),mud);
            AddCube("논두렁 북",new Vector3(x,.19f,z+depth*.5f),new Vector3(width,.34f,.58f),mud);
            AddCube("논물",new Vector3(x,.073f,z),new Vector3(width-.75f,.032f,depth-.75f),water,false);
            for(int a=0;a<8;a++)for(int b=0;b<5;b++)
            {
                if(Random.value<.05f)continue;
                float px=x-width*.45f+a*width*.125f+Random.Range(-.12f,.12f);
                float pz=z-depth*.43f+b*depth*.20f+Random.Range(-.11f,.11f);
                AddRice(px,pz,index*35+a*7+b);
            }
        }
        private void AddRice(float x,float z,int seed)
        {
            // four directional slender blades and grain droplets per plant
            List<Vector3> verts=new List<Vector3>();List<int> indices=new List<int>();
            float h=.55f+.13f*Mathf.Sin(seed*.26f);
            for(int i=0;i<5;i++)
            {
                float a=i*6.28318f/5f+seed*.16f;
                Vector3 foot=new Vector3(x,.12f,z);
                Vector3 mid=foot+new Vector3(.12f*Mathf.Sin(a),h*.56f,.12f*Mathf.Cos(a));
                Vector3 tip=mid+new Vector3(.14f*Mathf.Sin(a),h*.5f,.14f*Mathf.Cos(a));
                float wd=.039f;
                int v=verts.Count;
                verts.Add(foot+Vector3.right*wd);verts.Add(foot-Vector3.right*wd);
                verts.Add(mid+Vector3.right*wd*.7f);verts.Add(mid-Vector3.right*wd*.7f);
                verts.Add(tip);
                int[] tri={0,2,1,1,2,3,2,4,3,1,2,0,3,2,1,3,4,2};
                for(int k=0;k<tri.Length;k++)indices.Add(v+tri[k]);
            }
            Mesh mesh=new Mesh();mesh.SetVertices(verts);mesh.SetTriangles(indices,0);mesh.RecalculateNormals();
            CreateMesh("벼 · 다섯 잎",mesh,materials["rice"]);
        }
        private void MakeStream()
        {
            // winding brook beyond the paddy and tree line
            int segments=64;List<Vector3> v=new List<Vector3>();List<Vector2> u=new List<Vector2>();List<int> tr=new List<int>();
            for(int i=0;i<=segments;i++)
            {
                float z=-58+i*1.85f;
                float x=-37+2.5f*Mathf.Sin(z*.091f);
                float width=3.4f+.6f*Mathf.Sin(z*.15f);
                v.Add(new Vector3(x-width,.105f,z));v.Add(new Vector3(x+width,.105f,z));
                u.Add(new Vector2(0,z*.09f));u.Add(new Vector2(1,z*.09f));
                if(i>0){int k=i*2;tr.Add(k-2);tr.Add(k);tr.Add(k-1);tr.Add(k-1);tr.Add(k);tr.Add(k+1);}
                if(i%4==0)
                {
                    for(int q=0;q<2;q++)
                    {
                        float rx=x+(q==0?-1:1)*(width+.5f+Random.value*1.5f);
                        SmallRock(new Vector3(rx,.18f,z),.7f);
                    }
                }
            }
            Mesh mesh=new Mesh();mesh.SetVertices(v);mesh.SetUVs(0,u);mesh.SetTriangles(tr,0);mesh.RecalculateNormals();
            CreateMesh("시냇물 · 굽이치는 물길",mesh,river);
        }
        private void MakeFarHills()
        {
            for(int i=0;i<18;i++)
            {
                float angle=i*6.283f/18;
                float x=Mathf.Sin(angle)*91f,z=Mathf.Cos(angle)*91f;
                GameObject mount=GameObject.CreatePrimitive(PrimitiveType.Sphere);
                mount.name="먼 능선 · 흐린 산자락";mount.transform.SetParent(world,false);
                mount.transform.localPosition=new Vector3(x,3f+Random.value*4f,z);
                mount.transform.localScale=new Vector3(55f,17f+Random.value*9f,42f);
                Destroy(mount.GetComponent<Collider>());
                mount.GetComponent<Renderer>().sharedMaterial=mountain;
            }
        }
        private GameObject LoadModel(string resource,string name,Vector3 pos,float scale=1f,float yaw=0f)
        {
            GameObject prefab=Resources.Load<GameObject>("Models/"+resource);
            if (prefab==null){Debug.LogError("[망국의 장부] 3D 모델 누락: "+resource);return null;}
            GameObject go=Instantiate(prefab,world);
            go.name=name;
            go.transform.localPosition=pos;
            go.transform.localRotation=Quaternion.Euler(0,yaw,0);
            go.transform.localScale=Vector3.one*scale;
            foreach(Renderer renderer in go.GetComponentsInChildren<Renderer>(true))
            {
                Material[] arr=renderer.sharedMaterials;
                for(int i=0;i<arr.Length;i++)
                {
                    string key=arr[i]!=null?arr[i].name.Replace(" (Instance)","").Trim():renderer.gameObject.name;
                    if(!materials.ContainsKey(key))key=renderer.gameObject.name;
                    if(materials.ContainsKey(key))arr[i]=materials[key];
                    else if(key.IndexOf("straw",StringComparison.OrdinalIgnoreCase)>=0)arr[i]=materials["straw"];
                    else if(key.IndexOf("wood",StringComparison.OrdinalIgnoreCase)>=0)arr[i]=materials["wood"];
                    else if(key.IndexOf("wall",StringComparison.OrdinalIgnoreCase)>=0)arr[i]=materials["wall"];
                    else arr[i]=materials["stone"];
                }
                renderer.sharedMaterials=arr;
            }
            return go;
        }
        private void AddCube(string name,Vector3 pos,Vector3 size,Material mat,bool collision=true)
        {
            GameObject go=GameObject.CreatePrimitive(PrimitiveType.Cube);
            go.name=name;go.transform.SetParent(world,false);go.transform.localPosition=pos;go.transform.localScale=size;
            go.GetComponent<Renderer>().sharedMaterial=mat;
            if(!collision)Destroy(go.GetComponent<Collider>());
        }
        private void SmallRock(Vector3 pos,float scale)
        {
            GameObject go=GameObject.CreatePrimitive(PrimitiveType.Sphere);
            go.name="반쯤 묻힌 강돌";go.transform.SetParent(world,false);
            go.transform.position=pos;go.transform.localScale=new Vector3(scale,.42f*scale,scale*.78f);
            go.GetComponent<Renderer>().sharedMaterial=Random.value<.5f?materials["stone"]:materials["stoneLight"];
            Destroy(go.GetComponent<Collider>());
        }
        private void PlaceHouse(string name,Vector3 pos,float yaw=0,float scale=1f,bool tiled=false)
        {
            GameObject go=LoadModel(tiled?"House_Tiled":"House_Thatched",name,pos,scale,yaw);
            if(go!=null)
            {
                BoxCollider collider=go.AddComponent<BoxCollider>();
                collider.center=new Vector3(0,2.0f,0);collider.size=new Vector3(5.8f,3.7f,5.0f);
            }
        }
        private void SpawnProp(string res,string name,Vector3 pos,float scale,float yaw=0f,bool collision=false)
        {
            GameObject go=LoadModel(res,name,pos,scale,yaw);
            if(collision&&go!=null){BoxCollider box=go.AddComponent<BoxCollider>();box.center=Vector3.up*.9f;box.size=new Vector3(2f,1.8f,2f);}
        }
        private void GenerateVillage()
        {
            PlaceHouse("오탁의 집 · 누렁이의 마당",new Vector3(15,0,18),-22f,1.0f);
            PlaceHouse("도랑가 초가",new Vector3(-12,0,-7),22f,.91f);
            PlaceHouse("남쪽 초가",new Vector3(9,0,-17),-19f,.94f);
            PlaceHouse("기와지붕이 있는 촌장의 집",new Vector3(-11,0,20),22f,.97f,true);
            PlaceHouse("북쪽 마을집",new Vector3(15,0,39),-15f,.88f);
            SpawnProp("Village_Well","돌 우물",new Vector3(-1,0,12),.93f,0,true);
            SpawnProp("Ox_Cart","군량 운반 수레",new Vector3(-5,0,-18),.85f,28f,true);
            SpawnProp("Ox_Cart","상한 곡식 수레",new Vector3(18,0,-12),.68f,-14f,true);
            SpawnProp("Wooden_Fence","외양간 울타리 동",new Vector3(16,0,11),.77f,90f);
            SpawnProp("Wooden_Fence","외양간 울타리 북",new Vector3(20,0,14.5f),.77f,0f);
            SpawnProp("Wooden_Fence","외양간 울타리 남",new Vector3(20,0,5.1f),.77f,0f);
            SpawnProp("Wooden_Fence","마을입구 울타리",new Vector3(-8,0,-26),1.13f,26f);
            SpawnProp("Wooden_Fence","우물가 울타리",new Vector3(-16,0,8),.74f,-30f);
            SpawnProp("Cow_Nureongi","누렁이",new Vector3(18.9f,.02f,10.4f),1.04f,-58f);
            cow=world.Find("누렁이");
            GameObject go=LoadModel("Character_Otak","오탁 · 늙은 농부",new Vector3(11,0,9.5f),1.04f,104f);
            otak=go==null?null:go.transform;
            go=LoadModel("Character_Yeonhwa","연화 · 손녀",new Vector3(14.0f,0,7.2f),.82f,-75f);
            girl=go==null?null:go.transform;
            go=LoadModel("Character_Soldier","징발 군사",new Vector3(2.7f,0,-18.2f),1.04f,30f);
            soldiers=go==null?null:go.transform;
            SpawnProp("Character_Soldier","경계 군사",new Vector3(-7,0,-27),1f,38f);
            AddPoint("마을 어귀","발자국이 이어지는 흙길",new Vector3(-1f,0,-31f),DeokamPoint.Kind.Gate);
            AddPoint("오탁","누렁이를 지키려는 농부",new Vector3(11f,0,9.5f),DeokamPoint.Kind.Otak);
            AddPoint("연화","나무 울타리 곁의 아이",new Vector3(14f,0,7.2f),DeokamPoint.Kind.Child);
            AddPoint("누렁이","농가의 소",new Vector3(18.9f,0,10.4f),DeokamPoint.Kind.Cow);
            AddPoint("징발 군사","군량 징발을 수행하는 군사",new Vector3(2.7f,0,-18.2f),DeokamPoint.Kind.Soldier);
            AddPoint("마른 곡식 자루","왜 수레가 이곳에 왔는가",new Vector3(-5f,0,-18f),DeokamPoint.Kind.Cart);
            AddPoint("우물","마을 사람들의 생활",new Vector3(-1f,0,12f),DeokamPoint.Kind.Well);
            AddPoint("논","벼가 자라는 작은 논",new Vector3(-17,0,10f),DeokamPoint.Kind.Paddy);
            sunsetTarget=world;
        }
        private void AddPoint(string displayName,string desc,Vector3 pos,DeokamPoint.Kind kind)
        {
            GameObject go =new GameObject("조사 지점 · "+displayName);
            go.transform.SetParent(world,false);go.transform.localPosition=pos;
            DeokamPoint p=go.AddComponent<DeokamPoint>();p.title=displayName;p.description=desc;p.kind=kind;
            Points.Add(p);
        }
        private void GenerateVegetation()
        {
            for(int i=0;i<58;i++)
            {
                float x=Random.Range(-64f,64f),z=Random.Range(-66f,66f);
                if(Mathf.Abs(x)<28f&&Mathf.Abs(z)<43f)continue;
                float s=Random.Range(.73f,1.58f);
                GameObject pine=LoadModel("Pine_Tree","오래된 소나무",new Vector3(x,GroundAt(x,z),z),s,Random.Range(0,360));
                if(pine!=null){DeokamSway sway=pine.AddComponent<DeokamSway>();sway.amplitude=.25f;}
            }
            for(int i=0;i<9;i++)
            {
                Vector3 p=i<5?new Vector3(-30f,0,-27f+i*17f):new Vector3(24f,0,-19f+(i-5)*15f);
                p.x+=Random.Range(-2f,2f);p.z+=Random.Range(-3f,3f);
                SpawnProp(i%3==0?"Willow_Tree":"Pine_Tree","마을의 느티나무와 소나무",p,Random.Range(.74f,1.02f),Random.Range(0,360));
            }
            // Faceted ground flowers and tufts are combined into a handful of meshes rather than thousands of GameObjects.
            MakeGrassBatch();
            for(int i=0;i<12;i++)
            {
                float x=Random.Range(-36,-30),z=Random.Range(-47,50);
                SpawnProp("Rice_Reeds","시냇가의 갈대",new Vector3(x,.05f,z),Random.Range(.63f,1.15f),Random.Range(0,360));
            }
            for(int i=0;i<90;i++)
            {
                float x=Random.Range(-33,32),z=Random.Range(-39,48);
                if(Random.value<.67f && Mathf.Abs(x)<6 && Mathf.Abs(z)<36) continue;
                SmallRock(new Vector3(x,GroundAt(x,z)+.08f,z),Random.Range(.13f,.45f));
            }
        }
        private void MakeGrassBatch()
        {
            for(int patch=0;patch<9;patch++)
            {
                float cx=-28f+patch%3*29f,cz=-37f+patch/3*36f;
                List<Vector3> v=new List<Vector3>();List<int> tr=new List<int>();
                for(int i=0;i<1250;i++)
                {
                    float x=cx+Random.Range(-13f,13f),z=cz+Random.Range(-14f,14f);
                    // Don't cover the main road or entrances with tall grass.
                    if(Mathf.Abs(x-(-.5f+.09f*z))<2.8f)continue;
                    if(x>7&&x<22&&z>2&&z<25)continue;
                    if(x>-28&&x<-15&&z>-15&&z<31)continue;
                    float h=Random.Range(.11f,.41f),a=Random.Range(0,6.28f);
                    Vector3 baseP=new Vector3(x,GroundAt(x,z)+.015f,z);
                    Vector3 across=new Vector3(Mathf.Cos(a),0,Mathf.Sin(a))*.055f;
                    Vector3 top=baseP+new Vector3(Random.Range(-.12f,.12f),h,Random.Range(-.11f,.11f));
                    int start=v.Count;
                    v.Add(baseP-across);v.Add(baseP+across);v.Add(top);
                    tr.Add(start);tr.Add(start+1);tr.Add(start+2);
                    tr.Add(start+2);tr.Add(start+1);tr.Add(start);
                }
                Mesh m=new Mesh();m.indexFormat=UnityEngine.Rendering.IndexFormat.UInt32;
                m.SetVertices(v);m.SetTriangles(tr,0);m.RecalculateNormals();
                CreateMesh("초목 무리지음 · 한 묶음",m,patch%2==0?materials["foliageLight"]:materials["rice"]);
            }
        }
        private void GenerateAtmosphere()
        {
            for(int i=0;i<12;i++)
            {
                GameObject mist=GameObject.CreatePrimitive(PrimitiveType.Sphere);
                mist.name="먼 산 너머 안개 덩어리";mist.transform.SetParent(world,false);
                mist.transform.localPosition=new Vector3(Random.Range(-73,73),Random.Range(16,28),Random.value<.5f?-81:81);
                mist.transform.localScale=new Vector3(Random.Range(14,26),2.1f,7f);
                mist.GetComponent<Renderer>().sharedMaterial=cloud;
                Destroy(mist.GetComponent<Collider>());
            }
        }
        private void SpawnHero()
        {
            GameObject actor=new GameObject("강윤 · 플레이어");
            actor.transform.position=new Vector3(-1f,.35f,-35f);
            CharacterController controller=actor.AddComponent<CharacterController>();
            controller.height=2.65f;controller.radius=.43f;controller.center=new Vector3(0,1.30f,0);
            controller.stepOffset=.32f;controller.slopeLimit=48f;
            Hero=actor.transform;
            GameObject figure=LoadModel("Character_GangYun","강윤 3D 모델",Vector3.zero,1f,0);
            if(figure!=null)
            {
                figure.transform.SetParent(actor.transform,false);figure.transform.localPosition=Vector3.zero;figure.transform.localRotation=Quaternion.Euler(0,180,0);
                foreach(Collider col in figure.GetComponentsInChildren<Collider>())Destroy(col);
            }
            DeokamWalker movement=actor.AddComponent<DeokamWalker>();
            movement.visual=figure==null?actor.transform:figure.transform;
        }
        private void SpawnCamera()
        {
            GameObject go=new GameObject("Main Camera · 가깝고 낮은 시네마틱 시점");
            go.tag="MainCamera";
            SceneCamera=go.AddComponent<Camera>();
            SceneCamera.fieldOfView=60f;SceneCamera.nearClipPlane=.08f;
            SceneCamera.farClipPlane=300f;
            SceneCamera.allowHDR=true;
            go.transform.position=new Vector3(-5.3f,4.5f,-42f);
            go.transform.LookAt(Hero.position+Vector3.up*1.65f);
            go.AddComponent<AudioListener>();
            go.AddComponent<DeokamFilm>();
            DeokamWalker walker=Hero.GetComponent<DeokamWalker>();
            walker.sceneCamera=SceneCamera;
            walker.heading=11f;
        }
        private void Update()
        {
            t+=Time.deltaTime;
            if(sun!=null) sun.intensity=Mathf.Lerp(sun.intensity,1.63f*lightFactor,Time.deltaTime*.6f);
            if(cow!=null) cow.localRotation=Quaternion.Euler(0,-58f+Mathf.Sin(t*.43f)*3.1f,0);
            if(otak!=null) otak.localRotation=Quaternion.Euler(0,104f+Mathf.Sin(t*.29f)*2.1f,0);
        }
    }

    public sealed class DeokamPoint : MonoBehaviour
    {
        public enum Kind{Gate,Otak,Child,Cow,Soldier,Cart,Well,Paddy}
        public string title,description;
        public Kind kind;
    }
}
