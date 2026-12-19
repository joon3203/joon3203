using UnityEngine;
#if ENABLE_INPUT_SYSTEM
using UnityEngine.InputSystem;
#endif

namespace Frontier.Hike
{
 [RequireComponent(typeof(CharacterController))]
 public sealed class RangeWalk : MonoBehaviour
 {
  public Camera view;
  public Terrain land;
  public Transform[] joints;
  public Transform footShade;
  public SkinnedMeshRenderer model;
  public float sensitivity=.12f;
  CharacterController motor;
  Vector3 move,spawn,rest,overviewPos,anchor;
  Quaternion overviewRot;
  float soleOffset;
  float yaw,pitch,zoom,arm,vertical,phase,blend,run,landPulse,air,grace,jumpQueue;
  bool overview,locked,ground;
  Vector2 keys,look;
  float wheel;
  bool leap,dash,back,escape,click,wide;
  readonly RaycastHit[] hits=new RaycastHit[18];
  public Vector3[] stations,road;
  static readonly string[] labels={"Trailhead","Reed bridge","East ascent","Sun ring","West pavilion","North ascent","Cloud observatory","Stone circle","South landing","Falls overlook"};
  static readonly int[] itinerary={1,2,9,3,4,5,6,7,8};
  bool[] logged;
  bool chart,logPressed,mapKey,glide,gliding;
  int near=-1,goal=1,count=1;
  float flash;

