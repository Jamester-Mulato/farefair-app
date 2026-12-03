# CHAPTER I

## FareFair: An AI-Assisted Fare Transparency System for Commuter Awareness of Tricycle Overcharging

**Researchers**

[Researcher 1]

[Researcher 2]

[Researcher 3]

FareFair is a mobile fare transparency system for tricycle commuters. It reconstructs the amount that the operative local fare instrument requires for a recorded trip, rather than estimating the fare from distance or trip attributes. The system resolves the pickup and drop-off to the printed place identities used by the tariff, selects the printed row or published sum of rows that governs the pair, records the ride through the device's location services, verifies that the recorded trail is sufficient evidence of a ride, and compares the amount the passenger reports paying with the reconstructed amount. Pricing, place resolution, and the verdict run on the device from a bundled tariff pack, so the check works without a network connection. The comparison produces one of five statuses, a severity level, and a ranked set of rule-derived explanations. An optional language-model layer rewords those explanations but cannot introduce a number, change a status, or name a cause that the rule engine did not propose. The study evaluates the correctness of fare reconstruction, the behavior of the evidence gate, the reproducibility of the verdict, the fidelity of the explanation layer, and the usability of the result for passengers in Cabadbaran City, Agusan del Norte.

## I. INTRODUCTION

### A. Trend and Topic

Tricycle fares in the Philippines are set locally, posted as fare matrices, and enforced by local government units. In practice, the matrix is often the only public statement of what a ride should cost, yet it is rarely available at the moment a passenger pays. A recent line of work has begun to close that gap by turning the matrix into a commuter-facing interface. Pizarro et al. (2025) proposed TC-TRISSEA, a mobile application for tricycle commuters in Tuguegarao City that computes fares upfront, applies student and person-with-disability discounts, tracks trips, and verifies drivers by QR code. In General Santos City, a local programmer released a web-based fare calculator and bus-route system that reflects the city's official fare matrix and is intended to protect commuters from overcharging (Daily Tribune, 2026). These projects show that a published matrix can be translated into a usable tool, and that commuters are the intended users.

A second trend supplies the explanatory layer. Large language models can turn structured evidence into readable prose, and recent work has begun to examine how such explanations affect what users believe. Kim et al. (2025) found that explanations increased reliance on both correct and incorrect AI answers, while showing sources and making inconsistencies visible reduced reliance on incorrect answers. For a system that displays peso amounts, this finding is not cosmetic. A fluent explanation can make an unauthorized amount persuasive, and a persuasive explanation of a wrong fare is worse than no explanation at all. The design question is therefore not only whether a model can write clearly, but whether the explanation is tied to a source the commuter can check.

A third trend concerns the evidence that a trip occurred. Han et al. (2022) showed that vehicle trajectories can be screened online for time-dependent anomalies, with taxi fraud as a motivating application. Their work suggests that a recorded route can carry information beyond distance: it can show that a trip departed from the pattern expected between two points. The same work, however, is built for fleet or platform data and for an operator who already holds the traces. A commuter on a tricycle has only a phone, a pickup point, and a destination.

These trends meet in the Philippine tricycle setting, but they do not yet meet in a single system. Fare tools compute an amount but do not show which printed row authorized it, do not verify the trip, and do not compare the computed amount with what the passenger actually paid. Studies of fare bargaining document the problem but propose policy or feedback mechanisms rather than a commuter tool. Trajectory work detects unusual movement but is not built to reconstruct a lawful fare. Explanation research shows how to reduce over-reliance but examines model answers, not a deterministic computation from a legal instrument.

The present study sits at that intersection. It treats the fare as a row in a published table, the trip as evidence that must pass a gate, and the explanation as a constrained reading of a result that has already been computed. The topic is fare transparency as a commuter-awareness problem: the commuter should be able to see what the instrument requires, what was paid, and why the two differ, without the system inventing an amount the instrument does not print. The study is set in Cabadbaran City, Agusan del Norte, where the tricycle schedule is a closed per-route table rather than a distance formula, which makes the difference between reconstruction and estimation especially visible.

### B. Problem

