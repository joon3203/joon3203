using UnityEngine;
namespace Deokamri
{
    [ExecuteAlways]
    [RequireComponent(typeof(Camera))]
    public sealed class DeokamFilm : MonoBehaviour
    {
        [Range(0,1)] public float intensity=.53f;
        private Material grade;
        private void OnRenderImage(RenderTexture source,RenderTexture destination)
        {
            if(grade==null)
            {
                Shader shader=Shader.Find("Hidden/Deokamri/Film");
                if(shader!=null&&shader.isSupported)grade=new Material(shader){hideFlags=HideFlags.HideAndDontSave};
            }
            if(grade==null){Graphics.Blit(source,destination);return;}
            grade.SetFloat("_Intensity",intensity);
            Graphics.Blit(source,destination,grade);
        }
        private void OnDisable()
        {
            if(grade!=null){if(Application.isPlaying)Destroy(grade);else DestroyImmediate(grade);grade=null;}
        }
    }
    public sealed class DeokamSway : MonoBehaviour
    {
        public float amplitude=.38f;
        private float speed,offset;
        private Quaternion baseRotation;
        private void Start()
        {
            baseRotation=transform.localRotation;
            offset=Mathf.Abs(transform.position.x*.71f+transform.position.z*.17f);
            speed=.34f+.17f*Mathf.Sin(offset);
        }
        private void Update()
        {
            float a=Mathf.Sin(Time.time*speed+offset)*amplitude;
            transform.localRotation=baseRotation*Quaternion.Euler(0,0,a);
        }
    }
}
