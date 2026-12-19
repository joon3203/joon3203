using UnityEngine;

namespace MangukLedger
{
    /// <summary>Procedural low-poly geometry: no external models or licensed artwork.</summary>
    public static class MangukStylizedArt
    {
        public static Material Material(Color c, float smoothness = 0.1f, bool transparent = false)
        {
            Shader shader = Shader.Find("Universal Render Pipeline/Lit");
            if (shader == null) shader = Shader.Find("Standard");
            if (shader == null) shader = Shader.Find("Sprites/Default");
            Material m = new Material(shader);
            m.color = c;
            if (m.HasProperty("_BaseColor")) m.SetColor("_BaseColor", c);
            if (m.HasProperty("_Smoothness")) m.SetFloat("_Smoothness", smoothness);
            if (transparent)
            {
                // URP Surface Type Transparent and standard blending.
                if (m.HasProperty("_Surface")) m.SetFloat("_Surface", 1f);
                m.SetInt("_SrcBlend", (int)UnityEngine.Rendering.BlendMode.SrcAlpha);
                m.SetInt("_DstBlend", (int)UnityEngine.Rendering.BlendMode.OneMinusSrcAlpha);
                m.SetInt("_ZWrite", 0);
                m.EnableKeyword("_SURFACE_TYPE_TRANSPARENT");
                m.renderQueue = 3000;
            }
            return m;
        }

        public static Transform Block(string name, Transform parent, Vector3 pos, Vector3 scale, Material mat, PrimitiveType type = PrimitiveType.Cube, bool collides = true)
        {
            GameObject go = GameObject.CreatePrimitive(type);
            go.name = name;
            go.transform.SetParent(parent, false);
            go.transform.localPosition = pos;
            go.transform.localScale = scale;
            Renderer r = go.GetComponent<Renderer>();
            if (r != null) r.sharedMaterial = mat;
            if (!collides)
            {
                Collider collider = go.GetComponent<Collider>();
                if (collider != null) Object.Destroy(collider);
            }
            return go.transform;
        }

        public static Transform MeshObject(string name, Transform parent, Vector3 pos, Mesh mesh, Material mat, bool collides = true)
        {
            GameObject go = new GameObject(name);
            go.transform.SetParent(parent, false);
            go.transform.localPosition = pos;
            go.AddComponent<MeshFilter>().sharedMesh = mesh;
            go.AddComponent<MeshRenderer>().sharedMaterial = mat;
            if (collides) go.AddComponent<MeshCollider>();
            return go.transform;
        }

        public static Mesh TentMesh()
        {
            Vector3[] v = { new Vector3(-2,0,-2.6f), new Vector3(2,0,-2.6f), new Vector3(0,2.7f,-2.6f),
                new Vector3(-2,0,2.6f), new Vector3(2,0,2.6f),new Vector3(0,2.7f,2.6f) };
            int[] t = {0,2,1,3,4,5, 0,3,5,0,5,2, 1,2,5,1,5,4, 0,1,4,0,4,3};
            Mesh m = new Mesh { vertices = v, triangles = t };
            m.RecalculateNormals(); m.RecalculateBounds();
            return m;
        }

        public static Mesh RoofMesh(float width, float depth, float height)
        {
            float w = width / 2f, d = depth / 2f;
            Vector3[] v = { new Vector3(-w,0,-d), new Vector3(w,0,-d), new Vector3(0,height,-d),
                new Vector3(-w,0,d), new Vector3(w,0,d),new Vector3(0,height,d) };
            int[] t = {0,2,1,3,4,5, 0,3,5,0,5,2, 1,2,5,1,5,4};
            Mesh m = new Mesh { vertices = v, triangles = t };
            m.RecalculateNormals(); m.RecalculateBounds();
            return m;
        }