Passengers in informal public transport rarely receive a receipt, a visible tariff at the point of payment, or a practical way to check a fare. The amount is often settled through verbal negotiation, incomplete knowledge of local rules, or a rough estimate that does not reflect the route actually taken. The passenger's disadvantage is not only that the fare may be wrong; it is that the passenger cannot tell whether it is wrong. Narag et al. (2025) found that fare bargaining in Tuguegarao City continued outside the hours allowed by the city's ordinance and that commuters could not tell where the distance increments applied. Caoleng (2024) found fare irregularities in Concepcion and reported that paying the asked fare was a common response. Alipala (2022) reported Zamboanga City riders paying ₱80 to ₱100 for a one-kilometre trip and ₱150 to ₱250 for a three-kilometre trip, against a city matrix of ₱20 for the first kilometre and ₱5 for each succeeding kilometre. In each case, a published instrument existed; the commuter could not use it at the moment of payment.

The local setting makes the problem sharper than a generic fare-estimation problem would suggest. Philippine tricycle fares are set locally: the Local Government Code devolved the franchising authority over tricycles-for-hire to cities and municipalities, and the implementing guidelines require the sanggunian to fix fares after a public hearing and to post the table at the terminal and in a conspicuous part of the vehicle (Land Transportation Office, 1994). The discounts for students, senior citizens, and persons with disabilities derive from separate statutes (Republic Act No. 9442, 2007; Republic Act No. 9994, 2010; Republic Act No. 10754, 2016; Republic Act No. 11314, 2019). The matrix is therefore not a suggestion; it is the local instrument that authorizes the amount.

Cabadbaran City's operative tricycle schedule is a closed table. The 17 July 2026 posting under Special City Ordinance No. 2020-012 prints 66 per-passenger rows from ₱9.00 to ₱70.00, prices rides from Poblacion or the Land Transport Terminal to each barangay, and sets no per-kilometre rate; the ordinance's succeeding-kilometre rate is zero (Cabadbaran City, 2020; Cabadbaran City Security and Traffic Management Task Force [CSTMTF], 2026). A later ordinance, City Ordinance No. 2026-011, created a tricycle fare regulatory board and fixed a ₱13.00 and ₱11.00 matrix, but the Sangguniang Panlalawigan of Agusan del Norte declared the ordinance invalid as ultra vires in Resolution No. 432-2026 on 6 October 2026; the board's 24 September 2026 matrix was never posted (Sangguniang Panlalawigan of Agusan del Norte, 2026). The lawful amount for a tricycle ride is therefore not a function of distance. It is a row in a table, selected by place.

That distinction changes what a fare system must do. To know the expected amount, the system must know which printed place the pickup and drop-off are, whether the pair has a direct row, whether the rider needs two or three published rides, whether the statutory discount applies, and how many passengers are on board. A distance-based estimate cannot answer those questions. It can produce a plausible number for a pair the ordinance never priced, and it can miss an overcharge on a pair the ordinance priced exactly. In a closed table, an estimate that looks reasonable may be the least defensible number in the system.

A second difficulty is evidentiary. A fare can be quoted for any pair of labels, including a receipt produced by pressing start and stop without moving. Comparing a payment with such a receipt would manufacture an overcharge from nothing. The system must therefore establish that a ride occurred before it judges the payment. Han et al. (2022) show that trajectory anomalies can be detected at scale, but their method assumes a fleet or platform that already holds the traces. A commuter-facing system has to make the same kind of judgment from a single phone record and has to refuse a verdict when the record is too thin.

A third difficulty is explanatory. A passenger needs to know not only that an amount differs but how it differs: whether the amount paid equals another sitio's printed fare, whether the terminal link was added, whether the discount was missed, or whether the amount matches no row at all. An explanation that speculates about intent is not supported by the data and can harm the driver. The explanation must be a statement about the table, not about the person. Kim et al. (2025) show why this constraint matters: explanations can increase reliance on wrong answers, and only sources and visible inconsistencies reliably reduce that over-trust.

The people affected are not only the passengers who are overcharged. Daily commuters, students, senior citizens, persons with disabilities, and visitors are the most exposed because they are least able to compute the correct amount or to challenge a driver. Drivers are also affected: a fare that looks high may reflect a composed trip, a special hire, or a missed discount rather than misconduct, and an accusation without a basis damages the driver as well. The local government is affected because a posted matrix that cannot be used at the point of payment undermines the instrument it publishes. The problem matters because a fare matrix is supposed to settle the price. When the commuter cannot tell whether the matrix was followed, the instrument loses its practical authority.

