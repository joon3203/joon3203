using System;
using System.Collections;
using System.Collections.Generic;
using UnityEngine;

namespace MangukLedger
{
    /// <summary>
    /// Fully authored Chapter 1 vertical-slice loop; UI uses Unity IMGUI to remain independent
    /// of scene prefab GUIDs and third-party UI or font assets.
    /// </summary>
    public sealed class MangukDirector : MonoBehaviour
    {
        public MangukWorld world;
        public MangukProtagonist protagonist;
        public Camera sceneCamera;
        public bool CinematicActive { get; private set; }
        public bool InputBlocked { get { return menuOpen || journalOpen || dialogueOpen || CinematicActive; } }
        private bool menuOpen = true;
        private bool journalOpen;
        private bool dialogueOpen;
        private bool finished;
        private int phase = 1;
        private string currentSpeaker = "";
        private string currentText = "";
        private string[] choices = new string[0];
        private Action<int> choiceAction;
        private string cinematicText = "";
        private MangukInteractable nearby;
        private readonly List<string> ledger = new List<string>();
        private float lastAutosave;
        private Texture2D pixel;
        private Font korean;
        private GUIStyle titleStyle, mediumStyle, smallStyle, bodyStyle, choiceStyle, centerStyle, quoteStyle;
        private GUIStyle objectiveStyle;
        private AudioSource rainSound;
        private static readonly Color Paper = new Color(.94f,.87f,.73f,1);
        private static readonly Color Gold = new Color(.91f,.75f,.47f,1);
        private static readonly Color Dark = new Color(.055f,.07f,.078f,.96f);
        private static readonly Color Glass = new Color(.055f,.072f,.082f,.86f);
        private const float W=1600f,H=900f;

        private readonly string[] objectives = {
            "", "손도익을 찾아 박주언의 죽음에 대해 듣기", "강변에서 박주언의 군적패 조사하기",
            "군량 담당 군사에게 당시 상황 확인하기", "한언석 별장에게 사망 기록을 보고하기",
            "기록대에서 공식 장부와 개인 장부 쓰기", "첫 번째 기록을 마쳤다. 군영과 마을을 자유롭게 둘러보자."
        };

        public void Initialize(MangukWorld builtWorld, MangukProtagonist character, Camera cam)
        {
            world=builtWorld;protagonist=character;sceneCamera=cam;character.director=this;
            ledger.Add("무진년 여름 · 위화도. 회군을 앞둔 군영에서 나는 죽은 사람의 수를 기록하고 있다.");
            SaveState();
            rainSound=gameObject.AddComponent<AudioSource>();
            rainSound.clip=CreateRainSound();rainSound.loop=true;rainSound.volume=.075f;rainSound.spatialBlend=0f;
            rainSound.Play();
            menuOpen=true;
        }

        private static AudioClip CreateRainSound()
        {
            const int rate=22050;
            float[] buffer=new float[rate*3];
            System.Random r=new System.Random(1388);
            float low=0f;
            for(int i=0;i<buffer.Length;i++)
            {
                float n=(float)(r.NextDouble()*2-1);
                low=low*.97f + n*.03f;
                buffer[i] = n*.10f + low*.48f;
            }
            AudioClip clip=AudioClip.Create("위화도 빗소리 · procedural",buffer.Length,1,rate,false);
            clip.SetData(buffer,0);return clip;
        }

        private void Update()
        {
            if(world==null||protagonist==null)return;
            if (Input.GetKeyDown(KeyCode.J) && !menuOpen && !CinematicActive)
            {
                dialogueOpen=false;journalOpen=!journalOpen;
            }
            if (Input.GetKeyDown(KeyCode.Escape) && !CinematicActive)
            {
                if (dialogueOpen) dialogueOpen=false;
                else if (journalOpen) journalOpen=false;
                else menuOpen=!menuOpen;
            }
            if (menuOpen || journalOpen || dialogueOpen || CinematicActive) { nearby=null;return; }
            nearby=null;float best=3.7f;
            foreach(MangukInteractable target in world.interactables)
            {
                if(target==null)continue;
                float d=Vector3.Distance(protagonist.transform.position,target.transform.position);
                if(d<best && d<=target.distance+0.25f) {best=d;nearby=target;}
            }
            if(nearby!=null && Input.GetKeyDown(KeyCode.E)) Interact(nearby);
        }

