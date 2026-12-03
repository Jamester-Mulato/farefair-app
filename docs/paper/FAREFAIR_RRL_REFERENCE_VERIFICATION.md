# FareFair RRL — Reference Verification and Relevance Review

**Study:** *FareFair: An AI-Assisted Fare Transparency System for Commuter Awareness of Tricycle Overcharging*
**Source reviewed:** `FareFair Review of Related Literature.docx` (56 entries, 6 strands, dated 27 Nov 2026)
**Verification date:** 27 November 2026
**Method:** Each entry was matched against a canonical record — Crossref DOI metadata, OpenAlex, arXiv, J-STAGE, the publisher landing page, or the issuing institution's own page. Claims carrying numbers were checked against the abstract or the article text where accessible. No entry was accepted on the strength of the RRL text alone.

---

## 1. Headline result

| Result | Count |
|---|---|
| Entries that exist and are searchable | **55 of 56** |
| Entries with a working DOI or direct URL | 55 |
| Entries needing a metadata correction (author, year, title, volume, pages) | 18 — 4 major, 14 minor |
| Entries that could **not** be verified and should be removed | **1** (Ferris, 2013) |
| Entries with a **wrong title** that would fail a plagiarism/AI check | **1** (Bello et al., 2025) |
| Entries with a **wrong first author** | **1** (Tian et al., 2019, cited as "Yang et al.") |

**Bottom line:** the reference list is substantially real. It is not fabricated wholesale. The problems are the normal ones: one phantom-looking grey citation, one mis-titled arXiv paper, several missing author lists, several "n.d." dates that are now known, and a handful of volume/page errors. Fix those and the list is defensible.

---

## 2. Must-fix list (do these before submission)

| # | Entry as written | Problem | Fix |
|---|---|---|---|
| 17 | Ferris, B., et al. (2013). *GTFS fare model proposal* (Google Doc) | **No such retrievable document found.** Searches of GTFS archives, GitHub `google/transit`, and the web return only the 2018/2021 GTFS-Fares v2 proposal, not a 2013 Ferris document. | **Delete.** If you need the point, cite the GTFS-Fares v2 community page (entry 15) and/or Mohun & Roberts (2020) (entry 20). |
| 29 | Bello, M. (2025). *Explainability in context: A multilevel framework aligning AI explanations with stakeholders with LLMs* | The arXiv ID (2506.05887) is real, but the **title is wrong**. The actual title is *"A three-Level Framework for LLM-Enhanced eXplainable AI: From technical explanations to natural language."* | Replace title and add the full author list (Bello, Bello, García, Nowé, Sevillano-García, Herrera). |
| 5 | Yang, Y., et al. (2019). *How to eliminate detour behaviors in e-hailing?* | The first author is **Qiong Tian**, not Yang. Full list: Tian, Yang, Wen, Ding, He. | Correct author order; cite as Tian et al. (2019). |
| 23 | *Encoding legislation…* (2024). *AI & Law, 32*, 293–324 | No authors shown. Actual authors: **Witt, Huggins, Governatori, & Buckley**. | Add authors; the online-first year is 2023, issue year 2024. |
| 31 | *Evaluating the false trust engendered by LLM explanations* (2026) | Authors missing. Actual: **Palod, Biswas, & Kambhampati**. | Add authors. |
| 32 | *Information that matters…* (2024) | Authors missing. Actual: **Schmude, Koesten, Möller, & Tschiatschek**. | Add authors. |
| 33 | Design-science study of an explainable LLM-based open data assistant (KIT record) | Too vague to cite. The record resolves to a **fully published 2026 article**. | Replace with: Schelhorn, Gnewuch, & Maedche (2026), *Decision Support Systems, 207*, 114698. |
| 14 | Haghani, M., & Nassir, N. (n.d.) | Published **14 February 2025**. | Change to 2025. |
| 39 | Tolentino, N. J. Y., et al. (n.d.) | Presented at the **30th TSSP Conference, 2024** (Iloilo). | Change to 2024; add all seven authors. |
| 45 | BusinessMirror. (n.d.) | Dated **15 October 2017**, by Alladin S. Diega. | Add date and author. |
| 46 | Inquirer. (2023). *Manila sets new P16 tricycle…* | Exact date **7 November 2023**, by Luisa Cabato. | Add date and author. |
| 47 | WWF-Philippines. (n.d.). *Pre-feasibility study for EV trikes in Butuan* | Document created **June 2025**; data as of 2024. Also: **Cabadbaran appears only in the provincial/energy profile, not in any tricycle-fare data.** | Date as 2025 and weaken the Cabadbaran claim. |
| 2 | Liu et al. (2014) "volume and year to confirm" | Confirmed: *IEEE TVT, 63*(1), 464–472, 2014. | Keep. |
| 4 | Wan et al. (2022) | Missing co-author Cheng; volume/pages now known. | *Electronic Research Archive, 30*(12), 4507–4529. |
| 28 | Weitz et al. (2024) | Two authors missing. Full list: Weitz, Schlagowski, André, Männiste, George. | Add. |
| 35 | Tolentino et al. (2024), DOI 10.11175/easts.15.2217 | DOI **resolves on J-STAGE**, but Crossref has no deposited record (hence a 404 on API lookup). | Keep the DOI; cite J-STAGE URL as backup. |
| 48 | Hevner et al. (2004), pp. 75–105 | Crossref records 75–106. | Either is defensible; use 75–105 (JSTOR pagination) and keep the DOI. |
| 51 | Brooke (1996), pp. 189–194 | Correct for the original chapter; the CRC reprint paginates 207–212. | Keep 189–194 if citing the 1996 book. |
| 54 | Portuguese UTAUT (2023) | Authors missing. Actual: Araújo, Grilo, & Silva. | Add. |
| 55 | Kenya UTAUT study | Journal now confirmed: *BMC Women's Health, 23*, Article 676; authors Soehnchen, Weirauch, Schmook, Henningsen, Meister. | Add full metadata. |