The central research question is:

> How can a commuter-facing, AI-assisted mobile system reconstruct the fare that the operative local fare instrument requires for a recorded tricycle trip, determine whether the amount paid departs from it, and explain the difference in plain language without generating an amount that the instrument does not authorize?

Supporting questions:

1. How can the operative fare instrument and its printed rows be represented so that every displayed amount is traceable to a specific row or published rule, including statutory discounts and instruments that have been invalidated?
2. How can a recorded trip be verified as sufficient evidence and compared with the reconstructed amount to produce a defensible status of compliant, overcharged, undercharged, not covered, or contract?
3. How can an AI explanation layer be constrained to explain the computed result using only the evidence and the printed rows, and how well do commuters understand and trust the result?

### C. Existing Solutions and Literature

Four lines of work bear on the problem: commuter fare tools, commuter-side studies of fare bargaining, trajectory anomaly detection, and AI explanation. Table 1 summarizes what each line produces and what it leaves unresolved for this study.

The first line builds a commuter-facing fare tool. Pizarro et al. (2025) developed TC-TRISSEA for Tuguegarao City and evaluated it with 90 commuters and 10 information technology experts using the Technology Acceptance Model and ISO 25010. The application computes fares upfront, applies student and person-with-disability discounts, tracks trips, and verifies drivers by QR code. The study reported commuter dissatisfaction with fare payment, safety, and driver conduct, and assessed the app's effect on safety, satisfaction, and usability. In General Santos City, a web-based fare calculator and bus-route system was built on the city's official fare matrix to help commuters verify what they should pay (Daily Tribune, 2026). These projects establish that the matrix can be turned into a usable interface and that commuters are the intended users. They do not, however, show which printed row produced a given amount, how the system handles an instrument that has been voided, or how it compares the computed amount with the amount actually paid. The General Santos tool is also a web application with limited features, and its coverage is a route and fare lookup rather than a verified trip record.

The second line studies the commuter's experience of the fare. Narag et al. (2025) used a qualitative design to examine fare bargaining in Tuguegarao City and identified four themes: a flexible fare system, the initiation of bargaining, the attitudes of drivers and commuters, and the perceived fairness of the fare system. They found that bargaining occurred beyond the hours allowed by City Ordinance No. 50-09-2022, which limits bargaining to 9:00 p.m. to 5:00 a.m. and sets incremental charges for excess distance. Commuters found the computation burdensome and could not tell where the increments applied. The authors proposed a dynamic fare system and a feedback mechanism for overcharging. Caoleng (2024) used a phenomenological design in Concepcion and reported that fare pricing exhibited irregularities, that fares were often more expensive than in previous years, and that passengers were dissatisfied with inconsistencies and worried about affordability. Paying the asked fare was the most common response, and the study called for a standardized fare structure. Alipala (2022) supplied a concrete local case: Zamboanga City riders reported fares far above the city's published matrix, and the city responded by issuing a matrix and ordering it displayed in every tricycle. These studies establish that the problem is real and that it is partly informational. They do not produce a tool that reconstructs the lawful amount for a specific trip or compares it with the payment.

The third line detects unusual movement. Han et al. (2022) proposed DeepTEA, an online time-dependent trajectory outlier detection method motivated in part by taxi fraud. The method uses deep learning to model time-dependent outliers across large volumes of trajectories, and the authors report that it is 17.52% more accurate than seven competitors on average while handling millions of trajectories. The work establishes that a recorded route can be screened for anomalies in something close to real time. It is built for taxis and platforms, however, and its output is an outlier flag, not a fare. It does not reconstruct the amount a printed instrument requires, and it does not give a commuter a verdict about a payment.

