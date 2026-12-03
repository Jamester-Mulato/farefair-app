"""Build the final Selected RRL Abstracts PDF for FareFair.

Keeps entries 1-6, replaces 7 with Wan et al. (2022), and removes the former
8 (Osswald et al., 2014) and 9 (Han et al., 2022).

Run:  ml\\.venv\\Scripts\\python.exe docs\\paper\\build_rrl_pdf.py
"""

from reportlab.lib.enums import TA_CENTER, TA_JUSTIFY, TA_RIGHT
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle
from reportlab.lib.units import mm
from reportlab.lib.colors import HexColor
from reportlab.platypus import (
    BaseDocTemplate,
    Frame,
    PageTemplate,
    Paragraph,
    Spacer,
    PageBreak,
    KeepTogether,
)

OUT = r"C:\Users\caloy\Downloads\FAREFAIR_SELECTED_RRL_ABSTRACTS_FINAL.pdf"

INK = HexColor("#15211d")
MUTED = HexColor("#5b6660")
RULE = HexColor("#c9d2ca")

PAGE_W, PAGE_H = A4
MARGIN_X = 24 * mm
MARGIN_TOP = 22 * mm
MARGIN_BOTTOM = 22 * mm

styles = {
    "kicker": ParagraphStyle(
        "kicker",
        fontName="Helvetica-Bold",
        fontSize=8.5,
        leading=11,
        textColor=MUTED,
        spaceAfter=6,
        alignment=TA_CENTER,
    ),
    "title": ParagraphStyle(
        "title",
        fontName="Times-Bold",
        fontSize=21,
        leading=26,
        textColor=INK,
        alignment=TA_CENTER,
        spaceAfter=8,
    ),
    "subtitle": ParagraphStyle(
        "subtitle",
        fontName="Times-Italic",
        fontSize=13,
        leading=17,
        textColor=INK,
        alignment=TA_CENTER,
        spaceAfter=18,
    ),
    "meta": ParagraphStyle(
        "meta",
        fontName="Helvetica",
        fontSize=9,
        leading=12,
        textColor=MUTED,
        alignment=TA_CENTER,
        spaceAfter=4,
    ),
    "body": ParagraphStyle(
        "body",
        fontName="Times-Roman",
        fontSize=11,
        leading=15.5,
        textColor=INK,
        alignment=TA_JUSTIFY,
    ),
    "note": ParagraphStyle(
        "note",
        fontName="Times-Roman",
        fontSize=10,
        leading=14.5,
        textColor=INK,
        alignment=TA_JUSTIFY,
        spaceBefore=4,
        spaceAfter=8,
    ),
    "h2": ParagraphStyle(
        "h2",
        fontName="Helvetica-Bold",
        fontSize=10,
        leading=13,
        textColor=MUTED,
        spaceBefore=14,
        spaceAfter=6,
    ),
    "tocItem": ParagraphStyle(
        "tocItem",
        fontName="Times-Roman",
        fontSize=11,
        leading=17,
        textColor=INK,
    ),
    "entryHead": ParagraphStyle(
        "entryHead",
        fontName="Times-Bold",
        fontSize=13,
        leading=16.5,
        textColor=INK,
        spaceBefore=0,
        spaceAfter=3,
    ),
    "citation": ParagraphStyle(
        "citation",
        fontName="Times-Roman",
        fontSize=9.5,
        leading=13,
        textColor=HexColor("#33413a"),
        leftIndent=14,
        firstLineIndent=-14,
        spaceAfter=10,
    ),
    "label": ParagraphStyle(
        "label",
        fontName="Helvetica-Bold",
        fontSize=8.5,
        leading=11,
        textColor=MUTED,
        spaceAfter=3,
    ),
    "summary": ParagraphStyle(
        "summary",
        fontName="Times-Roman",
        fontSize=10.8,
        leading=15.2,
        textColor=INK,
        alignment=TA_JUSTIFY,
        spaceAfter=18,
    ),
}