### Claim checks that passed
- Balafoutas et al. (2013): "lack of information on the local tariff system increases the likelihood of manipulated bills by about fifteen percentage points" — **verbatim in the abstract.** ✔
- Wan et al. (2022): false-positive rate **1.64%** — **in the abstract.** ✔
- Tian et al. (2019): AUC **> 0.98** offline, **> 0.90** online — **in the abstract.** ✔
- Kim et al. (2025): **N = 308**, explanations raise reliance on correct *and* incorrect answers, sources/inconsistencies reduce reliance on incorrect ones — **in the abstract.** ✔
- Ong et al. (2023): **654** tricycle passengers, SEM/SERVQUAL — **in the abstract.** ✔
- Saldanha (2022): **2,052** excess-fare cases in 2022, drivers blaming road closures — **in the article text.** ✔
- Alipala (2015): **7,144** tricycles, all with a displayed fare matrix — **in the article text.** ✔
- Manila (2023): **P16** first kilometre + **P5 per 500 m**; Ordinance 8979 — **in the article and the ordinance.** ✔
- Quezon City: Ordinance 2466-2016; **P5,000 / six months** — **in the article text.** ✔

---

## 3. Entry-by-entry verification and relevance

**Status key:** ✅ verified · 🔧 verified but metadata corrected · ⚠️ exists but weak/indirect for the claim · ❌ remove

### Strand 1 — Fare overcharging and compliance in paratransit

| # | Reference | Status | Search link | How it relates to FareFair |
|---|---|---|---|---|
| 1 | Balafoutas, Beck, Kerschbamer, & Sutter (2013) | ✅ | https://doi.org/10.1093/restud/rds049 | The strongest empirical warrant for the problem: a field experiment showing that passengers who lack route and tariff knowledge are detoured and overbilled. It justifies FareFair's two-part intervention — show the lawful fare *and* give route evidence. Caveat: Athens taxis, not Philippine tricycles. |
| 2 | Liu, Ni, & Krishnan (2014) | 🔧 | https://doi.org/10.1109/TVT.2013.2272792 | Detects distance-padding from GPS speed/behaviour despite noisy traces. Supports the technical feasibility of FareFair's GPS-versus-shortest-route comparison, but it is operator-side fraud analytics, not commuter-facing. |
| 3 | Chen et al. (2013), iBOAT | ✅ | https://doi.org/10.1109/TITS.2013.2238531 | The methodological ancestor of "compare this trip to normal trips between the same endpoints." FareFair borrows the logic (deviation = evidence) but applies it to a single rider's fare, not fleet anomaly mining. |
| 4 | Wan et al. (2022) | 🔧 | https://doi.org/10.3934/era.2022229 | Shows detour detection can run at a **1.64% false-positive rate** on real trajectories. That number is useful for arguing that a route-deviation signal is credible enough to put in front of a commuter. |
| 5 | Tian et al. (2019) | 🔧 | https://arxiv.org/abs/1910.06949 | Demonstrates **real-time** detour detection (AUC > 0.90 online). Supports the feasibility of flagging a suspicious fare during or just after the trip. Also contrasts with FareFair: they propose pricing fixes; FareFair proposes transparency. |
| 6 | Garg et al. (2010) | ✅ | https://www.cppr.in/wp-content/uploads/2021/01/Auto-Study-Chennai.pdf | Documents structural drivers (meters not used, fares not revised) and driver economics in a paratransit mode. Supports the claim that overcharging is systemic, not just individual greed. Grey literature, India — use as context, not proof about Cabadbaran. |
| 7 | Saldanha (2022) | ✅ | https://www.deccanherald.com/india/karnataka/bengaluru/as-if-surge-prices-aren-t-enough-riders-gripe-over-erratic-auto-fares-in-bengaluru-1171883.html | Concrete enforcement statistics and drivers' own justifications (road closures, longer routes). Useful for arguing that complaint-based enforcement is reactive and that evidence capture matters. News source — pair with a peer-reviewed source. |

### Strand 2 — Fare transparency and consumer awareness

| # | Reference | Status | Search link | How it relates to FareFair |
|---|---|---|---|---|
| 8 | Kaplan, de Abreu e Silva, & Di Ciommo (2014) | ✅ | https://doi.org/10.1016/j.tranpol.2014.08.004 | Links perceived fare fairness to perceived service quality and willingness to use transit. Supports the premise that a transparent, justified fare improves acceptance — a likely outcome variable for FareFair's user study. |
| 9 | Raux & Souche (2007) | ✅ | https://shs.hal.science/halshs-00179514 | Finds that prices used to ration demand are perceived as unfair, while compensation is seen as fair. Useful for framing the official matrix as the legitimate benchmark rather than a market price. Working paper; cite cautiously. |
| 10 | Brakewood & Watkins (2019) | ⚠️ | https://doi.org/10.1080/01441647.2018.1472147 | Reviews passenger benefits of real-time *arrival* information (shorter waits, less uncertainty). It supports the general mechanism "information reduces uncertainty," but it is **not** evidence that fare information reduces overcharging. Say so explicitly. |
| 11 | Dziekan & Kottenhoff (2007) | ⚠️ | https://doi.org/10.1016/j.tra.2006.11.006 | Real-time displays reduce perceived wait and uncertainty. Same caveat as #10: arrival-time evidence, not fare-correctness evidence. Best used for the perceived-usefulness dimension of evaluation. |
| 12 | Narul Akhla, Thong, Shibghatullah, & Chit (2022) | ✅ | https://doi.org/10.1142/S0219649222500654 | Systematic review (31 articles) confirming positive traveller effects of real-time information. Corroborates #10–11 at review level. Again: not fare-specific. |
| 13 | Rezapour & Ferraro (2021) | ✅ | https://doi.org/10.3389/fpsyg.2021.619308 | Shows that inaccurate information changes how much people value the information system. Supports FareFair's insistence on traceable, correct outputs and on measuring perceived accuracy, not just satisfaction. |
| 14 | Haghani & Nassir (2025) | 🔧 | https://eng.unimelb.edu.au/ingenium/heres-why-some-people-still-evade-public-transport-fares-even-when-theyre-50-cents | Frames fare compliance as a trust/fairness issue, not only a price issue. Useful in the introduction to connect transparency with compliance. Grey/opinion piece — do not use as primary evidence. |