        private static Mesh BellMesh(float lower,float upper,float height,int sides=10)
        {
            Vector3[] v=new Vector3[(sides+1)*2];Vector2[] uv=new Vector2[v.Length];int[] tr=new int[sides*6];
            for(int i=0;i<=sides;i++)
            {
                float a=i*Mathf.PI*2/sides;
                v[i]=new Vector3(Mathf.Cos(a)*lower,0,Mathf.Sin(a)*lower*.7f);
                v[i+sides+1]=new Vector3(Mathf.Cos(a)*upper,height,Mathf.Sin(a)*upper*.7f);
                uv[i]=new Vector2((float)i/sides,0);uv[i+sides+1]=new Vector2((float)i/sides,1);
            }
            for(int i=0;i<sides;i++)
            {
                int k=i*6;
                tr[k]=i;tr[k+1]=i+sides+1;tr[k+2]=i+1;
                tr[k+3]=i+1;tr[k+4]=i+sides+1;tr[k+5]=i+sides+2;
            }
            Mesh m=new Mesh{vertices=v,uv=uv,triangles=tr};m.RecalculateNormals();return m;
        }
        private static void Stripe(string name,Transform parent,Vector3 a,Vector3 b,float width,Material mat)
        {
            Transform line=Block(name,parent,(a+b)*.5f,new Vector3(width,(b-a).magnitude,.04f),mat,PrimitiveType.Cube,false);
            line.up=(b-a).normalized;
        }
        public static void Human(Transform root, Material skin, Material cloth, Material trouser, Material hair,
            out Transform leftArm, out Transform rightArm, out Transform leftLeg, out Transform rightLeg)
        {
            // Multi-part human silhouette: layered cloth, robe panels, long sleeves,
            // face detailing, knotted hair, scholar's satchel and tied book.
            Transform parts=Pivot("손으로 다듬은 의복과 인물",root,Vector3.zero);
            Material contrast=Material(new Color(.79f,.66f,.46f));
            Material seam=Material(new Color(.13f,.15f,.15f));
            Material pale=Material(new Color(.68f,.68f,.62f));
            Material ink=Material(new Color(.065f,.066f,.065f));
            Material satchel=Material(new Color(.45f,.29f,.19f));
            // Overlapping bell-shaped jeogori and the draped skirt/po give a more natural silhouette.
            MeshObject("넓게 퍼지는 도포 자락",parts,new Vector3(0,.24f,0),BellMesh(.57f,.32f,1.15f,14),cloth,false);
            MeshObject("속저고리",parts,new Vector3(0,1.08f,0),BellMesh(.36f,.47f,.66f,12),pale,false);
            MeshObject("어깨가 잡힌 겉저고리",parts,new Vector3(0,1.03f,-.015f),BellMesh(.39f,.51f,.68f,12),cloth,false);
            Block("천을 묶은 허리띠",parts,new Vector3(0,.97f,0),new Vector3(.82f,.11f,.62f),seam,PrimitiveType.Cube,false);
            Block("허리띠 마감",parts,new Vector3(.23f,.98f,-.32f),new Vector3(.16f,.15f,.06f),contrast,PrimitiveType.Cube,false);
            Stripe("깃 가장자리 • 왼쪽",parts,new Vector3(-.32f,1.64f,-.37f),new Vector3(.16f,1.09f,-.39f),.095f,pale);
            Stripe("깃 가장자리 • 오른쪽",parts,new Vector3(.31f,1.63f,-.38f),new Vector3(-.14f,1.13f,-.40f),.075f,seam);
            Stripe("매듭으로 내려오는 끈",parts,new Vector3(.12f,.97f,-.39f),new Vector3(.18f,.50f,-.39f),.064f,contrast);
            // Folded cloak is a visible asymmetric silhouette cue rather than the old capsule.
            Transform cape=MeshObject("젖은 어깨 두루마기",parts,new Vector3(0,1.46f,.23f),BellMesh(.55f,.42f,.28f,12),cloth,false);
            cape.localRotation=Quaternion.Euler(0,0,0);
            Block("목",parts,new Vector3(0,1.77f,.02f),new Vector3(.23f,.32f,.22f),skin,PrimitiveType.Cylinder,false);
            Block("고개",parts,new Vector3(0,2.04f,.03f),new Vector3(.48f,.56f,.46f),skin,PrimitiveType.Sphere,false);
            Block("콧대",parts,new Vector3(0,2.01f,-.232f),new Vector3(.115f,.20f,.13f),skin,PrimitiveType.Sphere,false);
            for(int side=-1;side<=1;side+=2)
            {
                float x=side*.115f;
                Block("눈썹",parts,new Vector3(x,2.116f,-.204f),new Vector3(.12f,.030f,.023f),hair,PrimitiveType.Cube,false);
                Block("눈동자",parts,new Vector3(x,2.063f,-.234f),new Vector3(.046f,.035f,.025f),ink,PrimitiveType.Sphere,false);
                Block("귀",parts,new Vector3(side*.237f,2.027f,.035f),new Vector3(.07f,.135f,.095f),skin,PrimitiveType.Sphere,false);
            }
            Block("입술",parts,new Vector3(0,1.914f,-.220f),new Vector3(.092f,.018f,.019f),satchel,PrimitiveType.Cube,false);
            Block("머리카락",parts,new Vector3(0,2.27f,.035f),new Vector3(.5f,.22f,.48f),hair,PrimitiveType.Sphere,false);
            Block("상투",parts,new Vector3(0,2.46f,.056f),new Vector3(.2f,.27f,.20f),hair,PrimitiveType.Sphere,false);
            Block("상투 끈",parts,new Vector3(0,2.39f,.06f),new Vector3(.23f,.06f,.23f),contrast,PrimitiveType.Cylinder,false);
            leftArm=Pivot("왼팔 관절",parts,new Vector3(-.49f,1.66f,0));
            rightArm=Pivot("오른팔 관절",parts,new Vector3(.49f,1.66f,0));
            leftLeg=Pivot("왼다리 관절",parts,new Vector3(-.22f,.72f,.045f));
            rightLeg=Pivot("오른다리 관절",parts,new Vector3(.22f,.72f,.045f));
            Transform sleeveL=MeshObject("넓은 왼팔 소매",leftArm,new Vector3(0,-.70f,0),BellMesh(.24f,.15f,.67f,10),cloth,false);
            Transform sleeveR=MeshObject("넓은 오른팔 소매",rightArm,new Vector3(0,-.70f,0),BellMesh(.24f,.15f,.67f,10),cloth,false);
            Block("왼손",leftArm,new Vector3(0,-.68f,-.015f),new Vector3(.15f,.24f,.18f),skin,PrimitiveType.Sphere,false);
            Block("오른손",rightArm,new Vector3(0,-.68f,-.015f),new Vector3(.15f,.24f,.18f),skin,PrimitiveType.Sphere,false);
            for(int side=-1;side<=1;side+=2)
            {
                Transform leg=side<0?leftLeg:rightLeg;
                Block("속바지",leg,new Vector3(0,-.29f,0),new Vector3(.26f,.62f,.29f),trouser,PrimitiveType.Capsule,false);
                Block("가죽 신발",leg,new Vector3(0,-.61f,-.08f),new Vector3(.30f,.20f,.48f),seam,PrimitiveType.Capsule,false);
            }
            // Scholar's bound book is a unique feature of Gang Yun, visually ties the player to the narrative.
            Block("옆구리 가죽 가방",parts,new Vector3(.48f,.88f,.13f),new Vector3(.35f,.53f,.3f),satchel,PrimitiveType.Cube,false);
            Block("장부의 모서리",parts,new Vector3(.47f,.92f,-.11f),new Vector3(.25f,.28f,.11f),pale,PrimitiveType.Cube,false);
            Stripe("가방 어깨끈",parts,new Vector3(-.33f,1.56f,-.41f),new Vector3(.48f,.85f,.18f),.08f,satchel);
        }

        public static Transform Pivot(string name, Transform parent, Vector3 localPosition)
        {
            Transform t = new GameObject(name).transform;
            t.SetParent(parent, false); t.localPosition = localPosition;
            return t;
        }
    }
}