ENTRIES = [
    {
        "heading": "1. Pizarro et al. (2025) — TC-TRISSEA",
        "citation": (
            "Pizarro, J. B., Gumabay, M. V. N., &amp; Gumarang, S. G. (2025). "
            "TC-TRISSEA (Tuguegarao City Tricycle Riders Information, Security and "
            "Satisfaction Enhancement App): A proposed mobile app for tricycle "
            "commuters of Tuguegarao City. <i>International Journal of Innovative "
            "Technology and Exploring Engineering, 14</i>(6), 1–14. "
            "https://doi.org/10.35940/ijitee.D1076.14060525"
        ),
        "summary": (
            "This study developed TC-TRISSEA, a mobile application intended to improve "
            "tricycle commuters’ safety, satisfaction, and service experience in "
            "Tuguegarao City. The researchers used an exploratory sequential "
            "mixed-methods design, first interviewing commuters and drivers and then "
            "surveying 90 participants. Ten IT experts also assessed the application "
            "against ISO 25010 software-quality standards. The study identified "
            "dissatisfaction involving safety, fare payment, and driver conduct. The "
            "application addressed these concerns through features such as real-time "
            "tracking, commuter feedback, and QR-based driver-profile verification. The "
            "researchers reported favorable expert assessments and improvements in "
            "commuter safety and satisfaction. The study is relevant to FareFair as a "
            "Philippine tricycle-focused mobile application precedent, although its "
            "central functions concern commuter information and accountability rather "
            "than post-trip fare reconstruction from GPS evidence."
        ),
    },
    {
        "heading": "2. Narag et al. (2025) — Fare bargaining in Tuguegarao City",
        "citation": (
            "Narag, D. A. B., Abeya, R. F., Pascua, J. R., &amp; Tuppil, M. J. A. (2025). "
            "Negotiating navigations: A comprehensive analysis of the bargaining "
            "practices in a component city’s fare system. <i>International Journal of "
            "Social Sciences and Management Review, 8</i>(5), 46–68. "
            "https://doi.org/10.37602/IJSSMR.2025.8505"
        ),
        "summary": (
            "This qualitative study examined fare bargaining between tricycle drivers "
            "and commuters in Tuguegarao City in light of Ordinance No. 50-09-2022, "
            "which limits bargaining to specified nighttime hours and regulates "
            "additional-distance charges. Through informal interviews, the researchers "
            "identified themes involving fare flexibility, how bargaining begins, "
            "stakeholder attitudes, and perceived fairness. The findings indicate that "
            "bargaining continued beyond the hours permitted by the ordinance and that "
            "commuters and drivers experienced uncertainty around the fare process. The "
            "authors recommended policy measures, clearer conduct rules, and "
            "reconsideration of the fare structure. This study supports FareFair’s focus "
            "on commuter awareness and the practical difficulty of understanding local "
            "fare rules, while providing a Philippine context rather than a technical "
            "fare-evaluation method."
        ),
    },
    {
        "heading": "3. Palma et al. (2025) — Electronic fare meters for tricycle drivers",
        "citation": (
            "Palma, C. S., Perez, M. P., Padama, S. R., Catahan, J. P. G., &amp; "
            "Balaria, F. E. (2025). Economic suitability of electronic fare meters for "
            "tricycle drivers in Cabanatuan City. <i>International Journal of Advanced "
            "Engineering, Management and Science, 11</i>(1), 160–166. "
            "https://doi.org/10.22161/ijaems.111.11"
        ),
        "summary": (
            "This descriptive study investigated whether electronic fare meters would be "
            "economically suitable for tricycle drivers in Cabanatuan City, Philippines. "
            "Using stratified random sampling and a researcher-developed questionnaire, "
            "the study examined drivers’ operating conditions and views about fare-meter "
            "adoption. Drivers generally used distance-based fares, but opinions about "
            "electronic meters included both potential advantages and concerns. "
            "Respondents associated the technology with fairer fares, improved passenger "
            "trust, and easier fare collection, while also raising concerns about initial "
            "costs and possible reductions or fluctuations in income. The authors "
            "concluded that fare meters may offer operational and economic benefits if "
            "affordability and driver concerns are addressed. The study is directly "
            "relevant to FareFair’s tricycle fare-transparency context, although it "
            "evaluates driver perceptions of meters rather than a passenger-side "
            "post-trip fare assessment."
        ),
    },
    {
        "heading": "4. Wang (2026) — Fare estimation discrepancies",
        "citation": (
            "Wang, T. (2026). From meter to algorithm: An empirical analysis of fare "
            "estimation discrepancies on ride-hailing platforms. <i>Studies in Social "
            "Science Research, 7</i>(4), 1–16. https://doi.org/10.22158/sssr.v7n4p1"
        ),
        "summary": (
            "This empirical study investigated differences between estimated fares and "
            "final fares in conventional taxi and app-based ride-hailing services. The "
            "researcher collected paired observations by sending researchers on trips "
            "between fixed origin–destination pairs and compared fare estimates with "
            "amounts ultimately paid. The results showed that taxi fare estimates "
            "exceeded actual paid fares by 5.4%, while ride-hailing platform estimates "
            "did not differ significantly from the final amounts paid in the observed "
            "trips. The study discusses these discrepancies in relation to information "
            "asymmetry and platform fare practices. It is relevant to FareFair because it "
            "directly examines the relationship between an estimated fare and the amount "
            "paid by a passenger. Its setting and sample are limited, however, and it "
            "does not evaluate local tricycle ordinances or GPS route anomalies."
        ),
    },
    {
        "heading": "5. Hu et al. (2024) — TAPS taxi spatial anomaly detection",
        "citation": (
            "Hu, W., Li, M., Kwan, M.-P., Luo, H., &amp; Chen, B. (2024). Real-time taxi "
            "spatial anomaly detection based on vehicle trajectory prediction. <i>Travel "
            "Behaviour and Society, 34</i>, Article 100698. "
            "https://doi.org/10.1016/j.tbs.2023.100698"
        ),
        "summary": (
            "This study introduced TAPS, a taxi-trajectory anomaly-detection framework "
            "designed to identify unusual spatial movements that may indicate detours. "
            "The approach trains a vehicle-location prediction model using recommended "
            "routes from a navigation platform, then compares observed taxi movement with "
            "predicted next locations during the trip. The framework was designed to "
            "address limitations of methods that depend heavily on large historical "
            "trajectory datasets or simple spatial-distance comparisons. The authors "
            "evaluated the approach through a case study and reported that the "
            "trajectory-prediction component could predict next locations with "
            "approximately 80% accuracy. TAPS is relevant to FareFair’s use of GPS route "
            "information to contextualize a completed trip. However, it was designed for "
            "taxi trajectory monitoring and does not itself determine whether a passenger "
            "paid more than the legally applicable fare."
        ),
    },
    {
        "heading": "6. Alagano et al. (2025) — Tricycle fare-ordinance knowledge and compliance",
        "citation": (
            "Alagano, R. D., Bayogna, K.-J. B., Camacam, C. N., Mari, A. G., Norberte, "
            "Q. J. P., Raros, K. R. B., &amp; Ollier, K. C. C. (2025). Regulatory "
            "knowledge and compliance of tricycle drivers/operators with Municipal Fare "
            "Ordinance No. 2021-05-10 in Solano, Nueva Vizcaya, Philippines. In <i>2025 "
            "IEEE 17th International Conference on HNICEM</i>. "
            "https://doi.org/10.1109/HNICEM69498.2025.11569293"
        ),
        "summary": (
            "This descriptive-correlational study examined how well tricycle drivers and "
            "operators in Solano, Nueva Vizcaya understood and followed Municipal "
            "Ordinance No. 2021-05-10. The ordinance covers fare rates, negotiated "
            "special-trip fares, operating rules, fare-schedule posting, and penalties. "
            "Survey data were gathered from 130 drivers and operators using a validated "
            "questionnaire. The findings indicated advanced knowledge of the ordinance "
            "and generally compliant practices, with stronger results for fare and "
            "negotiated-fare provisions than for certain health and safety requirements. "
            "The researchers also found a significant positive relationship between "
            "regulatory knowledge and compliance. The study is relevant to FareFair "
            "because it demonstrates the role of local fare ordinances and regulatory "
            "awareness in tricycle operations in the Philippines. It does not develop a "
            "fare-computation or GPS-based commuter application."
        ),
    },
    {
        "heading": "7. Wan et al. (2022) — Taxi detour detection with iBAT and DTW",
        "citation": (
            "Wan, J., Yang, P., Zhang, W., Cheng, Y., Cai, R., &amp; Liu, Z. (2022). A "
            "taxi detour trajectory detection model based on iBAT and DTW algorithm. "
            "<i>Electronic Research Archive, 30</i>(12), 4507–4529. "
            "https://doi.org/10.3934/era.2022229"
        ),
        "summary": (
            "This study proposed a taxi detour trajectory detection framework that "
            "identifies detour fraud at the microscopic level from GPS trajectory data "
            "and analyses the characteristics of detouring trajectories through "
            "microscopic motion traits. The authors argued that deviation from normal "
            "driving trajectories can support automatic detour detection for an off-site "
            "taxi supervision platform, and that tourists unfamiliar with city roads are "
            "especially vulnerable to detours. Addressing limitations of the "
            "isolation-Based Anomalous Trajectory (iBAT) algorithm, the paper compared "
            "three variants — iBAT alone, iBAT combined with Dynamic Time Warping (DTW), "
            "and iBAT + DTW incorporating driving distance and time. Case studies on taxi "
            "trajectory data from Nanjing showed that the proposed method outperformed the "
            "alternatives, with a false positive rate of only 1.64%. The work is relevant "
            "to FareFair because it supplies a route-comparison method for distinguishing "
            "a genuine detour from ordinary variation, which is the route evidence "
            "FareFair draws on when explaining a fare gap. It remains a taxi detection "
            "method: it does not compute fares or interpret local fare ordinances."
        ),
    },
]