### Strand 3 — Fare matrices as data and rules as code

| # | Reference | Status | Search link | How it relates to FareFair |
|---|---|---|---|---|
| 15 | GTFS (n.d.), Fares v2 | ✅ | https://gtfs.org/resources/gtfs-schedule-feature-guides/fares/intro | Proves that fare products, rider categories, route/zone/time fares can be standardized. It also shows the limit: GTFS prices *itineraries*, it does not audit a quoted fare against a legal instrument. That is exactly FareFair's gap. |
| 16 | Google (n.d.), GTFS fares guide | ✅ | https://support.google.com/transitpartners/answer/6377425 | Shows origin–destination fare rules and notes that Google Maps supports only one fare category. Supports both the "matrix as rules" design and the argument that mainstream trip planners cannot express local rider categories. |
| 17 | Ferris et al. (2013) | ❌ | — | **Remove.** No retrievable source. Replace with #15/#20 if the sentence needs support. |
| 18 | r5r project (n.d.), fare vignette | ✅ | https://cran.r-project.org/web/packages/r5r/vignettes/fare_structure.html | The vignette itself says GTFS fare features are "too limited for many use cases" and that its own calculator cannot handle distance/zone fares, rider categories, or time-of-day fares. Strong support for building a bespoke ordinance-driven fare engine. |
| 19 | Shulman (2015) | ✅ | https://news.mit.edu/2015/digital-matatus-project-makes-invisible-visible-0826 | The Nairobi matatu GTFS project mapped routes but **could not obtain regular fares**. This is direct precedent that informal-transport fare data are missing — the exact data gap FareFair fills with a municipal matrix. **Stronger peer-reviewed version of the same claim:** Williams, White, Waiganjo, Orwa, & Klopp (2015), *Journal of Transport Geography, 49*, 39–51, https://doi.org/10.1016/j.jtrangeo.2015.10.005 — the paper explicitly states that system-wide fares and schedules "are simply not available to the public for the majority of paratransit routes." Prefer Williams et al. if you want a journal citation. |
| 20 | Mohun & Roberts (2020), OECD OPSI | ✅ | https://doi.org/10.1787/3afe6ba5-en | Defines Rules as Code as an official machine-consumable version of rules existing alongside the natural-language text. This is the conceptual basis for treating the ordinance as both human-readable law and computable table. Grey/policy literature, but authoritative. |
| 21 | Ma & Wilson (2021) | ✅ | https://arxiv.org/abs/2108.08678 | Argues RaC works best where legislation is formulaic. A tricycle fare matrix (first km + per-km/500 m + rider category) is exactly formulaic, so this supports feasibility. Preprint. |
| 22 | Witt, Huggins, Governatori, & Buckley (2021) | ✅ | https://doi.org/10.1145/3462757.3466083 | Shows legally trained coders interpret the same text differently. This is the strongest justification for FareFair's row-level provenance and human-readable citation: the app must show *which* row produced the peso amount, not silently codify. |
| 23 | Witt, Huggins, Governatori, & Buckley (2024) | 🔧 | https://doi.org/10.1007/s10506-023-09350-1 | Proposes a methodology for validating encoded legislation and aligning it with the legal text. Directly informs FareFair's verification/audit step for the Cabadbaran ordinance encoding. |
| 24 | OECD (2026), Law as Code consultation | ✅ | https://www.oecd.org/en/events/public-consultations/2026/07/consultation-on-the-digital-provision-of-law-towards-a-shared-reference-framework-for-law-as-code.html | Current international guidance that interpretation, discretion, and individual decisions must remain visible rather than being absorbed into code. Supports FareFair's boundary: the system *explains and compares*, it does not adjudicate. Very recent; treat as grey literature. |

### Strand 4 — Explainable AI for consumers

| # | Reference | Status | Search link | How it relates to FareFair |
|---|---|---|---|---|
| 25 | Miller (2019) | ✅ | https://doi.org/10.1016/j.artint.2018.07.007 | Grounds explanation design in how people actually explain (contrastive, selective, causal). Informs the LLM explainer's structure: "your fare differs from the matrix because…", not a generic model summary. |
| 26 | Bansal et al. (2021) | ✅ | https://doi.org/10.1145/3411764.3445717 | Finds explanations increase acceptance of AI advice whether or not it is correct. This is the core risk for FareFair: a fluent explanation could make a wrong peso amount persuasive. Justifies measuring *appropriate reliance*, not trust. |
| 27 | Kim et al. (2025) | ✅ | https://doi.org/10.1145/3706598.3714020 | Shows that citing sources and exposing inconsistencies reduces reliance on wrong answers. Directly supports showing the ordinance row as the source and flagging when the quoted fare and computed fare disagree. N = 308. |
| 28 | Weitz, Schlagowski, André, Männiste, & George (2024) | 🔧 | https://doi.org/10.1145/3613904.3642563 | Co-design with public-sector end users on what explanations they need. Supports involving commuters, drivers, and LGU staff in designing FareFair's explanation screens. |
| 29 | Bello et al. (2025) | 🔧 | https://arxiv.org/abs/2506.05887 | Proposes an LLM layer that turns technical explanations into natural language. This mirrors FareFair's architecture exactly: deterministic fare computation first, LLM explanation second. **Fix the title before citing.** |
| 30 | Lukassen et al. (2026) | ✅ | https://arxiv.org/abs/2605.26770 | Reports a quality–usefulness gap: LLM explanations can score well on fluency without helping decisions. Warns against judging FareFair's explainer by readability alone; test decision accuracy. Preprint. |
| 31 | Palod, Biswas, & Kambhampati (2026) | 🔧 | https://arxiv.org/abs/2605.10930 | Asks which LLM explanation styles induce false trust in hallucinated answers. Directly informs guardrails: no free-form peso computation by the model, no persuasive confidence language. Preprint. |
| 32 | Schmude, Koesten, Möller, & Tschiatschek (2024) | 🔧 | https://arxiv.org/abs/2401.13324 | Interviews AI novices about what they need explained when a public institution's algorithm affects them. Informs FareFair's plain-language content: what was charged, what should be charged, why, and what the commuter can do. Preprint. |
| 33 | Schelhorn, Gnewuch, & Maedche (2026) | 🔧 | https://doi.org/10.1016/j.dss.2026.114698 | The closest published design-science precedent: a two-cycle DSR project building an explainable LLM open-data assistant, evaluated with 223 citizens. It supports both FareFair's method (DSR + user experiment) and its design principles (transparent reasoning, interface simplification). Replace the vague KIT record with this. |

