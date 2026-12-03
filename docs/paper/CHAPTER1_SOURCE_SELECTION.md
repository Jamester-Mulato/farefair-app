# Chapter I — Source Selection (2022+ RRL)

**Study:** *FareFair: An AI-Assisted Fare Transparency System for Commuter Awareness of Tricycle Overcharging*
**Source pool:** `FareFair_Review_of_Related_Literature_2022_onward.docx` (34 entries, 15 marked ★)
**Selection date:** 27 November 2026

---

## 1. How the set was chosen

The 2022+ RRL marks 15 sources as "very close," but several of those are news items, a capstone, or a thesis. For Chapter I, a source earns a place only if it does at least one of the following:

1. Establishes the **problem** (overcharging, fare bargaining, information asymmetry) in the Philippines or in a comparable paratransit setting.
2. Supplies the **evidence logic** (how a recorded route can support a fare judgment).
3. Explains **why transparency/fairness matters** to consumers.
4. Grounds the **legal encoding** of a fare matrix (rules-as-code, validation, provenance).
5. Governs the **AI explanation layer** (appropriate reliance, source citation, false trust).
6. Represents the **closest existing system** so the gap can be stated precisely.
7. Documents the **local operational and equity context**.

Fourteen core sources satisfy all seven. Four more are optional backups.

---

## 2. Core fourteen

### A. The problem: overcharging, bargaining, and awareness

| # | Source | Type | What it gives the study | Use in Chapter I |
|---|---|---|---|---|
| 1 | **Narag, Abeya, Pascua, & Tuppil (2025)**. Negotiating navigations: A comprehensive analysis of the bargaining practices in a component city's fare system. *IJSSMR, 8*(5), 46–68. https://doi.org/10.37602/IJSSMR.2025.8505 | PH, peer-reviewed, qualitative (full text read) | Fare bargaining in Tuguegarao continues outside the hours Ordinance 50-09-2022 allows; commuters cannot tell where distance increments apply; the study calls for a fare system and a feedback mechanism. | **I-B** (problem), **I-A** (trend), **I-D** (gap). The strongest Philippine evidence that the problem is informational, not only price-related. |
| 2 | **Caoleng (2024)**. Tricycle fare price in the Municipality of Concepcion: A commuters' perspective. *Revista de Gestão Social e Ambiental, 18*(9), e06590. https://doi.org/10.24857/rgsa.v18n9-077 | PH, peer-reviewed, qualitative | Fares are irregular and often higher than before; commuters are dissatisfied; paying the asked fare is a common coping response. | **I-B** (who is affected), **I-A** (local trend). Pairs with Narag to show the pattern is not one city. |
| 3 | **Alipala (2022, August 17)**. Complaints mount vs Zamboanga City trike drivers over high fare. *Philippine Daily Inquirer*. https://newsinfo.inquirer.net/1647930/complaints-mount-vs-zambo-trike-drivers-over-high-fare | PH, news (grey) | Riders charged ₱80–₱100 for one kilometre and ₱150–₱250 for a three-kilometre trip, against a city matrix of ₱20 for the first kilometre plus ₱5 per succeeding kilometre, with discounts. | **I-B** (concrete local cost of overcharging), **I-C** (matrix exists but is not followed). Cite as factual context, not as peer-reviewed proof. |
| 4 | **Ong et al. (2023)**. Determining tricycle service quality and satisfaction in the Philippine urban areas: A SERVQUAL approach. *Cities, 137*, 104339. https://doi.org/10.1016/j.cities.2023.104339 | PH, peer-reviewed, SEM survey (N = 654) | Cheapness and reliability are among passengers' main concerns; responsiveness and tangibles drive satisfaction. | **I-A** (why tricycle service quality is a live issue), **I-B** (who is affected), **III** (passenger benefit). |
| 5 | **Tolentino, Tiglao, Sanciangco, & Ng (2024)**. Operational analysis of tricycles-for-hire services in Puerto Princesa City. *JEASTS, 15*, 2217–2236. https://doi.org/10.11175/easts.15.2217 | PH, peer-reviewed, IoT + household survey | Most tricycle trips are short and most driver-headed households are lower-income. | **I-B** (equity framing: the driver is not simply a villain), **I-E** (scope: short, local trips), **III** (driver benefit). |

