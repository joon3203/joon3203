using System;
using UnityEngine;
using Random = UnityEngine.Random;

namespace MangukLedger
{
    public sealed class MangukWorld : MonoBehaviour
    {
        private Transform scenery;
        private Material grass, grassLight, mud, path, river, stone, darkWood, warmWood, straw, tentCanvas, roofTiles;
        private Material pine, pineLight, foliage, mountain, lantern, metal, white;
        private Material clothHero, clothDoik, clothHan, skin, hair, boot;
        public MangukInteractable[] interactables;
        private int weatherSeed = 1388;
        private ParticleSystem rain;

        public void Build()
        {
            scenery = new GameObject("World — 위화도, 1388").transform;
            scenery.SetParent(transform, false);
            Random.InitState(weatherSeed);
            grass = M(new Color(.19f,.31f,.24f));
            grassLight = M(new Color(.27f,.36f,.23f));
            mud = M(new Color(.26f,.23f,.19f));
            path = M(new Color(.32f,.27f,.21f));
            river = M(new Color(.16f,.34f,.40f),0.62f);
            stone = M(new Color(.40f,.41f,.40f));
            darkWood = M(new Color(.17f,.14f,.115f));
            warmWood = M(new Color(.36f,.24f,.16f));
            straw = M(new Color(.50f,.42f,.29f));
            tentCanvas = M(new Color(.52f,.49f,.37f));
            roofTiles = M(new Color(.22f,.25f,.28f));
            pine = M(new Color(.12f,.22f,.19f));
            pineLight = M(new Color(.20f,.30f,.24f));
            foliage = M(new Color(.35f,.37f,.22f));
            mountain = M(new Color(.16f,.22f,.23f));
            lantern = M(new Color(1f,.62f,.22f),0.42f);
            metal = M(new Color(.39f,.40f,.41f),0.55f);
            white = M(new Color(.68f,.68f,.59f));
            clothHero = M(new Color(.21f,.33f,.39f));
            clothDoik = M(new Color(.32f,.29f,.24f));
            clothHan = M(new Color(.28f,.30f,.22f));
            skin = M(new Color(.77f,.59f,.44f));
            hair = M(new Color(.085f,.080f,.073f));
            boot = M(new Color(.17f,.14f,.12f));
            MangukPremiumEnvironment.Build(scenery); MakeQuestProps(); MakeWeather(); MakePremiumLight();
        }