        private void Interact(MangukInteractable target)
        {
            switch(target.actionId)
            {
                case 1: // Son Doik
                    if(phase==1)
                        Talk("손도익", "강변에서 박주언이라는 군졸이 죽은 채 발견됐어. 열아홉이었지. 목에는 줄로 조인 흔적이 있었는데, 군영에서는 탈영 중 죽었다고만 하더라.\n\n그 애가 어제 나한테 묻더군. '명나라 군사들도 집에 어머니가 있겠지요?'라고.",
                            new []{"강변의 흔적을 직접 보겠다.","그 애에 대해 조금만 더 이야기해줘."},
                            index=>{
                                if(index==0){Advance(2);AddLedger("손도익의 증언: 박주언(19)은 강변에서 발견됐다. 목에 줄 자국이 있었으나 사망 원인은 확인되지 않았다.");}
                                else Talk("손도익", "평산 출신이라고 했어. 집에는 어머니가 계신다고 했지.\n\n내가 원하는 건 복수가 아니야. 그 애가 어떻게 죽었는지라도 제대로 적는 거다.",new[]{"강변에서 군적패를 찾는다."},_=>Advance(2));
                            });
                    else Talk("손도익",phase>=6?"사람을 살리는 건 쉽지 않겠지. 그래도 그 아이가 어떤 사람이었는지 적어둔 건 잘한 일이야.":"강변부터 살펴봐. 네가 직접 확인한 것과 다른 사람에게 들은 것은 구별해서 적고.",new[]{"알겠어."},_=>{});
                    break;
                case 2: // Badge
                    if(phase==2)
                        Talk("강변 · 젖은 군적패", "빗물에 젖은 군적패에 이름이 새겨져 있다.\n\n'박주언 · 평산 · 19세'\n\n돌 틈에는 짓눌린 풀과 발자국이 남아 있지만, 비 때문에 누구의 것인지 구별할 수 없다. 이것만으로 사망 경위를 단정할 수는 없다.",
                            new[]{"군적패를 보관하고 관찰 사실을 기록한다."},_=>{
                                AddLedger("현장 관찰: 박주언의 군적패를 강변에서 찾았다. 발자국 등 흔적은 비로 훼손되어 판단 불가.");Advance(3);
                                StartCoroutine(Cinematic(new Vector3(15,4,-10),new Vector3(25,3,2),"강물은 아무것도 말하지 않았다. 그러나 기록하지 않으면 남는 것도 없었다.",4.2f));
                            });
                    else Talk("강변", "물살이 거세다. 박주언이 마지막으로 이 강을 보았을까.",new[]{"돌아선다."},_=>{});
                    break;
                case 3: // Quartermaster
                    if(phase==3)
                        Talk("군량 담당 군사", "그 애 이름을 아오. 며칠 동안 배급을 받아갔소.\n\n사망 보고서에는 '탈영 중 사망'이라 적혀 있더군. 그러나 누가 현장을 직접 봤는지는 나도 모르오.",
                            new[]{"근거 없는 사망 원인 기재를 문제 삼는다.","정확히 확인된 사실만 기록하겠다."},index=>{
                                AddLedger(index==0?"군량 담당자의 진술: 탈영으로 처리되었으나 직접 목격자는 확인하지 못했다.":"기록 원칙: 확인된 사실과 전언, 추정을 명확히 분리한다.");
                                Advance(4);
                            });
                    else Talk("군량 담당 군사", "먹을 것이 모자랍니다. 군적의 숫자와 배급하는 사람의 숫자마저 다릅니다.",new[]{"알겠다."},_=>{});
                    break;
                case 4: // Han
                    if(phase==4)
                        Talk("한언석 별장", "강 서리. 박주언의 사인은 '군율 위반, 탈영 중 사망'으로 적게.\n\n군적은 세상의 진실을 모조리 적는 책이 아니네. 군대를 움직이는 데 필요한 사실을 적는 책이지.",
                            new[]{"'증거가 없는 내용을 적을 수는 없습니다.'","'명령을 이해했습니다.'"}, index=>{
                                AddLedger(index==0?"한언석에게 사인 미확인을 보고했으나 기존 사망 분류를 수정하라는 명령을 받았다.":"한언석의 명령: 사망 사유를 '탈영 중 사망'으로 정정할 것.");
                                Talk("한언석 별장",index==0?"자네는 아직 군영을 잘 모르는군. 고쳐 적게. 그리고 이 문제는 더 조사하지 말게.":"좋네. 지금은 군심을 흔들지 않는 것이 더 중요한 때이니.",new[]{"군적으로 돌아간다."},_=>Advance(5));
                            });
                    else Talk("한언석 별장", "강물이 넘치고 군량이 부족하네. 전쟁을 결정하는 것은 단지 칼과 창이 아니지.",new[]{"물러난다."},_=>{});
                    break;
                case 5: // Ledger
                    if(phase==5)
                        Talk("기록대 · 두 권의 장부", "공식 군적에는 박주언의 죽음을 '군율 위반, 탈영 중 사망'으로 정정하라는 명령이 내려졌다.\n\n그러나 개인 장부에는 확인된 사실과, 도익이 전해준 마지막 말을 남길 수 있다.\n\n어느 쪽을 선택하겠는가?",
                            new[]{"공식 명령을 따르되, 개인 장부에 증언과 불확실성을 남긴다.","공식 기록만 남긴다. 위험한 기록은 하지 않는다."},index=>{
                                bool privateRecord=index==0;
                                if(privateRecord)
                                {
                                    AddLedger("공식 군적: 박주언 — 군율 위반, 탈영 중 사망(상관 명령에 따라 기재).");
                                    AddLedger("개인 장부: 사인 확인되지 않음. 손도익에 따르면 박주언은 적군에게도 어머니가 있는지 물었다고 한다. 직접 확인하지 않은 전언임.");
                                }
                                else AddLedger("공식 군적: 박주언 — 군율 위반, 탈영 중 사망. 개인 장부에는 기재하지 않았다.");
                                PlayerPrefs.SetInt("Manguk_Chapter1_PrivateLedger",privateRecord?1:0);
                                PlayerPrefs.Save();
                                Advance(6);finished=true;
                                StartCoroutine(Cinematic(new Vector3(-6,4,15),new Vector3(-5,8,23),
                                    privateRecord?"한 권에는 군대가 기억할 사실. 다른 한 권에는 군대가 지우려는 이름.":"사람이 죽고, 기록이 남았다. 다만 그 기록에는 그 사람의 삶이 없었다.",6.5f));
                            });
                    else Talk("기록대",phase>=6?"한 장의 기록이 완성되었다. [J] 키를 눌러 장부를 펼쳐보자.":"군적과 개인 장부가 놓여 있다. 아직 적을 일이 남았다.",new[]{"돌아선다."},_=>{});
                    break;
                case 6: Talk("정무생", "서리 나리, 이 전쟁이 끝나면 상주로 돌아갈 수 있겠지요? 분이가 기다리고 있습니다.\n\n이 나무 얼굴이 분이가 만든 겁니다. 웃고 있지요?",new[]{"'반드시 돌아가시길 바랍니다.'"},_=>{});break;
                case 7: Talk("경계병", "밤이면 강 쪽에서 이상한 소리가 들립니다. 강을 건너는 것은 정말 가능한 일일까요?",new[]{"'조심하게.'"},_=>{});break;
                case 8: Talk("부상병", "열이 나고 먹을 것이 없습니다. 하지만 장부에 나는 아직 '전투 가능'이라고 적혀 있을지도 모르지요.",new[]{"그의 상태를 기억한다."},_=>AddLedger("병자 관찰: 공식 전투 인원 수와 실제 건강 상태는 일치하지 않을 수 있다."));break;
            }
        }

