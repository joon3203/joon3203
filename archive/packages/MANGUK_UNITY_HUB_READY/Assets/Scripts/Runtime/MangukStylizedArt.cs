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

        public static void Human(Transform root, Material skin, Material cloth, Material trouser, Material hair,
            out Transform leftArm, out Transform rightArm, out Transform leftLeg, out Transform rightLeg)
        {
            Transform parts = new GameObject("Body Art").transform;
            parts.SetParent(root, false);
            Block("Torso · 포", parts, new Vector3(0f, 1.17f, 0f), new Vector3(0.69f, 0.95f, 0.38f), cloth, PrimitiveType.Capsule, false);
            Block("Face", parts, new Vector3(0, 1.95f, 0.02f), new Vector3(0.46f, 0.52f, 0.45f), skin, PrimitiveType.Sphere, false);
            Block("Hair cap", parts, new Vector3(0, 2.18f, -0.035f), new Vector3(0.49f, 0.24f, 0.46f), hair, PrimitiveType.Sphere, false);
            Block("Topknot", parts, new Vector3(0, 2.35f, -0.08f), new Vector3(0.21f, 0.25f, 0.22f), hair, PrimitiveType.Sphere, false);
            leftArm = Pivot("Left arm", parts, new Vector3(-0.41f, 1.57f, 0));
            rightArm = Pivot("Right arm", parts, new Vector3(0.41f, 1.57f, 0));
            leftLeg = Pivot("Left leg", parts, new Vector3(-0.21f, 0.7f, 0));
            rightLeg = Pivot("Right leg", parts, new Vector3(0.21f, 0.7f, 0));
            Block("Left sleeve", leftArm, new Vector3(0,-0.33f,0), new Vector3(0.29f,0.74f,0.31f), cloth, PrimitiveType.Capsule, false);
            Block("Right sleeve", rightArm, new Vector3(0,-0.33f,0), new Vector3(0.29f,0.74f,0.31f), cloth, PrimitiveType.Capsule, false);
            Block("Left foot", leftLeg, new Vector3(0,-0.29f,0), new Vector3(0.22f,0.66f,0.24f), trouser, PrimitiveType.Capsule, false);
            Block("Right foot", rightLeg, new Vector3(0,-0.29f,0), new Vector3(0.22f,0.66f,0.24f), trouser, PrimitiveType.Capsule, false);
            Material belt = Material(new Color(0.19f,0.17f,0.14f));
            Block("Belt", parts, new Vector3(0,0.89f,0),new Vector3(0.73f,0.12f,0.43f),belt,PrimitiveType.Cube,false);
        }

        public static Transform Pivot(string name, Transform parent, Vector3 localPosition)
        {
            Transform t = new GameObject(name).transform;
            t.SetParent(parent, false); t.localPosition = localPosition;
            return t;
        }
    }
}