### Strand 5 — Philippine local context

| # | Reference | Status | Search link | How it relates to FareFair |
|---|---|---|---|---|
| 34 | Ong et al. (2023) | ✅ | https://doi.org/10.1016/j.cities.2023.104339 | Survey of 654 tricycle passengers; cheapness and reliability are salient, responsiveness drives satisfaction. Supports framing fare transparency as part of service quality and as a commuter-facing benefit, not just a regulatory nicety. |
| 35 | Tolentino, Tiglao, Sanciangco, & Ng (2024) | ✅ | https://doi.org/10.11175/easts.15.2217 | IoT trip data plus household profiling in Puerto Princesa: trips are short and driver households are lower-income. Supports the feasibility of GPS-based trip evidence and the equity framing of FareFair (drivers are not simply villains). |
| 36 | Diaz & Cal (2005) | ✅ | https://doi.org/10.11175/easts.6.214 | Shows how franchise and fare rules affect paratransit viability. Supports treating the ordinance as the authoritative instrument and anticipating that enforcement has economic consequences for drivers. Older but directly relevant to Philippine paratransit regulation. |
| 37 | Mangco, Montiveros, Latonero, Kamid, & Regidor (2024) | 🔧 | https://ncts.upd.edu.ph/tssp/wp-content/uploads/2024/07/TSSP2023-Vol7-No1_05-Mangco-and-Others.pdf | Documents motorcycle-taxi fares, routes, safety, and legal ambiguity in Metro Manila. Useful for the broader claim that informal modes operate with unclear fare rules; **not** evidence about tricycle fare compliance. |
| 38 | Santiago, Villarete, & Fillone (2023) | 🔧 | https://ncts.upd.edu.ph/tssp/wp-content/uploads/2024/01/TSSP2023-06-Santiago.pdf | Argues habal-habal regulation is legally invisible and recommends, among other things, posting a suggested fare. Supports the argument that informal modes lack enforceable fare information — analogous to tricycle matrix-posting gaps. |
| 39 | Tolentino et al. (2024), EV trikes | 🔧 | https://ncts.upd.edu.ph/tssp/wp-content/uploads/2025/06/TSSP-Paper-Tolentino-et-al-Final-Copy.pdf | Manila tricycle operations study that **uses the fare matrix to estimate revenue** and documents LGU devolution and DILG circulars. The most direct local precedent for treating a fare matrix as a computable input. |
| 40 | LTO Memorandum Circular No. 94-199 (1994) | ✅ | https://elibrary.judiciary.gov.ph/thebookshelf/showdocs/11/47970 | The legal basis for LGU fare-setting and for posting the table at the terminal and in the vehicle. This is the primary source behind FareFair's premise that the municipal matrix is the authoritative instrument. It also sets a default minimum + per-km formula. |
| 41 | SafeTravelPH & FNF Philippines (2022) | ✅ | https://www.freiheit.org/sites/default/files/2023-05/keys-to-sustainable-safe-and-integrated-local-public-transportation-planning-a-handbook.pdf | Notes that national policy is largely silent on tricycles because regulation is devolved to LGUs. Supports the local-context framing and the choice of an LGU as a key beneficiary. |
| 42 | Davao CTTMO (2020) | ✅ | https://davaocity.gov.ph/transportation-planning-traffic-management/cttmo-issues-fare-matrix-for-tricycles/ | A concrete, real example of a fare matrix plus a complaint protocol (PUV ID, body/plate number, photos, location, amount). Directly informs FareFair's evidence-capture and reporting workflow. Cite the MTH Board Resolution No. 01-2020 as the primary instrument. |
| 43 | Alipala (2015) | ✅ | https://newsinfo.inquirer.net/678932/zambo-tricycles-tagged-vultures | The single best local fact for the problem statement: overcharging continued even though **all 7,144 tricycles displayed a fare matrix**. That proves posting alone is insufficient and is the strongest justification for a computation/verification layer. |
| 44 | Marquez (2020) | ✅ | https://newsinfo.inquirer.net/1286922/lgus-must-issue-fare-matrix-to-allow-tricycles-to-operate-dilg | DILG says LGUs must issue a fare matrix and that sanctions depend on LGU guidelines. Supports the governance framing: the national government mandates the instrument, but the LGU owns the content and enforcement. |
| 45 | Diega (2017) | 🔧 | https://businessmirror.com.ph/2017/10/15/overcharging-tricycle-drivers-to-face-stiffer-penalties | Shows a real ordinance (QC 2466-2016) with a real penalty (P5,000 / six months) and a real fare table. Supports the argument that rules exist and are enforceable *in principle*; the gap is detection and evidence. |
| 46 | Cabato (2023) | 🔧 | https://newsinfo.inquirer.net/1856068/manila-sets-new-tricycle-pedicab-fare-of-p16-for-first-kilometer-of-trip | A real, computable matrix (P16 first km + P5 per 500 m, e-trike flat P20) with graduated penalties and a complaint route. Excellent concrete precedent for what FareFair would encode and for the reporting channel it could feed. |
| 47 | WWF-Philippines (2025) | 🔧 | https://wwfph.awsassets.panda.org/downloads/pre-feasibility-study-for-ev-trikes-in-the-city-of-butuan.pdf | Provides Agusan del Norte / Butuan tricycle-modernization context, which is geographically close to Cabadbaran. **Correction:** Cabadbaran appears only in the provincial and energy profiles, not in tricycle-fare data. Do not cite it as fare evidence. |

