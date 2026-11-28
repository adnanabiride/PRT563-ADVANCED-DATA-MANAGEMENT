# PRT563 Assessment 4 – Group 2: The Industry School in Neo4j

Migration of the Assessment 2 SQLite database of The Industry School (26 tables, 600 rows) to Neo4j, with four
Cypher query use cases and two Graph Data Science (GDS) analyses. The report is submitted separately as a Word
document; every script it mentions is in this repository.

**Tested on** Neo4j Desktop 2.2.1 with Neo4j 2026.09.0 (Cypher 25) and Graph Data Science 2026.09.0, on 14 October 2026:
every result matched `supplementary/EXPECTED_RESULTS.md` (screenshots in `supplementary/run_evidence/`). The scripts
also run on Neo4j 5.9 or later with GDS 2.x.

**Group 2:** Cynthia Ebele Ikegbunam (group leader), Md Adnan Abir, Chepngenoh S Chepkwony, Najmus Sakeeb.

## Contents

| Path | Purpose |
|---|---|
| `import.txt` | **Task 2.** Constraints, indexes, `LOAD CSV` import of the optimised graph model (Model B), derived structures and validation (sections 1–8). |
| `queries.txt` | **Task 3.** Four use cases, Q1–Q4, each with its scenario and stakeholder. |
| `gds_centrality.txt` | **Task 4.** Key-person risk: seven centrality algorithms (C0–C10). |
| `gds_similarity.txt` | **Task 5.** Placement matching: NodeSimilarity and KNN variants (S0–S11). |
| `csv/` | The 26 CSV files, one per relational table (header row; SQL `NULL` = empty field). |
| `figures/` | The report's figures. `figure2_graph_model.svg` is the full-size graph data model (**Task 1**). `make_all_figures.py` redraws every SVG diagram (`pip install pillow cairosvg`, then `python make_all_figures.py`). |
| `supplementary/EXPECTED_RESULTS.md` | What every script should return, produced by an independent replica of the graph. |
| `supplementary/run_evidence/` | Screenshots of every script run in Neo4j, with a checklist against the expected results. |
| `supplementary/import_baseline.txt`, `queries_baseline.txt` | Model A, the direct rule-based translation used as the baseline in Section 4 of the report. |
| `supplementary/experiment_profile.txt`, `experiment_results_template.csv` | The modelling-experiment workload with `PROFILE`, and a sheet to record database hits. |
| `supplementary/a2_feedback_fixes.sql` | Assessment 2 feedback: corrected debt query; billing-account category enforced with UNIQUE indexes and triggers. |
| `supplementary/A2_revised_UML.svg` / `.png` | Assessment 2 feedback: revised UML class diagram (all classes; composition at the Invoice end). |
| `supplementary/analysis/` | Python replica used for the cell-level reconciliation, the experiment and the algorithm evaluations. |
| `supplementary/DECISIONS.md` | Design decision log. |
| `supplementary/trello/` | How the project board was organised. |

## Run order (Neo4j Desktop)

1. **Create a local instance** with Neo4j 5.9 or later (tested on 2026.09.0; `->+` in Q4 needs 5.9+, the
   relationship-property uniqueness constraint 5.7+). Install the *Graph Data Science* plugin, then start it.
2. **Copy the CSV files**: open the DBMS folder (… › *Open folder* › *Import*) and copy every file from `csv/`
   into it, without the `csv/` folder itself (`import.txt` reads `file:///campus.csv` and so on).
3. **Run `import.txt`**, either `cypher-shell -u neo4j -p <password> -f import.txt` or statement by statement in
   Neo4j Browser (enable *multi-statement query editor* in Browser settings). Section 8 validates the load; compare
   it with section 1 of `EXPECTED_RESULTS.md`. Statement 8.8 is commented out: run it on its own to watch the
   constraint reject a second holder for an account.
4. **Run `queries.txt`** (Q1–Q4) and compare with section 2 of `EXPECTED_RESULTS.md`. The queries use the fixed
   reporting date 2026-09-14, so the results are reproducible.
5. **Run `gds_centrality.txt`, then `gds_similarity.txt`** and compare with sections 4 and 5. Both scripts drop their
   own in-memory graphs first, so they can be re-run.
6. *Optional, modelling experiment:* create a second DBMS, copy the CSV files into its import folder and run
   `supplementary/import_baseline.txt` there. Run PART A of `supplementary/experiment_profile.txt` against it and
   PART B against the first DBMS, and record the database hits in `experiment_results_template.csv`.

The scripts use only Community Edition features. Property-existence and node-key constraints are
Enterprise-only, so NOT NULL and cardinality rules are checked by validation query 8.7 instead.

## Reproducing the analysis (Python 3.10+)

```
pip install -r supplementary/analysis/requirements.txt
cd supplementary/analysis
python reconcile.py          # 3,143 cell-level checks against the CSV rows
python experiment.py         # Model A, Model B and the five ablations on the six-query workload
cd gds
python centrality.py         # seven algorithms against the ground truth (about a minute)
python similarity.py         # nine similarity variants, leave-one-out test, recommendations
cd ..
python make_expected.py ../EXPECTED_RESULTS.md
```

The replica builds both graph models from the same CSV files with the same rules as `import.txt` and
`import_baseline.txt`, and counts logical accesses (label-scan nodes, index seeks, relationship expansions and
property reads) for each query.