TOC = [e["heading"] for e in ENTRIES]


def footer(canvas, doc):
    canvas.saveState()
    canvas.setStrokeColor(RULE)
    canvas.setLineWidth(0.5)
    canvas.line(MARGIN_X, MARGIN_BOTTOM - 6 * mm, PAGE_W - MARGIN_X, MARGIN_BOTTOM - 6 * mm)
    canvas.setFont("Helvetica", 7.5)
    canvas.setFillColor(MUTED)
    canvas.drawString(MARGIN_X, MARGIN_BOTTOM - 11 * mm, "FareFair · Selected RRL Abstracts")
    canvas.drawRightString(
        PAGE_W - MARGIN_X, MARGIN_BOTTOM - 11 * mm, f"{doc.page}"
    )
    canvas.restoreState()


def build():
    doc = BaseDocTemplate(
        OUT,
        pagesize=A4,
        leftMargin=MARGIN_X,
        rightMargin=MARGIN_X,
        topMargin=MARGIN_TOP,
        bottomMargin=MARGIN_BOTTOM,
        title="FareFair — Selected RRL Abstracts (Final)",
        author="FareFair study",
        subject="Review of Related Literature — abstract summaries",
    )
    frame = Frame(
        MARGIN_X,
        MARGIN_BOTTOM,
        PAGE_W - 2 * MARGIN_X,
        PAGE_H - MARGIN_TOP - MARGIN_BOTTOM,
        id="body",
    )
    doc.addPageTemplates([PageTemplate(id="page", frames=[frame], onPage=footer)])

    story = []

    # Title page
    story.append(Spacer(1, 26 * mm))
    story.append(Paragraph("SELECTED REVIEW OF RELATED LITERATURE AND STUDIES", styles["kicker"]))
    story.append(Paragraph("Abstracts and Abstract Summaries", styles["kicker"]))
    story.append(Spacer(1, 6 * mm))
    story.append(
        Paragraph(
            "FareFair: An AI-Assisted Fare Transparency System for Commuter "
            "Awareness of Tricycle Overcharging",
            styles["title"],
        )
    )
    story.append(Paragraph("Final compilation · 27 November 2026", styles["subtitle"]))
    story.append(Spacer(1, 4 * mm))
    story.append(Paragraph("Seven selected sources · entries 1–7", styles["meta"]))
    story.append(Spacer(1, 14 * mm))
    story.append(
        Paragraph(
            "<b>Revision note.</b> This final compilation keeps entries 1–6, replaces the "
            "former item 7 with Wan et al. (2022) on taxi detour detection using iBAT and "
            "DTW, and removes the former items 8 and 9. The entries below are concise "
            "paraphrased summaries of the published abstracts, not verbatim reproductions.",
            styles["note"],
        )
    )
    story.append(
        Paragraph(
            "<b>Selection note.</b> The set now moves from the Philippine tricycle fare "
            "context (1, 2, 3, 6) to the estimated-versus-paid fare question (4) and to "
            "GPS-based route analysis (5, 7). Wan et al. was preferred over the former "
            "item 7 because FareFair needs a concrete detour-detection precedent for its "
            "route evidence, whereas the earlier paper addressed interpretability in "
            "bike-sharing operations. All seven sources are peer-reviewed.",
            styles["note"],
        )
    )
    story.append(PageBreak())

    # Contents
    story.append(Paragraph("CONTENTS", styles["h2"]))
    story.append(Spacer(1, 2 * mm))
    for item in TOC:
        story.append(Paragraph(item, styles["tocItem"]))
    story.append(Spacer(1, 8 * mm))
    story.append(
        Paragraph(
            "The selection covers Philippine tricycle fare transparency and ordinance "
            "awareness, estimated-versus-paid fare comparison, GPS trajectory and detour "
            "anomaly detection, and the passenger-facing fare-review workflow that "
            "FareFair extends with plain-language explanations.",
            styles["body"],
        )
    )
    story.append(PageBreak())

    # Entries
    for i, entry in enumerate(ENTRIES):
        story.append(
            KeepTogether(
                [
                    Paragraph(entry["heading"], styles["entryHead"]),
                    Paragraph(entry["citation"], styles["citation"]),
                ]
            )
        )
        story.append(Paragraph("ABSTRACT SUMMARY", styles["label"]))
        story.append(Paragraph(entry["summary"], styles["summary"]))

    doc.build(story)
    print("wrote", OUT)


if __name__ == "__main__":
    build()