### Strand 6 — Methods and evaluation

| # | Reference | Status | Search link | How it relates to FareFair |
|---|---|---|---|---|
| 48 | Hevner, March, Park, & Ram (2004) | ✅ | https://doi.org/10.2307/25148625 | The canonical design-science guidelines. Frames FareFair as an artifact to be built and evaluated against a real problem, which is exactly the study's logic. |
| 49 | Peffers, Tuunanen, Rothenberger, & Chatterjee (2007) | ✅ | https://doi.org/10.2753/MIS0742-1222240302 | Supplies the six-step DSR process (problem → objectives → design → demonstration → evaluation → communication). Use it to structure Chapter III and the Chapter IV demonstration. |
| 50 | Venkatesh, Morris, Davis, & Davis (2003) | ✅ | https://doi.org/10.2307/30036540 | UTAUT is the acceptance model for the commuter/driver/LGU survey. It answers "would they use it?", not "can they use it?" — keep that distinction explicit alongside SUS. |
| 51 | Brooke (1996) | ✅ | https://doi.org/10.1201/9781498710411-35 | The ten-item SUS instrument. Use it for the post-task usability score with commuters. |
| 52 | Bangor, Kortum, & Miller (2008) | ✅ | https://doi.org/10.1080/10447310802205776 | Provides the empirical benchmarks for interpreting SUS scores. Without it, a raw SUS number is hard to defend. |
| 53 | Clark et al. (2021) | ✅ | https://arxiv.org/abs/2101.00455 | Small samples make SUS means unstable; this gives bootstrap/Bayesian intervals. Important because FareFair's commuter sample may be small. Preprint. |
| 54 | Araújo, Grilo, & Silva (2023) | 🔧 | https://doi.org/10.3390/healthcare11131916 | A validated UTAUT adaptation for a mobile app. Supports adapting UTAUT items to FareFair's mobile context rather than using the original workplace-oriented wording. |
| 55 | Soehnchen, Weirauch, Schmook, Henningsen, & Meister (2023) | 🔧 | https://doi.org/10.1186/s12905-023-02839-6 | Pairs UTAUT with SUS in a resource-limited setting. A useful precedent for FareFair's combined acceptance + usability evaluation, though the domain is health education, not transport. |
| 56 | ISO 9241-11:2018 | ✅ | https://www.iso.org/standard/63500.html | Defines usability as effectiveness, efficiency, and satisfaction in a specified context of use. Use it to justify why FareFair evaluates comprehension and task success, not only satisfaction. |

---

## 4. How the RRL maps onto the study (relevance synthesis)

### Where the RRL is strong
1. **Strand 1 gives the problem a causal mechanism, not just an anecdote.** Balafoutas et al. show *why* overcharging works (information asymmetry), and Chen/Wan/Tian show it is *detectable* from traces. Together they justify both halves of FareFair: the lawful fare and the route evidence.
2. **Strand 5 supplies the local institutional chain.** LTO MC 94-199 → LGU ordinance → posted matrix → LGU complaint process (Davao, Manila, QC). This is exactly the chain FareFair encodes. Alipala (2015) is the pivotal fact: a posted matrix did not stop overcharging.
3. **Strand 6 is clean and sufficient.** Hevner/Peffers for DSR, Brooke/Bangor/Clark for SUS, Venkatesh for UTAUT. No changes needed beyond metadata.

### Where the RRL over-reaches (tighten the wording)
1. **Strand 2 is not evidence that fare transparency reduces overcharging.** Brakewood & Watkins, Dziekan & Kottenhoff, and Narul Akhla are about *arrival-time* information. They support the general information-uncertainty mechanism, not the fare effect. The RRL already admits this strand is "thinner"; keep that admission and avoid phrases like "studies show fare transparency works."
2. **Strand 3 shows standards and RaC are possible, not that anyone encoded a tricycle ordinance.** GTFS Fares v2, r5r, and the RaC literature each cover one piece. The gap claim ("no study encodes a municipal tricycle ordinance as a computable table") is still standing on the evidence reviewed — which is good for the study, but phrase it as "we found no study," not "no study exists."
3. **Strand 4 explains model predictions, not legal computations.** Miller, Bansal, Kim, and the 2025–2026 preprints are about LLM/XAI answers. FareFair's novelty is that the LLM explains a *deterministic* result from a legal instrument. That distinction is the contribution; do not let the review imply the XAI literature already covers it.
4. **Grey literature is doing a lot of work in Strand 5.** News items (43–46) and the WWF report (47) are fine for context, but the load-bearing claims about fares and penalties should cite the ordinance/resolution itself (40, 42) plus the official LGU page. Add the Cabadbaran City ordinance and the CTFRB matrix as primary sources — the RRL itself flags that they are missing.

### Fit with the empty template
The template's Chapter II asks for "Related Literature" (concepts) and "Related Studies" (7 studies with purpose, method, data, findings, relevance), then a synthesis and gap. The 56-entry RRL is above the 25–40 target mentioned in its own notes. For the template:
- **Related Literature:** Strands 1–4 (concepts: overcharging, transparency, fare-as-code, XAI).
- **Related Studies:** pick 7–8 empirical studies — Balafoutas (2013), Chen (2013) or Wan (2022), Ong (2023), Tolentino (2024), Schelhorn (2026), Kim (2025), and one Philippine policy study (Diaz & Cal, 2005).
- **Synthesis/Gap:** the four-part gap already written (fraud detection / fare standards / RaC / XAI / Philippine practice) is sound; add the explicit sentence that no reviewed source combines all four in a commuter-facing tool.
- **References:** use the cleaned list in §5. Drop Ferris (2013); if the template requires a minimum count, the remaining 55 is still ample.

