<!--
FAREFAIR — REVISED CHAPTERS I–III (SEED)
Prepared for: IT_109_Mulato-Yangao-Sandigan_completed.docx
Basis: current FareFair source code (Flutter app + backend), 18 November 2026

HOW TO USE THIS FILE
- Everything after the "PAPER TEXT BEGINS" line is draft paper text.
- Replace the existing Abstract and Chapters I–III only.
- Keep the existing Chapter IV, V, VI and the existing reference entries.
- Append the optional reference addendum at the end of this file to REFERENCES.
- Do not add figures. The three tables here are numbered 1–3 so that the
  existing Table 4, Table 5 and Table 6 in Chapter IV keep their numbers.

TITLE NOTE
Primary title used below:
  Fare Overcharging Detection Using Published Fare Matrices, Recorded Trip
  Routes, and Fare Patterns: The FareFair Mobile System
Fallback title if the adviser requires "machine learning" in the title:
  Fare Overcharging Detection Using Machine Learning-Assisted Fare
  Analysis from Published Matrices, Recorded Trip Routes, and Fare
  Patterns
The fallback is defensible only if Section H of Chapter III (the optional
analytics baseline) is retained and reported. See the insertion brief.

PAPER TEXT BEGINS
-->

# CHAPTER I

## Fare Overcharging Detection Using Published Fare Matrices, Recorded Trip Routes, and Fare Patterns: The FareFair Mobile System

**Researchers**

Jamester C. Mulato

Sam C. Yangao

Aira S. Sandigan

A mobile system that detects possible fare overcharging by reconstructing the amount a published fare instrument requires for a specific recorded trip, rather than by estimating the fare from trip attributes. The system resolves the pickup and drop-off to the printed place identities used by the tariff, selects the printed row or the published sum of rows that governs the pair, records the ride through the device's location services, verifies that the recorded trail is sufficient evidence of a ride, and compares the amount the passenger reports paying with the reconstructed amount. Pricing, place resolution, and the verdict run on the device from a bundled tariff pack, so the check works without a network connection. The comparison produces one of five statuses, a severity level, and a ranked set of rule-derived explanations. An optional language-model layer rewords those explanations but cannot introduce a number, change a status, or name a cause that the rule engine did not propose. The study evaluates the correctness of fare reconstruction, the behavior of the evidence gate, the reproducibility of the verdict, the fidelity of the explanation layer, and the usability of the result for passengers in Cabadbaran City, Agusan del Norte.

## I. INTRODUCTION

### A. Trend and Topic

Research on transportation fares has developed along two lines that rarely meet. The first treats the fare as a quantity to be predicted from trip attributes. Huang (2023) compared Linear Regression, Decision Tree, and Random Forest models for taxi fares using Haversine-derived distance and passenger count; Rathore et al. (2024) grouped New York taxi trips into clusters and recast price prediction as an ordinal classification problem; and Sebastian and Joseph (2023) applied machine learning to taxi fare data. These studies show that trip attributes carry information about price and that model choice materially affects error.

The second line treats the trip as a trajectory to be audited. Feng et al. (2022) separated kind from malicious detours; Wan et al. (2022) combined isolation-based anomaly detection with Dynamic Time Warping; Xia et al. (2023) built a cost-factor model for anomalous trajectories; Hu et al. (2024) predicted a taxi's next locations and flagged departures from the prediction; and Liu and Jiang (2022) and Liu et al. (2024) used inverse reinforcement learning to model route preference and driver behavior. These studies show that a recorded route can reveal conduct that a fare alone cannot.

A third and more recent line supplies the explanatory layer. Language models can turn structured evidence into readable prose, and tool-using designs let a model query an external source instead of relying on memory (Lewis et al., 2020; Yao et al., 2023). The same literature documents the central risk: generated text can be fluent and factually unsupported (Ji et al., 2023). For a system that displays peso amounts, that risk is not cosmetic. A single invented figure can turn a legitimate fare into an accusation.

The present study sits at the intersection of these lines but does not treat them as interchangeable. It does not ask a model to predict a fare. It asks a deterministic procedure to reconstruct the amount that a published instrument requires for a specific recorded trip, and it uses route, time, and place evidence only to explain a difference that has already been computed. The topic is therefore fare overcharging detection as an evidentiary problem, not fare estimation as a regression problem.

### B. Problem

Passengers in informal public transport rarely receive a receipt, a visible tariff, or a practical way to check a fare. The amount is often settled through verbal negotiation, incomplete knowledge of local rules, or a rough estimate that does not reflect the route actually taken. The passenger's disadvantage is not only that the fare may be wrong; it is that the passenger cannot tell whether it is wrong.

The local setting makes this disadvantage sharper than a generic fare-estimation problem would suggest. Cabadbaran City's operative tricycle schedule is a closed table. The 17 July 2026 posting under Special City Ordinance No. 2020-012 prints 66 per-passenger rows from ₱9.00 to ₱70.00, prices rides from Poblacion or the Land Transport Terminal to each barangay, and sets no per-kilometre rate; the ordinance's succeeding-kilometre rate is zero. A later board matrix that would have added ₱2.00 per kilometre was never posted, and the ordinance that created the board was declared invalid by Sangguniang Panlalawigan Resolution No. 432-2026 on 6 October 2026. The lawful amount for a tricycle ride is therefore not a function of distance. It is a row in a table, selected by place.

That distinction changes the detection problem. To know the expected amount, the system must know which printed place the pickup and drop-off are, whether the pair has a direct row, whether the rider needs two or three published rides, whether the statutory 20% discount applies, and how many passengers are on board. A distance-based estimate cannot answer those questions. It can produce a plausible number for a pair the ordinance never priced, and it can miss an overcharge on a pair the ordinance priced exactly. In a closed table, an estimate that looks reasonable may be the least defensible number in the system.

A second difficulty is evidentiary. A fare can be quoted for any pair of labels, including a receipt produced by pressing start and stop without moving. Comparing a payment with such a receipt would manufacture an overcharge from nothing. The system must therefore establish that a ride occurred before it judges the payment. A third difficulty is explanatory. A passenger needs to know not only that an amount differs but how it differs: whether the amount paid equals another sitio's printed fare, whether the terminal link was added, whether the discount was missed, or whether the amount matches no row at all. An explanation that speculates about intent is not supported by the data and can harm the driver. The explanation must be a statement about the table, not about the person.

The central research question is:

> How can a passenger-facing mobile system reconstruct the fare that a published local instrument requires for a recorded trip, determine whether the amount paid departs from it, and explain the difference without deriving an amount that the instrument does not print?

Supporting questions:

1. What instruments and rules govern fares for each priced vehicle class in the study area, and how can they be represented so that every displayed amount is traceable to a printed row or a published formula?
2. How can a location fix be resolved to the printed place identity that the tariff uses, and what should the system do when one barangay prints several fares?
3. How can the system select a printed row, a published sum of rows, no amount, or a contract, and record the basis of that selection on the receipt?
4. How can a recorded trip be verified as evidence before a fare judgment is made?
5. How reliably does the reconstructed amount and verdict agree with an independent manual application of the same rules, and does the result remain reproducible offline?
6. Can a constrained language model explain the verdict without introducing a number, changing a status, or naming a cause that the rule engine did not propose?
7. Which evaluation measures best describe correctness, reproducibility, and explainability in this setting?

### C. Existing Solutions and Literature

Fare-prediction studies estimate a price from trip features. Huang (2023) reported root mean squared errors of 1.264 for Random Forest, 1.277 for Decision Tree, and 1.718 for Linear Regression on taxi fares. Rathore et al. (2024) found that the most important predictors differed across clusters of trips, which argues against a single global model. Sebastian and Joseph (2023) extended the application of machine learning to taxi fare analysis. The common assumption is that the fare is a computable function of the features and that prediction error is the main thing to measure.