The fourth line governs the explanation. Kim et al. (2025) conducted a think-aloud study and a pre-registered controlled experiment with 308 participants to isolate the effects of explanations, sources, and inconsistencies on reliance on large language model answers. They found that the presence of explanations increased reliance on both correct and incorrect responses, but that reliance on incorrect responses was lower when sources were provided or when explanations exhibited visible inconsistencies. The finding supports a design in which the model's narrative is tied to a checkable source and in which a mismatch between the narrative and the computed result is shown rather than hidden. The study, however, explains model answers. It does not address a deterministic computation from a legal instrument, and it does not specify how a model should be prevented from introducing a number that was never computed.

**Table 1**

*Comparison of Reviewed Approaches*

| Study | Focus | Data / Method | Output |
|---|---|---|---|
| Pizarro et al. (2025) | Commuter tricycle app in Tuguegarao City | 90 commuters and 10 IT experts; Technology Acceptance Model and ISO 25010 | Fare computed upfront; student and PWD discounts; trip tracking; QR driver verification |
| Narag et al. (2025) | Fare bargaining in a component city | Qualitative interviews; thematic analysis | Evidence that bargaining occurs outside ordinance hours; commuters cannot compute increments; proposed dynamic fare and feedback mechanism |
| Daily Tribune (2026) | Web fare calculator in General Santos City | News report on a locally developed web tool built on the official matrix | Route and fare lookup; bus-route map; transparency tool with limited features |
| Alipala (2022) | Tricycle overcharging in Zamboanga City | News report; city fare matrix | Reported fares of ₱80–₱100 per kilometre against a ₱20 + ₱5 per kilometre matrix; complaints; matrix ordered posted |
| Caoleng (2024) | Commuter experience of tricycle fares in Concepcion | Phenomenological qualitative study | Fare irregularities; passengers pay the asked fare; call for a standardized fare structure |
| Han et al. (2022) | Online trajectory anomaly detection | Deep learning on large-scale taxi trajectories; time-dependent outlier detection | Outlier flag; 17.52% more accurate than seven competitors |
| Kim et al. (2025) | Reliance on LLM explanations | Think-aloud study and controlled experiment, N = 308 | Explanations raise reliance on correct and incorrect answers; sources and visible inconsistencies reduce over-trust |

*Note.* The table compares what each line of work produces. None of the reviewed studies reconstructs a fare from a printed local instrument, verifies that the recorded trip is sufficient evidence, compares the reconstructed amount with the amount paid, and constrains an AI explanation to the computed result.

Two observations follow. First, the lines of work are largely separate: the fare tools compute, the commuter studies describe, the trajectory work audits movement, and the explanation work governs model answers. None closes the loop from the instrument to the payment to the explanation. Second, the settings are mostly taxis, ride-hailing platforms, or large cities, where the fare is metered or platform-computed and the operator already holds the trace. A passenger on a tricycle in a Philippine municipality has neither a meter nor fleet data, and the fare is a closed table rather than a formula.

### D. Issue / Research Gap

Estimating an expected fare is not the same as making a fare transparent. Transparency requires the amount actually paid, a rule for what counts as a difference, a result the passenger can interpret, and a visible basis for that result. The reviewed fare tools supply an amount but not the basis: Pizarro et al. (2025) and the General Santos calculator compute from a matrix, but they do not show which printed row authorized the amount, how a voided instrument is handled, or what happens when no row exists for the pair. A commuter can see a number without being able to check it against the instrument.

The reviewed tools also do not audit the payment. They tell the commuter what the fare should be; they do not record the trip, verify that it occurred, compare the reconstructed amount with what was paid, and classify the difference. Without that comparison, a fare tool is a reference, not a transparency system. It cannot tell the commuter whether the amount charged was consistent with the table, and it cannot distinguish an overcharge from a composed trip, a special hire, or a missed discount.

The trajectory work supplies evidence that something unusual happened, but an unusual route is not a wrong fare. Han et al. (2022) detect outliers from fleet trajectories; their output is an anomaly flag, not a fare-level finding, and their setting assumes data that an individual passenger does not control. A detour may be forced by a one-way street, traffic, or a road closure; a short trail may be an incomplete recording rather than a shortcut. Route evidence has to be tied to the fare computation and to an evidence gate before it can support a verdict.