### B. The evidence logic: route and trajectory

| # | Source | Type | What it gives the study | Use in Chapter I |
|---|---|---|---|---|
| 6 | **Wan, Yang, Zhang, Cheng, Cai, & Liu (2022)**. A taxi detour trajectory detection model based on iBAT and DTW algorithm. *Electronic Research Archive, 30*(12), 4507–4529. https://doi.org/10.3934/era.2022229 | International, peer-reviewed | Compares a trip against normal routes; reports a **1.64% false-positive rate** on Nanjing taxi data. | **I-C** and **Table 1**. Shows route comparison is technically credible; it is operator-side and taxi-based, which sets up the gap. |
| 7 | **Han, Cheng, Ma, & Grubenmann (2022)**. DeepTEA: Effective and efficient online time-dependent trajectory outlier detection. *PVLDB, 15*(7), 1493–1505. https://doi.org/10.14778/3523210.3523225 | International, peer-reviewed | Online, time-dependent outlier detection for vehicle trajectories, explicitly motivated by taxi fraud; 17.52% more accurate than seven competitors. | **I-C** and **Table 1**. Establishes that detection can run online, not only after the fact. |

### C. Why transparency and fairness matter

| # | Source | Type | What it gives the study | Use in Chapter I |
|---|---|---|---|---|
| 8 | **Alderighi, Nava, Calabrese, Christille, & Salvemini (2022)**. Consumer perception of price fairness and dynamic pricing: Evidence from Booking.com. *Journal of Business Research, 145*, 769–783. https://doi.org/10.1016/j.jbusres.2022.03.017 | International, peer-reviewed | Examines how consumers judge the fairness of dynamically set prices in an online setting. | **I-A** (fairness as a consumer issue), **I-B** (why a visible rule matters). Use cautiously: the setting is online travel, not transport. |

### D. Grounding the fare matrix in law

| # | Source | Type | What it gives the study | Use in Chapter I |
|---|---|---|---|---|
| 9 | **Witt, Huggins, Governatori, & Buckley (2024)**. Encoding legislation: A methodology for enhancing technical validation, legal alignment and interdisciplinarity. *Artificial Intelligence and Law, 32*(2), 293–324. https://doi.org/10.1007/s10506-023-09350-1 | International, peer-reviewed | Proposes a method for validating encoded legislation against the legal text and keeping the two aligned. | **I-C**, **I-D**, **I-E**. Justifies row-level provenance and the transcription/validation step. |
| 10 | **OECD (2026)**. Consultation on the digital provision of law: Towards a shared reference framework for Law as Code. https://www.oecd.org/en/events/public-consultations/2026/07/consultation-on-the-digital-provision-of-law-towards-a-shared-reference-framework-for-law-as-code.html | International, grey/policy | Law as Code should keep interpretation, discretion, and individual decisions visible rather than absorbing them into code. | **I-E** (the system explains and compares; it does not adjudicate), **I-D** (gap). |

### E. Governing the AI explanation

| # | Source | Type | What it gives the study | Use in Chapter I |
|---|---|---|---|---|
| 11 | **Kim, Vaughan, Liao, Lombrozo, & Russakovsky (2025)**. Fostering appropriate reliance on large language models: The role of explanations, sources, and inconsistencies. *CHI '25*. https://doi.org/10.1145/3706598.3714020 | International, peer-reviewed | N = 308: explanations raise reliance on correct **and** incorrect answers; sources and visible inconsistencies reduce reliance on wrong ones. | **I-A** (AI-assisted trend), **I-C**, **I-E** (why sources and mismatch flags are mandatory). |
| 12 | **Bello, Bello, García, Nowé, Sevillano-García, & Herrera (2025)**. A three-level framework for LLM-enhanced explainable AI: From technical explanations to natural language (arXiv:2506.05887). https://arxiv.org/abs/2506.05887 | International, preprint | Proposes an LLM layer that turns technical explanations into natural language for non-experts. | **I-A** (AI-assisted trend), **I-E** (architecture: compute first, explain second). **Fix the title**; the 2022 RRL has the wrong one. |