---

## 5. Cleaned APA 7 reference list (paste-ready)

> Entries are ordered by strand to match the RRL; numbering here is sequential and differs from the original entry numbers in §3. Replace the old list wholesale. Ferris (2013) is omitted.

**Strand 1**
1. Balafoutas, L., Beck, A., Kerschbamer, R., & Sutter, M. (2013). What drives taxi drivers? A field experiment on fraud in a market for credence goods. *The Review of Economic Studies, 80*(3), 876–891. https://doi.org/10.1093/restud/rds049
2. Liu, S., Ni, L. M., & Krishnan, R. (2014). Fraud detection from taxis' driving behaviors. *IEEE Transactions on Vehicular Technology, 63*(1), 464–472. https://doi.org/10.1109/TVT.2013.2272792
3. Chen, C., Zhang, D., Castro, P. S., Li, N., Sun, L., Li, S., & Wang, Z. (2013). iBOAT: Isolation-based online anomalous trajectory detection. *IEEE Transactions on Intelligent Transportation Systems, 14*(2), 806–818. https://doi.org/10.1109/TITS.2013.2238531
4. Wan, J., Yang, P., Zhang, W., Cheng, Y., Cai, R., & Liu, Z. (2022). A taxi detour trajectory detection model based on iBAT and DTW algorithm. *Electronic Research Archive, 30*(12), 4507–4529. https://doi.org/10.3934/era.2022229
5. Tian, Q., Yang, Y., Wen, J., Ding, F., & He, J. (2019). *How to eliminate detour behaviors in e-hailing? Real-time detecting and time-dependent pricing* (arXiv:1910.06949). arXiv. https://arxiv.org/abs/1910.06949
6. Garg, S., Gayen, A. S., Jena, P., Jose, G. S., Ramamurthy, L., Jiyad, K. M., & Dhanuraj, D. (2010). *Study on the autorickshaw sector in Chennai*. Civitas Consultancies for City Connect Foundation Chennai. https://www.cppr.in/wp-content/uploads/2021/01/Auto-Study-Chennai.pdf
7. Saldanha, S. (2022, December 15). *'As if surge prices aren't enough...': Riders' gripe over erratic auto fares in Bengaluru*. Deccan Herald. https://www.deccanherald.com/india/karnataka/bengaluru/as-if-surge-prices-aren-t-enough-riders-gripe-over-erratic-auto-fares-in-bengaluru-1171883.html

**Strand 2**
8. Kaplan, S., de Abreu e Silva, J., & Di Ciommo, F. (2014). The relationship between young people's transit use and their perceptions of equity concepts in transit service provision. *Transport Policy, 36*, 79–87. https://doi.org/10.1016/j.tranpol.2014.08.004
9. Raux, C., & Souche, S. (2007). *How fair is urban transport pricing perceived to be? An empirical study* (halshs-00179514). HAL. https://shs.hal.science/halshs-00179514
10. Brakewood, C., & Watkins, K. (2019). A literature review of the passenger benefits of real-time transit information. *Transport Reviews, 39*(3), 327–356. https://doi.org/10.1080/01441647.2018.1472147
11. Dziekan, K., & Kottenhoff, K. (2007). Dynamic at-stop real-time information displays for public transport: Effects on customers. *Transportation Research Part A: Policy and Practice, 41*(6), 489–501. https://doi.org/10.1016/j.tra.2006.11.006
12. Narul Akhla, A. A., Thong, C. L., Shibghatullah, A. S., & Chit, S. M. (2022). Impact of real-time information for travellers: A systematic review. *Journal of Information & Knowledge Management, 22*(1). https://doi.org/10.1142/S0219649222500654
13. Rezapour, M., & Ferraro, F. R. (2021). Rail transport delay and its effects on the perceived importance of a real-time information. *Frontiers in Psychology, 12*, Article 619308. https://doi.org/10.3389/fpsyg.2021.619308
14. Haghani, M., & Nassir, N. (2025, February 14). *Here's why some people still evade public transport fares – even when they're 50 cents*. University of Melbourne, Ingenium. https://eng.unimelb.edu.au/ingenium/heres-why-some-people-still-evade-public-transport-fares-even-when-theyre-50-cents

**Strand 3**
15. GTFS. (n.d.). *Fares: Introduction*. https://gtfs.org/resources/gtfs-schedule-feature-guides/fares/intro
16. Google. (n.d.). *Fares*. Transit Partners Help. https://support.google.com/transitpartners/answer/6377425
17. r5r project. (n.d.). *Accounting for monetary costs* [Vignette]. CRAN. https://cran.r-project.org/web/packages/r5r/vignettes/fare_structure.html
18. Shulman, K. (2015, August 26). *Digital Matatus project makes the invisible visible*. MIT News. https://news.mit.edu/2015/digital-matatus-project-makes-invisible-visible-0826
19. Mohun, J., & Roberts, A. (2020). *Cracking the code: Rulemaking for humans and machines* (OECD Working Papers on Public Governance No. 42). OECD Publishing. https://doi.org/10.1787/3afe6ba5-en
20. Ma, M., & Wilson, B. (2021). *The legislative recipe: Syntax for machine-readable legislation* (arXiv:2108.08678). arXiv. https://arxiv.org/abs/2108.08678
21. Witt, A., Huggins, A., Governatori, G., & Buckley, J. (2021). Converting copyright legislation into machine-executable code: Interpretation, coding validation and legal alignment. In *Proceedings of the 18th International Conference on Artificial Intelligence and Law*. ACM. https://doi.org/10.1145/3462757.3466083
22. Witt, A., Huggins, A., Governatori, G., & Buckley, J. (2024). Encoding legislation: A methodology for enhancing technical validation, legal alignment and interdisciplinarity. *Artificial Intelligence and Law, 32*(2), 293–324. https://doi.org/10.1007/s10506-023-09350-1
23. Organisation for Economic Co-operation and Development. (2026). *Consultation on the digital provision of law: Towards a shared reference framework for Law as Code*. https://www.oecd.org/en/events/public-consultations/2026/07/consultation-on-the-digital-provision-of-law-towards-a-shared-reference-framework-for-law-as-code.html

