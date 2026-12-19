#if UNITY_EDITOR
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.SceneManagement;

namespace Deokamri.Editor
{
    /// <summary>A fallback installer when the generated YAML scene is rejected by Unity.</summary>
    public static class DeokamSceneRepair
    {
        [MenuItem("Tools/망국의 장부/덕암리 씬 재생성")]
        public static void Rebuild()
        {
            Scene scene=EditorSceneManager.NewScene(NewSceneSetup.EmptyScene,NewSceneMode.Single);
            GameObject root=new GameObject("DEOKAMRI_SCENE_BOOTSTRAP");
            root.AddComponent<DeokamBootstrap>();
            EditorSceneManager.MarkSceneDirty(scene);
            string path="Assets/Scenes/Deokamri_1388.unity";
            EditorSceneManager.SaveScene(scene,path);
            EditorBuildSettings.scenes=new[]{new EditorBuildSettingsScene(path,true)};
            AssetDatabase.SaveAssets();
            EditorUtility.DisplayDialog("망국의 장부","덕암리 씬을 재생성했습니다. Play를 누르세요.","확인");
        }
    }
}
#endif