### F. The closest existing systems

| # | Source | Type | What it gives the study | Use in Chapter I |
|---|---|---|---|---|
| 13 | **Pizarro, Gumabay, & Gumarang (2025)**. TC-TRISSEA: A proposed mobile app for tricycle commuters of Tuguegarao City. *IJITEE, 14*(6), 1–14. https://doi.org/10.35940/ijitee.D1076.14060525 | PH, peer-reviewed, mixed methods (90 commuters, 10 IT experts, TAM + ISO 25010) | Commuters were dissatisfied with fare payment, safety, and driver conduct. The app computes fares upfront, applies student and PWD discounts, tracks trips, and verifies drivers by QR. | **I-C** and **Table 1**. The closest Philippine system. It computes a fare but does not reconstruct it from a printed row or audit a payment — this is the precise gap. |
| 14 | **Palma, Perez, Padama, Catahan, & Balaria (2025)**. Economic suitability of electronic fare meters for tricycle drivers in Cabanatuan City. *IJAEMS, 11*(1), 160–166. https://doi.org/10.22161/ijaems.111.11 | PH, peer-reviewed, survey (N = 327) | Drivers use distance-based fares; most are aware of e-meters; benefits and concerns are mixed (upfront cost, possible fare reduction, fairness, trust). | **I-C** and **Table 1**. Represents the meter approach and the driver-adoption barrier; FareFair is matrix-based and needs no driver device. |

---

## 3. Optional four (use only if a section needs them)

| Source | Why keep it | Where it would go |
|---|---|---|
| **Cobol, Alestre, Maruhom, & Geloca (2025)**. Barya lang po sa umaga: Financial challenges and coping mechanisms of tricycle drivers. *SJEBM, 12*(9), 228–241. https://doi.org/10.36347/sjebm.2025.v12i09.001 | Explains the driver's financial pressure (unstable income, fuel, maintenance, debt) and why "overcharging" is not simply greed. | **I-B** or **III-B** (driver stakeholder). |
| **Daily Tribune (2026, January 21)**. GenSan transport app targets tricycle overcharging. https://tribune.net.ph/2026/01/21/gensan-transport-app-targets-tricycle-overcharging | A real, recent Philippine fare-calculator precedent built on an official matrix. | **I-C** (existing solutions). Grey; use as precedent only. |
| **Palod, Biswas, & Kambhampati (2026)**. Evaluating the false trust engendered by LLM explanations (arXiv:2605.10930). | Complements Kim et al. on how explanation styles can induce false trust. | **I-A** or **I-E**. Preprint. |
| **Araújo, Grilo, & Silva (2023)**. Portuguese validation of UTAUT for a COVID-19 mobile application. *Healthcare, 11*(13), 1916. https://doi.org/10.3390/healthcare11131916 | Supports the acceptance instrument used in Chapter III. | **Chapter III**, not Chapter I. |

---

## 4. Coverage check