**Strand 4**
24. Miller, T. (2019). Explanation in artificial intelligence: Insights from the social sciences. *Artificial Intelligence, 267*, 1–38. https://doi.org/10.1016/j.artint.2018.07.007
25. Bansal, G., Wu, T., Zhou, J., Fok, R., Nushi, B., Kamar, E., Ribeiro, M. T., & Weld, D. S. (2021). Does the whole exceed its parts? The effect of AI explanations on complementary team performance. In *Proceedings of the 2021 CHI Conference on Human Factors in Computing Systems*. ACM. https://doi.org/10.1145/3411764.3445717
26. Kim, S. S. Y., Vaughan, J. W., Liao, Q. V., Lombrozo, T., & Russakovsky, O. (2025). Fostering appropriate reliance on large language models: The role of explanations, sources, and inconsistencies. In *Proceedings of the 2025 CHI Conference on Human Factors in Computing Systems*. ACM. https://doi.org/10.1145/3706598.3714020
27. Weitz, K., Schlagowski, R., André, E., Männiste, M., & George, C. (2024). Explaining it your way: Findings from a co-creative design workshop on designing XAI applications with AI end-users from the public sector. In *Proceedings of the CHI Conference on Human Factors in Computing Systems*. ACM. https://doi.org/10.1145/3613904.3642563
28. Bello, M., Bello, R., García, M.-M., Nowé, A., Sevillano-García, I., & Herrera, F. (2025). *A three-level framework for LLM-enhanced explainable AI: From technical explanations to natural language* (arXiv:2506.05887). arXiv. https://arxiv.org/abs/2506.05887
29. Lukassen, F., Herrmann, J., Weisser, C., Silbersdorff, A., Saefken, B., & Kneib, T. (2026). *Quality without usefulness: LLM-generated XAI narratives as trust heuristics rather than decision aids* (arXiv:2605.26770). arXiv. https://arxiv.org/abs/2605.26770
30. Palod, V., Biswas, U., & Kambhampati, S. (2026). *Evaluating the false trust engendered by LLM explanations* (arXiv:2605.10930). arXiv. https://arxiv.org/abs/2605.10930
31. Schmude, T., Koesten, L., Möller, T., & Tschiatschek, S. (2024). *Information that matters: Exploring information needs of people affected by algorithmic decisions* (arXiv:2401.13324). arXiv. https://arxiv.org/abs/2401.13324
32. Schelhorn, T. C., Gnewuch, U., & Maedche, A. (2026). Effective use of open data portals for social good: Design principles for explainable LLM-based open data assistants. *Decision Support Systems, 207*, Article 114698. https://doi.org/10.1016/j.dss.2026.114698

**Strand 5**
33. Ong, A. K. S., Prasetyo, Y. T., Lagura, F. C., Ramos, R. N., Sigua, K. M., Villas, J. A., Nadlifatin, R., Young, M. N., & Diaz, J. F. T. (2023). Determining tricycle service quality and satisfaction in the Philippine urban areas: A SERVQUAL approach. *Cities, 137*, Article 104339. https://doi.org/10.1016/j.cities.2023.104339
34. Tolentino, N. J. Y., Tiglao, N. C. C., Sanciangco, E. S., & Ng, A. C. L. (2024). Operational analysis of tricycles-for-hire services in Puerto Princesa City, Philippines through exploratory data analysis with household profiling and tricycle Internet of Things (IoT) data. *Journal of the Eastern Asia Society for Transportation Studies, 15*, 2217–2236. https://doi.org/10.11175/easts.15.2217
35. Diaz, C. E. D., & Cal, P. C. (2005). Impacts of government regulation on the sustainability of paratransit services in the Philippines: Case of FX services between Manila City and Quezon City. *Journal of the Eastern Asia Society for Transportation Studies, 6*, 214–224. https://doi.org/10.11175/easts.6.214
36. Mangco, R. A. A., Montiveros, J. L. T., Latonero, G. S., Kamid, S. A., & Regidor, J. R. F. (2024). Study on the operational characteristics of motorcycle taxis in Metro Manila. *Philippine Transportation Journal, 7*(1), 78–97. https://ncts.upd.edu.ph/tssp/wp-content/uploads/2024/07/TSSP2023-Vol7-No1_05-Mangco-and-Others.pdf
37. Santiago, R. S., Villarete, N. P., & Fillone, A. M. (2023). Out from the cold: Unboxing "habal-habal" in the Philippines (and the motorcycle-taxis in the Global South). In *Proceedings of the 29th Annual Conference of the Transportation Science Society of the Philippines*. TSSP. https://ncts.upd.edu.ph/tssp/wp-content/uploads/2024/01/TSSP2023-06-Santiago.pdf
38. Tolentino, N. J. Y., Alcanzare, M., Sanciangco, E. S., Tiglao, N. C. C., Lue, M., Benjamin, M. P., & Babela, D. (2024). The viability of tricycle electrification through vehicle unit conversion in the City of Manila, Philippines. In *Proceedings of the 30th Annual Conference of the Transportation Science Society of the Philippines*. TSSP. https://ncts.upd.edu.ph/tssp/wp-content/uploads/2025/06/TSSP-Paper-Tolentino-et-al-Final-Copy.pdf
39. Land Transportation Office. (1994). *Memorandum Circular No. 94-199: Guidelines to implement the devolution of LTFRB's franchising authority over tricycles-for-hire to local government units*. Supreme Court E-Library. https://elibrary.judiciary.gov.ph/thebookshelf/showdocs/11/47970
40. SafeTravelPH Mobility Innovations Organization, & Friedrich Naumann Foundation for Freedom Philippines. (2022). *Keys to sustainable, safe, and integrated local public transportation planning: Handbook*. https://www.freiheit.org/sites/default/files/2023-05/keys-to-sustainable-safe-and-integrated-local-public-transportation-planning-a-handbook.pdf
41. City Transport and Traffic Management Office, Davao City. (2020). *MTH Board Resolution No. 01-2020: Authorized fare rates for motorized tricycles-for-hire*. https://davaocity.gov.ph/transportation-planning-traffic-management/cttmo-issues-fare-matrix-for-tricycles/
42. Alipala, J. S. (2015, March 15). Zambo tricycles tagged 'vultures'. *Philippine Daily Inquirer*. https://newsinfo.inquirer.net/678932/zambo-tricycles-tagged-vultures
43. Marquez, C. (2020, June 5). LGUs must issue fare matrix to allow tricycles to operate — DILG. *Philippine Daily Inquirer*. https://newsinfo.inquirer.net/1286922/lgus-must-issue-fare-matrix-to-allow-tricycles-to-operate-dilg
44. Diega, A. S. (2017, October 15). Overcharging tricycle drivers to face stiffer penalties. *BusinessMirror*. https://businessmirror.com.ph/2017/10/15/overcharging-tricycle-drivers-to-face-stiffer-penalties
45. Cabato, L. (2023, November 7). Manila sets new P16 tricycle, pedicab fare for first kilometer. *Philippine Daily Inquirer*. https://newsinfo.inquirer.net/1856068/manila-sets-new-tricycle-pedicab-fare-of-p16-for-first-kilometer-of-trip
46. WWF-Philippines. (2025). *Pre-feasibility study for EV trikes in the City of Butuan*. https://wwfph.awsassets.panda.org/downloads/pre-feasibility-study-for-ev-trikes-in-the-city-of-butuan.pdf