Route and trajectory studies detect unusual movement. Feng et al. (2022) used trip data from three metropolitan cities and combined hybrid sampling with ensemble learning to address the rarity of detours. Wan et al. (2022) improved isolation-based anomalous trajectory detection with Dynamic Time Warping and reported a false-positive rate of 1.64% on Nanjing taxi data. Xia et al. (2023) reported F1-scores from 0.927 to 0.993 for an anomaly-score model built on distance and duration. Hu et al. (2024) predicted a taxi's next locations from navigation-platform routes and flagged trajectories that departed from the prediction. Liu and Jiang (2022) studied personalized route recommendation, and Liu et al. (2024) separated normal from anomalous drivers with inverse reinforcement learning, an autoencoder, and clustering, reporting 91.7% precision and 97.1% recall.

Edge-computing reviews explain how such work can run near the rider. Singh and Gill (2023) describe edge artificial intelligence as computation performed near users rather than in a centralized data center, with resource-constrained devices. Li et al. (2023) distinguish edge inference from edge learning and review distributed inference and federated learning. Gill et al. (2025) add that local processing shortens response time, lowers bandwidth use, and can improve privacy, while noting limited resources, security threats, and scalability as continuing challenges. These works support an offline-first design, but they do not address what a fare system must prove.

The newest line concerns explanation. Retrieval-augmented generation conditions a model on retrieved documents rather than on parametric memory alone (Lewis et al., 2020), and reasoning-and-acting designs let a model interleave reasoning with tool calls (Yao et al., 2023). Both reduce the chance of an unsupported answer without eliminating it; Ji et al. (2023) catalog the ways generated text can remain unfaithful even when it is fluent. For fare verification, an explanation is acceptable only if its numbers can be checked against the record that produced them.

Table 1 summarizes the reviewed approaches and what each leaves unresolved for this study.

**Table 1**

*Comparison of Reviewed Approaches*

| Study | Focus | Data and method | Output | What it does not establish |
| --- | --- | --- | --- | --- |
| Huang (2023) | Taxi fare prediction | Haversine distance and passenger count; Linear Regression, Decision Tree, Random Forest | Predicted fare (RMSE) | Whether the amount paid was correct |
| Rathore et al. (2024) | Taxi price prediction | New York yellow and app-based taxi data; clustering with ordinal classification | Fare quartile; predictors per cluster | A fare-level judgment for an individual trip |
| Sebastian and Joseph (2023) | Taxi fare analysis | Machine-learning analysis of taxi fare data | Fare model | A published-instrument basis for the amount |
| Feng et al. (2022) | Detour behavior | Trip data from three cities; hybrid sampling and ensemble learning | Kind, malicious, or no detour | Whether the fare charged matched a tariff |
| Wan et al. (2022) | Detour detection | Taxi trajectories; iBAT with DTW, distance, and time | Detour flag (false-positive rate) | A fare comparison or a passenger-facing explanation |
| Xia et al. (2023) | Anomalous trajectories | Grid-mapped trajectories; cost factor from distance and duration | Anomaly score (F1-score) | Whether the anomaly changed the lawful fare |
| Hu et al. (2024) | Taxi spatial anomalies | Navigation-route-based trajectory prediction (TAPS) | Real-time anomaly flag | A fare verdict or an instrument citation |
| Liu and Jiang (2022) | Route recommendation | Ride-hailing trajectories; deep inverse reinforcement learning | Personalized route | Whether a fare was overcharged |
| Liu et al. (2024) | Anomalous drivers | Ride-hailing trajectories; inverse reinforcement learning, autoencoder, K-means | Normal or abnormal driver | A fare-level finding for one ride |

*Note.* The table compares what each line of work produces. None of the reviewed studies reconstructs an amount from a printed local tariff and compares it with a reported payment for the same recorded trip.

Two observations follow. First, the fare-prediction and trajectory lines are largely separate: one estimates a price, the other audits a path, and neither closes the loop to a payment. Second, the reviewed settings are taxis and ride-hailing platforms in large cities, where the fare is usually a metered or platform-computed function and the operator already holds the GPS trace. A passenger on a tricycle in a Philippine municipality has neither a meter nor fleet data.

### D. Issue / Research Gap

Estimating an expected fare is not the same as detecting possible overcharging. Detection additionally requires the amount actually paid, a rule for what counts as a difference, and a result that a passenger can interpret. The fare-prediction studies supply the first element only in the form of a model output; they do not compare that output with a payment, and they do not state a tolerance that separates model error from a real discrepancy.

Route-anomaly studies supply evidence that something unusual happened, but an unusual route is not a wrong fare. A detour may be forced by a one-way street, traffic, or a road closure; a short trail may be an incomplete recording rather than a shortcut. The trajectory studies also depend on GPS data held by fleets or platforms, which an individual passenger does not control.

The closed-table setting breaks the regression assumption directly. When an instrument prints flat fares by origin and destination, there is no continuous function for a model to learn. A model trained on the table can reproduce the rows it has seen, but for a pair the table does not print it will still return a number. That number has no legal basis. Training labels generated from the same table also make the exercise circular: the model is asked to recover the tariff, and its error is then treated as evidence about a fare.

The explanation layer introduces a fourth gap. A language model can make a verdict readable, but it can also write a plausible amount that was never computed. Retrieval and tool use reduce this risk without removing it (Ji et al., 2023; Lewis et al., 2020; Yao et al., 2023). A fare system therefore needs a rule that the model cannot cross: the amount and the status are computed before the model is called, and any narrative that contradicts them is discarded.

Finally, the reviewed work does not address the local institutional setting. Philippine tricycle fares are set by city or municipal ordinances, posted by local task forces, and subject to statutory discounts for students, senior citizens, and persons with disabilities. The instruments can be suspended, voided, or never posted. A defensible system must represent that legal status, not only the numbers.

The research gap is therefore the absence of a passenger-accessible method that (a) reconstructs the expected amount from the operative printed instrument rather than from a learned estimate, (b) verifies that the recorded trip is sufficient evidence before judging a payment, (c) produces a fare-level verdict with a stated tolerance and a ranked, testable explanation, and (d) remains usable offline in a setting with closed fare tables and limited connectivity.

### E. Proposed Solution

This study proposes FareFair, a mobile fare-verification system that reconstructs the expected amount from the published instrument that governs the trip, records the ride through the device's location services, and compares the reconstructed amount with what the passenger reports paying. The system is organized around three chains that meet at the verdict:

1. **Law to matrix to expected amount.** The operative instrument is transcribed into rows, each row is tied to printed place identities, and the expected amount is rebuilt from the row numbers stored on the receipt.
2. **Place to trip to trail to evidence.** The Global Positioning System (GPS) fix is resolved to a printed place or barangay, the ride is recorded, and the trail is tested before it is allowed to support a judgment.
3. **Payment to comparison to explanation.** The reported payment is compared with the rebuilt amount, a status and severity are computed, and the difference is matched against the table to produce ranked explanations.

The current build already implements the core of this solution. It is an Android application written in Flutter, with a Mapbox basemap and a bundled fare pack that works without a network connection. The pack covers Agusan del Norte: 12 cities and municipalities, 66 printed tricycle rows, 249 barangay places, and 55 printed-place identities for the Cabadbaran table. Six vehicle classes are priced: tricycle in Cabadbaran, and traditional public utility jeepney (PUJ), multicab, modern PUJ, UV Express (traditional rate), and provincial bus (ordinary rate) under the Land Transportation Franchising and Regulatory Board (LTFRB) guides effective 28 September 2026. The application records a trip, resolves both ends to printed places, selects the governing row or published sum, stores the row numbers on the receipt, accepts an optional paid amount, and reports one of five statuses: compliant, overcharged, undercharged, not covered, or contract. It also compares the recorded trail with the shortest driving route, and can ask a language model to explain the result through seven read-only tools. The model's answer is accepted only if every number it writes already exists in the evidence packet or is a printed row number, its verdict matches the computed status, and its named cause is one the rule engine proposed; otherwise the deterministic reading is shown.

What the study adds is evaluation rather than invention. The study will test whether the transcribed rows match the instrument, whether the fare selector returns the correct row or composition across the full table and its edge cases, whether recorded distances are close enough to reference distances, whether the evidence gate admits real rides and rejects start-and-stop receipts, whether the verdict agrees with an independent manual application of the same rules, whether the narrative guard rejects invented figures, and whether passengers understand the five statuses. Field deployment at scale, adoption by other local government units, and a server-side mirror of the evidence gate remain outside the present evaluation.