| Chapter I section | Core sources |
|---|---|
| **A. Trend and Topic** | Narag (2025), Ong (2023), Alderighi (2022), Kim (2025), Bello (2025), Pizarro (2025) |
| **B. Problem** | Narag (2025), Caoleng (2024), Alipala (2022), Ong (2023), Tolentino (2024) |
| **C. Existing Solutions and Literature** | Wan (2022), Han (2022), Pizarro (2025), Palma (2025), Witt (2024), Kim (2025) |
| **D. Issue / Research Gap** | All core, especially Pizarro (2025), Wan/Han (2022), Witt (2024), OECD (2026), Kim (2025) |
| **E. Proposed Solution** | Pizarro (2025) as nearest system; Palma (2025) as contrast; Witt (2024) + OECD (2026) for legal traceability; Kim (2025) + Bello (2025) for explanation guardrails; Wan/Han for route evidence |
| **II. Objectives** | Derived from the gap; Pizarro (2025) informs the evaluation design |
| **III. Significance** | Ong (2023), Tolentino (2024), Narag (2025), Caoleng (2024), Alderighi (2022), Pizarro (2025) |

---

## 5. Sources deliberately not selected (and why)

| Source | Reason |
|---|---|
| **Ogunbameru & Adeniyi (2024)** | Could not be located in Crossref, OpenAlex, or the journal site. Do not cite until the exact article is found. |
| **Alferos et al. (2026), TriGo** | Booking and dispatch architecture; the abstract does not describe fare verification. Related system, but not close enough for Chapter I's core. |
| **Nesnia (2026), TRIGO** | A capstone, not peer-reviewed; a two-month pilot with 10 drivers. Useful as a related system in Chapter II, not as core evidence. |
| **Raquel (2026), Trike-O-Meter** | A postgraduate thesis; reports MAE ₱0.60 and 4.59 m deviation. Useful as a related system, but weaker than Pizarro. |
| **Inquirer (2023), Manila matrix** | Good local context; can be cited in I-B if a second matrix example is needed. |
| **Li et al. (2024), CausalTAD** | Preprint; the peer-reviewed Wan and Han already carry the trajectory argument. |
| **Narul Akhla et al. (2022)** | Real-time information review about arrival times, not fare correctness; indirect. |
| **Saldanha (2022)** | International auto-rickshaw parallel; useful in Chapter II, but the Philippine sources are stronger for Chapter I. |
| **Wang & Shalaby (2024); Jonnala et al. (2024)** | LLMs for transit schedules/policy, not fare explanation; optional context. |

---

## 6. Metadata fixes before these go into Chapter I

- **Bello et al. (2025):** the 2022 RRL title is wrong. Use *"A three-Level Framework for LLM-Enhanced eXplainable AI: From technical explanations to natural language."*
- **Alipala (2022):** the 2022 RRL lists it as "Inquirer.net" with no byline; the article is by **Julie S. Alipala**.
- **Witt et al. (2024):** authors are **Witt, Huggins, Governatori, & Buckley**.
- **OECD (2026):** use the full consultation title, not "OECD page."
- **Pizarro et al. (2025):** authors are **Pizarro, Gumabay, & Gumarang**; DOI confirmed.
- **Palma et al. (2025):** authors are **Palma, Perez, Padama, Catahan, & Balaria**.
- **Alderighi et al. (2022):** DOI is **10.1016/j.jbusres.2022.03.017**; pages 769–783.
- **Caoleng (2024):** DOI is **10.24857/rgsa.v18n9-077**; article e06590.
- **Narag et al. (2025):** DOI is **10.37602/IJSSMR.2025.8505**; 8(5), 46–68.
- **Han et al. (2022):** DOI is **10.14778/3523210.3523225**; 15(7), 1493–1505.

---

## 7. One caveat about the 2022 filter

The filter removes the study's foundational mechanism sources: **Balafoutas et al. (2013)** on information asymmetry and **Hevner et al. (2004) / Peffers et al. (2007) / Venkatesh et al. (2003) / Brooke (1996)** for design science and evaluation. The 2022 RRL itself says to decide whether to keep them as foundational exceptions.

Recommendation:
- **Chapter I:** keep the core fourteen. If the adviser allows one older source, add **Balafoutas et al. (2013)** — it is the cleanest statement of why fare ignorance is exploited. Without it, Narag and Caoleng still carry the local argument.
- **Chapter III:** the methods sources must return as foundational exceptions; otherwise DSR, SUS, and UTAUT have no citations.

