# Insertion Brief — Revised Chapters I–III

> **Status (18 November 2026): applied.** The finished file is
> `C:\Users\caloy\Downloads\IT_109_Mulato-Yangao-Sandigan_revised.docx` (also in
> `docs\paper\`, with a PDF preview). The original `.docx` is untouched. This
> brief is retained as the change record and as instructions for any later pass.

**Target file:** `C:\Users\caloy\Downloads\IT_109_Mulato-Yangao-Sandigan_completed.docx`
**Seed file:** `C:\Users\caloy\StudioProjects\FareFair\docs\paper\FAREFAIR_CH1-3_REVISED_SEED.md`
**Prepared:** 18 November 2026

This brief tells an editor (Claude or a person) exactly what to replace, what to leave alone, and how to check the result. Read it before touching the `.docx`.

---

## 1. What the edit is allowed to change

Replace three blocks only:

1. **All of Chapter I**, starting at the paragraph “CHAPTER l” (the original uses a lowercase L) and ending immediately before the paragraph “CHAPTER IV”. This block includes the old chapter title, the researchers’ names, and the one-paragraph abstract that begins “A system that detects possible fare overcharging…”; the seed supplies replacements for all of them. Do not also replace the abstract a second time.
2. **All of Chapter II**, which falls inside the same range.
3. **All of Chapter III**, which ends immediately before “CHAPTER IV”.

Append the **Optional Reference Addendum** at the end of the existing REFERENCES section. Do not rewrite, reorder, or delete any existing reference entry.

If the approved title changes, update the title paragraph at the top of Chapter I so that it matches the title used in the seed. There is no separate cover-page title in the current file.

Before any edit, save a backup copy of the original `.docx` (for example, `IT_109_Mulato-Yangao-Sandigan_backup.docx`). Work on the copy, not on the only original.

## 2. What the edit must not change

- The existing image, header and footer content, and the document’s overall formatting. The researchers’ names must remain exactly as they are; the seed repeats them, so verify the spelling.
- Chapter IV, Chapter V, and Chapter VI, including their headings, paragraphs, tables, and placeholders.
- The existing reference entries and their order.
- The footer, page size, margins, fonts, line spacing, and paragraph styles.
- The existing image in the document.
- **Do not add any figure.** The existing “Figure 1” in Chapter IV must remain Figure 1.
- **Do not add any table beyond the three in the seed.** The existing Table 4, Table 5, and Table 6 in Chapter IV must keep their numbers.

## 3. Formatting rules

- Use **Heading 1** for “CHAPTER I”, “CHAPTER II”, “CHAPTER III”, and for the chapter titles.
- Use **Heading 2** for the Roman-numeral sections in Chapter I and for the major divisions of Chapters II and III, such as “REVIEW OF RELATED LITERATURE AND STUDIES”, “METHODOLOGY”, “Related Literature”, and “Conceptual Framework”.
- Use **Heading 3** for the lettered sections (`A.`, `B.`, `C.`, …) and for the named topics in Chapter II.
- Use **Heading 4**, or bold body text if the template stops at Heading 3, for the numbered procedures in Chapter III, Section G (`1. Place Resolution`, and so on). Do not turn them into a numbered list that Word will renumber automatically.
- Keep the paper’s existing body font, size, spacing, and justification. Do not import Markdown styling into the document.
- Keep the peso sign `₱`, the en dash `–`, and the multiplication sign `×` where the seed uses them.
- Table captions go **above** the table, in the paper’s existing caption style: `Table 1`, then the italic title on the next line. Notes go **below** the table, in the existing note style.
- Do not use footnotes, text boxes, or comments.
- Keep the seeded three tables as Word tables, not as plain-text pipe tables.
- Use “CHAPTER I”, not the original “CHAPTER l”.

## 4. Table and figure numbering

The seed uses exactly three tables:

| Number | Location | Title |
| --- | --- | --- |
| Table 1 | Chapter I, Section C | Comparison of Reviewed Approaches |
| Table 2 | Chapter II, Synthesis | Requirements Matrix for the Reviewed Work |
| Table 3 | Chapter III, Section I | Objectives, Procedures, and Evaluation Measures |

Do not insert, split, or merge tables. If an editor believes a table is needed elsewhere, it must be converted to a bulleted list instead, so that the downstream numbering survives.

The seed deliberately adds no figures. Chapter IV’s existing Figure 1 therefore remains the only Figure 1.

## 5. Citation and reference rules

The seed keeps all twelve existing sources cited: Feng et al. (2022), Gill et al. (2025), Hu et al. (2024), Huang (2023), Li et al. (2023), Liu and Jiang (2022), Liu et al. (2024), Rathore et al. (2024), Sebastian and Joseph (2023), Singh and Gill (2023), Wan et al. (2022), and Xia et al. (2023).

It introduces additional citations that are supplied in the seed’s **Optional Reference Addendum**. Append those entries after the last existing reference, under two subheadings:

- **Additional Academic Sources**
- **Primary Legal and Regulatory Sources**

Insert only the two subheadings and the entries. Omit the addendum’s explanatory sentence that begins “The following entries support citations…”. Match the existing reference formatting, including the hanging indent and the italics used for titles. Use the same heading level as the existing REFERENCES heading for the addendum, and one level below for the two subgroupings.

Do not change the existing entries. If the adviser does not allow new references, remove the sentences that cite the addendum sources rather than leaving dangling citations. The affected citations are Hevner et al. (2004), Ji et al. (2023), Lewis et al. (2020), Schwaber and Sutherland (2020), Welch and Bishop (2006), Yao et al. (2023), and Brooke (1996).

Verify every legal citation against the source document before submission. The seed gives the instrument numbers and dates used by the current codebase, but the final paper must match the official text.

## 6. Integrity rules for the editor

- **Do not invent results.** The seed contains targets and procedures, not findings. Chapter IV is where measured results belong.
- **Do not fill bracketed placeholders** such as `[device model]`, `[date range]`, `[number of passenger participants]`, or `[institution or local government unit]`. Leave them visibly bracketed for the researchers to complete.
- **Do not convert proposed work into accomplished work.** The seed distinguishes what the build implements from what the study evaluates. Preserve that distinction.
- **Do not strengthen claims.** Keep “may,” “is intended to,” and “the study evaluates” where they appear.
- **Do not name or quote code identifiers** in the prose unless the seed already does. The paper is for an academic panel, not a code review.
- **Do not add screenshots** to Chapters I–III. Screenshots belong in Chapter IV.
- **Do not change the five status names**: compliant, overcharged, undercharged, not covered, contract.
- **Do not call the result proof of misconduct.** It is an indicator.

### 6.1 Additional editor notes

- **Length.** The seed is about 12,900 words, roughly three times the original Chapters I–III, because it documents the behavior of the current build rather than a short prototype. If the adviser expects the original length, condense by merging repeated explanations in Chapter I, Section D and in Chapter II's research-gap section, and by shortening the procedure descriptions in Chapter III, Section G. Do not remove the three tables, the five statuses, or the evidence-gate paragraph.
- **Abstract results.** The seeded abstract states the purpose, method, and evaluation but contains no findings. After Chapter IV is finalized, add one or two sentences with the measured results. Do not invent them now.
- **Test counts.** The seed cites 197 Flutter tests and 94 backend tests because those are the counts in the current repository. Re-run the suites before final submission and update the numbers if they change.
- **List numbering.** The functional requirements and the non-functional requirements are two separate numbered lists. Restart numbering at 1 for the non-functional list; do not let Word continue from 13.
- **Status names in prose.** Use "not covered" in running text and reserve `not_covered` for any table or code reference. The paper should read as prose, not as an API.
- **No software identifiers in the body.** The seed mentions one file path only in Chapter III, Section E, to establish that the app and the backend share the asset. Keep it, but do not add more code paths to the chapters.
- **Template-specific sections.** If your template requires a locale map, ask the adviser whether it can be unnumbered or placed in an appendix; adding a numbered figure inside Chapters I–III would shift Chapter IV’s Figure 1. If your template requires a Definition of Terms, add a short unnumbered list at the end of Chapter I and do not add a table.

## 7. Post-edit verification checklist

Run these checks after the edit and report the result:

1. The document still opens without a repair prompt.
2. Chapter IV still begins with the exact heading “CHAPTER IV”.
3. Chapter V and Chapter VI headings are unchanged.
4. Table 4, Table 5, and Table 6 are still numbered 4, 5, and 6.
5. Figure 1 is still the only figure and is still in Chapter IV.
6. The replaced chapters contain exactly three tables, numbered 1–3.
7. Every in-text citation has a matching reference entry.
8. The abstract before Chapter I is the new one, not the old machine-learning sentence.
9. The replaced chapters do not present an embedded ONNX model, a four-model comparison, or XGBoost as the study's own method. Names such as Linear Regression, Decision Tree, and Random Forest may appear only when summarizing the reviewed literature or the optional baseline in Chapter III, Section H.
10. The peso amounts and the 66-row description match the seed.
11. The document’s page count and font rendering were not disturbed.
12. The researchers’ names are unchanged and correctly spelled, and no existing image or footer was disturbed.

## 8. Downstream conflicts that must be addressed before submission

The user asked not to touch Chapters IV–VI. That is respected here. However, the old Chapters IV–VI describe the previous build, which used an embedded ONNX model and did not collect the amount paid. The revised Chapters I–III describe the current build, which reconstructs the fare from printed rows and does collect the amount paid. The following sentences will therefore contradict the revised chapters. They should be revised in a later pass, with the researchers’ approval.

### Chapter IV

- **Section A, selected objective.** It says the partial implementation covers “Specific Objective 3” and part of “Objective 4.” The revised objectives are: 1 instruments, 2 data representation, 3 place resolution, 4 fare selection, 5 recording and evidence gate, 6 verdict, 7 evaluation, 8 usability. The mapping must be rewritten.
- **Section B, pending work.** It says the actual fare paid is not collected, the comparison is not implemented, the result categories are not implemented, and the four models are not compared. The current build does collect the paid amount, compares it, and produces five statuses. The remaining true gaps are the optional analytics baseline as a reported model comparison, rider-facing cross-trip analysis, and field validation. Rewrite the paragraph around those.
- **Figure 1, data flow.** It shows an embedded ONNX model returning an expected fare. That component no longer exists. The figure must be redrawn as: place resolution → printed-row selection → receipt with basis rows → evidence gate → rebuilt expected amount → verdict → optional route comparison and constrained reading.
- **Table 5, “Estimated Fare Tests on the Device.”** It compares a “matrix fare” with an “app estimate.” The app no longer estimates. Replace the columns with the printed expected amount, the independently computed expected amount, the difference, and the result; or repurpose the table for distance tests.
- **Table 6, “Candidate Model Comparison on Test Data.”** It lists Linear Regression, Decision Tree, Random Forest, and XGBoost. Only the ridge linear-regression baseline exists, and it is an analytics artifact. Either delete the table or convert it to a single-baseline table and state its caveat.
- **Section D, discussion.** It says the results “do not yet show whether FareFair can detect overcharging.” The current build can produce a verdict. Rewrite the discussion around the new test corpus.
- **Section E, limitations.** It says the prototype does not collect the paid amount, embeds only one model, trains on fare-matrix data, and accepts terrain, passenger count, special-hire, and night-travel inputs. The current build collects the paid amount, embeds no fare model, does not train on tariff data in the app, and does not use terrain or night travel as fare inputs. Passenger count, discount, and pakyaw are in scope. Rewrite.

### Chapter V

- The conclusion says the general objective is not achieved because the paid amount is not collected, no tolerance rule is applied, and the four models are not compared. That is no longer accurate. Rewrite the conclusion around the evaluated artifact, the measured agreement, and the limits that remain.

### Chapter VI

- The recommendations say to add the paid-fare entry, remove the situational inputs, train and compare four models, and set a tolerance from the selected model’s error. These are obsolete. Replace them with: field validation across more routes and devices; extension to other LGUs with published schedules; a server-side mirror of the evidence gate; re-running the gate in the analysis window; privacy review of the optional provider path; and a key-management plan.

## 9. Why the paper no longer uses machine learning to price the fare

This section is for the researchers and the adviser, not for insertion into the paper.

The original framing treated the expected fare as a regression target. The current source code shows why that is not defensible for the Cabadbaran tricycle table. The operative instrument is a closed per-route table, not a distance formula. Its succeeding-kilometre rate is zero. A model trained on the table can reproduce the rows it has seen, but for a pair the table does not print it will still return a number, and that number has no legal basis. Using the model’s output as the reference would also make the overcharge check circular: the app would compare a payment with its own estimate rather than with the ordinance.

The revised design keeps machine learning in two bounded roles. First, the backend retains a ridge linear-regression baseline as an analytics check on formula-priced classes; it is never used to price a tricycle ride. Second, the language-model layer explains an already-computed verdict and is constrained by a numeric allowlist and a hard fallback. This preserves a legitimate machine-learning component without making the model the pricing authority.

If the adviser requires “machine learning” in the title, use the fallback title in the seed’s front matter and retain Chapter III, Section H. The paper can then claim a model-comparison component while being explicit that the model is not the fare source. If the adviser requires the original four-model comparison, it would have to be reframed as an analytics exercise on formula-priced classes; it could not be used as the source of a tricycle fare.

## 10. Paste-ready instruction for Claude

> You are editing a completed capstone paper in Microsoft Word. Two files are attached: the paper `.docx` and the seed markdown file. Replace only Chapters I–III with the seed text, following the insertion brief exactly. The old abstract, title, and researchers’ names sit inside that block; the seed supplies their replacements, so do not replace the abstract twice.
>
> Do not modify the existing image, header, footer, document styles, Chapters IV–VI, the existing reference entries, Table 4, Table 5, Table 6, or Figure 1. Do not add figures. Keep exactly three tables in the replaced chapters, numbered 1–3. Append the seed’s optional reference addendum after the last existing reference without altering the existing entries.
>
> Preserve the paper’s fonts, margins, spacing, heading styles, and table style. Use Heading 1 for chapter headings, Heading 2 for the Roman-numeral sections and the major divisions, Heading 3 for the lettered sections, and Heading 4 (or bold body text) for the numbered procedures in Chapter III. Keep the peso sign and en dashes. Leave every bracketed placeholder visible; do not invent data.
>
> After editing, report: (a) what was replaced, (b) the final heading outline, (c) confirmation that Chapter IV still begins with “CHAPTER IV” and that Tables 4–6 and Figure 1 are unchanged, (d) any citation without a reference entry, and (e) a list of remaining contradictions in Chapters IV–VI. Do not fix those contradictions unless I ask.
