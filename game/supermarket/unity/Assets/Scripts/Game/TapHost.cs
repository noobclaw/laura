// TapTap H5 mini-game build (scripting symbol SOUQ_TAPTAP, set by CiBuild.TapTap). Everything that differs from the
// App Store build goes through here:
//  - no in-app purchases (a personal developer has no licence number in mainland China, so nothing can be sold);
//    the shop trades rewarded videos for gems and for the one-time packs instead;
//  - rewarded video and storage come from the host's global `tap`, reached through Plugins/WebGL/SouqTap.jslib;
//  - the save is mirrored into tap storage, because a WebView can lose IndexedDB (where PlayerPrefs lives on WebGL).
// In the editor and in the App Store build every call here is a no-op and Enabled is false.
using System;
using System.Runtime.InteropServices;
using Souq.Core;
using UnityEngine;

namespace Souq
{
    public static class TapHost
    {
#if SOUQ_TAPTAP
        public const bool Enabled = true;
#else
        public const bool Enabled = false;
#endif

#if SOUQ_TAPTAP && UNITY_WEBGL && !UNITY_EDITOR
        [DllImport("__Internal")] static extern int SouqTapHasAds();
        [DllImport("__Internal")] static extern void SouqTapWatch(string receiver);
        [DllImport("__Internal")] static extern void SouqTapSave(string key, string value);
        [DllImport("__Internal")] static extern string SouqTapLoad(string key);
        [DllImport("__Internal")] static extern void SouqTapReady(string version);
        static bool Live => true;
#else
        static int SouqTapHasAds() => 0;
        static void SouqTapWatch(string receiver) { }
        static void SouqTapSave(string key, string value) { }
        static string SouqTapLoad(string key) => "";
        static void SouqTapReady(string version) { }
        static bool Live => false;
#endif

        /// The GameObject that receives the host's answer ("rewarded" | "closed" | "unavailable") via SendMessage.
        public const string Receiver = "App";

        /// Editor checks and store screenshots (CiBuild.TapTap): pretend the host has videos and every video is watched.
        public static bool FakeAds;
        public static bool AdsAvailable { get { if (!Enabled) return false; if (FakeAds) return true; if (!Live) return false; try { return SouqTapHasAds() == 1; } catch { return false; } } }

        static Action<bool> pending; static float pendingSince;
        /// Shows one rewarded video; done(true) only when it was watched to the end.
        public static void Watch(Action<bool> done)
        {
            if (!AdsAvailable) { done?.Invoke(false); return; }
            if (FakeAds) { done?.Invoke(true); return; }
            // the host never answering (app backgrounded mid-video) must not lock the buttons forever
            if (pending != null && Time.realtimeSinceStartup - pendingSince < 180) return;
            pending = done; pendingSince = Time.realtimeSinceStartup;
            try { SouqTapWatch(Receiver); } catch (Exception e) { Debug.LogWarning("TapHost: watch failed " + e.Message); Finish("unavailable"); }
        }
        public static void Finish(string result)
        {
            var cb = pending; pending = null;
            cb?.Invoke(result == "rewarded");
        }

        public static void Save(string key, string json) { if (!Enabled || !Live) return; try { SouqTapSave(key, json); } catch { } }
        public static string Load(string key) { if (!Enabled || !Live) return ""; try { return SouqTapLoad(key) ?? ""; } catch { return ""; } }
        /// Tells the page the first frame is up, so its loading screen can go.
        public static void Ready() { if (!Enabled || !Live) return; try { SouqTapReady(Application.version); } catch { } }

        // ---------- what a video is worth ----------
        public const int GemsPerVideo = 30;
        /// Daily caps, so a session of videos cannot replace the whole economy.
        public const int GemVideosPerDay = 10, OfferVideosPerDay = 20, OfflineVideosPerDay = 6;
        /// Videos needed for each one-time pack (they replace $1.99 / $5.99 / $9.99).
        public static int PackVideos(string id) => id == "starter" ? 3 : id == "offpro" ? 8 : id == "x2" ? 20 : 0;

        static void NewDay(Save s, int day) { if (s.adDay == day) return; s.adDay = day; s.adGemsToday = 0; s.adOffersToday = 0; s.adOfflineToday = 0; }
        public static int Today(double now) => (int)(now / 86400);
        public static bool CanGemVideo(Save s, int day) { NewDay(s, day); return s.adGemsToday < GemVideosPerDay; }
        public static bool CanOfferVideo(Save s, int day) { NewDay(s, day); return s.adOffersToday < OfferVideosPerDay; }
        public static bool CanOfflineVideo(Save s, int day) { NewDay(s, day); return s.adOfflineToday < OfflineVideosPerDay; }
        public static void CountGem(Save s, int day) { NewDay(s, day); s.adGemsToday++; s.adsWatched++; }
        public static void CountOffer(Save s, int day) { NewDay(s, day); s.adOffersToday++; s.adsWatched++; }
        public static void CountOffline(Save s, int day) { NewDay(s, day); s.adOfflineToday++; s.adsWatched++; }

        public static int PackDone(Save s, string id) => id == "starter" ? s.adStarter : id == "offpro" ? s.adOffpro : id == "x2" ? s.adX2 : 0;
        /// One more video towards a pack; true when this video completes it.
        public static bool PackStep(Save s, string id)
        {
            int need = PackVideos(id); if (need <= 0) return false;
            int n = Math.Min(need, PackDone(s, id) + 1);
            if (id == "starter") s.adStarter = n; else if (id == "offpro") s.adOffpro = n; else s.adX2 = n;
            s.adsWatched++;
            return n >= need;
        }
    }
}
