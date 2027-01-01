using System.IO;
using UnityEditor;
using UnityEditor.Build.Reporting;
using UnityEngine;

// Build iOS do H4 Miragem (Unity). Gera projeto Xcode em build-ios/xcode;
// o IPA sem assinatura sai do xcodebuild no CI (tools/build_ios.sh).
public static class BuildIOS
{
    [MenuItem("H4 Miragem/Build iOS")]
    public static void Build()
    {
        PlayerSettings.companyName = "H4YZ1N";
        PlayerSettings.productName = "H4 Miragem";
        PlayerSettings.bundleVersion = "1.0.0";
        PlayerSettings.SetApplicationIdentifier(
            BuildTargetGroup.iOS, "com.h4yz1n.h4miragem");
        PlayerSettings.iOS.targetOSVersionString = "16.0";
        PlayerSettings.defaultInterfaceOrientation = UIOrientation.LandscapeLeft;
        PlayerSettings.allowedAutorotateToPortrait = false;
        PlayerSettings.allowedAutorotateToPortraitUpsideDown = false;
        PlayerSettings.allowedAutorotateToLandscapeLeft = true;
        PlayerSettings.allowedAutorotateToLandscapeRight = true;
        // cena vazia: o jogo nasce por RuntimeInitializeOnLoadMethod (Boot)
        Directory.CreateDirectory("Assets/Scenes");
        string scene = "Assets/Scenes/Main.unity";
        if (!File.Exists(scene))
        {
            var s = UnityEditor.SceneManagement.EditorSceneManager.NewScene(
                UnityEditor.SceneManagement.NewSceneSetup.EmptyScene,
                UnityEditor.SceneManagement.NewSceneMode.Single);
            UnityEditor.SceneManagement.EditorSceneManager.SaveScene(s, scene);
        }
        var opts = new BuildPlayerOptions
        {
            scenes = new[] { scene },
            locationPathName = "build-ios/xcode",
            target = BuildTarget.iOS,
            options = BuildOptions.None
        };
        BuildReport report = BuildPipeline.BuildPlayer(opts);
        if (report.summary.result != BuildResult.Succeeded)
        {
            Debug.LogError("Build iOS falhou: " + report.summary.result);
            EditorApplication.Exit(1);
        }
        Debug.Log("Build iOS OK: " + report.summary.outputPath);
    }
}