The explanation work introduces a fourth gap. A language model can make a verdict readable, but it can also write a plausible amount that was never computed. Kim et al. (2025) show that explanations can increase reliance on wrong answers and that sources and visible inconsistencies reduce that risk. A fare system therefore needs a rule that the model cannot cross: the amount and the status are computed before the model is called, and any narrative that contradicts them is discarded. None of the reviewed explanation studies addresses a deterministic result from a legal instrument.

Finally, the reviewed work does not address the local institutional setting. Philippine tricycle fares are set by city or municipal ordinances, posted by local task forces, and subject to statutory discounts for students, senior citizens, and persons with disabilities. The instruments can be suspended, voided, or never posted. A defensible system must represent that legal status, not only the numbers. No reviewed study examines Cabadbaran City's ordinance or the matrix issued by its local task force.

The research gap is therefore the absence of a commuter-facing method that (a) reconstructs the expected amount from the operative printed instrument rather than from a learned estimate, (b) verifies that the recorded trip is sufficient evidence before judging a payment, (c) produces a fare-level status with a stated tolerance and a ranked, table-based explanation, (d) constrains an AI explanation to the computed result, and (e) remains usable offline in a setting with closed fare tables and limited connectivity.

### E. Proposed Solution

This study proposes FareFair, an AI-assisted mobile fare transparency system that reconstructs the expected amount from the published instrument that governs the trip, records the ride through the device's location services, compares the reconstructed amount with what the passenger reports paying, and explains the difference. The system is organized around three chains that meet at the result.

The first chain runs from law to matrix to expected amount. The operative instrument is transcribed into rows, each row is tied to printed place identities, and the expected amount is rebuilt from the row numbers stored on the receipt. The system does not interpolate. A pair the table does not print produces no amount, not a derived one. A composed two- or three-ride total is labeled as such and is not presented as a single enacted fare. Instruments that cannot be quoted, such as the suspended 2009 ordinance and the voided 2026 ordinance, remain in the dataset with their legal status and date so that a reader can see why they are excluded.

The second chain runs from place to trip to trail to evidence. The location fix is resolved to a printed place or barangay, the ride is recorded, and the trail is tested before it is allowed to support a judgment. The evidence gate is deliberate: a start-and-stop receipt without movement is not a ride, and a trail that is too short or too irregular is not allowed to produce an overcharge. This is the commuter-side counterpart of the trajectory screening in Han et al. (2022), scaled down to a single phone record and made conservative about what it will conclude.

The third chain runs from payment to comparison to explanation. The reported payment is compared with the rebuilt amount, a status and severity are computed, and the difference is matched against the table to produce ranked explanations. The comparison produces one of five statuses: compliant, overcharged, undercharged, not covered, or contract. A contract or pakyaw trip is never counted as an overcharge. The tolerance is the fare policy's customary leeway when one is set; otherwise it is ₱1.00, the coin-rounding allowance.

The AI layer is constrained by design. The model receives an evidence packet and can call seven read-only tools. Its answer is accepted only if every number it writes already exists in the evidence packet or is a printed row number, its verdict matches the computed status, and its named cause is one the rule engine proposed. Otherwise, the deterministic reading is shown. This is the design response to Kim et al. (2025): sources and visible inconsistencies, not fluency, are what reduce over-reliance. The model explains; it does not price, decide, or accuse.

The system is offline-first. Pricing, place resolution, and the verdict run from a bundled fare pack, so the check works without a network connection. The optional route comparison and language-model prose are diagnostics; a provider outage does not affect the local verdict. The current build is an Android application written in Flutter with a Mapbox basemap and a bundled pack covering Agusan del Norte: 12 cities and municipalities, 66 printed tricycle rows, 249 barangay places, and 55 printed-place identities for the Cabadbaran table. It records a trip, resolves both ends to printed places, selects the governing row or published sum, stores the row numbers on the receipt, accepts an optional paid amount, and reports the five statuses.

What the study adds is evaluation rather than invention. The study will test whether the transcribed rows match the instrument, whether the fare selector returns the correct row or composition across the full table and its edge cases, whether recorded distances are close enough to reference distances, whether the evidence gate admits real rides and rejects start-and-stop receipts, whether the verdict agrees with an independent manual application of the same rules, whether the narrative guard rejects invented figures, and whether passengers understand the five statuses. Field deployment at scale, adoption by other local government units, and a server-side mirror of the evidence gate remain outside the present evaluation.