Results are presented as indicators, not as proof of misconduct or as a legal fare determination. The five statuses describe the relationship between a reported payment and a published row. They do not establish intent, and they do not replace the ordinance or the due-process remedies of the parties involved.

### F. Scope and Delimitation

The study is limited to Agusan del Norte, Region XIII, with Cabadbaran City as the active focus. The tricycle analysis covers the 66 rows of the 17 July 2026 posting under Special City Ordinance No. 2020-012. The road-class analysis covers the LTFRB guides effective 28 September 2026. Habal-habal, extended habal-habal or skylab, motorela, trisikad, and bao-bao are excluded because no operative instrument in the study area prices them. Butuan's fuel-indexed tricycle bands are catalogued but not activated, and the other ten municipalities have an instrument title but no published numeric schedule; they cannot be priced from the present pack.

The evidentiary scope is equally deliberate. An amount is displayed only when it is a printed row, a sum of printed rows, a formula published by the instrument for that vehicle class, or a contract. There is no fifth basis. A pair the table does not print produces no amount, not an interpolated one. A pakyaw or direct hire is a contract and is never counted as an overcharge. A composed two- or three-ride total is labeled as such and is not presented as a single enacted fare.

The study does not verify the amount the passenger reports paying. That amount is self-reported, and a false report produces a false verdict. Place precision has a floor: four printed labels have verified coordinates, fifty resolve at barangay level, and the twelve Poblacion barangays collapse into one printed origin. The table also does not print a row for every place or pair; a trip to or from a sitio or barangay with no printed row produces no amount rather than a derived fare. Where a barangay prints several fares, the rider must declare the lugar, and a mis-declared place can look like an overcharge. The instrument is also time-bound: the ordinance contains a sunset clause, and the analysis cites the 17 July 2026 posting as the operative schedule.

Technically, the study covers the Android application, its bundled data, and the parallel backend used for administration and testing. It does not cover iOS, a public web deployment, or a production payment integration. The optional analysis layer contacts Mapbox for a diagnostic route and a language-model provider for prose; pricing and the verdict do not depend on either service.

## II. OBJECTIVES

### A. General Objective

To develop and evaluate a mobile system that reconstructs the fare required by the operative published instrument for a recorded trip, verifies that the trip is supported by evidence, and identifies possible overcharging by comparing the reconstructed amount with the amount the passenger reports paying.

### B. Specific Objectives

1. To determine the fare instruments and rules that govern each priced vehicle class in the study area, including the closed Cabadbaran tricycle table, the LTFRB road-class guides, and the statutory discounts for students, senior citizens, and persons with disabilities.
2. To design a data representation that ties every printed fare row to a place identity, an instrument, an effective date, and a provenance note, so that a displayed amount can be traced back to the instrument that authorizes it.
3. To implement place resolution that maps a GPS fix to a printed place or barangay, and that asks the rider to declare a printed place when one barangay contains several fares.
4. To implement fare selection that returns a printed row, a published two- or three-ride sum, no amount, or a contract, and that records the basis row numbers on the receipt.
5. To record the trip with the device's location services, compute distance and duration, and apply an evidence gate before any fare judgment is shown.
6. To implement a deterministic comparison between the reconstructed amount and the reported payment, with a stated tolerance, five statuses, a severity level, and ranked rule-derived explanations.
7. To evaluate the system's correctness, reproducibility, and explainability using transcription checks, fare-selection tests, distance tests, evidence-gate tests, verdict-agreement tests, and adversarial tests of the narrative guard.
8. To assess whether the result is understandable and usable for passengers in the local setting, and to document the limits of the current implementation.

## III. SIGNIFICANCE OF THE STUDY

The study may be valuable to the following groups. The benefits below are anticipated and are subject to the evaluation described in Chapter III.

### A. Passengers

The study may give passengers a way to compare what they paid with the amount the published instrument requires for the same origin and destination, including the statutory discount and the number of passengers. It may be most useful to riders who are unfamiliar with local fares or with the area, and to students, senior citizens, and persons with disabilities whose discount is often missed. Because the result is an indicator rather than a legal finding, it is intended to support a conversation, not to replace one.

### B. Drivers and Transport Operators

A transparent fare reference may reduce misunderstandings about legitimate differences. The system reports what the table prints and which row the amount came from; it does not infer intent. A driver whose fare matches a printed row can use the same receipt to show why the amount was correct, and a difference that comes from a missed discount or a composed trip can be resolved without an accusation.

### C. Local Transportation Regulators and Local Government Units

Aggregated, privacy-conscious results may offer supplementary information about recurring discrepancies across routes and vehicle classes. The row-level audit trail may also help an office check whether a posted schedule, an ordinance, and an application agree. Any such use is subject to data validation, privacy rules, and the legal status of the instrument; the study does not propose automated enforcement.

### D. Researchers and Developers

The study may provide a basis for further work on instrument-grounded fare verification, offline mobile decision support, and evidence-bound language-model explanations. It contributes a concrete method for separating the computed verdict from the generated prose, and a test design for closed-table settings where a regression model is not a lawful pricing source.

### E. Community and Public

The study may contribute to fare transparency and to a more informed public conversation about local transport costs. It may also demonstrate a general design pattern for civic software: publish the basis of a number, keep the computation local, and let a language model explain without letting it decide. Because model outputs and self-reported payments carry uncertainty, the results should be treated as information for review, not as a substitute for official fare rules or due process.

# CHAPTER II

## REVIEW OF RELATED LITERATURE AND STUDIES

This chapter reviews literature and studies related to FareFair, a mobile system that reconstructs the expected fare from a published instrument, verifies a recorded trip, and identifies possible overcharging. It covers fare setting and transparency in Philippine public transport, fare estimation from trip attributes, route and trajectory anomaly detection, edge and on-device computation, and grounded language-model explanation. It closes with a synthesis, the research gap, and the conceptual framework that guides the study.

## Related Literature

### Fare Setting and Transparency in Philippine Public Transport

Philippine public transport fares are set through several kinds of instrument. National road classes are priced by Land Transportation Franchising and Regulatory Board fare guides, while tricycle-for-hire services are priced by city or municipal ordinances and the postings that reproduce them. Statutory discounts sit outside the tariff table: Republic Act No. 9442 provides the 20% discount and related privileges for persons with disabilities, as expanded by Republic Act No. 10754; Republic Act No. 9994 provides the 20% discount for senior citizens; and Republic Act No. 11314 provides the 20% student fare discount. A fare system that reads only the table and ignores the statutes will overstate what a qualified passenger owes.

Cabadbaran City illustrates why the legal status of the instrument matters as much as its numbers. Special City Ordinance No. 2020-012, enacted on 22 July 2020, is an emergency provisional tricycle fare matrix. It prints a minimum fare and a closed per-route table, with a succeeding-kilometre rate of zero. The city's 17 July 2026 posting reproduces the table row for row and is the schedule the application displays. A prior ordinance, City Ordinance No. 2009-17, was suspended rather than repealed and could return if the sunset clause operates. City Ordinance No. 2026-011, which created a tricycle fare regulatory board and fixed a ₱13.00 and ₱11.00 matrix, was declared invalid as ultra vires by Sangguniang Panlalawigan Resolution No. 432-2026 on 6 October 2026. The board's 24 September 2026 matrix was never posted and is retained only as a research exhibit. These distinctions are not background detail; they determine which amounts may be quoted.

Transparency, in this setting, is therefore not satisfied by publishing a number. A passenger must be able to see which instrument produced the number, which row applies to the trip, and which discount was applied. Publishing a number is not the same as making it checkable; for a fare check, publication is the starting point. The system must also encode the places the table uses. A row that prices "Bugho, Bay-Ang" at ₱40.00 cannot be selected from a coordinate that resolves only to the barangay of Bay-ang, because the same barangay also prints ₱20.00 for Bay-ang, ₱35.00 for Bung-Aw, and ₱35.00 for Dal-As. The identity of the place, not the distance between points, decides the amount.

