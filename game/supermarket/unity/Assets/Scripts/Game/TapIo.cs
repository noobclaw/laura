// TapTap international (taptap.io) Android build only (scripting define SOUQ_TAPIO, set by CiBuild.Android).
// Talks to Assets/Plugins/Android/SouqTapIap.java. Same product ids as the App Store ("com.noobclaw.souq." + id).
// Flow: products -> buy -> grant with the TapTap order id (Store.Grant de-duplicates by id) -> finishPurchaseAsync.
// Unfinished orders are queried at start, when the app comes back to the foreground and on Restore: TapTap refunds
// orders that are not finished within 3 days. A non-consumable the account already owns comes back as "owned" and is
// granted again under "tapowned-<id>" (the SDK has no query for past purchases).
#if SOUQ_TAPIO
using System;
using System.Collections.Generic;
using UnityEngine;

namespace Souq
{
    public class TapIo : MonoBehaviour
    {
        [Serializable] class Item { public string id, price; }
        [Serializable] class Ev { public string ev, state, id, order, token; public bool ok; public int n; public Item[] items; }

        static TapIo inst; Store store; AndroidJavaClass java; bool ready;

        public static TapIo Attach(Store s)
        {
            if (inst == null) { var go = new GameObject("SouqTapio"); DontDestroyOnLoad(go); inst = go.AddComponent<TapIo>(); }
            inst.store = s; return inst;
        }

        /// TapTap Client ID and Client Token, written into Resources/tapio.txt by CiBuild.Android from the CI secrets.
        public void Begin()
        {
#if UNITY_ANDROID && !UNITY_EDITOR
            try
            {
                var cfg = Resources.Load<TextAsset>("tapio"); var lines = cfg != null ? cfg.text.Split('\n') : new string[0];
                string id = lines.Length > 0 ? lines[0].Trim() : "", token = lines.Length > 1 ? lines[1].Trim() : "";
                java = new AndroidJavaClass("com.noobclaw.souq.tapio.SouqTapIap");
                ready = java.CallStatic<bool>("init", id, token);
                if (!ready) { Debug.LogWarning("TapIo: init failed (client id/token missing?)"); return; }
                var ids = new List<string>(); foreach (var p in store.Products) ids.Add(p.Sku);
                java.CallStatic("products", string.Join(",", ids));
                java.CallStatic("unfinished");
            }
            catch (Exception e) { Debug.LogWarning("TapIo: start failed: " + e); }
#endif
        }

        public bool Ready => ready;
        public string Buy(string sku) => ready ? java.CallStatic<string>("buy", sku) : "unavailable";
        public void Unfinished() { if (ready) java.CallStatic("unfinished"); }
        void Finish(string order, string token) { if (ready && !string.IsNullOrEmpty(order)) java.CallStatic("finish", order, token ?? ""); }

        void OnApplicationPause(bool paused) { if (!paused) Unfinished(); }

        // UnitySendMessage target (kept by IL2CPP stripping)
        [UnityEngine.Scripting.Preserve] public void OnTap(string json)
        {
            Ev e; try { e = JsonUtility.FromJson<Ev>(json); } catch { return; }
            if (e == null) return;
            switch (e.ev)
            {
                case "products": store.TapProducts(e.items == null ? new (string, string)[0] : Array.ConvertAll(e.items, i => (i.id, i.price))); break;
                case "purchase":
                    var p = store.TapProduct(e.id);
                    if (e.state == "purchased" && p != null && !string.IsNullOrEmpty(e.order))
                    {
                        store.TapPaid(p, e.order);         // grants once per order id, saves
                        Finish(e.order, e.token);           // then tell TapTap it was delivered
                    }
                    else if (e.state == "owned" && p != null && p.once) store.TapPaid(p, "tapowned-" + p.id);
                    else store.TapFailed(e.state);
                    break;
            }
        }
    }
}
#endif