The scope is limited to Agusan del Norte, Region XIII, with Cabadbaran City as the active focus. The tricycle analysis covers the 66 rows of the 17 July 2026 posting under Special City Ordinance No. 2020-012. Habal-habal, extended habal-habal or skylab, motorela, trisikad, and bao-bao are excluded because no operative instrument in the study area prices them. The study does not verify the amount the passenger reports paying; that amount is self-reported, and a false report produces a false verdict. Place precision has a floor: some printed labels have verified coordinates, most resolve at barangay level, and the Poblacion barangays collapse into one printed origin. The instrument is time-bound: the ordinance contains a sunset clause, and the analysis cites the 17 July 2026 posting as the operative schedule. Results are presented as indicators, not as proof of misconduct or as a legal fare determination. The five statuses describe the relationship between a reported payment and a published row. They do not establish intent, and they do not replace the ordinance or the due-process remedies of the parties involved.

## II. OBJECTIVES

### A. General Objective

To develop and evaluate an AI-assisted mobile fare transparency system that reconstructs the fare required by the operative published instrument for a recorded tricycle trip, verifies that the trip is supported by evidence, compares the reconstructed amount with the amount the passenger reports paying, and explains the difference without generating an amount that the instrument does not authorize.

### B. Specific Objectives

1. To determine the fare instruments and rules that govern tricycle fares in the study area, including the closed Cabadbaran table, the legal status of competing instruments, and the statutory discounts for students, senior citizens, and persons with disabilities.
2. To design a data representation that ties every printed fare row to a place identity, an instrument, an effective date, and a provenance note, so that a displayed amount can be traced back to the instrument that authorizes it.
3. To implement place resolution that maps a location fix to a printed place or barangay, and that asks the rider to declare a printed place when one barangay contains several fares.
4. To implement fare selection that returns a printed row, a published two- or three-ride sum, no amount, or a contract, and that records the basis row numbers on the receipt.
5. To record the trip with the device's location services, compute distance and duration, and apply an evidence gate before any fare judgment is shown.
6. To implement a deterministic comparison between the reconstructed amount and the reported payment, with a stated tolerance, five statuses, a severity level, and ranked rule-derived explanations.
7. To implement an AI explanation layer that rewords the computed result using only the evidence packet and the printed rows, and to test whether it can be prevented from introducing a number, changing a status, or naming a cause the rule engine did not propose.
8. To evaluate the system's correctness, reproducibility, explainability, and usability through transcription checks, fare-selection tests, distance and evidence-gate tests, verdict-agreement tests, adversarial tests of the narrative guard, and a usability assessment with passengers in the local setting.

## III. SIGNIFICANCE OF THE STUDY

The study may be valuable to the following groups. The benefits below are anticipated and are subject to the evaluation described in Chapter III.

### A. Passengers

The study may give passengers a way to compare what they paid with the amount the published instrument requires for the same origin and destination, including the statutory discount and the number of passengers. It may be most useful to riders who are unfamiliar with local fares or with the area, and to students, senior citizens, and persons with disabilities whose discount is often missed. Because the result is an indicator rather than a legal finding, it is intended to support a conversation, not to replace one. The commuter studies reviewed above show that the information gap is real: passengers often cannot compute the increment and simply pay the asked fare (Caoleng, 2024; Narag et al., 2025).

### B. Drivers and Transport Operators

A transparent fare reference may reduce misunderstandings about legitimate differences. The system reports what the table prints and which row the amount came from; it does not infer intent. A driver whose fare matches a printed row can use the same receipt to show why the amount was correct, and a difference that comes from a missed discount or a composed trip can be resolved without an accusation. This matters in a setting where a high fare can reflect a special hire or a longer published route rather than overcharging, and where an unsupported accusation harms the driver's livelihood.

### C. Local Transportation Regulators and Local Government Units

Aggregated, privacy-conscious results may offer supplementary information about recurring discrepancies across routes. The row-level audit trail may also help an office check whether a posted schedule, an ordinance, and an application agree. The Cabadbaran case shows why this matters: the operative table, a later ordinance, and a never-posted board matrix coexisted, and the legal status of each determined which amounts could be quoted (Cabadbaran City, 2020; Sangguniang Panlalawigan of Agusan del Norte, 2026). Any use of the results is subject to data validation, privacy rules, and the legal status of the instrument; the study does not propose automated enforcement.