### Fare Estimation from Trip Attributes

Huang (2023) compared Linear Regression, Decision Tree, and Random Forest for taxi fare prediction using Haversine-derived distance and passenger count. Random Forest produced the lowest root mean squared error at 1.264, followed by Decision Tree at 1.277 and Linear Regression at 1.718. The study supports two conclusions: trip attributes carry fare signal, and a single model should not be assumed to be best. Rathore et al. (2024) added a second qualification. By clustering New York taxi trips and recasting price prediction as ordinal classification, they found that the most important predictors differed across groups of trips. A model that performs well on average can therefore perform poorly on the segment a passenger is in.

Sebastian and Joseph (2023) extended the application of machine learning to taxi fare analysis. Taken together, these studies establish a feasible pipeline: prepare trip features, fit several models, compare error, and select one. They also supply the measures that fare prediction usually reports, namely mean absolute error, root mean squared error, and the coefficient of determination.

The limits of this line are important for the present study. First, the fare is assumed to be a computable function of the features. That assumption holds for metered taxis and for per-kilometre guides, but not for a closed table in which the amount changes by place rather than by distance. Second, the label is usually the fare observed in the data, so the model learns the pricing practice of a platform or a city rather than the text of an instrument. Third, prediction error is treated as the main uncertainty; the studies do not compare the prediction with what a passenger actually paid, and they do not define a tolerance that separates model error from a real discrepancy.

For a closed table, the regression assumption also creates a circularity. If the training labels are generated from the same table, the model is asked to recover rows it has already seen. Its error measures how well it reproduces the tariff, not how well it matches the market. If the model is then used as the reference for an overcharge check, any error in the model becomes a false accusation. The present study therefore does not use a learned model to price a tricycle ride. It reads the row.

### Route and Trajectory Anomaly Detection

Route-anomaly research asks whether a trip departed from an expected path. Feng et al. (2022) distinguished kind from malicious detours using trip data from three metropolitan cities and combined hybrid sampling with ensemble learning to address the rarity of detours. Wan et al. (2022) improved the isolation-based anomalous trajectory method with Dynamic Time Warping, distance, and time, and reported a false-positive rate of 1.64% on Nanjing taxi data. Xia et al. (2023) proposed an anomaly-score model with a cost factor built from distance and duration, reporting F1-scores from 0.927 to 0.993 against several baselines. Hu et al. (2024) predicted a taxi's next locations from navigation-platform routes and flagged trajectories that departed from the prediction.

Other studies model the driver rather than the path. Liu and Jiang (2022) applied deep inverse reinforcement learning with real-time traffic to personalized route recommendation using ride-hailing trajectories from Chengdu. Liu et al. (2024) used inverse reinforcement learning to infer route preferences, then applied an autoencoder and K-means clustering to separate normal from anomalous drivers, reporting 91.7% precision and 97.1% recall. These works show that route data can support both trip-level and driver-level inferences.

The contribution to FareFair is the idea that a recorded trail can be compared with a reference route and described in measurable terms: length, deviation, on-road share, endpoint gaps, and time. The limitation is that an anomaly is not a fare verdict. A longer route may be lawful; a shorter trail may be an incomplete recording; a driver may take a required one-way system. The trajectory studies also assume access to fleet or platform GPS, which a passenger does not have. FareFair therefore treats the route as corroborating evidence. The shortest road route is diagnostic only and never changes the amount.

### Edge and On-Device Computation

Edge computing moves part of the work from a central server to the user's device or to equipment near the user. Singh and Gill (2023) describe edge artificial intelligence as computation performed near users at the network edge rather than in a centralized cloud data center, and they note that the devices involved are typically resource-constrained. Li et al. (2023) organize edge machine learning into edge inference, where a trained model makes predictions on or near the device, and edge learning, where training or updating also occurs outside a central server. They also review distributed inference and federated learning. Gill et al. (2025) add that processing data close to where it is captured shortens response time and lowers bandwidth use, and that edge artificial intelligence can help with the privacy and connectivity problems of cloud-only processing. The same review identifies limited resources, security threats, and scalability as continuing challenges.

These points matter for a passenger on a tricycle or a jeepney who may have weak or no mobile data, and for location data that is personal. The current FareFair build follows an offline-first design for the parts that decide the fare: the tariff, the place gazetteer, the boundaries, the selector, and the verdict engine ship with the application. The optional analysis layer is the exception. It contacts a routing service for a diagnostic route and a language-model provider for prose, and it discloses that boundary to the user.

The edge literature supports the deployment choice but does not establish the validity of a fare judgment. A model can run on a phone and still be wrong. The present study therefore treats on-device execution as a property of the artifact, not as evidence that the artifact is correct. Correctness is established by the evaluation in Chapter III.

### Grounded Language Models and Tool Use

Language models can produce fluent text without reliably grounding it in facts. Ji et al. (2023) survey hallucination in natural language generation and distinguish intrinsic failures, where the output contradicts the source, from extrinsic failures, where the output adds unsupported information. Both are fatal in a fare display. An intrinsic failure can reverse a verdict; an extrinsic failure can add a peso amount that no row prints.

Retrieval-augmented generation reduces the problem by conditioning the model on retrieved documents rather than on parametric memory alone (Lewis et al., 2020). Reasoning-and-acting designs go further by letting the model call tools, observe the results, and continue (Yao et al., 2023). Tool use is especially relevant here because the fare table is a structured source that can be queried exactly. The model does not need to remember the table; it can ask for the rows.

Grounding reduces risk without removing it. A model can misread a tool result, combine two rows incorrectly, or write a number that appears nowhere in the packet. The relevant design question is therefore not whether the model is grounded but what the system does when it is not. FareFair's answer is a numeric allowlist and a hard fallback. The verdict, the expected amount, the difference, and the tolerance are computed before the model is called. Every number in the narrative must match a number in the evidence packet within a small rounding margin. A narrative that fails the check is discarded, and the deterministic reading is shown instead. The model can improve the wording of an analysis; it cannot create, remove, or alter a fare.

### Synthesis of Reviewed Work

Table 2 maps the reviewed lines against the four requirements that a defensible fare-verification system must meet: an instrument-grounded amount, recorded-trip evidence, a passenger-facing explanation, and operation without a network connection.

**Table 2**

*Requirements Matrix for the Reviewed Work*

| Work or line | Instrument-grounded amount | Recorded-trip evidence | Passenger-facing explanation | Offline operation |
| --- | --- | --- | --- | --- |
| Fare prediction (Huang, 2023; Rathore et al., 2024; Sebastian & Joseph, 2023) | No | No | No | Partial |
| Trajectory anomaly (Feng et al., 2022; Hu et al., 2024; Liu et al., 2024; Liu & Jiang, 2022; Wan et al., 2022; Xia et al., 2023) | No | Yes, with fleet data | No | No |
| Edge artificial intelligence (Gill et al., 2025; Li et al., 2023; Singh & Gill, 2023) | No | No | No | Yes, in principle |
| Grounded language models (Ji et al., 2023; Lewis et al., 2020; Yao et al., 2023) | Partial, if the source is supplied | No | Yes | Partial |
| FareFair (this study) | Yes, from printed rows or a published formula | Yes, with an evidence gate | Yes, with a numeric guard and a deterministic fallback | Yes for pricing and verdict |

*Note.* "Partial" means the requirement is not the focus of the work or is met only under conditions the authors do not evaluate. The table is a synthesis of the reviewed literature, not a score of the individual studies.

The matrix makes the gap visible. Fare prediction supplies an amount but not an instrument basis, a recorded ride, or a comparison with a payment. Trajectory work supplies evidence but not a fare. Edge work supplies a deployment property but not a validity argument. Grounded generation supplies an explanation but not a computation. FareFair is designed to combine the four, and the study's task is to show whether the combination holds under test.

### Research Gap

Taken together, the reviewed works leave four gaps. First, the fare-prediction studies estimate what a trip should cost but do not compare that estimate with what the passenger actually paid. Second, the trajectory and anomaly studies judge routes or drivers rather than fares, and they depend on GPS data held by fleets or platforms. Third, the edge-artificial-intelligence reviews explain how computation can run near the user but do not address the evidentiary standard that a fare judgment requires. Fourth, the grounded-generation literature shows how to reduce unsupported text but does not define the guard that a peso display needs.