        private Material M(Color c, float smoothness = .1f) { return MangukStylizedArt.Material(c, smoothness); }
        private Transform B(string name, Transform parent, Vector3 pos, Vector3 scale, Material mat, PrimitiveType shape = PrimitiveType.Cube, bool collides = true)
        { return MangukStylizedArt.Block(name,parent,pos,scale,mat,shape,collides); }
        private Transform Empty(string name, Vector3 where)
        {
            Transform t = new GameObject(name).transform;
            t.SetParent(scenery, false); t.localPosition = where;
            return t;
        }
        private void MakeGround()
        {
            B("땅 · 들판", scenery, new Vector3(-19,-.22f,0),new Vector3(102,.42f,135), grass);
            for(int i=0;i<65;i++)
            {
                float x=Random.Range(-52f,24f), z=Random.Range(-55f,55f);
                if (Mathf.Abs(x)<8f && Mathf.Abs(z)<26f) continue;
                B("풀밭",scenery,new Vector3(x,.01f,z),new Vector3(Random.Range(1.5f,4f),.018f,Random.Range(1.5f,4f)),i%3==0?grassLight:grass,PrimitiveType.Cube,false);
            }
            B("강가 모래",scenery,new Vector3(24,.02f,0),new Vector3(9,.055f,133),mud,PrimitiveType.Cube,false);
        }
        private void MakeRiver()
        {
            B("압록강",scenery,new Vector3(37,.055f,0),new Vector3(22,.06f,140),river,PrimitiveType.Cube,false);
            for(int i=0;i<72;i++)
            {
                float x=Random.Range(27f,45f),z=Random.Range(-66f,66f);
                Transform wave = B("흐르는 물결",scenery,new Vector3(x,.094f,z),new Vector3(Random.Range(.8f,3f),.008f,.08f),white,PrimitiveType.Cube,false);
                wave.gameObject.AddComponent<MangukRiverWave>().phase = Random.Range(0f,10f);
            }
            for(int i=0;i<25;i++)
            {
                float z=Random.Range(-60f,60f),x=Random.Range(20f,26f);
                B("강가 돌",scenery,new Vector3(x,.15f,z),new Vector3(Random.Range(.3f,1.2f),Random.Range(.22f,.4f),Random.Range(.3f,.95f)),stone,PrimitiveType.Sphere);
            }
        }
        private void MakeMountains()
        {
            for(int i=0;i<18;i++)
            {
                float z=-65f+i*7.8f;
                AddMountain(new Vector3(-71,-.4f,z),Random.Range(22f,35f),Random.Range(17f,27f));
            }
            for(int i=0;i<15;i++)
            {
                float z=-61f+i*9.2f;
                AddMountain(new Vector3(56,-.8f,z),Random.Range(22f,36f),Random.Range(15f,31f));
            }
        }
        private void AddMountain(Vector3 pos,float width,float height)
        {
            GameObject go = new GameObject("산세 · 먼 능선");
            go.transform.SetParent(scenery,false);go.transform.localPosition=pos;
            Mesh m=new Mesh();
            Vector3[] v=new Vector3[9];
            for(int i=0;i<8;i++)
            {
                float a=i*Mathf.PI/4f;
                v[i]=new Vector3(Mathf.Cos(a)*width*.53f,0,Mathf.Sin(a)*width*.53f);
            }
            v[8]=new Vector3(0,height,0);
            int[] t=new int[8*3];
            for(int i=0;i<8;i++) {t[i*3]=i;t[i*3+1]=8;t[i*3+2]=(i+1)%8;}
            m.vertices=v;m.triangles=t;m.RecalculateNormals();m.RecalculateBounds();
            go.AddComponent<MeshFilter>().sharedMesh=m;
            go.AddComponent<MeshRenderer>().sharedMaterial=mountain;
        }
        private void MakeRoads()
        {
            B("중앙 행군로",scenery,new Vector3(-1,.028f,0),new Vector3(6,.055f,53),path,PrimitiveType.Cube,false);
            B("군영 옆길",scenery,new Vector3(-8,.031f,5),new Vector3(22,.055f,3),path,PrimitiveType.Cube,false);
            B("강으로 가는 길",scenery,new Vector3(9,.031f,0),new Vector3(30,.055f,3.4f),path,PrimitiveType.Cube,false);
            B("마을로 가는 길",scenery,new Vector3(-31,.03f,7.0f),new Vector3(41,.055f,3),path,PrimitiveType.Cube,false);
        }
        private void MakeTrees()
        {
            for(int i=0;i<90;i++)
            {
                float x=Random.Range(-54f,24f),z=Random.Range(-55f,55f);
                if ((Mathf.Abs(x)<18f&&Mathf.Abs(z)<25f) || (x< -30f && z>0 && z<28f) || x>21f) continue;
                Tree(new Vector3(x,0,z),Random.Range(.68f,1.6f),i%3==0?pineLight:pine);
            }
        }
        private void Tree(Vector3 pos,float factor, Material crown)
        {
            Transform t=Empty("소나무",pos);
            B("줄기",t,new Vector3(0,1.55f*factor,0),new Vector3(.3f*factor,3.1f*factor,.3f*factor),darkWood,PrimitiveType.Cylinder,false);
            for(int layer=0;layer<3;layer++)
            {
                float y=(2.8f+layer*.72f)*factor;
                Transform branch=B("솔가지",t,new Vector3(0,y,0),new Vector3((3.0f-layer*.63f)*factor,(2.05f-layer*.34f)*factor,(3.0f-layer*.63f)*factor),crown,PrimitiveType.Cylinder,false);
                branch.localRotation=Quaternion.Euler(0,30,0);
            }
        }
        private void MakeCamp()
        {
            Transform camp=Empty("회군 군영",Vector3.zero);
            for(int row=0;row<3;row++) for(int col=0;col<3;col++)
            {
                float x=-19+col*9.8f,z=-17+row*13f;
                if(x>-5 && z>-8)continue;
                Transform t=Empty("삼각 군막",new Vector3(x,0,z));
                t.SetParent(camp,true);
                MangukStylizedArt.MeshObject("천막",t,new Vector3(0,.12f,0),MangukStylizedArt.TentMesh(),tentCanvas);
                B("천막 앞 문",t,new Vector3(0,1.0f,-2.63f),new Vector3(1.0f,1.55f,.055f),darkWood,PrimitiveType.Cube,false);
                B("앞 지지목",t,new Vector3(0,1.65f,-2.72f),new Vector3(.10f,3.2f,.11f),warmWood,PrimitiveType.Cylinder,false);
                for(int s=-1;s<=1;s+=2)
                    B("말뚝",t,new Vector3(s*2.15f,.24f,0),new Vector3(.11f,.48f,.11f),darkWood,PrimitiveType.Cylinder);
            }
            for(int i=0;i<10;i++)
            {
                float x=-23+i*4.5f;
                B("창끝",camp,new Vector3(x,2.2f,30),new Vector3(.13f,4.3f,.12f),darkWood,PrimitiveType.Cylinder,false);
                B("창날",camp,new Vector3(x,4.2f,30),new Vector3(.18f,.6f,.18f),metal,PrimitiveType.Capsule,false);
            }
            for(int i=0;i<7;i++)
            {
                float x=-24+i*7f;
                B("목책",camp,new Vector3(x,.65f,-32),new Vector3(.34f,1.4f,.32f),darkWood,PrimitiveType.Cylinder);
                if(i>0)B("목책 가로대",camp,new Vector3(x-3.5f,.7f,-32),new Vector3(7,.18f,.18f),darkWood,PrimitiveType.Cube);
            }
            Torch(new Vector3(-8,0,16));Torch(new Vector3(3,0,16));Torch(new Vector3(13,0,4));
            Torch(new Vector3(-16,0,-3));Torch(new Vector3(-23,0,19));
        }
        private void MakeVillage()
        {
            House(new Vector3(-41,0,17),0f);House(new Vector3(-49,0,29),8f);
            House(new Vector3(-31,0,28),-12f);House(new Vector3(-44,0,-8),15f);
            House(new Vector3(-49,0,-27),-18f);House(new Vector3(-37,0,-30),6f);
            for(int i=0;i<5;i++)
            {
                float z=-12+i*7f;
                B("논두렁",scenery,new Vector3(-57,.015f,z),new Vector3(9,.08f,.29f),mud,PrimitiveType.Cube,false);
                B("벼가 자라는 논",scenery,new Vector3(-57,.016f,z+2.3f),new Vector3(8.7f,.04f,4.2f),grassLight,PrimitiveType.Cube,false);
            }
            B("덕암리 우물 턱",scenery,new Vector3(-36,.55f,20),new Vector3(2.5f,1.1f,2.5f),stone,PrimitiveType.Cylinder);
            B("우물 물",scenery,new Vector3(-36,1.12f,20),new Vector3(1.5f,.03f,1.5f),river,PrimitiveType.Cylinder,false);
        }
        private void House(Vector3 pos,float yaw)
        {
            Transform t=Empty("초가집 · 덕암리",pos);
            t.localRotation=Quaternion.Euler(0,yaw,0);
            B("흙벽",t,new Vector3(0,1.15f,0),new Vector3(6.5f,2.3f,5f),white);
            MangukStylizedArt.MeshObject("초가지붕",t,new Vector3(0,2.25f,0),MangukStylizedArt.RoofMesh(8,6,2),straw);
            B("문",t,new Vector3(0,1.05f,-2.54f),new Vector3(1.3f,2.1f,.13f),darkWood,PrimitiveType.Cube,false);
            B("문지방",t,new Vector3(0,.1f,-2.8f),new Vector3(2.1f,.20f,.65f),stone);
            for(int s=-1;s<=1;s+=2)
                B("기둥",t,new Vector3(s*2.9f,1.2f,-2.5f),new Vector3(.24f,2.55f,.24f),darkWood);
            B("작은 창",t,new Vector3(1.93f,1.54f,-2.56f),new Vector3(.84f,.74f,.08f),darkWood,PrimitiveType.Cube,false);
        }
        private void MakeQuestProps()
        {
            // Preserve the original quest marker positions and action IDs.
            Transform marker=Empty("박주언의 군적패",new Vector3(19,0,-1.5f));
            B("비에 젖은 군적패",marker,new Vector3(0,.15f,0),new Vector3(.56f,.08f,.91f),warmWood,PrimitiveType.Cube,false);
            AddInteractable(marker,"박주언의 군적패","강변의 젖은 나무패를 조사한다",2);
            Transform ledger=Empty("기록대",new Vector3(-8,0,17));
            B("어두운 목재 책상",ledger,new Vector3(0,.82f,0),new Vector3(2.45f,.18f,1.55f),darkWood);
            for(int x=-1;x<=1;x+=2)for(int z=-1;z<=1;z+=2)
                B("가구 다리",ledger,new Vector3(x, .43f,z*.55f),new Vector3(.14f,.85f,.14f),warmWood);
            B("종이 장부",ledger,new Vector3(-.19f,.935f,0),new Vector3(.96f,.045f,.72f),white,PrimitiveType.Cube,false);
            B("오래된 붓",ledger,new Vector3(.44f,.96f,.07f),new Vector3(.07f,.06f,.63f),darkWood,PrimitiveType.Cube,false);
            AddInteractable(ledger,"기록대","공식 군적과 개인 장부를 기록한다",5);
        }
        private void MakePremiumLight()
        {
            RenderSettings.fog = true;
            RenderSettings.fogColor=new Color(.52f,.62f,.65f);
            RenderSettings.fogMode=FogMode.ExponentialSquared;
            RenderSettings.fogDensity=.0085f;
            RenderSettings.ambientMode=UnityEngine.Rendering.AmbientMode.Trilight;
            RenderSettings.ambientSkyColor=new Color(.72f,.76f,.77f);
            RenderSettings.ambientEquatorColor=new Color(.61f,.67f,.61f);
            RenderSettings.ambientGroundColor=new Color(.32f,.35f,.34f);
            RenderSettings.reflectionIntensity=.46f;
            GameObject sun=new GameObject("여름 장마의 햇빛 · 그림자");sun.transform.SetParent(scenery,false);
            Light l=sun.AddComponent<Light>();l.type=LightType.Directional;
            l.color=new Color(1f,.86f,.72f);l.intensity=1.55f;
            l.shadows=LightShadows.Soft;l.shadowStrength=.75f;
            sun.transform.rotation=Quaternion.Euler(38f,-37f,0);
        }
        private void Torch(Vector3 p)
        {
            Transform t=Empty("횃불",p);
            B("장대",t,new Vector3(0,1.5f,0),new Vector3(.16f,3f,.16f),darkWood,PrimitiveType.Cylinder);
            B("불꽃",t,new Vector3(0,3.13f,0),new Vector3(.36f,.70f,.36f),lantern,PrimitiveType.Sphere,false);
            Light l=new GameObject("불빛").AddComponent<Light>();
            l.transform.SetParent(t,false);l.transform.localPosition=new Vector3(0,3.07f,0);
            l.type=LightType.Point;l.range=8f;l.intensity=4.5f;l.color=new Color(1,.66f,.33f);
        }
        private void MakeWeather()
        {
            GameObject go=new GameObject("차가운 비");go.transform.SetParent(scenery,false);go.transform.localPosition=new Vector3(-10,16,0);
            rain=go.AddComponent<ParticleSystem>();
            var main=rain.main;main.startLifetime=2.4f;main.startSpeed=0;main.maxParticles=1600;
            main.startSize=.022f;main.startColor=new Color(.78f,.86f,.93f,.31f);main.simulationSpace=ParticleSystemSimulationSpace.World;
            var em=rain.emission;em.rateOverTime=410f;
            var shape=rain.shape;shape.shapeType=ParticleSystemShapeType.Box;shape.scale=new Vector3(85,.5f,100);
            var vel=rain.velocityOverLifetime;vel.enabled=true;vel.space=ParticleSystemSimulationSpace.World;
            vel.y=new ParticleSystem.MinMaxCurve(-11f);vel.x=new ParticleSystem.MinMaxCurve(-1.8f);
            var rend=rain.GetComponent<ParticleSystemRenderer>();rend.renderMode=ParticleSystemRenderMode.Stretch;
            rend.lengthScale=2.3f;rend.velocityScale=.13f;
            rend.sharedMaterial=M(new Color(.55f,.70f,.77f,.35f));
        }
        private void MakeLight()
        {
            RenderSettings.fog=true; RenderSettings.fogColor=new Color(.38f,.47f,.49f);
            RenderSettings.fogMode=FogMode.ExponentialSquared;RenderSettings.fogDensity=.014f;
            RenderSettings.ambientMode=UnityEngine.Rendering.AmbientMode.Flat;
            RenderSettings.ambientLight=new Color(.58f,.64f,.66f);
            GameObject sun=new GameObject("흐린 하늘 · 주광");sun.transform.SetParent(scenery,false);
            Light light=sun.AddComponent<Light>();light.type=LightType.Directional;light.color=new Color(.90f,.86f,.76f);light.intensity=1.5f;
            light.shadows=LightShadows.Soft; sun.transform.rotation=Quaternion.Euler(44,-32,0);
        }