        private void Talk(string speaker,string message,string[] buttons,Action<int> callback)
        {
            dialogueOpen=true;currentSpeaker=speaker;currentText=message;choices=buttons;choiceAction=callback;
        }
        private void Choose(int index)
        {
            Action<int> callback=choiceAction;
            dialogueOpen=false;choiceAction=null;
            callback?.Invoke(index);
        }
        private void Advance(int step)
        {
            phase=step;SaveState();
        }
        private void AddLedger(string note)
        {
            if (!ledger.Contains(note)) ledger.Add(note);
        }
        private void SaveState()
        {
            lastAutosave=Time.time;
            // This prototype autosaves chapter outcome; transient quest resets when reopening.
            PlayerPrefs.SetInt("Manguk_LastPhase",phase);
            PlayerPrefs.Save();
        }

        private IEnumerator Cinematic(Vector3 from,Vector3 to,string caption,float duration)
        {
            CinematicActive=true;cinematicText=caption;
            Transform cam=sceneCamera.transform;
            Vector3 target=protagonist.transform.position+Vector3.up*1.6f;
            float t=0f;
            while(t<duration)
            {
                if(Input.GetKeyDown(KeyCode.Space)) break;
                t += Time.deltaTime;
                float a=Mathf.SmoothStep(0,1,Mathf.Clamp01(t/duration));
                cam.position=Vector3.Lerp(from,to,a);
                cam.rotation=Quaternion.Slerp(cam.rotation,Quaternion.LookRotation(target-cam.position),Time.deltaTime*8f);
                yield return null;
            }
            cinematicText="";CinematicActive=false;
        }