---

## 8. Next step

If this set is approved, Chapter I will be written around these fourteen, with:

- **I-A** opening on the shift from posted matrices to computable, commuter-facing fare tools, and the turn to LLMs as explanation layers.
- **I-B** centering on Cabadbaran's closed 66-row table, the information gap, and the commuter/driver/LGU stakes.
- **I-C** organized as four reviewed lines (overcharging/route evidence, transparency/fairness, fare-as-code, AI explanation) plus the closest Philippine systems, with a four-column **Table 1**.
- **I-D** stating the four-part gap precisely.
- **I-E** presenting FareFair's three chains, five statuses, constrained explainer, and boundaries.
- **II** with one general objective and eight specific objectives.
- **III** with five stakeholders: passengers, drivers/operators, LGU/regulators, researchers/developers, community/public.

---

## 9. Searchable links for reading

| # | Source | Open-access / direct link | Publisher or DOI |
|---|---|---|---|
| 1 | Narag et al. (2025) | http://ijssmr.org/uploads2025/ijssmr08_124.pdf | https://doi.org/10.37602/IJSSMR.2025.8505 |
| 2 | Caoleng (2024) | https://rgsa.openaccesspublications.org/rgsa/article/download/6590/2620 | https://doi.org/10.24857/rgsa.v18n9-077 |
| 3 | Alipala (2022) | https://newsinfo.inquirer.net/1647930/complaints-mount-vs-zambo-trike-drivers-over-high-fare | (news; opens in browser) |
| 4 | Ong et al. (2023) | Free copy (may be slow): https://kepegawaian.its.ac.id/images/kepegawaian/pegawai/profildosen/JL_83364.pdf | https://doi.org/10.1016/j.cities.2023.104339 |
| 5 | Tolentino et al. (2024) | https://www.jstage.jst.go.jp/article/easts/15/0/15_2217/_pdf | https://doi.org/10.11175/easts.15.2217 |
| 6 | Wan et al. (2022) | https://www.aimspress.com/article/doi/10.3934/era.2022229 | https://doi.org/10.3934/era.2022229 |
| 7 | Han et al. (2022) | https://www.vldb.org/pvldb/vol15/p1493-han.pdf | https://doi.org/10.14778/3523210.3523225 |
| 8 | Alderighi et al. (2022) | Free preprint (browser): https://iris.unito.it/retrieve/handle/2318/1851446/968968/Manuscript_RESUBMISSION.pdf | https://doi.org/10.1016/j.jbusres.2022.03.017 |
| 9 | Witt et al. (2024) | https://link.springer.com/content/pdf/10.1007/s10506-023-09350-1.pdf | https://doi.org/10.1007/s10506-023-09350-1 |
| 10 | OECD (2026) | https://www.oecd.org/en/events/public-consultations/2026/07/consultation-on-the-digital-provision-of-law-towards-a-shared-reference-framework-for-law-as-code.html | (policy page; opens in browser) |
| 11 | Kim et al. (2025) | https://arxiv.org/pdf/2502.08554 | https://doi.org/10.1145/3706598.3714020 |
| 12 | Bello et al. (2025) | https://arxiv.org/pdf/2506.05887 | https://arxiv.org/abs/2506.05887 |
| 13 | Pizarro et al. (2025) | https://www.ijitee.org/wp-content/uploads/papers/v14i6/D107614040325.pdf | https://doi.org/10.35940/ijitee.D1076.14060525 |
| 14 | Palma et al. (2025) | https://ijaems.com/upload_images/issue_files/11IJAEMS-10220257-Economic.pdf | https://doi.org/10.22161/ijaems.111.11 |

---

## 10. Final ten — your six plus three additions

**Your six (from the overview):**