        public MangukInteractable AddInteractable(Transform root,string title,string hint,int id)
        {
            MangukInteractable interactable=root.gameObject.AddComponent<MangukInteractable>();
            interactable.displayName=title;interactable.hint=hint;interactable.actionId=id;
            Transform mark=B("조사 표식",root,new Vector3(0,2.85f,0),new Vector3(.33f,.33f,.33f),lantern,PrimitiveType.Sphere,false);
            interactable.indicator=mark;
            return interactable;
        }
        public Transform AddPerson(string name, Vector3 pos, Material clothing, int actionId)
        {
            Transform npc=Empty(name,pos);
            MangukStylizedArt.Human(npc,skin,clothing,boot,hair,out _,out _,out _,out _);
            B("발밑 그림자",npc,new Vector3(0,.042f,0),new Vector3(.74f,.02f,.52f),mud,PrimitiveType.Cylinder,false);
            if(actionId>0)AddInteractable(npc,name,"대화하기",actionId);
            return npc;
        }
        public void PlacePeople()
        {
            AddPerson("손도익",new Vector3(-4.2f,0,-2.4f),clothDoik,1);
            AddPerson("군량 담당 군사",new Vector3(-12.4f,0,8.0f),clothDoik,3);
            AddPerson("한언석 별장",new Vector3(-2,0,17.2f),clothHan,4);
            AddPerson("정무생",new Vector3(-17,0,-11.7f),clothDoik,6);
            AddPerson("경계병",new Vector3(10,0,5.5f),clothHan,7);
            AddPerson("부상병",new Vector3(-20,0,12),clothHero,8);
            interactables = GetComponentsInChildren<MangukInteractable>(true);
        }
        public Transform MakePlayer(Vector3 position)
        {
            Transform hero=new GameObject("강윤 · 플레이어").transform;
            hero.SetParent(transform,false);hero.localPosition=position;
            CharacterController cc=hero.gameObject.AddComponent<CharacterController>();
            cc.height=2.1f;cc.radius=.35f;cc.center=new Vector3(0,1.04f,0);cc.stepOffset=.25f;cc.slopeLimit=46f;
            Transform art=MangukStylizedArt.Pivot("강윤 시각 모델",hero,Vector3.zero);
            MangukStylizedArt.Human(art,skin,clothHero,boot,hair,out Transform la,out Transform ra,out Transform ll,out Transform rl);
            MangukProtagonist p=hero.gameObject.AddComponent<MangukProtagonist>();
            p.artRoot=art;p.leftArm=la;p.rightArm=ra;p.leftLeg=ll;p.rightLeg=rl;
            return hero;
        }
    }

    public sealed class MangukRiverWave : MonoBehaviour
    {
        public float phase;
        private Vector3 start;
        private void Start(){start=transform.localPosition;}
        private void Update(){transform.localPosition=start+Vector3.right*Mathf.Sin(Time.time*.65f+phase)*.33f;}
    }
}
