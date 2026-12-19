using UnityEngine;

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

        private Camera CreateCamera()
        {
            GameObject go=new GameObject("Main Camera · 3인칭 시점");
            go.tag="MainCamera";
            Camera cam=go.AddComponent<Camera>();
            cam.fieldOfView=64f;
            cam.nearClipPlane=.07f;
            cam.farClipPlane=220f;
            cam.clearFlags=CameraClearFlags.Skybox;
            go.transform.position=new Vector3(-9,8,-12);
            go.transform.LookAt(new Vector3(0,1.5f,-6));
            go.AddComponent<AudioListener>();
            return cam;
        }
    }
}