The local setting widens the gap. The reviewed fare-prediction work assumes a continuous fare function; Philippine tricycle ordinances often print closed tables in which the amount depends on place identity, not distance. The reviewed anomaly work assumes fleet data; a passenger has only a phone. The reviewed explanation work assumes that a fluent answer is useful; a fare system needs an answer whose numbers can be audited.

FareFair is positioned to address these gaps by combining three things that the reviewed works treat separately: an expected amount reconstructed from the operative instrument, an on-device evidence gate that a passenger can use alone, and a comparison with the reported payment that produces a testable explanation. The contribution is the combination and its evaluation, not a claim that any one component is new.

## Conceptual Framework

The study follows the input–process–output logic shown in the system design, with a feedback loop for audit and correction.

The **input** consists of the operative instruments and their provenance, the printed place identities, the boundary polygons, the recorded trip, and the amount the passenger reports paying. Each input has a known limit: an instrument can be suspended or void, a place can be known only at barangay level, a trail can be sparse, and a payment can be misreported.

The **process** runs in a fixed order. The system resolves the two ends of the trip to printed places, selects the row or published sum that governs the pair, records the trip, applies the evidence gate, rebuilds the expected amount from the stored row numbers, compares it with the payment, computes a status and severity, and generates ranked explanations. Only after those steps may an optional language model render the explanation in prose. The order is the framework: no later step may change the output of an earlier one.

The **output** is a receipt with the printed basis, one of five statuses, a severity level where applicable, the ranked explanations, and a reading that separates the fare, the route, the time, and the pickup place. The **feedback** loop is the audit trail: transcription corrections, place corrections, and instrument updates are recorded so that a later run can reproduce or revise an earlier result.

The framework is anchored on design science, which treats the artifact and its evaluation as joint products of the research (Hevner et al., 2004), and on a human-in-the-loop view of decision support: the system informs a passenger's judgment rather than replacing it. It also adopts a rule that governs every chapter that follows: the instrument is the ground truth, the computation is deterministic, and the model is a renderer, not an oracle.

# CHAPTER III

## METHODOLOGY

This chapter describes how FareFair is built and evaluated. The study uses a design-science approach within the Scrum framework, so that the artifact and its evaluation develop in short iterations. The procedures, materials, and measures are organized to match the specific objectives in Chapter I.

### A. Research Design

The study uses design science research, in which the researcher builds an artifact and evaluates it against a defined problem (Hevner et al., 2004). The artifact is the FareFair mobile system and its parallel backend. The evaluation is not limited to whether the application runs; it asks whether the fare reconstruction is correct, whether the verdict is reproducible, whether the evidence gate behaves as intended, whether the explanation layer preserves the computed result, and whether passengers understand the output.

Development follows Scrum (Schwaber & Sutherland, 2020). The work is divided into short sprints with a product backlog, a sprint review, and a retrospective. Each sprint ends with a working build and a set of tests, so that a defect found in one layer does not silently propagate to the next. The study uses a mixed-methods design: quantitative measures cover transcription agreement, fare-selection accuracy, distance error, evidence-gate decisions, verdict agreement, and latency; qualitative measures cover task success, comprehension of the five statuses, and usability.

The unit of analysis is one recorded trip with one reported payment. A trip record contains the vehicle class, the resolved origin and destination, the distance and duration, the passenger count, the discount and pakyaw flags, the printed row numbers behind the amount, the optional amount paid, and the recorded trail. The verdict is a property of that record, not of a driver or a route in general.

The study proceeds in three phases. The first phase builds the knowledge base: the operative instruments, the printed place identities, the boundary polygons, and the road-class guides. The second phase builds the artifact: the recording flow, the selector, the receipt, the verdict engine, the route comparison, and the explanation layer. The third phase evaluates the artifact with a curated test corpus, field recordings, and a small usability study.

### B. Research Locale and Environment

The study is conducted in Cabadbaran City, Agusan del Norte, in the Caraga Region. Cabadbaran is the only local government unit in the current pack with a complete numeric tricycle schedule: the 66-row posting of 17 July 2026 under Special City Ordinance No. 2020-012. The city has 31 barangays. The gazetteer maps the 55 printed-place identities to the barangays that contain them, and the 12 Poblacion barangays collapse into the single printed origin "Poblacion." The wider pack covers the province's 12 cities and municipalities, which are used for the catalog, the intercity corridors, and place search.

The application runs on an Android smartphone with location services and a data connection for the optional analysis layer. Pricing, place resolution, and the verdict work without a connection because the fare pack, the gazetteer, and the boundary overlays are bundled. The test device is [device model], running Android [version]. Field recordings are taken on the reference routes described in Section I, during [date range], under [weather and traffic conditions]. The backend runs on a development machine with Node.js and PostgreSQL for the administrative tests and the batch checks.

### C. Data Sources and Instrument Validation

The study uses primary legal and regulatory sources rather than secondary summaries. The tricycle schedule comes from Special City Ordinance No. 2020-012 and the city's 17 July 2026 posting. The legal status of the competing instruments comes from City Ordinance No. 2009-17, City Ordinance No. 2026-011, Sangguniang Panlalawigan Resolution No. 432-2026, and the never-posted 24 September 2026 board matrix. The road-class formulas come from the LTFRB general fare guides effective 28 September 2026. The discounts come from Republic Act No. 9442, Republic Act No. 9994, Republic Act No. 10754, and Republic Act No. 11314.

The geospatial base comes from the Philippines Common Operational Datasets for Administrative Boundaries, sourced from the Philippine Statistics Authority and the National Mapping and Resource Information Authority and published by OCHA on the Humanitarian Data Exchange under CC BY-IGO. The pack contains 12 city and municipality polygons and 31 Cabadbaran barangay polygons. The printed place identities come from the labels in the posting. Of the 55 identities, four carry a verified coordinate with a radius of 70 to 120 metres, fifty resolve at barangay level, and one is the Poblacion cluster.

Transcription follows a two-coder procedure. Two researchers independently enter the 66 rows, including the origin label, destination label, regular fare, discounted fare, row number, and any remark. Disagreements are resolved against the source document, and the reconciled table is checked against the generated application asset and the backend seed. The study reports the number of disagreements and the final agreement rate. A row is accepted only when the source page, the row number, and the amount can be shown together.

Instruments that cannot be quoted are recorded as provenance, not as prices. The suspended 2009 ordinance, the voided 2026 ordinance, and the never-posted board matrix remain in the dataset with their status and date, so that a reader can see why they are excluded. The application displays only the 17 July 2026 posting for tricycles and the LTFRB guides for the road classes.

### D. System Requirements

The functional requirements are:

1. Select a vehicle class and indicate the passenger count, the statutory discount, and whether the trip is a pakyaw or direct hire.
2. Resolve the pickup and drop-off from the device's location to a printed place or a barangay.
3. Record the trip, including the breadcrumb trail, distance, duration, and time.
4. Return a printed row, a published two- or three-ride sum, no amount, or a contract, with the basis rows recorded.
5. Display a receipt that states the amount, the passenger count, the discount, the instrument, and the row numbers.
6. Accept an optional amount paid without making it a requirement for saving the trip.
7. Apply an evidence gate before any fare judgment is shown.
8. Compare the reported payment with the rebuilt amount and produce a status, a severity, and ranked explanations.
9. Compare the recorded trail with the shortest driving route and report the comparison as diagnostic evidence.
10. Offer an optional, constrained language-model reading with a deterministic fallback.
11. Save the trip to history and allow it to be reviewed later.
12. Provide an administrative surface for the fare rows, the city data, and an append-only audit trail.

The non-functional requirements are:

1. Pricing and the verdict must work without a network connection.
2. The same trip and the same payment must produce the same verdict on repeated runs.
3. Every displayed amount must be traceable to a printed row, a published formula, or a contract.
4. Personal data must be minimized, stored locally by default, and disclosed when an optional network service is used.
5. The quote and verdict must appear promptly on the test device, without waiting for the optional prose.
6. The result must be readable in plain language and must distinguish a fare difference from an accusation.
7. The core rules must be testable without a device, a network, or a live provider.