1. Pizarro et al. (2025), TC-TRISSEA
2. Narag et al. (2025), fare bargaining in Tuguegarao
3. Raquel (2026), Trike-O-Meter
4. Inquirer.net (2022), Zamboanga City trike fares
5. Caoleng (2024), tricycle fares in Concepcion
6. Kim et al. (2025), reliance on LLM explanations

**Add these three:**

7. **Witt, Huggins, Governatori, & Buckley (2024)** — legal encoding and validation.
8. **Wan et al. (2022)** — route/detour evidence.
9. **Tolentino, Tiglao, Sanciangco, & Ng (2024)** — local tricycle operations and equity.

**Optional tenth:** **OECD (2026)** for the Law-as-Code boundary, or **Ong et al. (2023)** for a large-N local passenger study.

| # | Source | Aspect covered |
|---|---|---|
| 1 | Pizarro (2025) | Closest existing system: fare-computing tricycle app |
| 2 | Narag (2025) | Problem: bargaining, computation burden, awareness |
| 3 | Raquel (2026) | Accuracy benchmark: ₱0.60 fare error, 4.59 m route deviation |
| 4 | Inquirer (2022) | Local evidence: overcharging against a published matrix |
| 5 | Caoleng (2024) | Commuter perspective: fare irregularities, paying the asked fare |
| 6 | Kim (2025) | AI explanation: sources and inconsistencies reduce over-trust |
| **7** | **Witt (2024)** | **Legal encoding: validating encoded rules against the instrument** |
| **8** | **Wan (2022)** | **Route evidence: detour detection at 1.64% false positives** |
| **9** | **Tolentino (2024)** | **Local operations and equity: short trips, lower-income drivers** |
| 10 | OECD (2026) *(optional)* | Legal boundary: interpretation and discretion stay visible |

**Why these three**

- **Witt (2024)** fills the gap Pizarro leaves: Pizarro computes a fare, but does not trace the amount to the ordinance. Witt supplies the method for validating encoded rules against the legal text, which is exactly FareFair's row-level provenance.
- **Wan (2022)** fills the route-evidence gap: FareFair compares the recorded trail with the shortest driving route. Wan gives a peer-reviewed benchmark (1.64% false positives) for that comparison.
- **Tolentino (2024)** fills the local-context gap: short tricycle trips and lower-income driver households. It keeps the study from treating drivers as villains and supports the equity framing in the significance section.

**Why not the others**

- **Han (2022)** overlaps with Wan on route evidence; Wan is enough for one citation with a concrete error rate.
- **Ong (2023)** is strong, but Narag and Caoleng already carry the commuter perspective. Use Ong as the tenth if you want a large-N local survey.
- **Palma (2025)** and **Cobol (2025)** are driver-side; better for Chapter II or III.
- **Daily Tribune (2026)** is news, not a study.
- **Nesnia (2026)** is a capstone; **Raquel (2026)** is already in your six, so do not add a second thesis.
- **Alderighi (2022)** is about hotel pricing; useful for fairness theory, but less direct than the three above.

**Citations for the three additions**

- Witt, A., Huggins, A., Governatori, G., & Buckley, J. (2024). Encoding legislation: A methodology for enhancing technical validation, legal alignment and interdisciplinarity. *Artificial Intelligence and Law, 32*(2), 293–324. https://doi.org/10.1007/s10506-023-09350-1
- Wan, J., Yang, P., Zhang, W., Cheng, Y., Cai, R., & Liu, Z. (2022). A taxi detour trajectory detection model based on iBAT and DTW algorithm. *Electronic Research Archive, 30*(12), 4507–4529. https://doi.org/10.3934/era.2022229
- Tolentino, N. J. Y., Tiglao, N. C. C., Sanciangco, E. S., & Ng, A. C. L. (2024). Operational analysis of tricycles-for-hire services in Puerto Princesa City, Philippines through exploratory data analysis with household profiling and tricycle Internet of Things (IoT) data. *Journal of the Eastern Asia Society for Transportation Studies, 15*, 2217–2236. https://doi.org/10.11175/easts.15.2217