  bool Supported(Vector3 p,out RaycastHit hit){
   int n=Physics.RaycastNonAlloc(p+Vector3.up*.38f,Vector3.down,hits,2.3f,~0,QueryTriggerInteraction.Ignore);
   hit=default;float best=float.MaxValue;
   for(int i=0;i<n;i++){
    var h=hits[i];if(h.collider==motor||h.normal.y<.54f||h.distance>=best)continue;
    best=h.distance;hit=h;
   }
   return best<float.MaxValue;
  }
  void Travel(int site){
   chart=false;Capture(true);ResetView();motor.enabled=false;
   transform.position=stations[site]+Vector3.up*.16f;motor.enabled=true;
   anchor=transform.position+Vector3.up*1.38f;
   yaw=site==1?90:site==2?-107:site==5?180:site==3?-67:site==4?114:5;
   transform.rotation=Quaternion.Euler(0,yaw,0);

  }
  void Survey(){
   near=-1;float best=4.1f;
   for(int i=0;i<stations.Length;i++){
    float d=Vector3.Distance(transform.position,stations[i]);
    if(d<best){near=i;best=d;}
   }
   if(logPressed&&ground&&near>=0&&!logged[near]){
    logged[near]=true;count++;flash=Time.time+2;
    if(logged[goal])foreach(int i in itinerary)if(!logged[i]){goal=i;break;}
   }
  }
  static Vector2 Dot(Vector3 p)=>new Vector2(290+p.x,300-p.z);
  static void Line(Vector2 a,Vector2 b,Color color,float thickness){
   var prev=GUI.matrix;var old=GUI.color;GUI.color=color;
   GUIUtility.RotateAroundPivot(Mathf.Atan2(b.y-a.y,b.x-a.x)*Mathf.Rad2Deg,a);
   GUI.DrawTexture(new Rect(a.x,a.y-thickness*.5f,(b-a).magnitude,thickness),Texture2D.whiteTexture);
   GUI.matrix=prev;GUI.color=old;
  }
  void OnGUI(){
   if(logged==null)return;
   var original=GUI.matrix;
   float scale=Mathf.Min(Screen.width/1024f,Screen.height/600f);
   GUI.matrix=Matrix4x4.TRS(new Vector3((Screen.width-1024*scale)/2,(Screen.height-600*scale)/2,0),Quaternion.identity,Vector3.one*scale);
   var style=new GUIStyle(GUI.skin.label){fontSize=15,alignment=TextAnchor.MiddleCenter};
   style.normal.textColor=Color.white;
   if(chart){
    GUI.color=new Color(.04f,.14f,.16f,.97f);GUI.DrawTexture(new Rect(10,12,1004,576),Texture2D.whiteTexture);
    GUI.color=new Color(.19f,.31f,.25f);GUI.DrawTexture(new Rect(34,44,512,512),Texture2D.whiteTexture);GUI.color=Color.white;
    GUI.Label(new Rect(34,14,512,28),"FIRST WATERS     /     512 m     /     N",style);
    Vector2 prev=Vector2.zero;
    for(int z=-256;z<=256;z+=4){
     float x=12+9*Mathf.Sin(z*.072f)+3*Mathf.Sin(z*.18f)+Mathf.SmoothStep(0,1,Mathf.InverseLerp(65,100,Mathf.Abs(z)))*14*Mathf.Sin(z*.044f);
     var q=Dot(new Vector3(x,0,z));if(z> -256)Line(prev,q,new Color(.22f,.65f,.74f),11);prev=q;
    }
    for(int i=1;i<road.Length;i++)Line(Dot(road[i-1]),Dot(road[i]),new Color(.87f,.75f,.51f),2);
    var junction=Dot(new Vector3(-23,0,43.52f));
    Line(Dot(stations[2]),Dot(stations[9]),Color.white,3);
    Line(Dot(stations[9]),Dot(stations[3]),Color.white,3);
    Line(Dot(stations[3]),Dot(stations[4]),Color.white,3);
    Line(junction,Dot(stations[5]),Color.white,3);
    GUI.Label(new Rect(570,22,420,32),"SURVEY     /     "+count+" of "+stations.Length+"     /     M  close",style);
    for(int i=0;i<stations.Length;i++){
     var q=Dot(stations[i]); if(i==9)q+=new Vector2(12,-6);if(i==4)q.x-=8;
     GUI.backgroundColor=logged[i]?new Color(.39f,1,.76f):i==goal?Color.yellow:Color.gray;
     if(GUI.Button(new Rect(q.x-10,q.y-10,21,21),(i+1).ToString()))goal=i;
     if(GUI.Button(new Rect(571,66+i*44,242,36),(goal==i?">  ":"")+(i+1)+"   "+labels[i]))goal=i;
     if(logged[i]){
      if(GUI.Button(new Rect(820,66+i*44,160,36),"Travel"))Travel(i);
     }else GUI.Label(new Rect(820,66+i*44,160,36),"Not surveyed",style);
    }
    GUI.backgroundColor=Color.white;
    var player=Dot(transform.position);
    Line(player,player+new Vector2(Mathf.Sin(yaw*Mathf.Deg2Rad),-Mathf.Cos(yaw*Mathf.Deg2Rad))*18,Color.yellow,3);
    GUI.color=Color.red;GUI.DrawTexture(new Rect(player.x-4,player.y-4,8,8),Texture2D.whiteTexture);GUI.color=Color.white;
    GUI.Label(new Rect(561,514,430,60),"Choose a destination to track it.\nPress E on arrival to unlock travel.",style);
   }else if(!overview){
    Vector3 d=stations[goal]-transform.position;
    string target=labels[goal];
    var pos=transform.position;
    if(goal==2&&pos.x<32&&Mathf.Abs(pos.z-1)<5){d=new Vector3(33,10.5f,1)-pos;target="Cross the bridge";}
    if(goal==5&&pos.z<52&&pos.x< -25&&pos.y>30){d=new Vector3(-23,33.5f,43.52f)-pos;target="North ramp";}
    float angle=Mathf.DeltaAngle(yaw,Mathf.Atan2(d.x,d.z)*Mathf.Rad2Deg);
    string direction=Mathf.Abs(angle)<12?"Ahead":(angle>0?"Right ":"Left ")+Mathf.RoundToInt(Mathf.Abs(angle))+"°";
    string cue=count==stations.Length?"All stations surveyed":target+"     "+Mathf.RoundToInt(d.magnitude)+" m     "+direction;
    if(near>=0&&!logged[near])cue="E    Survey     /     "+labels[near];
    if(Time.time<flash)cue="Recorded     "+count+" / "+stations.Length;
    if(Mathf.Max(Mathf.Abs(transform.position.x),Mathf.Abs(transform.position.z))>243)cue="Valley edge   /   Turn back";
    GUI.Box(new Rect(300,14,424,36),"");GUI.Label(new Rect(300,14,424,36),cue,style);
    GUI.Box(new Rect(290,552,444,34),"");
    GUI.Label(new Rect(290,552,444,34),locked?(gliding?"GLIDING   /   release G to descend":"M  Map      E  Survey      G  Glide      V  Vista      R  Home"):"Click inside Game to resume",style);
   }
   GUI.matrix=original;
  }
  void Start(){
   logged=new bool[stations.Length];logged[0]=true;
   motor=GetComponent<CharacterController>();spawn=transform.position;
   overviewPos=view.transform.position;overviewRot=view.transform.rotation;rest=joints[0].localPosition;
   ResetView();Capture(true);CameraStep(0);
  }
  void ResetView(){
   motor.enabled=false;transform.SetPositionAndRotation(spawn,Quaternion.Euler(0,5,0));motor.enabled=true;
   gliding=false;yaw=5;pitch=10;zoom=4.4f;arm=zoom;vertical=-1;ground=true;overview=false;
   move=Vector3.zero;soleOffset=0;air=jumpQueue=landPulse=phase=run=blend=0;anchor=spawn+Vector3.up*1.38f;
   model.enabled=true;footShade.gameObject.SetActive(true);
  }
  void Capture(bool value){
   locked=value;Cursor.lockState=value?CursorLockMode.Locked:CursorLockMode.None;Cursor.visible=!value;
  }
  void OnDisable(){if(locked)Capture(false);}
  void OnApplicationFocus(bool focus){if(!focus&&locked)Capture(false);}
  void Read(){
   mapKey=logPressed=glide=false;keys=look=Vector2.zero;wheel=0;leap=dash=back=escape=click=wide=false;
#if ENABLE_INPUT_SYSTEM
   var k=Keyboard.current;
   if(k!=null){
    keys=new Vector2((k.dKey.isPressed?1:0)-(k.aKey.isPressed?1:0),(k.wKey.isPressed?1:0)-(k.sKey.isPressed?1:0));
    mapKey=k.mKey.wasPressedThisFrame;logPressed=k.eKey.wasPressedThisFrame;glide=k.gKey.isPressed;
    dash=k.leftShiftKey.isPressed||k.rightShiftKey.isPressed;
    leap=k.spaceKey.wasPressedThisFrame;back=k.rKey.wasPressedThisFrame;
    escape=k.escapeKey.wasPressedThisFrame;wide=k.vKey.wasPressedThisFrame;
   }
   var m=Mouse.current;
   if(m!=null){look=m.delta.ReadValue();wheel=m.scroll.ReadValue().y/120f;click=m.leftButton.wasPressedThisFrame;}
#elif ENABLE_LEGACY_INPUT_MANAGER
   keys=new Vector2((Input.GetKey(KeyCode.D)?1:0)-(Input.GetKey(KeyCode.A)?1:0),(Input.GetKey(KeyCode.W)?1:0)-(Input.GetKey(KeyCode.S)?1:0));
   mapKey=Input.GetKeyDown(KeyCode.M);logPressed=Input.GetKeyDown(KeyCode.E);glide=Input.GetKey(KeyCode.G);
   dash=Input.GetKey(KeyCode.LeftShift)||Input.GetKey(KeyCode.RightShift);
   leap=Input.GetKeyDown(KeyCode.Space);back=Input.GetKeyDown(KeyCode.R);escape=Input.GetKeyDown(KeyCode.Escape);
   click=Input.GetMouseButtonDown(0);wide=Input.GetKeyDown(KeyCode.V);
   look=new Vector2(Input.GetAxisRaw("Mouse X"),Input.GetAxisRaw("Mouse Y"))*14;wheel=Input.mouseScrollDelta.y;
#endif
  }
  static float Damp(float dt,float speed)=>1-Mathf.Exp(-dt*speed);
  float Bed(Vector3 p)=>land.SampleHeight(p)+land.transform.position.y;
  void Update(){
   Read();
   if(mapKey||(chart&&escape)){chart=!chart;Capture(!chart);return;}
   if(chart)return;
   if(escape||Cursor.lockState!=CursorLockMode.Locked)Capture(false);
   if(click&&!locked){Capture(true);look=Vector2.zero;}
   if(back){ResetView();return;}
   if(!locked)return;
   if(wide){overview=!overview;model.enabled=!overview;footShade.gameObject.SetActive(!overview);}
   if(overview)return;
   Survey();
   float dt=Mathf.Min(Time.deltaTime,.0667f);
   yaw+=Mathf.Clamp(look.x,-280,280)*sensitivity;
   pitch=Mathf.Clamp(pitch-Mathf.Clamp(look.y,-280,280)*sensitivity,-34,68);
   zoom=Mathf.Clamp(zoom-Mathf.Clamp(wheel,-2,2)*.46f,2.35f,7.8f);
   Vector3 dir=Quaternion.Euler(0,yaw,0)*new Vector3(keys.x,0,keys.y).normalized;
   gliding=glide&&!ground&&vertical<0&&transform.position.y>5;
   bool wading=transform.position.y<4.98f;
   move=Vector3.MoveTowards(move,dir*(gliding?10.5f:wading?3.1f:dash?7.8f:3.25f),(ground?23f:9f)*dt);
   if(move.sqrMagnitude>.06f)transform.rotation=Quaternion.Slerp(transform.rotation,Quaternion.LookRotation(move),Damp(dt,15));
   grace=ground ? 0.105f:grace-dt;jumpQueue=leap ? 0.13f:jumpQueue-dt;
   if(grace>0&&jumpQueue>0){vertical=transform.position.y<5?8.6f:6.4f;ground=false;grace=jumpQueue=0;}
   if(ground&&vertical<0)vertical=-3.6f;
   vertical=Mathf.Max(-28,vertical-19*dt);
   Vector3 from=transform.position,delta=move*dt;
   if(gliding)vertical=Mathf.Max(-2.55f,vertical);
   delta.x=Mathf.Clamp(from.x+delta.x,-252,252)-from.x;
   delta.z=Mathf.Clamp(from.z+delta.z,-252,252)-from.z;
   CollisionFlags flags=motor.Move(delta+Vector3.up*(vertical*dt));
   bool landed=(flags&CollisionFlags.Below)!=0;
   if(!ground&&landed&&vertical< -4)landPulse=1;
   if((flags&CollisionFlags.Above)!=0)vertical=Mathf.Min(vertical,0);
   ground=landed;
   Vector3 p=transform.position;
   if(p.y<2||Mathf.Abs(p.x)>254||Mathf.Abs(p.z)>254){ResetView();return;}
   Vector3 horizontal=p-from;horizontal.y=0;
   Pose(dt,horizontal.magnitude/Mathf.Max(.001f,dt));
   Contact(dt);
   bool onDeck=Supported(p,out var hit);
   float floor=onDeck?hit.point.y:Bed(p);
   Vector3 baseP=new Vector3(p.x,floor+.054f,p.z);
   footShade.gameObject.SetActive(floor>5&&p.y-floor<1.8f);
   footShade.position=baseP;
   var local=p-land.transform.position;
   footShade.rotation=Quaternion.FromToRotation(Vector3.up,onDeck?hit.normal:land.terrainData.GetInterpolatedNormal(local.x/land.terrainData.size.x,local.z/land.terrainData.size.z));
   footShade.localScale=Vector3.one*Mathf.Clamp(1-(p.y-baseP.y)*.43f,.53f,1);
  }
  void Pose(float dt,float speed){
   float t=Time.time;
   blend=Mathf.Lerp(blend,Mathf.Clamp01(speed/2.6f),Damp(dt,13));
   run=Mathf.Lerp(run,Mathf.InverseLerp(3,6.4f,speed),Damp(dt,10));
   air=Mathf.Lerp(air,ground?0:1,Damp(dt,16));
   landPulse=Mathf.MoveTowards(landPulse,0,dt*4);
   phase+=dt*Mathf.Lerp(8.6f,12f,run)*blend;
   float gait=blend*(1-air),step=Mathf.Sin(phase),bob=Mathf.Cos(phase*2);
   joints[0].localPosition=rest+Vector3.up*(.006f*Mathf.Sin(t*2.3f)-(.032f+.022f*run)*gait*(1-bob)*.5f-.076f*landPulse);
   joints[0].localRotation=Quaternion.Euler(0,step*gait*6,Mathf.Cos(phase)*gait*2.4f);
   joints[1].localRotation=Quaternion.Euler(3*blend+10*run+8*landPulse+air*6,-step*gait*14,0);
   joints[2].localRotation=Quaternion.Euler(-2*blend-6*run+Mathf.Sin(t*1.4f),step*gait*7,0);
   for(int k=0;k<2;k++){
    int j=3+6*k;
    float sign=k==0?-1:1;
    float swing=sign*step;
    float bend=Mathf.Max(0,sign*Mathf.Cos(phase));
    float thigh=(-swing*(29+run*12)-bend*(14+run*25))*gait-15*landPulse-air*(k==0?46:9);
    float knee=(6+Mathf.Pow(bend,1.4f)*(41+run*40))*gait+32*landPulse+air*(k==0?47:68);
    joints[j].localRotation=Quaternion.Euler(thigh,0,0);
    joints[j+1].localRotation=Quaternion.Euler(knee,0,0);
    joints[j+2].localRotation=Quaternion.Euler(-(thigh+knee)*.8f+air*15,0,0);
    joints[j+3].localRotation=Quaternion.Euler(swing*gait*(21+run*16)+run*20+air*13,0,sign*(3+air*(gliding?72:34)+run*6));
    joints[j+4].localRotation=Quaternion.Euler(-7-11*gait-run*44-13*air,0,0);
   }
   for(int i=0;i<6;i++){
    float a=t*4-i*.92f;
    joints[15+i].localRotation=Quaternion.Euler((i==0?-24+33*blend:0)+5*Mathf.Sin(a),6*Mathf.Cos(t*3-i*.8f),4*Mathf.Sin(t*2+i));
   }
  }
   // Sample both ends of each boot, limiting body correction on steep slopes.
  float Gap(Transform foot,float toe){
   var q=foot.TransformPoint(0,-.1f,toe);
   return q.y-(Supported(q,out var hit)?hit.point.y:Bed(q));
  }
  void Contact(float dt){
   float gap=Mathf.Min(Mathf.Min(Gap(joints[5],-.063f),Gap(joints[5],.16f)),
                       Mathf.Min(Gap(joints[11],-.063f),Gap(joints[11],.16f)));
   float target=ground?Mathf.Clamp(-gap,-.105f,.067f):0;
   soleOffset=Mathf.Lerp(soleOffset,target,Damp(dt,24));
   joints[0].localPosition+=Vector3.up*soleOffset;
  }
  void LateUpdate(){CameraStep(Mathf.Min(Time.deltaTime,.067f));}
  void CameraStep(float dt){
   if(overview){view.transform.SetPositionAndRotation(overviewPos,overviewRot);return;}
   Quaternion q=Quaternion.Euler(pitch,yaw,0);
   Vector3 target=transform.position+Vector3.up*1.38f;
   anchor=Vector3.Lerp(anchor,target,Damp(dt,28));
   Vector3 ray=q*new Vector3(.105f,0,-1).normalized;
   float allowed=zoom;
   int n=Physics.SphereCastNonAlloc(anchor,.2f,ray,hits,zoom,~0,QueryTriggerInteraction.Ignore);
   for(int i=0;i<n;i++)if(hits[i].collider!=motor)allowed=Mathf.Min(allowed,Mathf.Max(.22f,hits[i].distance-.08f));
   arm=allowed<arm?allowed:Mathf.Lerp(arm,allowed,Damp(dt,8));
   var at=anchor+ray*arm;at.y=Mathf.Max(at.y,Mathf.Max(5.16f,Bed(at)+.28f));
   view.transform.SetPositionAndRotation(at,q);model.enabled=arm>.78f;
  }
 }
}