### E. System Architecture

The application is organized in layers. The interface layer contains the map, the vehicle selection, the passenger details, the live recording screen, the fare receipt, the trip analysis, and the history. The domain layer contains the place gazetteer, the service-area locator, the fare-matrix selector, the trip recorder, the trip analyser, the overcharge engine, the route comparison, the evidence packet, and the explanation agent. The data layer contains the bundled JSON pack, the boundary GeoJSON, the city datasets, and the local trip store. The optional backend contains an Express API, a PostgreSQL schema, an administrative console, and an audit trail.

The dependency direction is one-way: screens call services, services call models and bundled data, and widgets paint and animate but never price. Three rules are architectural rather than conventional. First, pricing never depends on the network. Second, the shortest road route never changes a fare. Third, the language model never changes a verdict. A change that violates any of these rules is treated as a defect, not as a feature.

The application and the backend share the same 66 rows. The mobile app reads the generated asset in `assets/data/agusan_del_norte_fares.json`; the backend reads the same dataset through its seed. The administrative console can edit a regular or discounted fare and records the change in `audit_events`. The mobile app does not depend on the backend for a quote, which is what makes the study usable offline.

### F. Data Model and Provenance

The data model has six core entities. An **instrument** is the legal document that fixes fares, with its number, date, status, status note, and applicability. A **fare row** is one printed origin–destination pair, with its row number, regular fare, discounted fare, direction, and remark. A **place** is a printed label with its identity, precision, coordinate where available, radius, and containing barangay. A **city** carries the fare policy, the vehicle catalog, and the ordinance entries. A **trip record** carries the recorded facts and the row numbers behind the amount. An **audit event** records an administrative change.

The receipt is the central evidentiary object. It stores the origin and destination as resolved, the distance and duration, the passenger count, the discount and pakyaw flags, the fare basis text, the printed row numbers, the optional amount paid, and the compacted trail. The row numbers are stored rather than re-derived, so a later change to the fare pack cannot silently rewrite the basis of an old receipt. When the receipt is reopened, the expected amount is rebuilt from those stored row numbers and the printed discount.

Provenance runs from the source document to the display. For tricycles, the chain is: ordinance or posting, transcription, generated JSON, application asset, and backend seed. For road classes, the chain is: LTFRB guide, transcription, national guide entry, and application asset. For places, the chain is: printed label, gazetteer identity, containing barangay polygon, and declared-place choice where needed. Each step is recorded in the data file's note, source, effective date, and provisional flag. The administrative console adds an append-only audit event for every fare or city edit.

### G. Core Procedures

#### 1. Place Resolution

The system resolves a GPS fix in a fixed order. It first checks whether the fix falls inside the radius of an exact printed place, such as the Land Transport Terminal, the District Hospital, the Catholic Cemetery, or Pandanon. If it does, that place wins, even when the containing polygon names a different barangay. This is why a pickup at the terminal remains "Land Transport Terminal" although its coordinate lies inside Mabini. If no exact place matches, the system uses point-in-polygon lookup to identify the city or municipality and, for tricycles, the barangay.

If the resolved barangay prints more than one fare, the system does not choose one silently. It offers the printed labels inside that barangay with the row and amount each would quote. The rider selects the lugar, or selects the bare barangay row when one exists. The receipt marks the end as "(chosen)" so that a declared place is never presented as GPS-derived. The choice is cleared when the rider crosses into another barangay. This procedure is what allows a sitio with its own printed row, such as Bugho at ₱40.00, to be priced correctly even when the polygon can only say "Bay-ang."

#### 2. Fare Selection

For tricycles, the selector matches place identity rather than label text. Each end is represented as an exact place, a declared place, a barangay-wide end, or a hub. A bidirectionally printed row also matches with its ends swapped. The origin is matched loosely, because the ordinance prints hub origins; the destination is matched strictly, because a place must hit its own row and only an unresolved barangay may fall back to a row that ends in that barangay. That asymmetry is what prevents a terminal-only row from pricing a Poblacion pickup.

The selection rules are applied in this order:

1. If a printed row covers the pair, return that row with one basis row.
2. If both ends are in the same rural barangay, return no amount, because the table prints no intra-barangay fare.
3. If both ends are spokes and each hub leg prints exactly one amount from the same hub, return a two-ride sum with both basis rows.
4. If both ends are spokes but meet only through the printed Poblacion and Terminal link, return a three-ride sum that includes the link row.
5. If either hub leg is ambiguous, return no amount until the rider declares the sitio.
6. If the trip is a pakyaw or direct hire, return a contract with no amount.
7. Otherwise, return no amount with a note that names the reason.

A composed total is labeled "2 rides" or "3 rides" and is stored with its row numbers, for example "2 rides · S.C.O. 2020-012." It is presented as the rider's published alternative, not as one enacted fare, and the note states that a single direct hire is a contract trip. For road classes, the selector returns the published formula for the class, or an intercity corridor fare where one applies. A tricycle fare is never computed from distance, and a road-class fare is never looked up as a barangay row.

#### 3. Trip Recording

The recording screen uses the device's location services. Raw fixes are passed through a four-state Kalman filter that estimates position and velocity in local east–north–up metres and fuses GPS position and speed with a low-pass-filtered accelerometer control input (Welch & Bishop, 2006). The filter reduces the jitter that makes a raw trail look like a scribble. The smoothed points supply the breadcrumb trail, the live distance, and the elapsed time. The trail is compacted to a bounded number of points when the trip is saved, so that history replay remains cheap. The saved record keeps only coordinates and optional timestamps; it does not store an audio, video, or telemetry payload.

#### 4. Evidence Gate

A fare can be quoted for any pair of labels, including a receipt produced without moving. The system therefore refuses a fare judgment unless the recorded trail has at least four breadcrumbs, has moved more than 20 metres, and covers at least 40% of the priced distance when that distance is at least one kilometre. When the gate fails, the card explains why and shows no verdict; it does not ask for a payment. The gate is applied by the receipt's overcharge check, using the same trail rules as the trip analyser.

#### 5. Expected Amount Reconstruction

The expected amount is rebuilt from the printed rows stored on the receipt, never from the application's own estimate. The procedure sums the per-passenger regular fares of the basis rows, sums the printed discounted fares, applies the discounted total only when the trip is marked discounted and the printed discounted total is lower, multiplies by the seat units, and rounds to two decimal places. The seat units are the passenger count, with a minimum of one. A composed receipt therefore rebuilds as the sum of its printed legs, and a single-row receipt rebuilds as that row.

#### 6. Verdict, Tolerance, and Severity

Let E be the reconstructed expected amount, A the amount paid, and τ the tolerance. The status is **compliant** when |A − E| ≤ τ, **overcharged** when A > E + τ, and **undercharged** when A < E − τ. When no printed row applies, the status is **not covered**; when the trip is a pakyaw, the status is **contract**. The tolerance is the fare policy's customary leeway when one is set; otherwise it is ₱1.00, the coin-rounding allowance. Cabadbaran's policy sets a ₱1.00 leeway.

Severity is reported for an overcharge only and never changes the status. A gap is **minor** when it is at most the larger of ₱5.00 and the tolerance, or at most 10% of the expected amount; **moderate** when it is at most ₱20.00 or at most 25%; and **serious** otherwise. The severity is a reading aid, not a legal classification. Paying less than the printed amount is reported as undercharged, not as an overcharge.

#### 7. Ranked Explanations

A verdict alone is not an explanation. The engine matches the payment against the table and produces ranked, testable hypotheses, each with a confidence value and the evidence behind it. The codes are:

- **matched other row** — the amount paid equals another printed fare.
- **matched adjacent sitio** — the amount equals a row in the same barangay.
- **matched unit row** — the amount per passenger equals another row's fare.
- **hub link added** — the amount equals a row plus the Poblacion and Terminal link.
- **composed as single hire** — the amount equals two printed legs charged as one hire.
- **discount missed** — the amount equals the undiscounted total.
- **per-passenger double** — a group total was multiplied by the passenger count.
- **solo double** — a solo hire was charged as two passenger fares.
- **rounded up** — a small gap lands on the next coin or five pesos.
- **surcharge added** — the gap matches no row.
- **unlisted place** — no printed row exists for the pair.
- **contract hire** — a direct hire outside the table.
- **unexplained** — no rule matched the amount.