        private void StartChapter()
        {
            menuOpen=false;
            StartCoroutine(Cinematic(new Vector3(22,15,-22),new Vector3(-5,5,-9),
                "1388년. 비는 그치지 않았고, 위화도의 강물은 불어나고 있었다.",7.5f));
        }

        private void EnsureStyles()
        {
            if(pixel==null)
            {
                pixel=new Texture2D(1,1,TextureFormat.RGBA32,false);
                pixel.SetPixel(0,0,Color.white);pixel.Apply();
            }
            if(titleStyle!=null)return;
            korean=Font.CreateDynamicFontFromOSFont(new[]{"Apple SD Gothic Neo","Malgun Gothic","Noto Sans CJK KR","Arial Unicode MS","Arial"},26);
            GUIStyle baseStyle = new GUIStyle(GUI.skin.label) { font=korean, wordWrap=true,richText=true,alignment=TextAnchor.MiddleLeft };
            titleStyle=new GUIStyle(baseStyle){fontSize=66,fontStyle=FontStyle.Bold,normal={textColor=Paper}};
            mediumStyle=new GUIStyle(baseStyle){fontSize=29,fontStyle=FontStyle.Bold,normal={textColor=Paper}};
            smallStyle=new GUIStyle(baseStyle){fontSize=21,normal={textColor=Gold}};
            bodyStyle=new GUIStyle(baseStyle){fontSize=25,normal={textColor=Paper},padding=new RectOffset(12,12,9,9)};
            quoteStyle=new GUIStyle(baseStyle){fontSize=24,normal={textColor=Paper},padding=new RectOffset(10,10,9,9)};
            centerStyle=new GUIStyle(baseStyle){fontSize=24,alignment=TextAnchor.MiddleCenter,normal={textColor=Paper}};
            choiceStyle=new GUIStyle(baseStyle){fontSize=24,alignment=TextAnchor.MiddleCenter,normal={textColor=Paper}};
            objectiveStyle=new GUIStyle(baseStyle){fontSize=23,normal={textColor=Paper}};
        }
        private void Fill(Rect r,Color color)
        {
            Color old=GUI.color;GUI.color=color;GUI.DrawTexture(r,pixel);GUI.color=old;
        }
        private bool Button(Rect rect,string label,bool gold=false)
        {
            Vector2 mouse=Event.current.mousePosition;
            bool hover=rect.Contains(mouse);
            Fill(rect,hover?(gold?new Color(.53f,.37f,.22f,.99f):new Color(.22f,.30f,.32f,.97f)):(gold?new Color(.33f,.27f,.17f,.95f):new Color(.12f,.18f,.20f,.95f)));
            Fill(new Rect(rect.x,rect.y,3f,rect.height),gold?Gold:new Color(.37f,.54f,.56f));
            return GUI.Button(rect,label,choiceStyle);
        }
        private void OnGUI()
        {
            if (world==null)return;
            GUI.matrix=Matrix4x4.Scale(new Vector3(Screen.width/W,Screen.height/H,1f));
            EnsureStyles();
            if(menuOpen)
            {
                Fill(new Rect(0,0,W,H),new Color(.025f,.043f,.05f,.79f));
                Fill(new Rect(154,138,5,515),Gold);
                GUI.Label(new Rect(200,147,800,80),"망국의 장부",titleStyle);
                GUI.Label(new Rect(204,234,600,44),"亡國의 帳簿  ·  THE LEDGER OF A FALLEN KINGDOM",smallStyle);
                GUI.Label(new Rect(203,311,1050,94),"1388년, 위화도.\n한 군졸의 죽음은 두 가지로 기록되었다.",mediumStyle);
                GUI.Label(new Rect(204,477,880,96),"3인칭 탐험 · 증언 조사 · 기록 선택 · 시네마틱 컷씬",bodyStyle);
                if(Button(new Rect(205,630,340,73),"제1화  시작",true))StartChapter();
                GUI.Label(new Rect(205,727,950,84),"WASD 이동   SHIFT 달리기   우클릭+드래그 시점   E 조사   J 장부   SPACE 회피",smallStyle);
                if(!CinematicActive && phase>1 && Button(new Rect(572,630,260,73),"계속 진행"))menuOpen=false;
                return;
            }
            // Persistent HUD.
            Fill(new Rect(32,30,530,125),Glass);
            Fill(new Rect(32,30,4,125),Gold);
            GUI.Label(new Rect(52,35,485,40),"망국의 장부  |  제1화 죽은 자의 이름",smallStyle);
            GUI.Label(new Rect(53,75,488,63),objectives[Mathf.Clamp(phase,0,6)],objectiveStyle);
            Fill(new Rect(1265,28,303,48),Glass);
            GUI.Label(new Rect(1282,32,278,39),"J  장부      ESC  메뉴",smallStyle);

            if(nearby!=null&&!InputBlocked)
            {
                Rect r=new Rect(570,724,470,70);
                Fill(r,Glass);Fill(new Rect(r.x,r.y,4,r.height),Gold);
                GUI.Label(new Rect(r.x+18,r.y+7,r.width-30,55),"[E]  "+nearby.displayName+"  ·  조사 / 대화",bodyStyle);
            }
            if(CinematicActive)
            {
                Fill(new Rect(0,0,W,90),new Color(.02f,.025f,.03f,.89f));
                Fill(new Rect(0,800,W,100),new Color(.02f,.025f,.03f,.89f));
                GUI.Label(new Rect(125,795,1350,83),cinematicText,centerStyle);
                GUI.Label(new Rect(1320,34,255,45),"SPACE 건너뛰기",smallStyle);
            }
            if(dialogueOpen)
            {
                Fill(new Rect(0,564,W,336),new Color(.02f,.028f,.035f,.95f));
                Fill(new Rect(58,586,5,272),Gold);
                GUI.Label(new Rect(89,590,900,50),currentSpeaker,mediumStyle);
                GUI.Label(new Rect(83,642,1415,113),currentText,bodyStyle);
                for(int i=0;i<choices.Length;i++)
                {
                    int selection=i;
                    if(Button(new Rect(93+i*713,778,695,70),choices[i],i==0))Choose(selection);
                }
            }
            if(journalOpen)
            {
                Fill(new Rect(0,0,W,H),new Color(.01f,.025f,.028f,.83f));
                Fill(new Rect(135,93,1330,716),new Color(.13f,.14f,.13f,.98f));
                Fill(new Rect(158,111,6,675),Gold);
                GUI.Label(new Rect(192,129,980,73),"개인의 장부",titleStyle);
                GUI.Label(new Rect(192,213,1145,38),"공식 기록이 빠뜨린 것들  ·  직접 본 것과 들은 말을 구분한다",smallStyle);
                int max=Mathf.Min(ledger.Count,9);
                for(int i=0;i<max;i++)
                {
                    float y=273+i*49f;
                    Fill(new Rect(193,y,1190,1),new Color(.75f,.65f,.5f,.21f));
                    GUI.Label(new Rect(204,y+3,1160,46),(i+1).ToString("00")+".  "+ledger[i],smallStyle);
                }
                if(finished)GUI.Label(new Rect(208,718,950,55),"제1화 기록 완료 · 이후 장면은 다음 개발 빌드에서 이어집니다.",smallStyle);
                if(Button(new Rect(1162,712,252,68),"장부 닫기",true))journalOpen=false;
            }
            if(finished && !journalOpen && !dialogueOpen && !CinematicActive)
            {
                Fill(new Rect(554,25,470,47),Glass);
                GUI.Label(new Rect(570,27,442,41),"제1화 완료   ·   J 키로 기록 확인",smallStyle);
            }
        }
    }
}
