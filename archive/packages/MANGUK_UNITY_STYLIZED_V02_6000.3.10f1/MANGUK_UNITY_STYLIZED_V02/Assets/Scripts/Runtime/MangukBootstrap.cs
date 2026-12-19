using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.Rendering.Universal;

namespace MangukLedger
{
    /// <summary>
    /// Attach to an empty bootstrap scene. Every required object is built at runtime.
    /// This is designed to let a non-developer open the project and press Play.
    /// </summary>
    [DefaultExecutionOrder(-100)]
    public sealed class MangukBootstrap : MonoBehaviour
    {
        private void Start()
        {
            Application.targetFrameRate = 60;
            QualitySettings.vSyncCount = 1;
            MangukWorld world=gameObject.AddComponent<MangukWorld>();
            world.Build();
            world.PlacePeople();
            Transform player=world.MakePlayer(new Vector3(0f,.14f,-7.2f));
            player.gameObject.layer=2; // Ignore Raycast: camera collision excludes the hero
            Camera cam=CreateCamera();
            MangukDirector director=gameObject.AddComponent<MangukDirector>();
            director.Initialize(world,player.GetComponent<MangukProtagonist>(),cam);
        }

        private static void ConfigureCinematicGrade(Camera cam)
        {
            QualitySettings.shadowDistance=92f;
            QualitySettings.shadowCascades=4;
            var data=cam.GetComponent<UniversalAdditionalCameraData>();
            if(data==null)data=cam.gameObject.AddComponent<UniversalAdditionalCameraData>();
            data.renderPostProcessing=true;
            GameObject grade=new GameObject("색보정 • 젖은 녹색과 따뜻한 등불");
            Volume volume=grade.AddComponent<Volume>();volume.isGlobal=true;volume.priority=20;
            VolumeProfile profile=ScriptableObject.CreateInstance<VolumeProfile>();
            var bloom=profile.Add<Bloom>(true);
            bloom.threshold.Override(1.03f);bloom.intensity.Override(.23f);bloom.scatter.Override(.65f);
            var vignette=profile.Add<Vignette>(true);
            vignette.intensity.Override(.18f);vignette.smoothness.Override(.38f);
            var grading=profile.Add<ColorAdjustments>(true);
            grading.contrast.Override(13f);grading.saturation.Override(8f);
            grading.postExposure.Override(.08f);
            var tone=profile.Add<Tonemapping>(true);tone.mode.Override(TonemappingMode.ACES);
            volume.sharedProfile=profile;
        }

        private Camera CreateCamera()
        {
            GameObject go=new GameObject("Main Camera · 3인칭 시점");
            go.tag="MainCamera";
            Camera cam=go.AddComponent<Camera>();
            cam.fieldOfView=57f;
            cam.nearClipPlane=.07f;
            cam.farClipPlane=320f;
            cam.clearFlags=CameraClearFlags.SolidColor;
            cam.backgroundColor = new Color(.55f,.67f,.72f);
            go.transform.position=new Vector3(-5,6,-14);
            go.transform.LookAt(new Vector3(0,1.5f,-6));
            go.AddComponent<AudioListener>();
            ConfigureCinematicGrade(cam);
            return cam;
        }
    }
}