A hypothesis is a statement about the table, not about the driver. "₱50.00 is the fare printed for Puting Bato Centro" is a fact that can be checked against the posting. "The driver overcharged on purpose" is not in the data and is not generated. The engine also names and denies conventions that do not apply locally; for example, it notes that the special or solo trip doubling rule belongs to another city and that Cabadbaran's posting prints no such clause.

#### 8. Route Comparison

When the rider chooses to analyze the ride, the system asks a routing service for the shortest driving route between the first and last recorded breadcrumb, requests alternatives, and keeps the shortest returned route. It then compares the recorded trail with that reference: recorded distance, route distance, straight-line distance between the ends, the difference in kilometres and percent, mean and maximum deviation, the location of the farthest point, the share of the trail within 150 metres of the route, the gap from each trail end to the route end, and the recorded versus the router's time. A trail more than 35% longer than the reference is described as much longer; a trail below 75% of the reference is read as an incomplete recording rather than a shortcut.

The route comparison is diagnostic only. It does not change the expected amount, the status, or the severity. If the routing service is unreachable, the screen says so, shows the recorded distance alone, and still analyzes the evidence it has.

#### 9. Constrained Explanation

The optional explanation layer receives an evidence packet containing the trip, the printed rows, the reconstructed amount, the payment, the difference, the tolerance, the ranked hypotheses, the route comparison, the local clock, the weekday, the part of the day, and both endpoints. It receives seven read-only tools: list the printed rows, find rows with a fare, return the computed assessment, return the ranked hypotheses, return the instrument's provenance, return the route evidence, and return the time context. The model is asked to answer four questions in order: the fare gap, the route against the shortest path, the time of day, and the pickup place, and then to say which fact, if any, explains the gap.

The model runs at a low temperature, with a bounded number of tool rounds and tool calls, and must return a single JSON object with a headline, an explanation, a route reading, a time reading, a most-likely cause code, reasoning bullets, and what-to-check steps. The narrative is accepted only if the headline and explanation are present, the most-likely code is one the engine proposed or "none", the verdict field, when supplied, equals the computed status, and every number in the text matches a number in the packet or a printed row number, within a rounding margin of ±0.51. A rejected or unavailable answer is replaced by the deterministic reading.

#### 10. Deterministic Fallback

The deterministic reading is not a degraded mode; it is the baseline. It is written from the same packet and covers the fare, the route, the time, and the pickup place, so the screen never shows a blank analysis when the provider is unreachable or its answer is rejected. The model can improve the wording of an analysis. It cannot create one, remove one, or change an amount.

### H. Optional Analytics Baseline

The study retains one quantitative model as an optional analytics baseline, not as a pricing source. The backend fits a ridge linear regression on engineered features derived from the fare formula: distance, passenger count, seat units, base fare, per-kilometre rate, billable distance, the base-fare-by-seat term, the per-kilometre-by-distance-by-seat term, and the discount interactions. The fit uses a fixed training, validation, and test split and reports mean absolute error, root mean squared error, and the coefficient of determination.

The baseline has a deliberate caveat. Its labels are generated from the published tariff, so the fit reproduces the tariff or its documented distance benchmark rather than an observed market. It is an analytics artifact: fares are always priced from the published matrix, never from the model. If the study retains an objective on model comparison, this baseline is the model under test, and the comparison is reported as a check on the reproducibility of formula-priced classes. It has no role in the tricycle verdict, where the printed row is the only lawful basis.

### I. Evaluation Plan and Metrics

The evaluation uses a curated corpus rather than an ad hoc set of demonstrations. The corpus has eight parts:

1. **Transcription corpus.** All 66 rows, entered twice by independent coders and reconciled against the source.
2. **Fare-selection corpus.** Every printed row in both directions, plus edge cases: same place, intra-barangay trip, two-ride sum, three-ride sum, ambiguous sitio, no row, pakyaw, out-of-scope point, discounted trip, and multiple passengers.
3. **Distance corpus.** Five to ten reference routes with lengths measured independently, using a second GPS device or a surveyed route length rather than the application itself, including a short trip, a long trip, and a route with weak GPS reception.
4. **Evidence-gate corpus.** Constructed traces for a valid ride, a start-and-stop receipt, a drifting trail, a partial trail, and a trail with missing timestamps.
5. **Verdict corpus.** Each fare-selection case paired with several payments: exact amount, within tolerance, just above tolerance, a missed discount, a doubled fare, another row's fare, and an amount that matches no row.
6. **Narrative corpus.** Model outputs that are correct, that invent a number, that contradict the status, that name an unproposed cause, and that omit a required field.
7. **Route corpus.** Recorded trails compared with the shortest driving route, reported descriptively.
8. **Usability corpus.** Task-based sessions with passengers, covering the five statuses and the receipt's basis line.

Table 3 maps each objective to its procedure, measure, and target. The targets are set before data collection and are reported whether or not they are met.

**Table 3**

*Objectives, Procedures, and Evaluation Measures*

