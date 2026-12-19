using System;
using System.Collections;
using System.Collections.Generic;
using UnityEngine;

namespace Deokamri
{
    /// <summary>Self-contained 5-10 minute vertical slice: O-tak / Nureongi requisition incident.</summary>
    public sealed class DeokamAdventure : MonoBehaviour
    {
        private DeokamBootstrap world;
        private int phase=0;
        private bool menu=true,dialogue,journal,finished;
        private bool cinematic;
        private string speaker,body,cutsceneCaption="";
        private string[] choices;
        private Action<int> next;
        private readonly List<string> ledger=new List<string>();
        private DeokamPoint current;
        private float fade=1f;
        private float introTimer;
        private AudioSource ambience,sfx;
        private Font font;
        private GUIStyle title,small,bodyStyle,speakerStyle,buttonStyle,objectiveStyle,tinyStyle;
        private Texture2D pixel;
        private Color parchment = new Color(.92f,.86f,.73f);
        private Color ink = new Color(.12f,.16f,.16f);
        private Color amber = new Color(.89f,.67f,.39f);
        private bool helped=false;
        private bool honestRecord=false;
        public bool IsCinematic {get{return cinematic;}}
        public bool IsInputBlocked {get{return menu||dialogue||journal||cinematic||finished;}}

        public void Initialize(DeokamBootstrap boot)
        {
            world=boot;
            ambience=gameObject.AddComponent<AudioSource>();
            ambience.clip=Resources.Load<AudioClip>("Audio/village_ambience");
            ambience.loop=true;ambience.volume=.42f;ambience.spatialBlend=0;
            if(ambience.clip!=null)ambience.Play();
            sfx=gameObject.AddComponent<AudioSource>();sfx.playOnAwake=false;sfx.spatialBlend=0;
        }
        private void Update()
        {
            introTimer+=Time.deltaTime;
            fade=Mathf.MoveTowards(fade,0f,Time.deltaTime*.72f);
            if(Input.GetKeyDown(KeyCode.Escape) && !cinematic)
            {
                if(dialogue)dialogue=false;
                else if(journal)journal=false;
                else if(!finished)menu=!menu;
            }
            if(menu)return;
            if(Input.GetKeyDown(KeyCode.J)&&!dialogue&&!cinematic&&!finished)journal=!journal;
            if(journal||dialogue||cinematic||finished)return;
            current=null;
            float best=3.6f;
            foreach(DeokamPoint point in world.Points)
            {
                if(point==null)continue;
                if(phase>=6 && (point.kind==DeokamPoint.Kind.Otak || point.kind==DeokamPoint.Kind.Cow))continue;
                float d=Vector3.Distance(world.Hero.position,point.transform.position);
                if(d<best){best=d;current=point;}
            }
            if(current!=null&&Input.GetKeyDown(KeyCode.E)) Interact(current);
        }