**Strand 6**
47. Hevner, A. R., March, S. T., Park, J., & Ram, S. (2004). Design science in information systems research. *MIS Quarterly, 28*(1), 75–105. https://doi.org/10.2307/25148625
48. Peffers, K., Tuunanen, T., Rothenberger, M. A., & Chatterjee, S. (2007). A design science research methodology for information systems research. *Journal of Management Information Systems, 24*(3), 45–77. https://doi.org/10.2753/MIS0742-1222240302
49. Venkatesh, V., Morris, M. G., Davis, G. B., & Davis, F. D. (2003). User acceptance of information technology: Toward a unified view. *MIS Quarterly, 27*(3), 425–478. https://doi.org/10.2307/30036540
50. Brooke, J. (1996). SUS: A "quick and dirty" usability scale. In P. W. Jordan, B. Thomas, B. A. Weerdmeester, & A. L. McClelland (Eds.), *Usability evaluation in industry* (pp. 189–194). Taylor & Francis. https://doi.org/10.1201/9781498710411-35
51. Bangor, A., Kortum, P. T., & Miller, J. T. (2008). An empirical evaluation of the System Usability Scale. *International Journal of Human–Computer Interaction, 24*(6), 574–594. https://doi.org/10.1080/10447310802205776
52. Clark, N., Dabkowski, M., Driscoll, P., Kennedy, D., Kloo, I., & Shi, H. (2021). *Empirical decision rules for improving the uncertainty reporting of small sample System Usability Scale scores* (arXiv:2101.00455). arXiv. https://arxiv.org/abs/2101.00455
53. Araújo, I., Grilo, A. M., & Silva, C. (2023). Portuguese validation of the Unified Theory of Acceptance and Use of Technology Scale (UTAUT) to a COVID-19 mobile application: A pilot study. *Healthcare, 11*(13), Article 1916. https://doi.org/10.3390/healthcare11131916
54. Soehnchen, C., Weirauch, V., Schmook, R., Henningsen, M., & Meister, S. (2023). An acceptance analysis of a sexual health education digital tool in resource-poor regions of Kenya: An UTAUT based survey study. *BMC Women's Health, 23*, Article 676. https://doi.org/10.1186/s12905-023-02839-6
55. International Organization for Standardization. (2018). *Ergonomics of human-system interaction — Part 11: Usability: Definitions and concepts* (ISO 9241-11:2018). https://www.iso.org/standard/63500.html

---

## 6. Recommended additions (especially for the Cabadbaran gap)

The RRL correctly says the Cabadbaran primary documents are missing. Add these before defending the study:

1. **Cabadbaran City tricycle fare ordinance / authorized fare matrix** — the actual instrument FareFair encodes. Cite the ordinance number, series, and section, plus the matrix row(s).
2. **Cabadbaran City Tricycle Franchising and Regulatory Board (CTFRB) resolution** — the board issuance that adopts or adjusts the matrix.
3. **DILG Memorandum Circular No. 2020-036** — the national-highway ban and tricycle route plan requirement (replace reliance on news for this point).
4. **DILG Memorandum Circular No. 195, s. 2023** — reinforcement of the tricycle ban (cited inside the Tolentino EV paper).
5. **PSA 2020 Census** for Cabadbaran population / Agusan del Norte context, if the introduction uses demographic framing.
6. **Data Privacy Act (RA 10173) and NPC guidance** — required because FareFair captures GPS traces and complaint evidence. Not in the RRL at all; this is a real methodological gap.
7. **Williams, S., White, A., Waiganjo, P., Orwa, D., & Klopp, J. M. (2015).** The digital matatu project: Using cell phones to create an open source data for Nairobi's semi-formal bus system. *Journal of Transport Geography, 49*, 39–51. https://doi.org/10.1016/j.jtrangeo.2015.10.005 — a peer-reviewed replacement for the WEF/MIT grey citation (#19) on the point that paratransit fare data are missing.

---

## 7. Verdict

- **Real and searchable:** yes, 55 of 56.
- **Safe to cite after the fixes in §2:** yes.
- **Relevance to FareFair:** strong in Strands 1, 5, and 6; supportive but indirect in Strands 2 and 3; correctly bounded in Strand 4. The RRL already states the gap well — the main risk is over-claiming that arrival-time information or generic XAI studies prove FareFair's effect. Keep the hedges the RRL already has, remove Ferris, fix the Bello title, and add the Cabadbaran primary documents.
