using UnityEngine;
#if ENABLE_INPUT_SYSTEM
using UnityEngine.InputSystem;
#endif

namespace Frontier.Hike
{
 [RequireComponent(typeof(CharacterController))]
 public sealed class SurveyorWalk : MonoBehaviour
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
  void Start(){
   motor=GetComponent<CharacterController>();spawn=transform.position;
   overviewPos=view.transform.position;overviewRot=view.transform.rotation;rest=joints[0].localPosition;
   ResetView();Capture(true);CameraStep(0);
  }
  void ResetView(){
   motor.enabled=false;transform.SetPositionAndRotation(spawn,Quaternion.Euler(0,5,0));motor.enabled=true;
   yaw=5;pitch=10;zoom=4.4f;arm=zoom;vertical=-1;ground=true;overview=false;
   move=Vector3.zero;soleOffset=0;air=jumpQueue=landPulse=phase=run=blend=0;anchor=spawn+Vector3.up*1.38f;
   model.enabled=true;footShade.gameObject.SetActive(true);
  }
  void Capture(bool value){
   locked=value;Cursor.lockState=value?CursorLockMode.Locked:CursorLockMode.None;Cursor.visible=!value;
  }
  void OnDisable(){if(locked)Capture(false);}
  void OnApplicationFocus(bool focus){if(!focus&&locked)Capture(false);}
  void Read(){
   keys=look=Vector2.zero;wheel=0;leap=dash=back=escape=click=wide=false;
#if ENABLE_INPUT_SYSTEM
   var k=Keyboard.current;
   if(k!=null){
    keys=new Vector2((k.dKey.isPressed?1:0)-(k.aKey.isPressed?1:0),(k.wKey.isPressed?1:0)-(k.sKey.isPressed?1:0));
    dash=k.leftShiftKey.isPressed||k.rightShiftKey.isPressed;
    leap=k.spaceKey.wasPressedThisFrame;back=k.rKey.wasPressedThisFrame;
    escape=k.escapeKey.wasPressedThisFrame;wide=k.vKey.wasPressedThisFrame;
   }
   var m=Mouse.current;
   if(m!=null){look=m.delta.ReadValue();wheel=m.scroll.ReadValue().y/120f;click=m.leftButton.wasPressedThisFrame;}
#elif ENABLE_LEGACY_INPUT_MANAGER
   keys=new Vector2((Input.GetKey(KeyCode.D)?1:0)-(Input.GetKey(KeyCode.A)?1:0),(Input.GetKey(KeyCode.W)?1:0)-(Input.GetKey(KeyCode.S)?1:0));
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
   if(escape||Cursor.lockState!=CursorLockMode.Locked)Capture(false);
   if(click&&!locked){Capture(true);look=Vector2.zero;}
   if(back){ResetView();return;}
   if(!locked)return;
   if(wide){overview=!overview;model.enabled=!overview;footShade.gameObject.SetActive(!overview);}
   if(overview)return;
   float dt=Mathf.Min(Time.deltaTime,.0667f);
   yaw+=Mathf.Clamp(look.x,-280,280)*sensitivity;
   pitch=Mathf.Clamp(pitch-Mathf.Clamp(look.y,-280,280)*sensitivity,-34,68);
   zoom=Mathf.Clamp(zoom-Mathf.Clamp(wheel,-2,2)*.46f,2.35f,7.8f);
   Vector3 dir=Quaternion.Euler(0,yaw,0)*new Vector3(keys.x,0,keys.y).normalized;
   move=Vector3.MoveTowards(move,dir*(dash?6.4f:3.0f),(ground?23f:9f)*dt);
   if(move.sqrMagnitude>.06f)transform.rotation=Quaternion.Slerp(transform.rotation,Quaternion.LookRotation(move),Damp(dt,15));
   grace=ground ? 0.105f:grace-dt;jumpQueue=leap ? 0.13f:jumpQueue-dt;
   if(grace>0&&jumpQueue>0){vertical=5.9f;ground=false;grace=jumpQueue=0;}
   if(ground&&vertical<0)vertical=-3.6f;
   vertical=Mathf.Max(-28,vertical-19*dt);
   Vector3 from=transform.position,delta=move*dt;
   // Shoreline is defined by the actual terrain height, not the visible plane.
   Vector3 dest=from+delta;
   if(Bed(dest)<5.12f||Mathf.Abs(dest.x)>60||Mathf.Abs(dest.z)>60){
    Vector3 slide=from+Vector3.right*delta.x;
    if(Bed(slide)>=5.12f&&Mathf.Abs(slide.x)<=60)delta.z=0;
    else if(Bed(from+Vector3.forward*delta.z)>=5.12f&&Mathf.Abs(dest.z)<=60)delta.x=0;
    else delta=Vector3.zero;
   }
   CollisionFlags flags=motor.Move(delta+Vector3.up*(vertical*dt));
   bool landed=(flags&CollisionFlags.Below)!=0;
   if(!ground&&landed&&vertical< -4)landPulse=1;
   if((flags&CollisionFlags.Above)!=0)vertical=Mathf.Min(vertical,0);
   ground=landed;
   Vector3 p=transform.position;
   if(p.y<4.4f||Mathf.Abs(p.x)>62||Mathf.Abs(p.z)>62){ResetView();return;}
   Vector3 horizontal=p-from;horizontal.y=0;
   Pose(dt,horizontal.magnitude/Mathf.Max(.001f,dt));
   Contact(dt);
   Vector3 baseP=new Vector3(p.x,Bed(p)+.054f,p.z);
   footShade.position=baseP;
   var local=p-land.transform.position;
   footShade.rotation=Quaternion.FromToRotation(Vector3.up,land.terrainData.GetInterpolatedNormal(local.x/land.terrainData.size.x,local.z/land.terrainData.size.z));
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
    joints[j+3].localRotation=Quaternion.Euler(swing*gait*(21+run*16)+run*20+air*13,0,sign*(3+air*34+run*6));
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
   return q.y-Bed(q);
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
   var at=anchor+ray*arm;at.y=Mathf.Max(at.y,Bed(at)+.28f);
   view.transform.SetPositionAndRotation(at,q);model.enabled=arm>.78f;
  }
 }
}
