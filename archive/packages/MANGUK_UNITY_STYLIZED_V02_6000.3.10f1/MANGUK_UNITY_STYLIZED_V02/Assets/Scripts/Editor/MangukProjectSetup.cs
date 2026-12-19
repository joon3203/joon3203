#if UNITY_EDITOR
using System;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.Rendering.Universal;

namespace MangukLedger.Editor
{
    /// <summary>
    /// One-time scene + URP configuration. Runs automatically on first opening the project.
    /// Menu item also allows a manual rebuild without editing code.
    /// </summary>
    [InitializeOnLoad]
    public static class MangukProjectSetup
    {
        private const string ScenePath="Assets/Scenes/Chapter01_Wihwado.unity";
        private const string RendererPath="Assets/Scenes/Manguk_URP_Renderer.asset";
        private const string PipelinePath="Assets/Scenes/Manguk_URP_Asset.asset";
        static MangukProjectSetup()
        {
            EditorApplication.delayCall += AutoSetup;
        }
        private static void AutoSetup()
        {
            if(EditorApplication.isPlayingOrWillChangePlaymode)return;
            if(EditorApplication.isCompiling || EditorApplication.isUpdating)
            {
                EditorApplication.delayCall += AutoSetup;
                return;
            }
            try
            {
                ConfigurePipeline();
                if(AssetDatabase.LoadAssetAtPath<SceneAsset>(ScenePath)==null)
                    CreateScene();
                // Importing a project must not leave the CEO staring at an empty Untitled scene.
                var active = EditorSceneManager.GetActiveScene();
                if (!active.isDirty && active.rootCount == 0 && active.path != ScenePath)
                    EditorSceneManager.OpenScene(ScenePath, OpenSceneMode.Single);
            }
            catch(Exception ex)
            {
                Debug.LogError("[망국의 장부] 자동 설정에 문제가 생겼습니다. Tools > 망국의 장부 > 장면 재구성 메뉴로 다시 시도하세요.\n"+ex);
            }
        }

        private static void ConfigurePipeline()
        {
            UniversalRendererData renderer=AssetDatabase.LoadAssetAtPath<UniversalRendererData>(RendererPath);
            if(renderer==null)
            {
                renderer=ScriptableObject.CreateInstance<UniversalRendererData>();
                AssetDatabase.CreateAsset(renderer,RendererPath);
            }
            UniversalRenderPipelineAsset pipeline=AssetDatabase.LoadAssetAtPath<UniversalRenderPipelineAsset>(PipelinePath);
            if(pipeline==null)
            {
                pipeline=ScriptableObject.CreateInstance<UniversalRenderPipelineAsset>();
                AssetDatabase.CreateAsset(pipeline,PipelinePath);
            }
            SerializedObject serialized=new SerializedObject(pipeline);
            SerializedProperty dataList=serialized.FindProperty("m_RendererDataList");
            if(dataList==null)
                throw new InvalidOperationException("URP renderer-data 필드가 예상과 다릅니다. 설치된 URP 패키지 버전을 확인하세요.");
            dataList.arraySize=1;
            dataList.GetArrayElementAtIndex(0).objectReferenceValue=renderer;
            SerializedProperty defaultIndex=serialized.FindProperty("m_DefaultRendererIndex");
            if(defaultIndex!=null)defaultIndex.intValue=0;
            serialized.ApplyModifiedPropertiesWithoutUndo();
            EditorUtility.SetDirty(pipeline);
            GraphicsSettings.defaultRenderPipeline=pipeline;
            QualitySettings.renderPipeline=pipeline;
            AssetDatabase.SaveAssets();
        }

        [MenuItem("Tools/망국의 장부/장면 재구성")]
        public static void Rebuild()
        {
            ConfigurePipeline();
            if(EditorApplication.isPlayingOrWillChangePlaymode)
            {
                EditorUtility.DisplayDialog("망국의 장부","Play 모드에서는 재구성할 수 없습니다.","확인");
                return;
            }
            if(EditorSceneManager.SaveCurrentModifiedScenesIfUserWantsTo())CreateScene();
        }

        private static void CreateScene()
        {
            var scene=EditorSceneManager.NewScene(NewSceneSetup.EmptyScene,NewSceneMode.Single);
            GameObject boot=new GameObject("MANGUK · Game Bootstrap (자동 구성)");
            boot.AddComponent<MangukBootstrap>();
            EditorSceneManager.MarkSceneDirty(scene);
            if(!EditorSceneManager.SaveScene(scene,ScenePath))
                throw new InvalidOperationException("게임 장면 저장 실패: "+ScenePath);
            EditorBuildSettings.scenes=new[]{new EditorBuildSettingsScene(ScenePath,true)};
            AssetDatabase.SaveAssets();
            Debug.Log("[망국의 장부] 첫 장면 준비 완료. 상단 Play 버튼을 눌러 게임을 시작하세요.");
        }
    }
}
#endif
