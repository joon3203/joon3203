using UnityEngine;

namespace Deokamri
{
    [RequireComponent(typeof(CharacterController))]
    public sealed class DeokamWalker : MonoBehaviour
    {
        public Camera sceneCamera;
        public Transform visual;
        public float heading = 14f;
        public float tilt = 15f;
        public float walkSpeed=3.25f;
        public float runSpeed=5.8f;
        private CharacterController controller;
        private Vector3 cameraVelocity;
        private float verticalSpeed;
        private float stride;
        private float idleTime;
        private bool running;
        private Vector3 lastPosition;
        private AudioSource steps;

        private void Awake()
        {
            controller=GetComponent<CharacterController>();
            lastPosition=transform.position;
            steps=gameObject.AddComponent<AudioSource>();
            steps.playOnAwake=false;steps.spatialBlend=0f;
            steps.volume=.12f;
            steps.clip=Resources.Load<AudioClip>("Audio/soft_footsteps");
        }
        private void Update()
        {
            if(sceneCamera==null||DeokamBootstrap.Instance==null)return;
            DeokamAdventure story=DeokamBootstrap.Instance.Adventure;
            if(story!=null&&story.IsInputBlocked)
            {
                if(visual!=null)visual.localPosition=Vector3.Lerp(visual.localPosition,Vector3.zero,Time.deltaTime*8f);
                return;
            }
            if(Input.GetMouseButton(1))
            {
                heading+=Input.GetAxis("Mouse X")*2.6f;
                tilt=Mathf.Clamp(tilt-Input.GetAxis("Mouse Y")*1.9f,-9f,54f);
            }
            Vector3 forward=Quaternion.Euler(0,heading,0)*Vector3.forward;
            Vector3 right=Quaternion.Euler(0,heading,0)*Vector3.right;
            Vector3 movement=(forward*Input.GetAxisRaw("Vertical")+right*Input.GetAxisRaw("Horizontal"));
            if(movement.sqrMagnitude>1f)movement.Normalize();
            running=Input.GetKey(KeyCode.LeftShift);
            float speed=running?runSpeed:walkSpeed;
            verticalSpeed=controller.isGrounded?-1f:Mathf.Max(verticalSpeed-21f*Time.deltaTime,-26f);
            Vector3 move=movement*speed+Vector3.up*verticalSpeed;
            controller.Move(move*Time.deltaTime);
            transform.position=new Vector3(Mathf.Clamp(transform.position.x,-49,49),transform.position.y,Mathf.Clamp(transform.position.z,-56,52));
            float motion=movement.magnitude;
            if(motion>.06f)
            {
                if(visual!=null)
                {
                    Quaternion dest=Quaternion.LookRotation(movement,Vector3.up)*Quaternion.Euler(0,180,0);
                    visual.rotation=Quaternion.Slerp(visual.rotation,dest,Time.deltaTime*11f);
                }
                stride+=Time.deltaTime*(running?12f:8f);
                if(stride>6.28318f){stride-=6.28318f;if(steps.clip!=null){steps.pitch=running?1.3f:1f;steps.PlayOneShot(steps.clip,.30f);}}
            }
            else idleTime+=Time.deltaTime;
            if(visual!=null)
            {
                float bob=motion*.038f*Mathf.Sin(stride*2f)+.007f*Mathf.Sin(idleTime*1.8f);
                visual.localPosition=Vector3.Lerp(visual.localPosition,new Vector3(0,bob,0),Time.deltaTime*9f);
                if(motion>.05f)
                {
                    Quaternion rootAngle=visual.localRotation;
                    visual.localRotation=Quaternion.Slerp(rootAngle,rootAngle*Quaternion.Euler(0,0,.25f*Mathf.Sin(stride)),Time.deltaTime*2f);
                }
            }
        }
        private void LateUpdate()
        {
            if(sceneCamera==null||DeokamBootstrap.Instance==null)return;
            DeokamAdventure story=DeokamBootstrap.Instance.Adventure;
            if(story!=null&&story.IsCinematic)return;
            Vector3 focus=transform.position+Vector3.up*1.68f;
            Quaternion rotation=Quaternion.Euler(tilt,heading,0);
            Vector3 delta=rotation*new Vector3(.72f,1.02f,-5.3f);
            Vector3 ideal=focus+delta;
            Vector3 dir=ideal-focus;
            RaycastHit hit;
            if(Physics.SphereCast(focus,.24f,dir.normalized,out hit,dir.magnitude,Physics.DefaultRaycastLayers,QueryTriggerInteraction.Ignore))
                ideal=focus+dir.normalized*Mathf.Max(.80f,hit.distance-.33f);
            sceneCamera.transform.position=Vector3.SmoothDamp(sceneCamera.transform.position,ideal,ref cameraVelocity,.095f);
            sceneCamera.transform.rotation=Quaternion.Slerp(sceneCamera.transform.rotation,Quaternion.LookRotation(focus-sceneCamera.transform.position,Vector3.up),Time.deltaTime*9f);
        }
    }
}
