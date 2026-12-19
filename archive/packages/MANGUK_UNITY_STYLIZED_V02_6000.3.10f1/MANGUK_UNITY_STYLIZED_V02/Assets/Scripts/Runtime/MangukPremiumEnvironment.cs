using System;
using UnityEngine;
using Random = UnityEngine.Random;

namespace MangukLedger
{
    /// <summary>
    /// Bespoke, procedural art pass. The scene is built from polygon meshes, painted texture assets,
    /// tile-roof architecture, sculpted tree crowns and grass batches rather than Unity primitive blocks.
    /// World coordinates match Chapter 01's interactables/quest so gameplay is preserved.
    /// </summary>
    public static class MangukPremiumEnvironment
    {
        private static Transform root;
        private static Material ground, dirt, water, rock, plaster, roof, wood, paleWood, canvas, straw, leaves, leaves2, leaves3, stone, dark, paper, rope, fire, banner, rice, reed;
        private static Material[] grassMats;
        private static Material jarMat;
        private static int seed = 1388;
        private static float H(float x,float z)
        {
            // Keep gameplay areas level, raise the inaccessible distant perimeter.
            float edge = Mathf.Max(0, Mathf.Abs(x+13)-56) * .14f;
            float far = Mathf.Max(0,Mathf.Abs(z)-57)*.12f;
            return (edge+far)*(1.2f+.27f*Mathf.Sin(z*.13f+x*.07f));
        }
        private static Material Mat(string texture,Color tint,float smooth=0.03f,bool transparent=false)
        {
            Material m = MangukStylizedArt.Material(tint,smooth,transparent);
            Texture2D tx = Resources.Load<Texture2D>("Art/"+texture);
            if(tx!=null)
            {
                tx.wrapMode=TextureWrapMode.Repeat;
                if(m.HasProperty("_BaseMap"))m.SetTexture("_BaseMap",tx);
                if(m.HasProperty("_MainTex"))m.SetTexture("_MainTex",tx);
                if(m.HasProperty("_BaseMap"))m.SetTextureScale("_BaseMap",new Vector2(1,1));
            }
            m.enableInstancing=true;
            return m;
        }
        private static Transform Empty(string name, Transform parent, Vector3 pos)
        {
            Transform t=new GameObject(name).transform;t.SetParent(parent,false);t.localPosition=pos;return t;
        }
        private static Transform Box(string name,Transform parent,Vector3 pos,Vector3 scale,Material material,bool collide=false)
            => MangukStylizedArt.Block(name,parent,pos,scale,material,PrimitiveType.Cube,collide);
        private static Transform MeshGO(string name,Transform parent,Vector3 pos,Mesh mesh,Material mat,bool collision=false)
            => MangukStylizedArt.MeshObject(name,parent,pos,mesh,mat,collision);
        private static Vector3 Polar(float r,float a,float h)=>new Vector3(Mathf.Cos(a)*r,h,Mathf.Sin(a)*r);
        private static void Rod(string name,Transform parent,Vector3 a,Vector3 b,float width,Material mat,int sides=7)
        {
            Vector3 d=b-a;
            Transform t=MeshGO(name,parent,a,Frustum(width,width,d.magnitude,sides),mat);
            t.up=d.normalized;
        }
        private static Mesh Frustum(float r0,float r1,float h,int sides=8)
        {
            Vector3[] v=new Vector3[(sides+1)*2];Vector2[] u=new Vector2[v.Length];int[] tri=new int[sides*6];
            for(int i=0;i<=sides;i++)
            {
                float a=(float)i/sides*Mathf.PI*2f;
                v[i]=new Vector3(Mathf.Cos(a)*r0,0,Mathf.Sin(a)*r0);
                v[i+sides+1]=new Vector3(Mathf.Cos(a)*r1,h,Mathf.Sin(a)*r1);
                u[i]=new Vector2((float)i/sides,0);u[i+sides+1]=new Vector2((float)i/sides,h);
            }
            for(int i=0;i<sides;i++)
            {
                int p=i*6;tri[p]=i;tri[p+1]=i+sides+1;tri[p+2]=i+1;
                tri[p+3]=i+1;tri[p+4]=i+sides+1;tri[p+5]=i+sides+2;
            }
            Mesh m=new Mesh{vertices=v,uv=u,triangles=tri};m.RecalculateNormals();m.RecalculateBounds();return m;
        }
        public static void Build(Transform parent)
        {
            root=Empty("ART DIRECTION • 고려의 마지막 여름",parent,Vector3.zero);
            Random.InitState(seed);
            ground=Mat("Ground",new Color(.93f,1f,.91f));dirt=Mat("Dirt",Color.white);
            water=Mat("Water",new Color(.63f,.88f,.87f,.95f),.78f,true);
            rock=Mat("Cliff",new Color(.83f,.9f,1f));stone=Mat("Stone",Color.white);
            plaster=Mat("Plaster",Color.white);roof=Mat("Roof",new Color(.91f,.94f,1f));
            wood=Mat("Bark",new Color(.78f,.79f,.80f));paleWood=Mat("Bark",new Color(1.15f,1.08f,.83f));
            canvas=Mat("Canvas",new Color(.94f,.94f,.86f));straw=Mat("Straw",Color.white);
            leaves=Mat("Leaf",new Color(.54f,.77f,.75f));leaves2=Mat("Leaf",new Color(.72f,.92f,.73f));leaves3=Mat("Leaf",new Color(.47f,.62f,.70f));
            dark=Mat("Roof",new Color(.54f,.58f,.59f));paper=Mat("Paper",new Color(1,.98f,.89f));
            rope=Mat("Straw",new Color(.65f,.53f,.38f));
            fire=MangukStylizedArt.Material(new Color(1f,.56f,.17f));
            if(fire.HasProperty("_EmissionColor")) {fire.EnableKeyword("_EMISSION");fire.SetColor("_EmissionColor",new Color(2.8f,1.2f,.33f));}
            banner=Mat("Canvas",new Color(.54f,.22f,.18f));rice=Mat("Leaf",new Color(1.27f,1.13f,.67f));reed=Mat("Straw",new Color(.68f,.87f,.65f));
            grassMats = new[]{
                MangukStylizedArt.Material(new Color(.23f,.39f,.27f)),
                MangukStylizedArt.Material(new Color(.29f,.45f,.30f)),
                MangukStylizedArt.Material(new Color(.45f,.49f,.30f))
            };
            Terrain();Roads();River();Hills();Architecture();Camp();Fields();Foliage();SetDressing();Lanterns();
        }
        private static void Terrain()
        {
            const int nx=98,nz=122;float x0=-76,z0=-81,dx=1.42f,dz=1.37f;
            Vector3[] v=new Vector3[(nx+1)*(nz+1)];Vector2[] uv=new Vector2[v.Length];int[] triangles=new int[nx*nz*6];
            for(int z=0;z<=nz;z++)for(int x=0;x<=nx;x++)
            {
                int i=z*(nx+1)+x;float wx=x0+x*dx,wz=z0+z*dz;
                float noise=Mathf.PerlinNoise(wx*.07f,wz*.07f)*.12f+.09f*Mathf.PerlinNoise(wx*.41f,wz*.41f);
                v[i]=new Vector3(wx,-.075f+H(wx,wz)+noise*(Mathf.Abs(wx)>55?2f:.15f),wz);
                uv[i]=new Vector2(wx*.105f,wz*.105f);
            }
            int t=0;
            for(int z=0;z<nz;z++)for(int x=0;x<nx;x++)
            {
                int i=z*(nx+1)+x;triangles[t++]=i;triangles[t++]=i+nx+1;triangles[t++]=i+1;
                triangles[t++]=i+1;triangles[t++]=i+nx+1;triangles[t++]=i+nx+2;
            }
            Mesh m=new Mesh();m.indexFormat=UnityEngine.Rendering.IndexFormat.UInt32;m.vertices=v;m.uv=uv;m.triangles=triangles;m.RecalculateNormals();m.RecalculateBounds();
            MeshGO("손으로 칠한 초지 • 굴곡 지형",root,Vector3.zero,m,ground,true);
            for(int i=0;i<85;i++)
            {
                float x=Random.Range(-70f,18f),z=Random.Range(-72f,70f);
                if(InPath(x,z)||x< -53f && z> -40f && z<48f)continue;
                float s=Random.Range(.55f,2.4f);
                MeshGO("이끼와 진흙",root,new Vector3(x,.035f+H(x,z),z),Disc(s,0.01f,11),i%2==0?ground:dirt);
            }
        }
        private static bool InPath(float x,float z)
        {
            return Mathf.Abs(x)<4.2f && Mathf.Abs(z)<33 || Mathf.Abs(z-6)<3.4f&&x>-53&&x<2 || Mathf.Abs(z-0)<3f&&x>0&&x<27;
        }
        private static Mesh Disc(float r,float thickness,int seg)
        {
            Vector3[] v=new Vector3[seg+1];Vector2[] u=new Vector2[v.Length];int[] tr=new int[seg*3];
            v[0]=Vector3.zero;u[0]=new Vector2(.5f,.5f);
            for(int i=0;i<seg;i++)
            {
                float a=2*Mathf.PI*i/seg;
                v[i+1]=new Vector3(Mathf.Cos(a)*r*(.92f+.08f*Mathf.Sin(i*18.91f)),thickness,Mathf.Sin(a)*r);
                u[i+1]=new Vector2(.5f+.5f*Mathf.Cos(a),.5f+.5f*Mathf.Sin(a));
                tr[i*3]=0;tr[i*3+1]=(i+1)%seg+1;tr[i*3+2]=i+1;
            }
            Mesh m=new Mesh{vertices=v,uv=u,triangles=tr};m.RecalculateNormals();return m;
        }
        private static void Roads()
        {
            Road("군영의 젖은 행군로",new Vector3(-1,.04f,-45),new Vector3(-1,.04f,40),4.6f);
            Road("강으로 이어지는 길",new Vector3(-4,.05f,0),new Vector3(25,.05f,0),3.3f);
            Road("덕암리 길",new Vector3(-57,.05f,6),new Vector3(0,.05f,6),3.1f);
            Road("마을 옆 샛길",new Vector3(-44,.052f,-40),new Vector3(-44,.052f,44),2.1f);
            for(int i=0;i<85;i++)
            {
                float x=Random.Range(-52f,15f),z=Random.Range(-48f,42f);
                if(!InPath(x,z))continue;
                Vector3 p=new Vector3(x,.07f,z);
                MeshGO("고인 빗물",root,p,Disc(Random.Range(.12f,.55f),.009f,10),water);
            }
        }
        private static void Road(string name,Vector3 from,Vector3 to,float width)
        {
            Vector3 d=to-from;int count=Mathf.CeilToInt(d.magnitude*1.2f);
            Vector3 n=new Vector3(-d.z,0,d.x).normalized;
            Vector3[] verts=new Vector3[(count+1)*2];Vector2[] uv=new Vector2[verts.Length];int[] tri=new int[count*6];
            for(int i=0;i<=count;i++)
            {
                float a=(float)i/count;Vector3 p=Vector3.Lerp(from,to,a);float w=width*(.93f+.065f*Mathf.Sin(a*35f)+.03f*Mathf.Sin(a*87f));
                verts[i*2]=p-n*w*.5f;verts[i*2+1]=p+n*w*.5f;
                uv[i*2]=new Vector2(0,a*d.magnitude*.25f);uv[i*2+1]=new Vector2(1,a*d.magnitude*.25f);
                if(i<count){int k=i*6;int j=i*2;tri[k]=j;tri[k+1]=j+2;tri[k+2]=j+1;tri[k+3]=j+1;tri[k+4]=j+2;tri[k+5]=j+3;}
            }
            Mesh m=new Mesh{vertices=verts,uv=uv,triangles=tri};m.RecalculateNormals();MeshGO(name,root,Vector3.zero,m,dirt);
        }
        private static void River()
        {
            Transform river=Empty("불어난 압록강과 안개",root,Vector3.zero);
            const int nx=18,nz=160;float x0=25f,z0=-85f;
            Vector3[] verts=new Vector3[(nx+1)*(nz+1)];Vector2[] u=new Vector2[verts.Length];int[] t=new int[nx*nz*6];
            for(int z=0;z<=nz;z++)for(int x=0;x<=nx;x++)
            {
                int i=z*(nx+1)+x;float xx=x0+x*2.5f,zz=z0+z*1.1f;
                verts[i]=new Vector3(xx,.11f+.022f*Mathf.Sin(zz*.44f+xx*.68f),zz);
                u[i]=new Vector2(xx*.08f,zz*.16f);
            }
            int k=0;for(int z=0;z<nz;z++)for(int x=0;x<nx;x++)
            {
                int i=z*(nx+1)+x;t[k++]=i;t[k++]=i+nx+1;t[k++]=i+1;t[k++]=i+1;t[k++]=i+nx+1;t[k++]=i+nx+2;
            }
            Mesh m=new Mesh();m.indexFormat=UnityEngine.Rendering.IndexFormat.UInt32;m.vertices=verts;m.uv=u;m.triangles=t;m.RecalculateNormals();
            Transform surface=MeshGO("물결이 있는 수면",river,Vector3.zero,m,water);
            surface.gameObject.AddComponent<MangukWaterScroll>().speed=new Vector2(.024f,.046f);
            for(int i=0;i<130;i++)
            {
                float z=Random.Range(-75,75),x=Random.Range(24.9f,29f);
                Vector3 p=new Vector3(x,.05f,z);
                Rock(p,Random.Range(.25f,.85f),i%3==0?stone:rock);
                if(i%2==0)Tuft(new Vector3(x-.38f,.04f,z),Random.Range(.65f,1.2f),reed,7);
            }
            for(int i=0;i<80;i++)
            {
                Vector3 p=new Vector3(Random.Range(30,56),.17f,Random.Range(-80,80));
                Transform w=MeshGO("흰 물결",river,p,Disc(Random.Range(.15f,.45f),0,10),paper);
                w.localScale=new Vector3(1,.1f,.1f);
            }
        }
        private static void Hills()
        {
            Transform hills=Empty("수묵화처럼 겹치는 먼 산세",root,Vector3.zero);
            for(int side=0;side<3;side++)
            {
                for(int i=0;i<12;i++)
                {
                    float z=-85+i*16+Random.Range(-9,9);
                    float x= side==0?-95f:side==1?80f:Random.Range(-80,65);
                    if(side==2)z=Random.value<.5f?-103f:103f;
                    float scale=Random.Range(24f,47f);
                    float height=Random.Range(22f,49f);
                    Mountain(hills,new Vector3(x,-3,z),scale,height,side);
                }
            }
        }
        private static void Mountain(Transform parent,Vector3 p,float radius,float height,int layer)
        {
            const int n=14, rings=5;
            Vector3[] v=new Vector3[(rings+1)*n];Vector2[] uv=new Vector2[v.Length];int[] t=new int[rings*n*6];
            for(int r=0;r<=rings;r++)for(int i=0;i<n;i++)
            {
                float f=(float)r/rings,a=i*Mathf.PI*2/n;
                float rr=radius*(1-f)*(1+.15f*Mathf.Sin(a*5+seed+layer));
                float y=height*f*(.88f+.13f*Mathf.Sin(a*3+3));
                int j=r*n+i;v[j]=new Vector3(Mathf.Cos(a)*rr,y,Mathf.Sin(a)*rr);uv[j]=new Vector2(i*.32f,f*3.5f);
            }
            int k=0;for(int r=0;r<rings;r++)for(int i=0;i<n;i++)
            {
                int j=r*n+i,next=r*n+(i+1)%n,above=j+n,aboveN=next+n;
                t[k++]=j;t[k++]=above;t[k++]=next;t[k++]=next;t[k++]=above;t[k++]=aboveN;
            }
            Mesh m=new Mesh{vertices=v,uv=uv,triangles=t};m.RecalculateNormals();
            MeshGO("먼 산 / 장마의 봉우리",parent,p,m,layer==0?rock:layer==1?dark:stone);
        }
        private static void Architecture()
        {
            Transform village=Empty("덕암리 • 빗물 젖은 초가와 기와집",root,Vector3.zero);
            House(village,new Vector3(-42,0,18),7,true);
            House(village,new Vector3(-51,0,31),-12,false);
            House(village,new Vector3(-31,0,29),-8,true);
            House(village,new Vector3(-44,0,-9),19,false);
            House(village,new Vector3(-51,0,-29),-15,false);
            House(village,new Vector3(-37,0,-31),12,false);
            for(int i=0;i<11;i++)
            {
                float x=-54+Random.Range(0,26),z=Random.Range(-37,38);
                if(Mathf.Abs(z-6)<3.2f)continue;
                Fencing(village,new Vector3(x,0,z),Random.Range(3.0f,8.0f),Random.Range(0,360));
            }
            Well(village,new Vector3(-36,0,20));
        }
        private static void House(Transform parent,Vector3 pos,float yaw,bool tile)
        {
            Transform house=Empty(tile?"기와집 • 서까래와 창호":"초가 • 흙벽과 짚지붕",parent,pos);
            house.localRotation=Quaternion.Euler(0,yaw,0);
            float w=tile?7.6f:6.7f,d=tile?5.7f:5.2f,h=tile?2.55f:2.2f;
            Box("높은 주춧돌",house,new Vector3(0,.17f,0),new Vector3(w+.4f,.33f,d+.45f),stone,true);
            Box("마른 흙벽",house,new Vector3(0,h*.51f+.25f,0),new Vector3(w,h,d),plaster,true);
            for(int s=-1;s<=1;s+=2)
                for(int q=-1;q<=1;q+=2)
                {
                    Box("기둥",house,new Vector3(s*w*.48f,h*.55f+.2f,q*d*.49f),new Vector3(.24f,h+.18f,.25f),wood);
                }
            for(int q=-1;q<=1;q+=2)
            {
                Box("도리",house,new Vector3(0,h+.25f,q*d*.49f),new Vector3(w+.6f,.25f,.27f),wood);
            }
            for(int s=-1;s<=1;s+=2)
                Box("측면 도리",house,new Vector3(s*w*.49f,h+.25f,0),new Vector3(.25f,.23f,d+.55f),wood);
            Mesh roofMesh=CurvedRoof(w+1.5f,d+1.6f,tile?2.1f:1.6f,16,14);
            MeshGO("곡선 처마 • 양쪽 지붕",house,new Vector3(0,h+.32f,0),roofMesh,tile?roof:straw);
            Rod("마루 용마루",house,new Vector3(-w*.57f,h+2.34f,0),new Vector3(w*.57f,h+2.34f,0),tile?.18f:.16f,tile?dark:straw);
            for(int j=-5;j<=5;j++)
            {
                float x=j*w*.11f;
                Rod("서까래",house,new Vector3(x,h+.20f,-d*.64f),new Vector3(x,h+1.7f,0),.055f,wood);
                Rod("서까래",house,new Vector3(x,h+1.7f,0),new Vector3(x,h+.20f,d*.64f),.055f,wood);
            }
            Box("문틀",house,new Vector3(0,1.35f,-d*.507f),new Vector3(1.88f,2.36f,.17f),wood);
            Box("한지 문살 바탕",house,new Vector3(0,1.30f,-d*.52f-.02f),new Vector3(1.52f,1.95f,.10f),paper);
            for(int i=-2;i<=2;i++)
                Box("창호 세로살",house,new Vector3(i*.27f,1.30f,-d*.53f-.08f),new Vector3(.035f,1.95f,.04f),paleWood);
            for(int i=0;i<6;i++)
                Box("창호 가로살",house,new Vector3(0,.45f+i*.34f,-d*.53f-.08f),new Vector3(1.56f,.035f,.04f),paleWood);
            for(int side=-1;side<=1;side+=2)
            {
                float x=side*w*.32f;
                Box("창문 나무틀",house,new Vector3(x,1.55f,-d*.509f),new Vector3(1.18f,1.05f,.12f),wood);
                Box("창호 한지",house,new Vector3(x,1.55f,-d*.53f),new Vector3(.95f,.86f,.085f),paper);
                for(int a=-1;a<=1;a+=2)Box("세로 창살",house,new Vector3(x+a*.20f,1.55f,-d*.542f),new Vector3(.035f,.9f,.035f),wood);
                for(int a=-1;a<=1;a+=2)Box("가로 창살",house,new Vector3(x,1.55f+a*.21f,-d*.542f),new Vector3(1.0f,.035f,.035f),wood);
            }
            for(int i=0;i<3;i++)
                Box("돌계단",house,new Vector3(0,.09f+(2-i)*.12f,-d*.53f-.55f-i*.42f),new Vector3(2.3f+i*.28f,.2f, .45f),stone,true);
            if(tile)
            {
                for(int i=-3;i<=3;i++)
                {
                    Rod("기와 마루 끝장식",house,new Vector3(i*w*.17f,h+.23f,-d*.64f),new Vector3(i*w*.17f,h+.42f,-d*.7f),.048f,dark);
                }
            }
            else
            {
                for(int i=0;i<7;i++)
                {
                    float x=Random.Range(-w*.45f,w*.45f),z=Random.Range(-d*.5f,d*.5f);
                    Rod("흘러내린 초가지붕",house,new Vector3(x,h+.9f,z),new Vector3(x+.2f,h+.22f,z-.2f),.035f,straw);
                }
            }
            for(int i=0;i<3;i++)Jar(house,new Vector3(w*.42f+i*.47f-.7f,.32f,-d*.65f-1.0f),Random.Range(.55f,.85f));
        }
        private static Mesh CurvedRoof(float width,float depth,float height,int nx,int nz)
        {
            Vector3[] v=new Vector3[(nx+1)*(nz+1)];Vector2[] uv=new Vector2[v.Length];int[] t=new int[nx*nz*6];
            for(int z=0;z<=nz;z++)for(int x=0;x<=nx;x++)
            {
                float fx=(float)x/nx, fz=(float)z/nz;
                float a=(fz-.5f)*2f;
                float y=height*(1-Mathf.Pow(Mathf.Abs(a),1.35f)) + .36f*Mathf.Pow(Mathf.Abs(a),5f) + .24f*Mathf.Pow(Mathf.Abs(fx-.5f)*2,4);
                int i=z*(nx+1)+x;
                v[i]=new Vector3((fx-.5f)*width,y,(fz-.5f)*depth);uv[i]=new Vector2(fx*7.0f,fz*6f);
            }
            int k=0;
            for(int z=0;z<nz;z++)for(int x=0;x<nx;x++)
            {
                int i=z*(nx+1)+x;t[k++]=i;t[k++]=i+nx+1;t[k++]=i+1;t[k++]=i+1;t[k++]=i+nx+1;t[k++]=i+nx+2;
            }
            Mesh m=new Mesh{vertices=v,uv=uv,triangles=t};m.RecalculateNormals();return m;
        }
        private static void Well(Transform parent,Vector3 pos)
        {
            Transform t=Empty("둥근 돌우물",parent,pos);
            for(int i=0;i<13;i++)
            {
                float a=i*Mathf.PI*2/13;
                Transform b=Box("낡은 우물 돌",t,new Vector3(Mathf.Cos(a)*1.06f,.42f,Mathf.Sin(a)*1.06f),new Vector3(.66f,.75f,.52f),stone,true);
                b.localRotation=Quaternion.Euler(0,-a*Mathf.Rad2Deg,0);
            }
            MeshGO("우물 속 어두운 물",t,new Vector3(0,.73f,0),Disc(.87f,0,32),water);
            Rod("우물 기둥",t,new Vector3(-1.03f,.6f,0),new Vector3(-1.03f,2.6f,0),.11f,wood);
            Rod("우물 기둥",t,new Vector3(1.03f,.6f,0),new Vector3(1.03f,2.6f,0),.11f,wood);
            Rod("두레박 걸이",t,new Vector3(-1.03f,2.55f,0),new Vector3(1.03f,2.55f,0),.09f,wood);
        }
        private static void Fencing(Transform parent,Vector3 pos,float length,float yaw)
        {
            Transform t=Empty("갈라진 나무울타리",parent,pos);t.localRotation=Quaternion.Euler(0,yaw,0);
            int count=Mathf.CeilToInt(length/.8f);
            for(int i=0;i<=count;i++)
            {
                float x=(i/(float)count-.5f)*length;
                Rod("기울어진 말뚝",t,new Vector3(x,0,0),new Vector3(x+Random.Range(-.13f,.13f),Random.Range(1.1f,1.8f),0),.065f,wood);
            }
            for(int i=0;i<2;i++)
                Rod("울타리 널빤지",t,new Vector3(-length*.5f,.52f+i*.43f,0),new Vector3(length*.5f,.56f+i*.43f,0),.07f,paleWood);
        }
        private static void Camp()
        {
            Transform camp=Empty("군영 • 길게 이어지는 회군의 밤",root,Vector3.zero);
            for(int row=0;row<3;row++)for(int col=0;col<4;col++)
            {
                float x=-23+col*9.1f,z=-24+row*12.8f;
                if(x> -6 && z>-13)continue;
                Tent(camp,new Vector3(x,0,z),Random.Range(-8,8));
            }
            for(int i=0;i<18;i++)
            {
                float x= -27 + i*3.3f;
                Rod("비틀어진 방책",camp,new Vector3(x,0,32),new Vector3(x+Random.Range(-.13f,.13f),2.7f,32),.13f,wood);
                if(i>0)Rod("방책의 가로목",camp,new Vector3(x-3.3f,1.3f,32),new Vector3(x,1.3f,32),.07f,paleWood);
            }
            for(int i=0;i<14;i++)
            {
                Vector3 p=new Vector3(Random.Range(-23,17),0,Random.Range(-28,32));
                if(InPath(p.x,p.z))continue;
                Crates(camp,p,Random.Range(.65f,1.2f));
            }
            for(int i=0;i<3;i++)
                Flag(camp,new Vector3(-19+i*17,0,30.6f),Random.Range(4.4f,6.1f));
            for(int i=0;i<6;i++)
            {
                Vector3 p=new Vector3(-18+i*7,0,Random.Range(-28,-19));
                Rack(camp,p);
            }
            Cart(camp,new Vector3(3,0,22));
            Campfire(camp,new Vector3(-6,0,-14));
            Campfire(camp,new Vector3(6,0,20));
        }
        private static void Tent(Transform parent,Vector3 pos,float yaw)
        {
            Transform t=Empty("깃대와 밧줄이 있는 군막",parent,pos);t.localRotation=Quaternion.Euler(0,yaw,0);
            MeshGO("물 먹은 군막 천",t,new Vector3(0,.1f,0),TentShape(),canvas,true);
            Rod("앞 장대",t,new Vector3(0,0,-2.6f),new Vector3(0,3.1f,-2.6f),.08f,wood);
            Rod("뒤 장대",t,new Vector3(0,0,2.6f),new Vector3(0,3.1f,2.6f),.08f,wood);
            Rod("천막 용마루",t,new Vector3(0,2.8f,-3f),new Vector3(0,2.8f,3f),.065f,wood);
            Box("어둠 속 천막 입구",t,new Vector3(0,.96f,-2.69f),new Vector3(1.05f,1.73f,.06f),dark);
            for(int side=-1;side<=1;side+=2)
                for(int forward=-1;forward<=1;forward+=2)
                {
                    Vector3 a=new Vector3(side*2.25f,1.04f,forward*2.4f);
                    Vector3 b=new Vector3(side*3.3f,.13f,forward*3.45f);
                    Rod("고정 밧줄",t,a,b,.018f,rope,5);
                    Rod("말뚝",t,b,b+Vector3.up*.35f,.065f,wood);
                }
            for(int i=0;i<4;i++)Box("묶인 군장",t,new Vector3(2.3f+i*.26f,.28f,-1.8f),new Vector3(.38f,.32f,.5f),straw);
        }
        private static Mesh TentShape()
        {
            Vector3[] v={new Vector3(-2.4f,0,-2.6f),new Vector3(0,2.7f,-2.6f),new Vector3(2.4f,0,-2.6f),
                         new Vector3(-2.4f,0,2.6f),new Vector3(0,2.7f,2.6f),new Vector3(2.4f,0,2.6f)};
            int[] tr={0,1,3, 3,1,4, 1,2,4, 4,2,5, 0,2,1,3,4,5};
            Vector2[] uv={new Vector2(0,0),new Vector2(1,1),new Vector2(2,0),new Vector2(0,2),new Vector2(1,3),new Vector2(2,2)};
            Mesh m=new Mesh{vertices=v,uv=uv,triangles=tr};m.RecalculateNormals();return m;
        }
        private static void Crates(Transform parent,Vector3 pos,float s)
        {
            Transform t=Empty("묶인 군량 상자",parent,pos);
            for(int i=0;i<2;i++)
            {
                Vector3 p=new Vector3(i*s*.38f,(i+1)*s*.34f,0);
                Box("목재 상자",t,p,new Vector3(1.4f*s,.68f*s,.85f*s),paleWood,true);
                Box("목재 테두리",t,p+new Vector3(0,s*.26f,-s*.44f),new Vector3(1.4f*s,.06f*s,.06f*s),wood);
                for(int j=-1;j<=1;j+=2)Box("상자 띠",t,p+new Vector3(j*.48f*s,0,-s*.442f),new Vector3(.085f*s,.68f*s,.05f*s),wood);
            }
        }
        private static void Cart(Transform parent,Vector3 pos)
        {
            Transform t=Empty("징발 수레 • 목제 바퀴",parent,pos);
            Box("수레 짐칸",t,new Vector3(0,.96f,0),new Vector3(2.9f,.32f,4.3f),paleWood);
            for(int side=-1;side<=1;side+=2)
            {
                Box("수레 측판",t,new Vector3(side*1.36f,1.53f,0),new Vector3(.17f,.96f,4.4f),wood);
                for(int i=-1;i<=1;i+=2)
                {
                    Transform wheel=Empty("바퀴",t,new Vector3(side*1.68f,.78f,i*1.34f));
                    Transform rim=MeshGO("나무 테",wheel,Vector3.zero,Frustum(.82f,.82f,.12f,20),wood);
                    rim.localRotation=Quaternion.Euler(0,0,90);
                    Rod("바퀴 차축",wheel,new Vector3(-.07f,0,0),new Vector3(.15f,0,0),.16f,stone);
                    for(int a=0;a<10;a++)
                    {
                        float angle=a*Mathf.PI/5;
                        Rod("바퀴 살",wheel,new Vector3(0,0,0),new Vector3(0,Mathf.Cos(angle)*.78f,Mathf.Sin(angle)*.78f),.055f,paleWood);
                    }
                }
            }
            for(int i=0;i<4;i++)Box("덮어둔 군량 자루",t,new Vector3(Random.Range(-.8f,.8f),1.45f,Random.Range(-1.5f,1.5f)),new Vector3(.8f,.7f,1.0f),straw);
        }
        private static void Rack(Transform parent,Vector3 pos)
        {
            Transform t=Empty("창과 방패를 걸어놓은 받침",parent,pos);
            Rod("받침",t,new Vector3(-1.2f,0,0),new Vector3(-1.2f,2.0f,0),.09f,wood);
            Rod("받침",t,new Vector3(1.2f,0,0),new Vector3(1.2f,2.0f,0),.09f,wood);
            Rod("가로 받침",t,new Vector3(-1.25f,1.7f,0),new Vector3(1.25f,1.7f,0),.09f,wood);
            for(int i=0;i<7;i++)
            {
                float x=-1.1f+i*.36f;
                Rod("젖은 장창",t,new Vector3(x,.1f,.13f),new Vector3(x,3.5f,.12f),.035f,wood);
                Rod("창날",t,new Vector3(x,3.5f,.12f),new Vector3(x,3.85f,.12f),.056f,stone);
            }
        }
        private static void Flag(Transform parent,Vector3 pos,float h)
        {
            Transform t=Empty("회군의 군기",parent,pos);
            Rod("군기 장대",t,Vector3.zero,new Vector3(0,h,0),.11f,wood);
            Box("깃대 매듭",t,new Vector3(0,h-.35f,0),new Vector3(.23f,.25f,.23f),rope);
            Mesh mesh=BannerShape();Transform cloth=MeshGO("젖은 군기 천",t,new Vector3(0,h-1.35f,0),mesh,banner);
            cloth.gameObject.AddComponent<MangukClothMotion>();
            Rod("밧줄",t,new Vector3(.05f,h,0),new Vector3(.05f,1.35f,0),.013f,rope);
        }
        private static Mesh BannerShape()
        {
            Vector3[] v={new Vector3(0,.68f,0),new Vector3(1.55f,.69f,.07f),new Vector3(1.8f,.14f,.13f),new Vector3(1.56f,-.63f,.09f),new Vector3(0,-.61f,0)};
            int[] tri={0,2,1,0,3,2,0,4,3,1,2,0,2,3,0,3,4,0};
            Vector2[] u={new Vector2(0,1),new Vector2(1,1),new Vector2(1,.56f),new Vector2(1,0),new Vector2(0,0)};
            Mesh m=new Mesh{vertices=v,uv=u,triangles=tri};m.RecalculateNormals();return m;
        }
        private static void Campfire(Transform parent,Vector3 pos)
        {
            Transform t=Empty("빗속 모닥불",parent,pos);
            for(int i=0;i<9;i++)
            {
                float a=i*Mathf.PI*2/9;
                Rock(pos+new Vector3(Mathf.Cos(a)*.91f,.08f,Mathf.Sin(a)*.91f),Random.Range(.2f,.4f),stone);
            }
            for(int i=0;i<5;i++)
            {
                float a=i*Mathf.PI*2/5;
                Rod("장작",t,new Vector3(-Mathf.Cos(a)*.65f,.18f,-Mathf.Sin(a)*.65f),new Vector3(Mathf.Cos(a)*.65f,.17f,Mathf.Sin(a)*.65f),.12f,wood);
            }
            Transform flame=MeshGO("불꽃",t,new Vector3(0,.55f,0),FlameMesh(),fire);
            flame.gameObject.AddComponent<MangukClothMotion>().amplitude=.085f;
            GameObject g=new GameObject("깜박이는 주황 불빛");g.transform.SetParent(t,false);g.transform.localPosition=new Vector3(0,1.3f,0);
            Light light=g.AddComponent<Light>();light.type=LightType.Point;light.color=new Color(1,.53f,.23f);light.range=11;light.intensity=2.4f;
            g.AddComponent<MangukFlicker>();
        }
        private static Mesh FlameMesh()
        {
            Vector3[] v={new Vector3(-.25f,0,0),new Vector3(.25f,0,0),new Vector3(0,1.1f,0),new Vector3(0,0,-.25f),new Vector3(0,0,.25f)};
            int[] t={0,1,2,1,0,2,3,4,2,4,3,2};Mesh m=new Mesh{vertices=v,triangles=t};m.RecalculateNormals();return m;
        }
        private static void Fields()
        {
            Transform fields=Empty("논 • 물고인 논과 벼",root,Vector3.zero);
            for(int j=0;j<4;j++)
            {
                float z=-17+j*8.5f;
                Transform plot=Empty("가을을 기다리는 논",fields,new Vector3(-64,.025f,z));
                Box("갈아놓은 논두렁",plot,Vector3.zero,new Vector3(13,.10f,7.2f),dirt);
                Box("논물",plot,new Vector3(0,.064f,0),new Vector3(12.1f,.02f,6.0f),water);
                Vector3[] tips=new Vector3[330];float[] scales=new float[330];
                for(int i=0;i<tips.Length;i++)
                {
                    int col=i%15,row=i/15;
                    tips[i]=new Vector3(-5.65f+col*.8f+Random.Range(-.10f,.10f),.12f,-2.75f+row*.26f);
                    scales[i]=Random.Range(.42f,.67f);
                }
                MeshGO("묶어 그린 벼의 잎과 이삭",plot,Vector3.zero,GrassBatch(tips,scales,j),rice);
            }
        }
        private static Mesh GrassBatch(Vector3[] positions,float[] scales,int style)
        {
            // Each tuft shares one renderer (far fewer draw calls than individual leaves).
            int bladeCount=positions.Length*3;
            Vector3[] v=new Vector3[bladeCount*3];Vector2[] uv=new Vector2[v.Length];int[] tr=new int[bladeCount*6];
            for(int n=0;n<positions.Length;n++)for(int b=0;b<3;b++)
            {
                int i=(n*3+b)*3;Vector3 p=positions[n];float s=scales[n];float a=b*2.09f+Mathf.Sin(n*1.73f);
                Vector3 tangent=new Vector3(Mathf.Cos(a),0,Mathf.Sin(a));Vector3 across=new Vector3(-tangent.z,0,tangent.x);
                float width=s*(.095f+.02f*Mathf.Sin(n));
                v[i]=p+across*width;v[i+1]=p-across*width;
                v[i+2]=p+Vector3.up*s*(.45f+.24f*Mathf.Sin(n+b)) + tangent*s*.21f;
                uv[i]=new Vector2(0,0);uv[i+1]=new Vector2(1,0);uv[i+2]=new Vector2(.5f,1);
                int j=(n*3+b)*6;
                tr[j]=i;tr[j+1]=i+2;tr[j+2]=i+1;
                tr[j+3]=i+1;tr[j+4]=i+2;tr[j+5]=i;
            }
            Mesh m=new Mesh();m.indexFormat=UnityEngine.Rendering.IndexFormat.UInt32;m.vertices=v;m.uv=uv;m.triangles=tr;m.RecalculateNormals();return m;
        }
        private static void Foliage()
        {
            Transform forest=Empty("소나무 숲 • 여러 층의 수관",root,Vector3.zero);
            for(int i=0;i<108;i++)
            {
                float x=Random.Range(-69f,22f),z=Random.Range(-70f,72f);
                if(InPath(x,z)|| x>15f || (x> -30f&&x<17f&&z>-32f&&z<35f) || (x< -27&&x>-55&&z>-39&&z<40))continue;
                Pine(forest,new Vector3(x,H(x,z),z),Random.Range(.75f,2f),i);
            }
            for(int a=0;a<3;a++)
            {
                Vector3[] points=new Vector3[1100];float[] scales=new float[points.Length];int used=0;
                for(int i=0;i<1800&&used<points.Length;i++)
                {
                    float x=Random.Range(-70f,23f),z=Random.Range(-66f,68f);
                    if(InPath(x,z) || x>18 || (x>-26&&x<16&&z>-31&&z<35) || (x< -27&&x>-56&&z>-40&&z<43))continue;
                    points[used]=new Vector3(x,H(x,z)+.02f,z);scales[used]=Random.Range(.6f,1.7f);used++;
                }
                Array.Resize(ref points,used);Array.Resize(ref scales,used);
                MeshGO("바람 부는 풀잎 • 일괄 메시 "+a,forest,Vector3.zero,GrassBatch(points,scales,a),grassMats[a]);
            }
            for(int i=0;i<260;i++)
            {
                float x=Random.Range(-73f,24f),z=Random.Range(-70f,72f);
                if(InPath(x,z)||x>22f)continue;
                if(Random.value<.22f)Rock(new Vector3(x,H(x,z)+.05f,z),Random.Range(.14f,.83f),i%3==0?stone:rock);
            }
        }
        private static void Pine(Transform parent,Vector3 pos,float scale,int index)
        {
            Transform t=Empty("적송 • 꺾인 줄기와 층층 솔잎",parent,pos);
            t.localRotation=Quaternion.Euler(0,Random.Range(0f,360f),0);
            float height=4.2f*scale;
            Vector3 a=new Vector3(0,0,0),b=new Vector3(.12f*scale,height*.58f,.03f),c=new Vector3(-.34f*scale,height,.1f);
            Rod("아랫 줄기",t,a,b,.18f*scale,wood,9);
            Rod("비틀린 줄기",t,b,c,.12f*scale,wood,8);
            for(int layer=0;layer<4;layer++)
            {
                float y=height*(.5f+.14f*layer);
                float rad=scale*(2.45f-layer*.33f);
                for(int branch=0;branch<4;branch++)
                {
                    float angle=(branch+(layer%2)*.5f)*Mathf.PI*.5f;
                    Vector3 origin=new Vector3(.06f*scale,y,0),tip=origin+new Vector3(Mathf.Cos(angle)*rad*.7f,.24f*scale,Mathf.Sin(angle)*rad*.7f);
                    Rod("굽은 솔가지",t,origin,tip,.065f*scale,wood,5);
                    Transform cluster=MeshGO("솔잎 덩이",t,tip,CrownMesh(scale*(1.35f-layer*.14f),index+layer*7+branch),branch%2==0?leaves:leaves2);
                    cluster.localRotation=Quaternion.Euler(Random.Range(-17,17),Random.Range(0,180),Random.Range(-9,9));
                }
            }
            MeshGO("맨위 솔잎",t,c,CrownMesh(scale*1.1f,index+95),leaves3);
        }
        private static Mesh CrownMesh(float r,int id)
        {
            const int sectors=13,rings=7;
            Vector3[] v=new Vector3[(rings+1)*(sectors+1)];Vector2[] uv=new Vector2[v.Length];int[] tri=new int[rings*sectors*6];
            for(int y=0;y<=rings;y++)for(int x=0;x<=sectors;x++)
            {
                float fy=y/(float)rings,fx=x/(float)sectors;
                float theta=fy*Mathf.PI,phi=fx*Mathf.PI*2;
                float noise=1+.14f*Mathf.Sin(x*2.43f+y*3.7f+id*.73f)+.07f*Mathf.Sin(x*7+y*2.2f);
                int i=y*(sectors+1)+x;
                v[i]=new Vector3(Mathf.Sin(theta)*Mathf.Cos(phi)*r*noise,Mathf.Cos(theta)*r*.37f,Mathf.Sin(theta)*Mathf.Sin(phi)*r*noise);
                uv[i]=new Vector2(fx*2,fy);
            }
            int k=0;for(int y=0;y<rings;y++)for(int x=0;x<sectors;x++)
            {
                int i=y*(sectors+1)+x;tri[k++]=i;tri[k++]=i+1;tri[k++]=i+sectors+1;
                tri[k++]=i+1;tri[k++]=i+sectors+2;tri[k++]=i+sectors+1;
            }
            Mesh m=new Mesh{vertices=v,uv=uv,triangles=tri};m.RecalculateNormals();return m;
        }
        private static void Tuft(Vector3 pos,float scale,Material mat,int blades)
        {
            Transform t=Empty("강변 갈대",root,pos);
            Mesh m=GrassBatch(new[]{Vector3.zero,new Vector3(.15f,0,.08f),new Vector3(-.11f,0,.07f)},new[]{scale,scale*.89f,scale*.95f},0);
            MeshGO("갈대 잎",t,Vector3.zero,m,mat);
        }
        private static void Rock(Vector3 pos,float radius,Material mat)
        {
            Transform t=MeshGO("빗물에 닳은 돌",root,pos,CrownMesh(radius,Random.Range(0,1000)),mat);
            t.localScale=new Vector3(1.25f,.63f,.95f);t.localRotation=Quaternion.Euler(0,Random.Range(0,360),0);
        }
        private static void Jar(Transform parent,Vector3 pos,float scale)
        {
            Transform t=Empty("옹기와 장독",parent,pos);
            if(jarMat==null)jarMat=Mat("Bark",new Color(.6f,.44f,.32f),.58f);
            MeshGO("도자기 몸체",t,Vector3.zero,Lathe(scale),jarMat);
            MeshGO("뚜껑",t,new Vector3(0,scale*1.55f,0),Disc(scale*.5f,0,12),dark);
        }
        private static Mesh Lathe(float size)
        {
            int sides=14,rings=9;Vector3[] v=new Vector3[(rings+1)*(sides+1)];Vector2[] u=new Vector2[v.Length];int[] tri=new int[rings*sides*6];
            for(int r=0;r<=rings;r++)
            {
                float f=r/(float)rings;
                float rad=size*(.25f+.55f*Mathf.Sin(f*Mathf.PI*.87f));
                for(int s=0;s<=sides;s++)
                {
                    float a=s/(float)sides*Mathf.PI*2;int i=r*(sides+1)+s;
                    v[i]=new Vector3(Mathf.Cos(a)*rad,f*size*1.55f,Mathf.Sin(a)*rad);u[i]=new Vector2(s/(float)sides*2,f*2);
                }
            }
            int k=0;for(int r=0;r<rings;r++)for(int s=0;s<sides;s++)
            {int i=r*(sides+1)+s;tri[k++]=i;tri[k++]=i+sides+1;tri[k++]=i+1;tri[k++]=i+1;tri[k++]=i+sides+1;tri[k++]=i+sides+2;}
            Mesh m=new Mesh{vertices=v,uv=u,triangles=tri};m.RecalculateNormals();return m;
        }
        private static void SetDressing()
        {
            Transform details=Empty("생활의 흔적 • 문학적 소품",root,Vector3.zero);
            for(int i=0;i<55;i++)
            {
                float x=Random.Range(-54f,-28f),z=Random.Range(-37f,43f);
                if(InPath(x,z))continue;
                if(i%2==0)Crates(details,new Vector3(x,0,z),Random.Range(.25f,.5f));
                else Jar(details,new Vector3(x,.12f,z),Random.Range(.28f,.66f));
            }
            for(int i=0;i<25;i++)
            {
                float x=Random.Range(-54f,20f),z=Random.Range(-49f,53f);
                if(InPath(x,z))continue;
                float s=Random.Range(.6f,1.15f);
                Transform roll=Empty("젖은 짚단",details,new Vector3(x,.18f,z));
                Transform b=MeshGO("묶인 볏짚",roll,Vector3.zero,Frustum(.44f*s,.44f*s,1.1f*s,9),straw);
                b.localRotation=Quaternion.Euler(90,0,Random.Range(0,360));
            }
        }
        private static void Lanterns()
        {
            foreach(Vector3 pos in new[]{new Vector3(-5,0,16),new Vector3(10,0,4),new Vector3(-19,0,-1),new Vector3(-25,0,22),new Vector3(-41,0,15),new Vector3(-33,0,30)})
            {
                Transform t=Empty("등불 • 야영지의 따뜻한 점광",root,pos);
                Rod("높은 장대",t,Vector3.zero,new Vector3(0,3.4f,0),.07f,wood);
                Rod("등걸이",t,new Vector3(0,3.4f,0),new Vector3(.47f,3.4f,0),.04f,wood);
                Box("등잔 틀",t,new Vector3(.47f,2.98f,0),new Vector3(.55f,.68f,.55f),wood);
                Box("비치는 한지",t,new Vector3(.47f,2.98f,-.29f),new Vector3(.43f,.53f,.04f),paper);
                Box("등불",t,new Vector3(.47f,2.90f,0),new Vector3(.27f,.4f,.28f),fire);
                if(pos.x>-30)
                {
                    GameObject light=new GameObject("등잔의 점광");light.transform.SetParent(t,false);light.transform.localPosition=new Vector3(.45f,3.0f,0);
                    Light l=light.AddComponent<Light>();l.type=LightType.Point;l.color=new Color(1f,.65f,.35f);l.intensity=2.3f;l.range=8f;
                    light.AddComponent<MangukFlicker>();
                }
            }
        }
    }
    public sealed class MangukWaterScroll : MonoBehaviour
    {
        public Vector2 speed = new Vector2(.025f,.04f);
        private Material instance;
        private void Start(){var rend=GetComponent<Renderer>();instance=rend.material;}
        private void Update(){if(instance!=null)instance.mainTextureOffset+=speed*Time.deltaTime;}
    }
    public sealed class MangukFlicker : MonoBehaviour
    {
        private Light lightSource;private float basePower,offset;
        private void Start(){lightSource=GetComponent<Light>();if(lightSource!=null)basePower=lightSource.intensity;offset=Random.Range(0,20f);}
        private void Update(){if(lightSource!=null)lightSource.intensity=basePower*(.86f+.14f*Mathf.Sin(Time.time*8f+offset)+.07f*Mathf.Sin(Time.time*13.7f+offset));}
    }
    public sealed class MangukClothMotion : MonoBehaviour
    {
        public float amplitude=2.7f;private Quaternion start;private float phase;
        private void Start(){start=transform.localRotation;phase=Random.Range(0,5);}
        private void Update(){transform.localRotation=start*Quaternion.Euler(Mathf.Sin(Time.time*1.55f+phase)*amplitude,0,Mathf.Sin(Time.time*1.15f+phase)*amplitude);}
    }
}
