// CI entry point. There is no editor on any of our machines, so everything a person
// would normally click (pipeline asset, base material, scene, player settings) is set up here.
using System;
using System.IO;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.UI;

public static class CiBuild
{
    static string Arg(string name, string fallback)
    {
        var a = Environment.GetCommandLineArgs();
        for (int i = 0; i < a.Length - 1; i++) if (a[i] == name) return a[i + 1];
        return fallback;
    }

    // URP types are reached by name so that an API change shows up as a logged
    // exception instead of a compile error that hides everything else.
    static bool SetupUrp()
    {
        try
        {
            const string asm = "Unity.RenderPipelines.Universal.Runtime";
            var dataType = Type.GetType("UnityEngine.Rendering.Universal.UniversalRendererData, " + asm, true);
            var assetType = Type.GetType("UnityEngine.Rendering.Universal.UniversalRenderPipelineAsset, " + asm, true);

            var data = ScriptableObject.CreateInstance(dataType);
            AssetDatabase.CreateAsset(data, "Assets/Settings/Renderer.asset");
            var pkgPath = (string)assetType.GetField("packagePath").GetValue(null);
            var reloader = Type.GetType("UnityEngine.Rendering.ResourceReloader, Unity.RenderPipelines.Core.Runtime", true);
            reloader.GetMethod("ReloadAllNullIn", new[] { typeof(object), typeof(string) }).Invoke(null, new object[] { data, pkgPath });
            EditorUtility.SetDirty(data);

            var create = assetType.GetMethod("Create", new[] { Type.GetType("UnityEngine.Rendering.Universal.ScriptableRendererData, " + asm, true) });
            var asset = (RenderPipelineAsset)create.Invoke(null, new object[] { data });
            AssetDatabase.CreateAsset(asset, "Assets/Settings/URP.asset");
            foreach (var kv in new (string, object)[] { ("shadowDistance", 150f), ("msaaSampleCount", 4), ("supportsHDR", true), ("shadowCascadeCount", 2), ("mainLightShadowmapResolution", 4096), ("supportsSoftShadows", true) })
            {
                try { var pi = assetType.GetProperty(kv.Item1, System.Reflection.BindingFlags.Public | System.Reflection.BindingFlags.NonPublic | System.Reflection.BindingFlags.Instance); if (pi != null && pi.GetSetMethod(true) != null) pi.SetValue(asset, kv.Item2); else Debug.Log("CiBuild: no setter for " + kv.Item1); }
                catch (Exception e) { Debug.Log("CiBuild: could not set " + kv.Item1 + ": " + e.Message); }
            }
            EditorUtility.SetDirty(asset);
            GraphicsSettings.defaultRenderPipeline = asset;
            QualitySettings.renderPipeline = asset;
            AssetDatabase.SaveAssets();
            Debug.Log("CiBuild: URP asset created");
            return true;
        }
        catch (Exception e)
        {
            Debug.LogWarning("CiBuild: URP setup failed, falling back to built-in pipeline: " + e);
            return false;
        }
    }

    static RenderTexture shotRt; static string shotDir = "../../../shots";
    /// Editor menu: play the sample store for a while and save pictures into the project folder.
    public static void Shots() { shotDir = "Shots"; GameShots(); Debug.Log("CiBuild: pictures saved to " + Path.GetFullPath(shotDir)); }
    static void Snap(Souq.Game g, string name)
    {
        // the camera keeps this target for the whole session, so screen positions are worked out for the right size
        Canvas.ForceUpdateCanvases(); g.Tick(0.001f); Canvas.ForceUpdateCanvases(); g.cam.Render();
        RenderTexture.active = shotRt;
        var tex = new Texture2D(shotRt.width, shotRt.height, TextureFormat.RGB24, false);
        tex.ReadPixels(new Rect(0, 0, shotRt.width, shotRt.height), 0, 0); tex.Apply();
        RenderTexture.active = null;
        Directory.CreateDirectory(shotDir);
        File.WriteAllBytes(shotDir + "/" + name + ".png", tex.EncodeToPNG());
        Debug.Log("CiBuild: wrote shot " + name);
    }

