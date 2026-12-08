# Lathewise / 车工宝 — evidence for every feature (M1 + M2)

Rule (user, 2026-12-07): every number the app shows must trace to a standard, a published table or a textbook formula, and be pinned by a test. Nothing is filled from memory.

| Feature | Source | How it is checked |
|---|---|---|
| Tangent points, fillets, chamfers | Plane geometry (line/circle intersection, offset primitives) | Python prototype (independent) + `TC_GEO_01..06`, `TC_NOSE_07`; independent audit `qa/AUDIT-M1.md` |
| Nose-radius compensation, tip numbers 3/2 | FANUC imaginary-tip convention; textbook taper correction ΔZ = r(1 − tan(α/4)), ΔX = 2ΔZ·tan(α/2) | `TC_NOSE_01..07`, `TC_TAP_03/04`; audit R2 fixed |
| G71/G72/G73/G70, G92/G76, G75/G74 formats | FANUC 0i-TC/0i-TF operator's manual (canned cycles chapter: "G73 U W R / P Q U W F", G74 "If X(U) and P are omitted … used for drilling") | `TC_PRG_01..10`, audit |
| Metric thread 6g/6H limits | ISO 965-2 (amesweb ASME B1.13M tables, Ganter tables, Wikipedia), `data/metric_6g.txt`, `data/metric_6H.txt` | `TC_THR_01..06` (70-row formula consistency) |
| NPT, BSP, Tr | ASME B1.20.1 (E0, L2), ISO 7 / ISO 228 (h = 0.640327P, gauge length), GB/T 5796 (ac, h3) | `TC_THR_10..12` |
| Infeed plan | Insert makers' modified constant-chip-area formula (first pass √(0.3/(n−1))) | `TC_THR_07` |
| **Worm** | Axial module worm, GB/T 10085/10087: px = πm, h = 2.2m, hf = 1.2m, da1 = d1 + 2m, df1 = d1 − 2.4m, axial tip width 0.843m, root space 0.697m, sn = sx·cos γ — know.cantaicloud.com "蜗杆基本要素及其尺寸计算"; fx361 "量化、数据蜗杆车削法" (0.843m / 0.697m / 2.2m, left-right cutting with tool tip < root space) | `TC_WORM_01` (m4: 0.843m = 3.372, 0.697m = 2.788), `TC_WORM_02` (program) |
| **Dovetail groove** | Geometry: bottom width = B + 2H/tan α, undercut H/tan α per side | `TC_DT_01` |
| **Knurling** | GB/T 6403.3-2008 Table 1: m 0.2/0.3/0.4/0.5 → h 0.132/0.198/0.264/0.326, P 0.628/0.942/1.257/1.571; §6.2 "滚花后工作直径大于滚花前直径 Δ≈(0.8～1.6)m" (standard PDF; 164580.com; mechtool.cn) | `TC_KN_01` |
| **Figure-8 oil groove** | G32 run in and back out at the same lead so the two helices cross (developer.aliyun.com "八字油槽的加工": G32 Z-66.5 F118 / G32 Z-7.5 F118 …) | `TC_OIL_01` |
| **Deep-hole drilling** | FANUC G74 R(e) / Z Q(Δk µm) F; drill point length (D/2)/tan(θ/2) (0.3D at 118°) | `TC_DR_01` |
| **Fits ISO 286** | IT5–IT11 from ISO 286-1 Table 1 (engineersedge + Wikipedia, identical); fundamental deviations ISO 286-1 Table 2; hole rules incl. Δ = ITn − IT(n−1) and the M6 250–315 special case. `data/iso286_gen.py` checks **207 published ISO 286-2 values** (simplybearings.co.uk tables; JIS B 0401 excerpt, mikipulley.co.jp) and fails on any mismatch — one mismatch found on the first run was a typo in the reference page (E7 315–355 +185; ISO/JIS +182) | generator self-check + `TC_FIT_01..03` |
| **Program editor** | Renumbering keeps G70–G73 P/Q targets; check flags no-decimal coordinates (FANUC reads X20 as 0.020 mm without decimal-point programming), unmatched brackets, non-ASCII characters, missing M30 | `TC_ED_01..03` |