        private void Interact(DeokamPoint p)
        {
            switch(p.kind)
            {
                case DeokamPoint.Kind.Gate:
                    Say("강윤", "개경으로 향하는 군대가 지나간 자리. 무거운 수레바퀴 자국이 아직 진흙에 남아 있다. 이 마을은 전쟁터가 아니지만, 전쟁은 이미 여기에 와 있다.", new[]{"계속 걷는다."},_=>{});
                    break;
                case DeokamPoint.Kind.Soldier:
                    if(phase<=1)
                    {
                        Say("징발 군사", "군량 운반용 수레가 모자라다. 위에서는 마을의 소를 징발하라 했지. 내 맘대로 할 수 있는 일이 아니야.",
                            new[]{"'누가 그 명령을 내렸소?'", "'마을 사람들에게는 다른 방법이 없소?'"},index=>{
                                AddLedger(index==0?"군사 증언: 소 징발은 상부 지시라고 한다. 명령 원본은 보지 못했다.":"군사 증언: 징발을 대체할 운반 수단은 마련되지 않았다.");
                                Say("강윤", "장부에는 소 한 마리라고만 적히겠지. 그러나 그 소가 어떤 집에 속했는지는 아직 적혀 있지 않다.",new[]{"오탁의 집으로 가본다."},_=>NextPhase(2));
                            });
                    }
                    else Say("징발 군사", phase>=6?"나는 상부에서 하라는 대로 했을 뿐이오. 그게 잘못이라면 누가 벌을 받아야 하오?":"그 집 소는 반드시 필요하오. 내게도 명령을 어길 만한 힘은 없소.",new[]{"알겠소."},_=>{});
                    break;
                case DeokamPoint.Kind.Child:
                    if(phase==2 || phase==3)
                    {
                        Say("연화", "할아버지가 누렁이는 우리 집 식구라고 했어요. 누렁이 없이는 논을 갈 수 없다는데… 아저씨는 그게 무슨 뜻인지 알아요?",
                            new[]{"'누렁이가 정말 가족 같구나.'", "'할아버지께 직접 물어보마.'"},index=>{
                                AddLedger("연화(여덟 살)의 말: 누렁이는 논을 가는 소이며 가족의 생계를 지탱한다.");
                                NextPhase(3);
                            });
                    }
                    else Say("연화",phase>=6?"할아버지는 어디 계세요? 누렁이는 왜 끌고 가요?":"누렁이가 오늘은 풀도 잘 안 먹어요. 사람들이 많이 와서 무서운가 봐요.",new[]{"조용히 고개를 끄덕인다."},_=>{});
                    break;
                case DeokamPoint.Kind.Cow:
                    if(phase==3)
                    {
                        Say("누렁이", "소가 코를 벌름거리며 당신의 손등을 핥는다. 목에 감긴 낡은 고삐는 수차례 기워져 있다. 저녁 햇빛이 누런 털 위로 흐른다.",
                            new[]{"고삐의 매듭을 살핀다."},_=>{
                                AddLedger("직접 관찰: 누렁이의 고삐는 여러 번 기운 낡은 물건이다. 오래 길러온 소로 보인다.");
                                NextPhase(4);
                            });
                    }
                    else Say("누렁이",phase>=6?"소는 어딘가로 끌려갔다. 빈 외양간 바닥에 볏짚만 남았다.":"소가 낮게 운다.",new[]{"물러난다."},_=>{});
                    break;
                case DeokamPoint.Kind.Otak:
                    if(phase==4)
                    {
                        Say("오탁", "서리 나리. 소를 빼앗기면 우리는 내년 농사를 지을 수 없소. 전쟁이 무서운 건 알지만, 우리 집도 지금 무너지고 있소.",
                            new[]{"'소의 쓰임을 기록하겠소.'", "'다른 운반 수단을 찾아보겠소.'"},index=>{
                                AddLedger(index==0?"오탁의 진술: 소가 없으면 다음 농사를 지을 수 없다.":"오탁의 진술: 누렁이는 가족의 유일한 농우다. 다른 수레 확보를 요청했다.");
                                NextPhase(5);
                                StartCoroutine(RequisitionCutscene());
                            });
                    }
                    else Say("오탁",phase>=6?"……":"제발 누렁이만은 데려가지 마시오. 저 소가 없으면 우린 죽은 것이나 다름없소.",new[]{"들었다."},_=>{});
                    break;
                case DeokamPoint.Kind.Cart:
                    Say("군량 수레", "바퀴에는 젖은 진흙이 엉겨 붙어 있다. 군영이 굶지 않으려면 수레가 움직여야 한다. 그러나 그 수레를 끌 소는 어디에서 오는가?",
                        new[]{"수레의 상태를 기록한다."},_=>AddLedger("관찰: 군량 수레의 운반력이 부족하다. 다른 지역의 사정은 확인하지 못했다."));
                    break;
                case DeokamPoint.Kind.Well:
                    if(phase>=6&&!finished)
                    {
                        Say("두 권의 장부", "공식 보고에는 '농민이 징발에 저항하다 넘어져 사망'이라고 적으라는 지시가 내려왔다. 그러나 당신은 군사가 그를 밀친 것을 직접 보았다.",
                            new[]{"공식 보고를 따르되, 개인 장부에 실제 경위를 남긴다.","공식 보고만 남긴다. 위험한 기록은 피한다."},index=>{
                                honestRecord=index==0;
                                AddLedger("공식 기록: 징발 과정에서 농민 오탁이 저항하다 넘어져 사망.");
                                if(index==0)AddLedger("개인 장부: 군사가 오탁을 밀쳤으며, 오탁은 돌에 머리를 부딪혔다. 누렁이와 손녀 연화를 남겼다.");
                                else AddLedger("개인 장부: 오탁의 죽음은 기록하지 않았다.");
                                PlayerPrefs.SetInt("Manguk_Deokamri_PrivateRecord",honestRecord?1:0);PlayerPrefs.Save();
                                StartCoroutine(EndingCutscene());
                            });
                    }
                    else Say("마을 우물", "돌 틈에 이끼가 끼어 있다. 밧줄은 오래 사용해 닳았다. 이 마을의 평범한 하루들이 우물 가장자리에 남아 있다.",new[]{"마을 사람들의 생활을 기록한다."},_=>AddLedger("덕암리의 우물은 마을 사람들이 함께 사용한다."));
                    break;
                case DeokamPoint.Kind.Paddy:
                    Say("덕암리의 논", "비를 머금은 벼가 바람에 기울고 있다. 누렁이가 없으면 내년에도 이 논을 갈 수 있을까."
                        ,new[]{"논의 상태를 기록한다."},_=>AddLedger("직접 관찰: 논은 물을 머금었으나 논둑 일부가 무너졌다. 농우의 필요성을 확인한다."));
                    break;
            }
        }
        private void Say(string name,string line,string[] option,Action<int> callback)
        {
            speaker=name;body=line;choices=option;next=callback;dialogue=true;
        }
        private void Choose(int index)
        {
            Action<int> action=next;dialogue=false;next=null;
            if(action!=null)action(index);
        }
        private void AddLedger(string entry)
        {
            if(!ledger.Contains(entry))ledger.Add(entry);
        }
        private void NextPhase(int n){phase=Mathf.Max(phase,n);}
        private IEnumerator RequisitionCutscene()
        {
            cinematic=true;cutsceneCaption="그 소가 없으면, 우리 집은 어떻게 살란 말입니까.";
            yield return CameraMove(new Vector3(5,4,-1),new Vector3(15,2,12),6.4f,world.otak==null?new Vector3(11,1.6f,9):world.otak.position+Vector3.up*1.5f);
            cinematic=false;
            Say("징발 군사", "국가의 군대를 움직여야 하오. 소 한 마리를 포기하면 그 수레에 실린 곡식도 움직이지 못하오.",
                new[]{"'사람을 다치게 하지 마시오!'", "군사에게 징발을 잠시 유예해 달라고 요청한다."},idx=>{
                    helped=idx==0;
                    if(helped)AddLedger("징발을 제지하려 했으나 군사는 강윤의 개입을 거부했다.");
                    else AddLedger("징발 유예를 요청했으나 받아들여지지 않았다.");
                    StartCoroutine(TragedyCutscene());
                });
        }
        private IEnumerator TragedyCutscene()
        {
            cinematic=true;
            world.lightFactor=.74f;
            cutsceneCaption="그만두시오! 저 소는… 내 아들이 죽고 남긴…";
            yield return CameraMove(new Vector3(20,4,-1),new Vector3(12,2,9),3.1f,new Vector3(14,1.5f,9));
            cutsceneCaption="넘어지는 소리. 돌에 부딪히는 둔탁한 울림.";
            AudioClip thud=Resources.Load<AudioClip>("Audio/impact_soft");
            if(thud!=null)sfx.PlayOneShot(thud,.65f);
            yield return CameraMove(new Vector3(14,3,7),new Vector3(11,1.9f,10),2.6f,new Vector3(11,1,9.5f));
            if(world.otak!=null)world.otak.gameObject.SetActive(false);
            if(world.cow!=null)world.cow.gameObject.SetActive(false);
            cutsceneCaption="군사는 소를 끌고 갔다. 오탁은 다시 일어나지 못했다.";
            yield return CameraMove(new Vector3(18,3.8f,11),new Vector3(15,3.4f,15),3.4f,new Vector3(12,1.1f,10));
            cutsceneCaption="";cinematic=false;
            AddLedger("직접 본 사실: 오탁이 소의 고삐를 잡자 군사가 그를 밀쳤다. 오탁은 넘어져 머리를 다쳤으며 결국 사망했다.");
            NextPhase(6);
            Say("강윤", "누렁이는 끌려갔다. 연화는 할아버지가 왜 일어나지 못하는지 묻고 있다. 내가 할 수 있는 일은 이제 무엇인가?",
                new[]{"우물가로 돌아가 장부를 펼친다."},_=>{});
        }
        private IEnumerator EndingCutscene()
        {
            cinematic=true;
            cutsceneCaption=honestRecord?"거짓은 장부에 남고, 진실은 사람의 기억 속에 남는다.":"오탁은 죽었고, 기록에는 한 줄만 남았다.";
            yield return CameraMove(new Vector3(-10,4,10),new Vector3(9,8,17),7.8f,new Vector3(5,1.5f,13));
            cinematic=false;finished=true;
        }
        private IEnumerator CameraMove(Vector3 from,Vector3 to,float duration,Vector3 look)
        {
            float t=0;
            while(t<duration)
            {
                if(Input.GetKeyDown(KeyCode.Space))break;
                t+=Time.deltaTime;
                float a=Mathf.SmoothStep(0,1,Mathf.Clamp01(t/duration));
                Vector3 pos=Vector3.Lerp(from,to,a);
                world.SceneCamera.transform.position=pos;
                Quaternion rot=Quaternion.LookRotation(look-pos,Vector3.up);
                world.SceneCamera.transform.rotation=Quaternion.Slerp(world.SceneCamera.transform.rotation,rot,Time.deltaTime*6f);
                yield return null;
            }
        }
        private string Objective()
        {
            switch(phase)
            {
                case 0:case 1:return "군량을 징발하러 온 군사의 말을 듣는다";
                case 2:return "소의 주인 손녀 연화를 찾아간다";
                case 3:return "외양간의 누렁이를 살펴본다";
                case 4:return "농부 오탁과 대화한다";
                case 5:return "사건이 전개되고 있다";
                case 6:return "마을 우물에서 두 권의 장부를 정리한다";
                default:return "망국의 장부";
            }
        }
        private DeokamPoint.Kind TargetKind()
        {
            switch(phase)
            {
                case 0:case 1:return DeokamPoint.Kind.Soldier;
                case 2:return DeokamPoint.Kind.Child;
                case 3:return DeokamPoint.Kind.Cow;
                case 4:return DeokamPoint.Kind.Otak;
                case 6:return DeokamPoint.Kind.Well;
                default:return DeokamPoint.Kind.Gate;
            }
        }
        private void MakeStyles()
        {
            if(pixel==null){pixel=new Texture2D(1,1,TextureFormat.RGBA32,false);pixel.SetPixel(0,0,Color.white);pixel.Apply();}
            if(title!=null)return;
            font=Font.CreateDynamicFontFromOSFont(new[]{"AppleMyungjo","Nanum Myeongjo","Noto Serif CJK KR","Apple SD Gothic Neo","Malgun Gothic","Arial Unicode MS","Arial"},24);
            GUIStyle baseStyle=new GUIStyle(GUI.skin.label){font=font,richText=true,wordWrap=true,alignment=TextAnchor.MiddleLeft};
            title=new GUIStyle(baseStyle){fontSize=59,fontStyle=FontStyle.Bold,normal={textColor=parchment}};
            small=new GUIStyle(baseStyle){fontSize=18,normal={textColor=parchment}};
            tinyStyle=new GUIStyle(baseStyle){fontSize=14,normal={textColor=amber}};
            bodyStyle=new GUIStyle(baseStyle){fontSize=27,normal={textColor=parchment},padding=new RectOffset(8,8,9,9)};
            speakerStyle=new GUIStyle(baseStyle){fontSize=19,fontStyle=FontStyle.Bold,normal={textColor=amber}};
            buttonStyle=new GUIStyle(baseStyle){fontSize=19,alignment=TextAnchor.MiddleCenter,normal={textColor=parchment}};
            objectiveStyle=new GUIStyle(baseStyle){fontSize=22,fontStyle=FontStyle.Bold,normal={textColor=parchment}};
        }
        private void RectFill(Rect r,Color color)
        {
            Color old=GUI.color;GUI.color=color;GUI.DrawTexture(r,pixel);GUI.color=old;
        }
        private void Border(Rect r,Color col,float width=1)
        {
            RectFill(new Rect(r.x,r.y,r.width,width),col);
            RectFill(new Rect(r.x,r.y+r.height-width,r.width,width),col);
            RectFill(new Rect(r.x,r.y,width,r.height),col);
            RectFill(new Rect(r.x+r.width-width,r.y,width,r.height),col);
        }
        private bool Button(Rect r,string label)
        {
            bool hover=r.Contains(Event.current.mousePosition);
            RectFill(r,hover?new Color(.35f,.31f,.24f,.96f):new Color(.10f,.16f,.17f,.91f));
            Border(r,hover?amber:new Color(.60f,.52f,.39f,.75f));
            return GUI.Button(r,label,buttonStyle);
        }
        private void OnGUI()
        {
            MakeStyles();
            float sx=Screen.width/1440f,sy=Screen.height/900f;
            GUI.matrix=Matrix4x4.Scale(new Vector3(sx,sy,1));
            Rect screen=new Rect(0,0,1440,900);
            if(menu)
            {
                RectFill(screen,new Color(.07f,.12f,.14f,.89f));
                RectFill(new Rect(170,186,2,488),amber);
                GUI.Label(new Rect(212,166,800,40),"1388  ·  고려 말  ·  덕암리",speakerStyle);
                GUI.Label(new Rect(202,231,1025,109),"망국의 장부",title);
                GUI.Label(new Rect(212,342,960,52),"亡 國 의 帳 簿",small);
                GUI.Label(new Rect(212,416,960,96),"나라가 무너지는 시대,\n한 사람의 기록은 무엇을 지킬 수 있는가.",bodyStyle);
                GUI.Label(new Rect(212,558,920,34),"3D  ART  SLICE     ·     덕암리의 마지막 저녁",tinyStyle);
                if(Button(new Rect(212,637,360,66),"덕암리로 들어가기"))
                {
                    menu=false;phase=1;
                    StartCoroutine(IntroCinematic());
                }
                GUI.Label(new Rect(212,723,800,36),"WASD 이동    Shift 달리기    마우스 우클릭 시점    E 조사    J 장부",tinyStyle);
                return;
            }
            if(cinematic)
            {
                RectFill(new Rect(0,0,1440,89),new Color(.04f,.055f,.060f,.97f));
                RectFill(new Rect(0,811,1440,89),new Color(.04f,.055f,.060f,.97f));
                GUI.Label(new Rect(180,730,1080,62),cutsceneCaption,bodyStyle);
                GUI.Label(new Rect(1180,28,230,40),"SPACE · 건너뛰기",tinyStyle);
                return;
            }
            if(finished)
            {
                RectFill(screen,new Color(.035f,.055f,.061f,.95f));
                GUI.Label(new Rect(246,180,940,60),"제1부 · 덕암리의 마지막 저녁",speakerStyle);
                GUI.Label(new Rect(244,252,980,110),"망국의 장부",title);
                GUI.Label(new Rect(250,408,940,138),honestRecord?
                    "공식 장부: 징발에 저항하다 사고로 사망.\n개인 장부: 군사가 오탁을 밀쳤으며, 손녀 연화와 누렁이를 남겼다.":
                    "공식 장부: 징발에 저항하다 사고로 사망.\n개인 장부: 기록하지 않았다.",bodyStyle);
                GUI.Label(new Rect(251,586,940,50),"— 덕암리 시연판 끝 —",speakerStyle);
                if(Button(new Rect(248,675,280,62),"다시 시작")) {PlayerPrefs.DeleteKey("Manguk_Deokamri_PrivateRecord");UnityEngine.SceneManagement.SceneManager.LoadScene(0);}
                return;
            }
            RectFill(new Rect(32,26,490,126),new Color(.045f,.095f,.104f,.78f));
            Border(new Rect(32,26,490,126),new Color(.66f,.51f,.35f,.59f));
            GUI.Label(new Rect(53,38,440,27),"제 1 부   ·   1388   ·   덕암리",tinyStyle);
            GUI.Label(new Rect(52,75,445,72),Objective(),objectiveStyle);
            GUI.Label(new Rect(1017,25,397,37),"WASD 이동  |  SHIFT 달리기  |  우클릭 시점",tinyStyle);
            GUI.Label(new Rect(1158,58,254,37),"E 조사  |  J 장부",tinyStyle);
            // Compass target and optional interactable labels.
            if(world!=null&&world.Hero!=null)
            {
                DeokamPoint target=null;
                foreach(DeokamPoint p in world.Points)if(p.kind==TargetKind()){target=p;break;}
                if(target!=null)
                {
                    Vector3 dir=target.transform.position-world.Hero.position;
                    float distance=dir.magnitude;
                    GUI.Label(new Rect(535,34,365,30),"◆  " + target.title + "   " + Mathf.RoundToInt(distance) + "m",small);
                }
                if(current!=null)
                {
                    RectFill(new Rect(517,723,410,70),new Color(.04f,.08f,.09f,.90f));
                    Border(new Rect(517,723,410,70),new Color(.83f,.69f,.46f,.9f));
                    GUI.Label(new Rect(535,731,388,54),"[ E ]  " + current.title + " · 조사",objectiveStyle);
                }
            }
            if(dialogue)
            {
                Rect r=new Rect(91,599,1258,262);
                RectFill(r,new Color(.043f,.081f,.089f,.96f));Border(r,new Color(.83f,.65f,.41f,.87f),2f);
                GUI.Label(new Rect(128,620,1050,37),speaker,speakerStyle);
                GUI.Label(new Rect(126,665,1171,94),body,bodyStyle);
                for(int i=0;i<choices.Length;i++)
                {
                    Rect br=new Rect(120+i*(1098f/choices.Length+6),763,1098f/choices.Length,69);
                    if(Button(br,choices[i])){Choose(i);GUIUtility.ExitGUI();}
                }
            }
            if(journal)
            {
                RectFill(screen,new Color(.02f,.03f,.04f,.87f));
                RectFill(new Rect(170,92,1100,733),new Color(.83f,.77f,.63f,.98f));
                Border(new Rect(170,92,1100,733),new Color(.46f,.34f,.22f,1),3);
                RectFill(new Rect(718,112,3,690),new Color(.48f,.36f,.25f,.63f));
                GUI.Label(new Rect(207,119,490,65),"망국의 장부",new GUIStyle(title){fontSize=43,normal={textColor=ink}});
                GUI.Label(new Rect(211,197,448,51),"죽은 자와 살아 있는 자의 이름",new GUIStyle(small){fontSize=18,normal={textColor=ink}});
                GUIStyle lines=new GUIStyle(bodyStyle){fontSize=18,normal={textColor=ink}};
                int entryCount=Mathf.Min(ledger.Count,9);
                for(int i=0;i<entryCount;i++)GUI.Label(new Rect(211,250+i*55,461,52),"• "+ledger[i],lines);
                GUI.Label(new Rect(754,183,469,118),"'사실'이라 부르는 말에도\n누군가의 선택이 들어 있다.",new GUIStyle(bodyStyle){fontSize=27,normal={textColor=ink}});
                GUI.Label(new Rect(754,370,469,260),"여기 적힌 것 가운데 내가 직접 본 것은 무엇이며, 다른 사람에게 들은 것은 무엇인가.\n\n그것을 구별해 두지 않으면 이 장부 역시 또 하나의 거짓이 될 것이다.",lines);
                if(Button(new Rect(988,738,234,61),"장부 덮기 [ J ]")){journal=false;GUIUtility.ExitGUI();}
            }
            if(fade>.01f)RectFill(screen,new Color(.02f,.04f,.05f,fade));
        }
        private IEnumerator IntroCinematic()
        {
            cinematic=true;cutsceneCaption="1388년. 회군한 군대가 덕암리를 지나간다.";
            yield return CameraMove(new Vector3(-25,13,-42),new Vector3(-14,10,-18),5.4f,new Vector3(2,2,7));
            cutsceneCaption="어떤 사람에게는 군량 수레였다. 어떤 사람에게는 마지막 소였다.";
            yield return CameraMove(new Vector3(-13,5,-12),new Vector3(4,4,-14),4.8f,new Vector3(12,2,11));
            cutsceneCaption="";cinematic=false;
        }
    }
}