    // Runs the rule core alone for four simulated hours with a simple buying habit. Checks it never breaks and prints the pace.
    static void SimAudit()
    {
        double clock = 1e9; var s = Souq.Core.Save.Fresh(); var sim = new Souq.Core.Sim(s, () => clock);
        double paid = 0, lastPaid = 0, t = 0; int nd = Souq.Core.T.ND; sim.OnPaid += (c, b) => paid += b;
        var sb = new System.Text.StringBuilder(); int bad = 0, fullTicks = 0, ticks = 0;
        for (int step = 0; step < 4 * 3600 * 4; step++)
        {
            sim.Tick(0.25); clock += 0.25; t += 0.25; ticks++; if (sim.MarketFull()) fullTicks++;
            if (sim.truckHere) sim.CollectTruck();
            if (step % 4 == 0)
            {
                bool again = true; int guard = 0;
                while (again && guard++ < 300)
                {
                    again = false;
                    if (sim.TaskDone) { sim.TaskClaim(); again = true; continue; }
                    int next = -1; for (int d = 0; d < nd; d++) if (!s.dOpen[d]) { next = d; break; }
                    if (next >= 0 && sim.BuildDept(next)) { sb.Append(" build" + next + "@" + (t / 60).ToString("0.0") + "m"); again = true; continue; }
                    if (sim.StarUp()) { sb.Append(" star" + s.star + "@" + (t / 60).ToString("0.0") + "m"); again = true; continue; }
                    if (sim.MarketFull() && sim.CashHire()) { again = true; continue; }
                    if (s.coin >= sim.ParkCost() * 3 && sim.ParkUp()) { again = true; continue; }
                    int best = -1; for (int d = 0; d < nd; d++) if (s.dOpen[d] && s.dLevel[d] < Souq.Core.T.MaxLevel && (best < 0 || sim.LevelCost(d) < sim.LevelCost(best))) best = d;
                    if (best >= 0 && sim.LevelCost(best) <= s.coin * 0.5 && sim.LevelUp(best)) { again = true; continue; }
                    for (int d = 0; d < nd && !again; d++) if (s.dOpen[d] && sim.HireCost(d) <= s.coin * 0.3 && sim.Hire(d)) again = true;
                    for (int d = 0; d < nd && !again; d++) if (s.dOpen[d] && sim.ProdCost(d) <= s.coin * 0.1 && sim.ProdUp(d)) again = true;
                    for (int c = 0; c < Souq.Core.T.NC && !again; c++) if (s.cLevel[c] > 0 && sim.CashUpCost(c) <= s.coin * 0.05 && sim.CashUp(c)) again = true;
                    if (!again && sim.AdLevelCost() <= s.coin * 0.05 && sim.AdLevelUp()) again = true;
                }
            }
            // invariants
            if (double.IsNaN(s.coin) || s.coin < 0) bad++;
            for (int d = 0; d < nd; d++) for (int k = 0; k < Souq.Core.T.MaxStaff; k++) if (sim.dq[d][k].Count > Souq.Core.T.MaxQueue) bad++;
            foreach (var c in sim.custs) { int inq = 0; for (int d = 0; d < nd; d++) for (int k = 0; k < Souq.Core.T.MaxStaff; k++) if (sim.dq[d][k].Contains(c)) inq++; for (int q = 0; q < Souq.Core.T.NC; q++) if (sim.cq[q].Contains(c)) inq++; if (inq > 1) bad++; }
            if (step % (600 * 4) == 0 && step > 0)
            {
                int open = 0; string lv = ""; for (int d = 0; d < nd; d++) if (s.dOpen[d]) { open++; lv += s.dLevel[d] + "/" + s.dStaff[d] + " "; }
                Debug.Log("AUDIT t=" + (t / 60).ToString("0") + "m coin=" + Souq.Loc.Num(s.coin) + " full/min=" + Souq.Loc.Num(sim.EarnPerMin) + " flow/min=" + Souq.Loc.Num(sim.FlowPerMin) + " real/min=" + Souq.Loc.Num((paid - lastPaid) / 10) + " shoppers=" + sim.custs.Count + " park=" + s.parkLevel + " cash=" + sim.CashOpen + " ad=" + s.adLevel + " star=" + s.star + " task=" + s.task + " gems=" + s.gem + " lv/staff: " + lv);
                lastPaid = paid;
            }
        }
        Debug.Log("AUDIT events:" + sb);
        Debug.Log("AUDIT done: invariantBreaks=" + bad + " checkoutsFullShare=" + (100.0 * fullTicks / ticks).ToString("0.0") + "% offline8h=" + Souq.Loc.Num(sim.IdleIncome(8 * 3600)));
        if (bad > 0) throw new Exception("SimAudit: " + bad + " invariant breaks");
    }