### D. Researchers and Developers

The study may provide a basis for further work on instrument-grounded fare verification, offline mobile decision support, and evidence-bound language-model explanations. It contributes a concrete method for separating the computed result from the generated prose, and a test design for closed-table settings where a regression model is not a lawful pricing source. It also extends the commuter-tool line represented by Pizarro et al. (2025) and the General Santos calculator (Daily Tribune, 2026) by adding row-level provenance, an evidence gate, and a payment comparison.

### E. Community and Public

The study may contribute to fare transparency and to a more informed public conversation about local transport costs. It may also demonstrate a design pattern for civic software: publish the basis of a number, keep the computation local, and let a language model explain without letting it decide. Because model outputs and self-reported payments carry uncertainty, the results should be treated as information for review, not as a substitute for official fare rules or due process.

---

## Sources Used in This Chapter

**Reviewed studies**

- Alipala, J. S. (2022, August 17). Complaints mount vs Zamboanga City trike drivers over high fare. *Philippine Daily Inquirer*. https://newsinfo.inquirer.net/1647930/complaints-mount-vs-zambo-trike-drivers-over-high-fare
- Caoleng, E. T. (2024). Tricycle fare price in the Municipality of Concepcion: A commuters' perspective. *Revista de Gestão Social e Ambiental, 18*(9), Article e06590. https://doi.org/10.24857/rgsa.v18n9-077
- Daily Tribune. (2026, January 21). GenSan transport app targets tricycle overcharging. https://tribune.net.ph/2026/01/21/gensan-transport-app-targets-tricycle-overcharging
- Han, X., Cheng, R., Ma, C., & Grubenmann, T. (2022). DeepTEA: Effective and efficient online time-dependent trajectory outlier detection. *Proceedings of the VLDB Endowment, 15*(7), 1493–1505. https://doi.org/10.14778/3523210.3523225
- Kim, S. S. Y., Vaughan, J. W., Liao, Q. V., Lombrozo, T., & Russakovsky, O. (2025). Fostering appropriate reliance on large language models: The role of explanations, sources, and inconsistencies. In *Proceedings of the 2025 CHI Conference on Human Factors in Computing Systems* (Article 420). ACM. https://doi.org/10.1145/3706598.3714020
- Narag, D. A. B., Abeya, R. F., Pascua, J. R., & Tuppil, M. J. A. (2025). Negotiating navigations: A comprehensive analysis of the bargaining practices in a component city's fare system. *International Journal of Social Sciences and Management Review, 8*(5), 46–68. https://doi.org/10.37602/IJSSMR.2025.8505
- Pizarro, J. B., Gumabay, M. V. N., & Gumarang, S. G. (2025). TC-TRISSEA (Tuguegarao City Tricycle Riders Information, Security and Satisfaction Enhancement App): A proposed mobile app for tricycle commuters of Tuguegarao City. *International Journal of Innovative Technology and Exploring Engineering, 14*(6), 1–14. https://doi.org/10.35940/ijitee.D1076.14060525

**Primary legal and regulatory sources**

- Cabadbaran City. (2020). *Special City Ordinance No. 2020-012: Emergency provisional tricycle-for-hire fare matrix.*
- Cabadbaran City Security and Traffic Management Task Force. (2026, July 17). *Tricycle-for-hire fare matrix posting.*
- Land Transportation Office. (1994). *Memorandum Circular No. 94-199: Guidelines to implement the devolution of LTFRB's franchising authority over tricycles-for-hire to local government units.*
- Republic Act No. 9442. (2007). *Magna Carta for Persons with Disability, as amended.*
- Republic Act No. 9994. (2010). *Expanded Senior Citizens Act of 2010.*
- Republic Act No. 10754. (2016). *An Act Expanding the Benefits and Privileges of Persons with Disability.*
- Republic Act No. 11314. (2019). *Student Fare Discount Act.*
- Sangguniang Panlalawigan of Agusan del Norte. (2026, October 6). *Resolution No. 432-2026.*