| Objective | Procedure | Measure | Target |
| --- | --- | --- | --- |
| 1. Fare rules and instruments | Dual transcription; reconciliation against the source; legal-status check | Row agreement; number of unresolved discrepancies | 100% agreement after reconciliation; zero unexplained rows |
| 2. Data representation | Traceability audit of every displayed amount | Share of amounts with an instrument, row or formula, and effective date | 100% |
| 3. Place resolution | Curated fixes at exact places, barangay-only points, and multi-fare barangays | Correct place or barangay; correct declaration prompt; correct chosen marker | 100% on exact places; at least 95% overall |
| 4. Fare selection | Full table in both directions plus edge cases | Exact-match accuracy against the expected output | 100% on printed rows; at least 95% on edge cases |
| 5. Recording and evidence gate | Reference routes and constructed traces | Distance error; valid traces admitted; invalid traces refused | At most 5% distance error; 100% correct gate decisions |
| 6. Verdict | Constructed trips and payments compared with an independent implementation; repeated offline runs | Agreement (Cohen's κ); repeatability | κ of at least 0.90; 100% identical repeated results |
| 7. Explainability | Adversarial narrative corpus | Invalid narratives rejected; valid narratives accepted | 100% rejection of invalid; at least 90% acceptance of valid |
| 8. Usability and limits | Task-based sessions; five-status comprehension; SUS (Brooke, 1996) | Task success; comprehension rate; SUS score | At least 80% task success; at least 80% comprehension; SUS of at least 70 |

*Note.* Cohen's κ is used for agreement between the system and the independent implementation because both produce categorical statuses. Distance error is reported as the absolute difference between the recorded and reference lengths divided by the reference length. Latency is reported separately for the quote and verdict, which are local, and for the optional narrative, which depends on a provider.

Usability is measured with the System Usability Scale (Brooke, 1996), a ten-item instrument scored from 0 to 100, together with a task-success checklist and a short comprehension quiz on the five statuses. The scale is reported alongside the task results rather than as a substitute for them.

The participants for the usability study are a purposive sample of [number of passenger participants] passengers who regularly use public transport in Cabadbaran City, with a mix of students, senior citizens, persons with disabilities, and other riders. The study also seeks [number of key informants] key informants from the City Business Permits and Licensing Office or the City Security and Traffic Management Task Force for the instrument validation, if permission is granted. Participation is voluntary, and no participant is asked to identify a driver.

The analysis is descriptive. Continuous measures are reported as means and standard deviations or as medians and ranges when the distribution is skewed. Categorical agreement is reported with Cohen's κ and a confusion matrix. Percentages are reported with the numerator and denominator. The study does not claim statistical generalization from a small usability sample; it reports the observed performance of the artifact and the conditions under which it was observed.

### J. Testing and Verification

Testing proceeds at four levels. Unit and widget tests cover the fare selector, the gazetteer, the service-area locator, the overcharge engine, the evidence gate, the evidence packet, the route comparison, and the receipt card. At the time of writing, the Flutter suite contains 197 tests, including 36 on the fare selector, 32 on the overcharge check, 17 on the route reference, 14 on the gazetteer, and 13 on the service-area locator. The backend suite contains 94 tests, including 24 on the overcharge rules, 11 on the trip analysis contract, 13 on authentication and administration, and 39 on the API surface.

Integration tests exercise the flow from vehicle selection to receipt to verdict, with seeded trips and simulated trails. The offline path is tested by disabling the network and confirming that the quote, the receipt, and the verdict still work. The optional path is tested with a provider key present and absent, and with a provider that returns an invalid narrative. Field tests record real rides on the reference routes and compare the recorded distance with the independent measurement. Adversarial tests feed the guard a narrative with an invented amount, a contradictory verdict, an unproposed cause, and a missing field, and confirm that each is rejected.

The build is also installed on the test device and exercised end to end. A release build is checked for the presence of the required strings and for the absence of a hard-coded provider key. The key is a build-time definition, never a source file. Without a key, the application builds and runs with the rule-based reading only.

### K. Ethical Considerations and Data Privacy

The study processes location data, which is personal data under Republic Act No. 10173, the Data Privacy Act of 2012. The application collects only what the analysis needs: coordinates, timestamps, distance, duration, the resolved origin and destination labels, the selected vehicle, the passenger count, the discount and pakyaw flags, and the optional amount paid. It does not collect names, contact details, driver identities, plate numbers, audio, or video. Trip records are stored locally by default and can be deleted by the rider.

Participation in the field and usability sessions is voluntary and based on informed consent. Participants are told what is recorded, why it is recorded, who can see it, and how to withdraw. They are told that the result is an indicator, not a legal finding, and that the study does not report a driver to an authority. The optional analysis layer is disclosed separately: it sends the recorded endpoints and the evidence packet to a routing service and a language-model provider, and the rider can decline it and still receive the local verdict. No provider key is stored in the application source or in the paper.

The study avoids language that attributes intent. The receipt says "above the printed fare," not "the driver overcharged." The five statuses are described as readings of the table. The study does not publish a trip record that could identify a driver, and it does not present a self-reported payment as verified fact. Permission to conduct the study in the locale is requested from [institution or local government unit] before field data collection.

### L. Development Plan

The work is organized into five sprints that realize the three phases described in Section A. Sprint 0 establishes the knowledge base: the instruments, the 66 rows, the place gazetteer, the boundary overlays, and the legal-status notes. Sprint 1 builds the recording and quote flow: vehicle selection, passenger details, place resolution, the selector, and the live receipt. Sprint 2 builds the payment and verdict flow: the optional paid field, the evidence gate, the expected-amount reconstruction, the five statuses, the severity, and the ranked explanations. Sprint 3 builds the analysis layer: the shortest-route comparison, the evidence packet, the seven tools, the narrative guard, and the deterministic fallback. Sprint 4 builds the evaluation: the curated corpus, the field recordings, the usability sessions, the backend checks, and the documentation of limits.

Each sprint produces a working build, a test report, and a short review note. A sprint is not closed while a test in its scope is failing, unless the failure is recorded as a known limit with a reason. The final deliverable is the application, the data pack, the backend, the test suite, and the evaluation report that supplies the measured results.

### M. Limitations of the Method

The method has limits that the study states in advance. The tricycle analysis covers one city with a complete table; the other eleven local government units in the pack have an instrument title but no published numeric schedule, so the findings do not establish performance for their fares. Within Cabadbaran, only the places and pairs that the printed rows use can be priced; a trip with no printed row returns no amount. The road-class analysis uses national guides and a distance-based formula, which is a different geometry from the closed tricycle table.

The amount paid is self-reported. The system cannot detect a false report, and a false report produces a false verdict. The evidence gate establishes that a trail is consistent with a ride, not that the reported payment is true. Place precision also has a floor: four labels are survey-grade, fifty resolve at barangay level, and a mis-declared sitio can look like an overcharge. The constructed test corpus cannot cover every real combination of place, trail, and payment, and field recordings are limited by device, weather, and traffic.

The optional route comparison and narrative depend on external services. A provider outage does not affect the local verdict, but it does remove the route reading and the model-written prose. The instrument itself is time-bound: the ordinance contains a sunset clause, and a future posting or judicial action could change the operative schedule. The study cites the 17 July 2026 posting and records its provisional status.

Two implementation limits are known and are treated as hardening items rather than as solved problems. First, the receipt's overcharge card applies the evidence gate, but the analysis window opened from the receipt can still accept a typed amount and recompute the verdict without re-running the gate. Second, the backend's HTTP overcharge endpoint assumes that the stored trip came from a real recording; a batch run must filter on the breadcrumb count before treating a verdict as a measurement. The study reports both limits and does not claim that either path is fully gated.

Finally, the study does not produce a legal determination. It reports the relationship between a payment and a published row. It does not decide whether a driver violated a law, and it does not replace the ordinance, the local government's enforcement process, or the remedies available to either party.

---

## Optional Reference Addendum

The following entries support citations introduced in Chapters I–III. They are additive: the existing reference entries should remain unchanged. Verify each bibliographic detail against the source before final submission, especially the exact titles and dates of the legal instruments.

### Additional Academic Sources

Brooke, J. (1996). SUS: A "quick and dirty" usability scale. In P. W. Jordan, B. Thomas, B. A. Weerdmeester, & I. L. McClelland (Eds.), *Usability evaluation in industry* (pp. 189–194). Taylor & Francis.

Hevner, A. R., March, S. T., Park, J., & Ram, S. (2004). Design science in information systems research. *MIS Quarterly, 28*(1), 75–105. https://doi.org/10.2307/25148625

Ji, Z., Lee, N., Frieske, R., Yu, T., Su, D., Xu, Y., Ishii, E., Bang, Y. J., Madotto, A., & Fung, P. (2023). Survey of hallucination in natural language generation. *ACM Computing Surveys, 55*(12), Article 248. https://doi.org/10.1145/3571730

Lewis, P., Perez, E., Piktus, A., Petroni, F., Karpukhin, V., Goyal, N., Küttler, H., Lewis, M., Yih, W., Rocktäschel, T., Riedel, S., & Kiela, D. (2020). Retrieval-augmented generation for knowledge-intensive NLP tasks. *Advances in Neural Information Processing Systems, 33*, 9459–9474.

Schwaber, K., & Sutherland, J. (2020). *The Scrum Guide: The definitive guide to Scrum: The rules of the game*. Scrum.org.

Welch, G., & Bishop, G. (2006). *An introduction to the Kalman filter* (Technical Report TR 95-041). University of North Carolina at Chapel Hill.

Yao, S., Zhao, J., Yu, D., Du, N., Shafran, I., Narasimhan, K., & Cao, Y. (2023). ReAct: Synergizing reasoning and acting in language models. In *Proceedings of the 11th International Conference on Learning Representations* (ICLR 2023).

### Primary Legal and Regulatory Sources

Cabadbaran City. (2020). *Special City Ordinance No. 2020-012: Emergency provisional tricycle-for-hire fare matrix.*

Cabadbaran City Security and Traffic Management Task Force. (2026, July 17). *Tricycle-for-hire fare matrix posting.*

Land Transportation Franchising and Regulatory Board. (2026). *General fare guides for public utility jeepneys, UV Express, and provincial buses* (effective 28 September 2026).

Republic Act No. 9442. (2007). *An Act Amending Republic Act No. 7277, otherwise known as the “Magna Carta for Disabled Persons,” and for Other Purposes.*

Republic Act No. 9994. (2010). *Expanded Senior Citizens Act of 2010.*

Republic Act No. 10173. (2012). *Data Privacy Act of 2012.*

Republic Act No. 10754. (2016). *An Act Expanding the Benefits and Privileges of Persons with Disability.*

Republic Act No. 11314. (2019). *Student Fare Discount Act.*

Sangguniang Panlalawigan of Agusan del Norte. (2026, October 6). *Resolution No. 432-2026.*