    // Plays a mid-game save for a while in the editor and saves pictures of it: the only way to see the game without a device.
    static void GameShots(int width = 1290, int height = 2796, string tablet = null)
    {
        Debug.Log("CiBuild: shots on " + SystemInfo.graphicsDeviceType + " / " + SystemInfo.graphicsDeviceName);
        EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);
        var s = Souq.Core.Save.Fresh();
        int[] lv = { 130, 62, 27, 9, 40, 80, 30, 60 }; int[] st = { 5, 4, 3, 2, 2, 3, 2, 3 };
        for (int d = 0; d < lv.Length; d++) { s.dOpen[d] = true; s.dLevel[d] = lv[d]; s.dStaff[d] = st[d]; s.dSpeed[d] = 3; }
        s.cLevel[0] = 12; s.cLevel[1] = 8; s.cLevel[2] = 5; s.cLevel[3] = 2; s.cLevel[4] = 1;
        s.parkLevel = 5; s.adLevel = 42; s.coin = 7.4e12; s.gem = 345; s.task = 9; s.star = 1; s.lang = "en"; s.music = false; s.sfx = false; s.tut = Souq.Tutorial.Done;
        var g = new Souq.Game(); g.editor = true; g.Start(s, false);
        shotRt = new RenderTexture(width, height, 24, RenderTextureFormat.ARGB32); g.cam.targetTexture = shotRt;
        Canvas.ForceUpdateCanvases(); g.cam.Render();        // first frame warms up lighting
        g.sim.truckHere = true; g.sim.vipHere = true; g.sim.vipReward = 4.2e9; g.sim.busOffer = true;
        for (int i = 0; i < 1500; i++) g.Tick(0.05f);
        Debug.Log("CiBuild: shot scene actors=" + g.world.ActorCount + " kitMissing=" + Souq.Kit.Missing + " codeBuilt=" + Souq.Person.Rigged);
        int tris = 0, rends = 0; foreach (var mf in UnityEngine.Object.FindObjectsByType<MeshFilter>(FindObjectsSortMode.None)) if (mf.sharedMesh != null && mf.gameObject.activeInHierarchy) { rends++; for (int k = 0; k < mf.sharedMesh.subMeshCount; k++) tris += (int)(mf.sharedMesh.GetIndexCount(k) / 3); }
        foreach (var sk in UnityEngine.Object.FindObjectsByType<SkinnedMeshRenderer>(FindObjectsSortMode.None)) if (sk.sharedMesh != null && sk.gameObject.activeInHierarchy) { rends++; for (int k = 0; k < sk.sharedMesh.subMeshCount; k++) tris += (int)(sk.sharedMesh.GetIndexCount(k) / 3); }
        Debug.Log("CiBuild: whole scene triangles=" + tris + " renderers=" + rends);
        if (tablet != null)
        {
            g.focus = new Vector3(0, 0, 8); g.zoom = 22f; g.PlaceCamera();
            Snap(g, tablet + "-1");
            g.ui.OpenDept(1);
            for (int i = 0; i < 20; i++) g.Tick(0.03f);
            Snap(g, tablet + "-2");
            RenderTexture.active = null;
            g.cam.targetTexture = null;
            shotRt.Release();
            return;
        }
        g.focus = new Vector3(0, 0, 8); g.zoom = 22f; g.PlaceCamera(); g.Tick(0.02f); Snap(g, "1_store");
        g.focus = new Vector3(0, 0, 14); g.zoom = 13f; g.PlaceCamera(); g.Tick(0.02f); Snap(g, "2_close");
        g.focus = new Vector3(0, 0, -8); g.zoom = 18f; g.PlaceCamera(); g.Tick(0.02f); Snap(g, "3_parking");
        g.focus = new Vector3(0, 0, 3); g.zoom = 13f; g.PlaceCamera(); g.Tick(0.02f); Snap(g, "4_front");
        { int keepStar = g.sim.s.star; var keepOpen = (bool[])g.sim.s.dOpen.Clone(); string[] names = { "", "Joe's Corner", "Laura's Market", "MEGA MART", "سوق لورا" }; int[] stars = { 0, 2, 5, 9, 13 }; int[] open = { 2, 4, 6, 9, 11 };
          for (int si = 0; si < 5; si++)
          {
              g.sim.s.star = stars[si]; g.sim.s.storeName = names[si]; for (int d = 0; d < Souq.Core.T.ND; d++) g.sim.s.dOpen[d] = d < open[si];
              g.world.SyncStatic(true, false); g.world.RefreshStore(); g.focus = new Vector3(0, 0, 9f); g.zoom = 24f; g.PlaceCamera(); g.Tick(0.02f); Snap(g, "14_stage" + (si + 1));
              g.focus = new Vector3(0, 0, -16f); g.PlaceCamera(); g.Tick(0.02f); Snap(g, "15_lot" + (si + 1));
          }
          g.sim.s.star = keepStar; g.sim.s.storeName = ""; for (int d = 0; d < Souq.Core.T.ND; d++) g.sim.s.dOpen[d] = keepOpen[d]; g.world.SyncStatic(true, false); g.world.RefreshStore(); }
        g.focus = new Vector3(0, 0, 36); g.zoom = 14f; g.PlaceCamera(); g.Tick(0.02f); Snap(g, "5_shelves");
        g.focus = new Vector3(0, 0, 8); g.zoom = 20.5f; g.PlaceCamera();
        g.ui.OpenDept(1); for (int i = 0; i < 20; i++) g.Tick(0.03f); Snap(g, "6_department");
        g.ui.CloseSheet(); for (int i = 0; i < 6; i++) { g.sim.s.coin = 1e13; g.sim.LevelUp(0); g.OnLevel(0, 4, 1); g.Tick(0.05f); }
        g.ui.Ribbon("x4 BONUS", Souq.Loc.G("produce"), Souq.World.DeptColor[0], true); g.ui.Confetti(new Vector2(540, 1300), 60); g.ui.FlyIcons(Souq.Spr.Coin, new Vector2(540, 900), g.ui.coinPill, 12);
        for (int i = 0; i < 10; i++) g.Tick(0.03f); Snap(g, "7_effects");
        for (int i = 0; i < 80; i++) g.Tick(0.03f);
        g.ui.TutPoint(g.ui.ToCanvas(Souq.World.DeptFx(0)), "tut1"); g.Tick(0.02f); Snap(g, "8_tutorial"); g.ui.TutHide();
        g.ui.Shutter(Souq.Loc.G("title"), Souq.Loc.G("opening"), new Color(0.80f, 0.13f, 0.15f), null, true); for (int i = 0; i < 31; i++) g.Tick(0.03f); Snap(g, "9_shutter");
        for (int i = 0; i < 40; i++) g.Tick(0.03f);
        g.ui.OpenShop(); for (int i = 0; i < 20; i++) g.Tick(0.03f); Snap(g, "10_shop");
        g.ui.CloseSheet(); g.ui.OfflinePopup(3.2e13, 30000, true); for (int i = 0; i < 20; i++) g.Tick(0.03f); Snap(g, "11_offline");
        g.ui.ClosePopup(); g.SetLang("ar"); g.ui.OpenDept(0); for (int i = 0; i < 20; i++) g.Tick(0.03f); Snap(g, "12_arabic");
        g.ui.CloseSheet(); g.SetLang("de"); g.ui.OpenParking(); for (int i = 0; i < 20; i++) g.Tick(0.03f); Snap(g, "13_german");
    }

    /// Everything a person would normally set up by hand in the editor: pipeline asset and the materials the game clones.
    static bool urpOk;
    public static void Setup()
    {
        Directory.CreateDirectory("Assets/Settings");
        Directory.CreateDirectory("Assets/Resources");
        Directory.CreateDirectory("Assets/Scenes");
        AssetDatabase.Refresh();

        PlayerSettings.colorSpace = ColorSpace.Linear;
        urpOk = SetupUrp(); bool urp = urpOk;

        // Material assets keep the shaders in the build; runtime objects clone them.
        var shader = (urp ? Shader.Find("Universal Render Pipeline/Lit") : null) ?? Shader.Find("Standard");
        Debug.Log("CiBuild: base shader = " + (shader ? shader.name : "none"));
        AssetDatabase.CreateAsset(new Material(shader), "Assets/Resources/BaseLit.mat");
        var solid = Shader.Find("Souq/Solid"); Debug.Log("CiBuild: solid shader " + (solid != null ? "found" : "MISSING"));
        if (solid != null)
        {
            AssetDatabase.CreateAsset(new Material(solid), "Assets/Resources/Solid.mat");
            var glow = new Material(solid); glow.SetFloat("_Glow", 1f); AssetDatabase.CreateAsset(glow, "Assets/Resources/SolidGlow.mat");
        }
        AssetDatabase.SaveAssets(); AssetDatabase.Refresh();
    }

    public static void IOS()
    {
        Setup();
        SimAudit();
        try { GameShots(); } catch (Exception e) { Debug.LogWarning("CiBuild: GameShots failed: " + e); }

        var scene = EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);
        EditorSceneManager.SaveScene(scene, "Assets/Scenes/Main.unity");

        PlayerSettings.companyName = "noobclaw";
        PlayerSettings.productName = "Souq Tycoon";
        PlayerSettings.SetApplicationIdentifier(UnityEditor.Build.NamedBuildTarget.iOS, "com.noobclaw.souq");
        PlayerSettings.bundleVersion = "1.0.1"; PlayerSettings.iOS.targetDevice = iOSTargetDevice.iPhoneOnly;
        PlayerSettings.iOS.buildNumber = Arg("-buildNumber", "1");
        PlayerSettings.defaultInterfaceOrientation = UIOrientation.Portrait;
        PlayerSettings.iOS.targetOSVersionString = "15.0";
        // One 1024 px source; Unity scales it to every slot, including the App Store one.
        var icon = AssetDatabase.LoadAssetAtPath<Texture2D>("Assets/Icon/icon.png");
        if (icon == null) throw new Exception("Assets/Icon/icon.png missing");
        PlayerSettings.SetIcons(UnityEditor.Build.NamedBuildTarget.Unknown, new[] { icon }, IconKind.Any);
        AssetDatabase.SaveAssets();

        var report = BuildPipeline.BuildPlayer(new BuildPlayerOptions
        {
            scenes = new[] { "Assets/Scenes/Main.unity" },
            locationPathName = Arg("-customBuildPath", "build/iOS/iOS"),
            target = BuildTarget.iOS,
            options = BuildOptions.None,
        });
        var ok = report.summary.result == UnityEditor.Build.Reporting.BuildResult.Succeeded;
        Debug.Log("CiBuild result: " + report.summary.result + ", errors: " + report.summary.totalErrors + ", urpOk: " + urpOk);
        EditorApplication.Exit(ok ? 0 : 1);
    }

    // Play uses the standard Unity Purchasing store and the same product catalog as iOS.
    public static void GooglePlay()
    {
        Setup();
        shotDir = "build/Play/tablets";
        GameShots(1200, 1920, "tab7");
        GameShots(1600, 2560, "tab10");
        SimAudit();
        var scene = EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);
        EditorSceneManager.SaveScene(scene, "Assets/Scenes/Main.unity");

        var sdk = UnityEditor.Android.AndroidExternalToolsSettings.sdkRootPath;
        var platform = Path.Combine(sdk, "platforms", "android-36");
        if (!Directory.Exists(platform))
            FileUtil.CopyFileOrDirectory("sdk-platform/android-36", platform);
        var target = UnityEditor.Build.NamedBuildTarget.Android;
        PlayerSettings.companyName = "noobclaw";
        PlayerSettings.productName = "Souq Tycoon";
        PlayerSettings.SetApplicationIdentifier(target, "com.noobclaw.souq");
        PlayerSettings.bundleVersion = "1.0.1";
        PlayerSettings.Android.bundleVersionCode = int.Parse(Arg("-buildNumber", "1"));
        PlayerSettings.Android.minSdkVersion = AndroidSdkVersions.AndroidApiLevel24;
        PlayerSettings.Android.targetSdkVersion = (AndroidSdkVersions)36;
        PlayerSettings.SetScriptingBackend(target, ScriptingImplementation.IL2CPP);
        PlayerSettings.Android.targetArchitectures = AndroidArchitecture.ARM64;
        PlayerSettings.defaultInterfaceOrientation = UIOrientation.Portrait;
        var icon = AssetDatabase.LoadAssetAtPath<Texture2D>("Assets/Icon/icon.png");
        PlayerSettings.SetIcons(UnityEditor.Build.NamedBuildTarget.Unknown, new[] { icon }, IconKind.Any);
        EditorUserBuildSettings.buildAppBundle = true;
        PlayerSettings.Android.useCustomKeystore = true;
        AssetDatabase.SaveAssets();
        Directory.CreateDirectory("build/Play");
        File.Copy("ProjectSettings/ProjectSettings.asset", "build/Play/ProjectSettings.asset", true);
        PlayerSettings.Android.keystoreName = Path.GetFullPath("play-signing/upload.jks");
        PlayerSettings.Android.keystorePass = File.ReadAllText("play-signing/store-password");
        PlayerSettings.Android.keyaliasName = File.ReadAllText("play-signing/alias");
        PlayerSettings.Android.keyaliasPass = File.ReadAllText("play-signing/key-password");
        AssetDatabase.SaveAssets();
        Directory.CreateDirectory("build/Play");
        var report = BuildPipeline.BuildPlayer(new BuildPlayerOptions
        {
            scenes = new[] { "Assets/Scenes/Main.unity" },
            locationPathName = "build/Play/souq-release.aab",
            target = BuildTarget.Android,
            options = BuildOptions.None,
        });
        if (report.summary.result != UnityEditor.Build.Reporting.BuildResult.Succeeded)
            throw new Exception("Google Play export failed: " + report.summary.result);
    }

    // ---------- taptap.io (TapTap international) Android APK with TapTap Payments ----------
    // The player is compiled with the extra define SOUQ_TAPIO (TapIo.cs + the TapTap branch of Store); the iOS build is untouched.
    // Arguments: -buildNumber N -versionName x.y.z -tapioId ID -tapioToken TOKEN -keystore PATH -keystorePass P -keyAlias A -keyPass P
    static readonly string[] TapDeps = {
        "com.taptap.sdk:tap-core:4.10.1", "com.taptap.android.payment:iap:4.10.1", "com.taptap.android.payment:base:4.10.1",
        "com.taptap.android.payment:stripe:4.10.1", "com.taptap.android.payment:braintree:4.10.1", "com.taptap.android.payment:alipay:4.10.1" };

    static void GradleTemplates()
    {
        string src = EditorApplication.applicationContentsPath + "/PlaybackEngines/AndroidPlayer/Tools/GradleTemplates/";
        Directory.CreateDirectory("Assets/Plugins/Android");
        var main = File.ReadAllText(src + "mainTemplate.gradle");
        var deps = ""; foreach (var d in TapDeps) deps += "    implementation '" + d + "'\n";
        if (!main.Contains("**DEPS**")) throw new Exception("mainTemplate.gradle has no **DEPS** placeholder");
        main = main.Replace("**DEPS**", deps + "**DEPS**");
        File.WriteAllText("Assets/Plugins/Android/mainTemplate.gradle", main);
        var props = File.ReadAllText(src + "gradleTemplate.properties");
        props = props.Replace("**ADDITIONAL_PROPERTIES**", "android.useAndroidX=true\nandroid.enableJetifier=true\n**ADDITIONAL_PROPERTIES**");
        File.WriteAllText("Assets/Plugins/Android/gradleTemplate.properties", props);
        // Unity IAP's Google Play Billing library adds com.android.vending.BILLING; the taptap.io build pays through
        // TapTap Payments only, so the app manifest (highest merge priority) removes it, as the other tapio builds do.
        string player = EditorApplication.applicationContentsPath + "/PlaybackEngines/AndroidPlayer/";
        string tpl = null;
        foreach (var f in Directory.GetFiles(player, "LauncherManifest.xml", SearchOption.AllDirectories)) { tpl = f; break; }
        Debug.Log("CiBuild: launcher manifest template: " + (tpl ?? "none, using the built-in default"));
        var launcher = tpl != null ? File.ReadAllText(tpl) :
            "<?xml version=\"1.0\" encoding=\"utf-8\"?>\n<manifest xmlns:android=\"http://schemas.android.com/apk/res/android\" android:installLocation=\"preferExternal\">\n" +
            "  <supports-screens android:smallScreens=\"true\" android:normalScreens=\"true\" android:largeScreens=\"true\" android:xlargeScreens=\"true\" android:anyDensity=\"true\" />\n" +
            "  <application android:extractNativeLibs=\"true\" android:label=\"@string/app_name\" android:icon=\"@mipmap/app_icon\" />\n</manifest>\n";
        if (!launcher.Contains("xmlns:tools")) launcher = launcher.Replace("<manifest ", "<manifest xmlns:tools=\"http://schemas.android.com/tools\" ");
        if (!launcher.Contains("</manifest>")) throw new Exception("LauncherManifest.xml has no </manifest>");
        launcher = launcher.Replace("</manifest>", "  <uses-permission android:name=\"com.android.vending.BILLING\" tools:node=\"remove\" />\n</manifest>");
        File.WriteAllText("Assets/Plugins/Android/LauncherManifest.xml", launcher);
        Debug.Log("CiBuild: gradle templates written with TapTap Payments 4.10.1; BILLING permission removed");
    }

    public static void Android()
    {
        Setup();
        SimAudit();
        try { GameShots(); } catch (Exception e) { Debug.LogWarning("CiBuild: GameShots failed: " + e); }
        try { PromoFrames(); } catch (Exception e) { Debug.LogWarning("CiBuild: PromoFrames failed: " + e); }

        var scene = EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);
        EditorSceneManager.SaveScene(scene, "Assets/Scenes/Main.unity");
        var android = UnityEditor.Build.NamedBuildTarget.Android;
        PlayerSettings.companyName = "noobclaw";
        PlayerSettings.productName = "Souq Tycoon";
        PlayerSettings.SetApplicationIdentifier(android, "com.noobclaw.souq");   // same id as the App Store build
        PlayerSettings.bundleVersion = Arg("-versionName", "1.0.1");
        PlayerSettings.Android.bundleVersionCode = int.Parse(Arg("-buildNumber", "1"));
        PlayerSettings.Android.minSdkVersion = AndroidSdkVersions.AndroidApiLevel24;
        PlayerSettings.SetScriptingBackend(android, ScriptingImplementation.IL2CPP);
        PlayerSettings.Android.targetArchitectures = AndroidArchitecture.ARM64;   // TapTap does not accept 32-bit-only APKs
        PlayerSettings.defaultInterfaceOrientation = UIOrientation.Portrait;
        var icon = AssetDatabase.LoadAssetAtPath<Texture2D>("Assets/Icon/icon.png");
        if (icon == null) throw new Exception("Assets/Icon/icon.png missing");
        PlayerSettings.SetIcons(UnityEditor.Build.NamedBuildTarget.Unknown, new[] { icon }, IconKind.Any);
        EditorUserBuildSettings.buildAppBundle = false;
        PlayerSettings.Android.applicationEntry = AndroidApplicationEntry.Activity;   // SouqTapIap.java uses UnityPlayer.currentActivity

        // TapTap Client ID / Token for TapIo.cs (not in git: written for this build only)
        File.WriteAllText("Assets/Resources/tapio.txt", Arg("-tapioId", "") + "\n" + Arg("-tapioToken", "") + "\n");
        GradleTemplates();
        var ks = Arg("-keystore", "");
        if (ks.Length > 0)
        {
            PlayerSettings.Android.useCustomKeystore = true;
            PlayerSettings.Android.keystoreName = Path.GetFullPath(ks);
            PlayerSettings.Android.keystorePass = Arg("-keystorePass", "");
            PlayerSettings.Android.keyaliasName = Arg("-keyAlias", "");
            PlayerSettings.Android.keyaliasPass = Arg("-keyPass", "");
        }
        else Debug.LogWarning("CiBuild: no -keystore, the APK is debug-signed");
        AssetDatabase.SaveAssets(); AssetDatabase.Refresh();

        var report = BuildPipeline.BuildPlayer(new BuildPlayerOptions
        {
            scenes = new[] { "Assets/Scenes/Main.unity" },
            locationPathName = Arg("-customBuildPath", "build/Android/souq.apk"),
            target = BuildTarget.Android,
            extraScriptingDefines = new[] { "SOUQ_TAPIO" },
            options = BuildOptions.None,
        });
        var ok = report.summary.result == UnityEditor.Build.Reporting.BuildResult.Succeeded;
        Debug.Log("CiBuild Android result: " + report.summary.result + ", errors: " + report.summary.totalErrors + ", size: " + report.summary.totalSize);
        EditorApplication.Exit(ok ? 0 : 1);
    }

    // Store promo material for taptap.io, rendered from the real game: a portrait clip (frames, made into an MP4 by CI)
    // and a 1920x1080 header picture without any text (the interface is switched off for it).
    // Game.PlaceCamera clamps the zoom to the in-game range (13..24) and centres the store; promo close-ups go nearer,
    // so the camera is placed directly here (editor only, the game itself is unchanged).
    static void Aim(Souq.Game g, Vector3 focus, float size)
    {
        g.focus = focus; g.PlaceCamera();
        g.cam.orthographicSize = size; g.cam.transform.position = focus - g.cam.transform.forward * 90f;
    }

    static void PromoFrames()
    {
        EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);
        var s = Souq.Core.Save.Fresh();
        int[] lv = { 130, 62, 27, 9, 40, 80, 30, 60 }; int[] st = { 5, 4, 3, 2, 2, 3, 2, 3 };
        for (int d = 0; d < lv.Length; d++) { s.dOpen[d] = true; s.dLevel[d] = lv[d]; s.dStaff[d] = st[d]; s.dSpeed[d] = 3; }
        s.cLevel[0] = 12; s.cLevel[1] = 8; s.cLevel[2] = 5; s.cLevel[3] = 2; s.cLevel[4] = 1;
        s.parkLevel = 5; s.adLevel = 42; s.coin = 7.4e12; s.gem = 345; s.task = 9; s.star = 5; s.lang = "en"; s.music = false; s.sfx = false; s.tut = Souq.Tutorial.Done;
        var g = new Souq.Game(); g.editor = true; g.Start(s, false);
        var dir = "../../../shots/promo"; Directory.CreateDirectory(dir);
        shotRt = new RenderTexture(1080, 1920, 24, RenderTextureFormat.ARGB32); g.cam.targetTexture = shotRt;
        Canvas.ForceUpdateCanvases(); g.cam.Render();
        for (int i = 0; i < 600; i++) g.Tick(0.05f);                   // shoppers fill the aisles
        g.sim.truckHere = true; g.sim.vipHere = true; g.sim.vipReward = 4.2e9;
        int frames = 360; var tex = new Texture2D(1080, 1920, TextureFormat.RGB24, false);
        for (int f = 0; f < frames; f++)
        {
            float k = f / (float)(frames - 1);                             // slow dolly from the car park to the shop floor
            g.focus = new Vector3(Mathf.Sin(k * 3.1f) * 2.5f, 0, Mathf.Lerp(-10f, 12f, k)); g.zoom = Mathf.Lerp(24f, 13f, Mathf.SmoothStep(0, 1, k));
            g.PlaceCamera(); g.Tick(1f / 30f); Canvas.ForceUpdateCanvases(); g.cam.Render();
            RenderTexture.active = shotRt; tex.ReadPixels(new Rect(0, 0, 1080, 1920), 0, 0); tex.Apply(); RenderTexture.active = null;
            File.WriteAllBytes(dir + "/f" + f.ToString("0000") + ".jpg", tex.EncodeToJPG(88));
        }
        // header: landscape, no interface
        g.ui.canvas.enabled = false;
        var wide = new RenderTexture(1920, 1080, 24, RenderTextureFormat.ARGB32); g.cam.targetTexture = wide; shotRt = wide;
        g.focus = new Vector3(0, 0, 6f); g.zoom = 20f; g.PlaceCamera(); g.Tick(0.02f); g.cam.Render();
        var t2 = new Texture2D(1920, 1080, TextureFormat.RGB24, false); RenderTexture.active = wide; t2.ReadPixels(new Rect(0, 0, 1920, 1080), 0, 0); t2.Apply(); RenderTexture.active = null;
        File.WriteAllBytes(dir + "/../header_scene_1920x1080.png", t2.EncodeToPNG());
        g.focus = new Vector3(0, 0, 12f); g.zoom = 15f; g.PlaceCamera(); g.Tick(0.02f); g.cam.Render();
        RenderTexture.active = wide; t2.ReadPixels(new Rect(0, 0, 1920, 1080), 0, 0); t2.Apply(); RenderTexture.active = null;
        File.WriteAllBytes(dir + "/../header_scene2_1920x1080.png", t2.EncodeToPNG());
        // close-ups where the store fills the whole frame at native resolution (taptap.io rejects art that is mostly
        // flat colour or upscaled), for the header, promo picture and video cover
        var close = new (float x, float z, float zoom)[] { (0f, 10f, 7.5f), (-1.5f, 15f, 7f), (1.5f, 5f, 8f), (0f, 19f, 7.5f) };
        for (int c = 0; c < close.Length; c++)
        {
            g.Tick(0.02f); Aim(g, new Vector3(close[c].x, 0, close[c].z), close[c].zoom); g.cam.Render();
            RenderTexture.active = wide; t2.ReadPixels(new Rect(0, 0, 1920, 1080), 0, 0); t2.Apply(); RenderTexture.active = null;
            File.WriteAllBytes(dir + "/../header_close" + (c + 1) + "_1920x1080.png", t2.EncodeToPNG());
        }
        // landscape clip, no interface: a slow pan along the shop floor and out over the till line and car park
        var wdir = dir + "_wide"; Directory.CreateDirectory(wdir);
        int wf = 330;
        for (int f = 0; f < wf; f++)
        {
            float k = f / (float)(wf - 1), e = Mathf.SmoothStep(0, 1, k);
            g.Tick(1f / 30f); Aim(g, new Vector3(Mathf.Sin(k * 2.6f) * 2f, 0, Mathf.Lerp(18f, -2f, e)), Mathf.Lerp(7f, 11f, e)); g.cam.Render();
            RenderTexture.active = wide; t2.ReadPixels(new Rect(0, 0, 1920, 1080), 0, 0); t2.Apply(); RenderTexture.active = null;
            File.WriteAllBytes(wdir + "/f" + f.ToString("0000") + ".jpg", t2.EncodeToJPG(92));
        }
        g.ui.canvas.enabled = true;
        Debug.Log("CiBuild: promo frames " + frames + " + header scenes");
    }
}
