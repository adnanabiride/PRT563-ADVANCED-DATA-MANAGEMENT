# Neo4j run evidence

All scripts were run on **14 October 2026** on Neo4j Desktop 2.2.1 (Neo4j 2026.09.0, Cypher 25) with the
Graph Data Science library 2026.09.0. Each screenshot below is checked against `../EXPECTED_RESULTS.md`.

**Result: every count, query row, centrality score and recommendation matched.** The table also lists the
details that differ from the replica, and why.

| Step | Screenshot | What it shows | Check |
|---|---|---|---|
| Task 1 | `00_task1_schema_visualization.png` | `CALL db.schema.visualization()`: the 20 labels and 22 relationship types of the graph model (Neo4j's SVG export: `figures/figure4_neo4j_schema_export.svg`) | ✔ |
| Task 2 | `01_task2_import_totals.png` | 323 nodes, 633 relationships | ✔ |
| 8.1 | `02a…`, `02b_check_8-1_nodes_per_label.png` | 20 labels, every count as expected | ✔ |
| 8.2 | `03a…` – `03c_check_8-2_relationships_per_type.png` | 22 types, every count as expected | ✔ |
| 8.7 | `04_check_8-7_structural_integrity.png` | violations = 0 | ✔ (a "Feature deprecated" notice for the `CALL { }` form is harmless) |
| 8.8 | `05_check_8-8_constraint_rejects_second_holder.png` | Second holder for ACC-1001 rejected: GQLSTATUS 22N79, property uniqueness constraint violated | ✔ |
| Q1 | `06_task3_Q1_conflict_of_interest.png` | Priya Raman – Ethan Brady – CONFLICT – SUB-0004 – RDLD – 2026T3; eligible: Meena Chandra | ✔ |
| Q2 | `07_task3_Q2_blue_card_sweep.png` | Meena (16 days), Sarah (75), Daniel (31), Nadia (82); escalation to Tom > Grace | ✔ |
| Q3 | `08_task3_Q3_campus_debt.png` | Five campuses, school-wide average 2553.0; Caboolture and Ipswich above average | ✔ |
| Q4 | `09a…`, `09b_task3_Q4_prerequisite_breaches.png` | 10 rows: 5 outside program, 3 program design gap, 2 progression control failure | ✔ |
| C0–C2 | `10…`, `11…`, `12…` | Projection: 65 nodes, 272 relationships; memory estimate 25 KiB | ✔ |
| C3 | `13a…` – `13d…` | All seven algorithms wrote 65 values. PageRank 20 iterations, did not converge; ArticleRank converged in 19; eigenvector 20 iterations, did not converge | ✔ (PageRank's non-convergence is noted in the report) |
| C4 | `14_task4_C4_eigenvector_convergence.png` | Eigenvector converged after **227** iterations | ✔ (the replica's stricter tolerance needed 622; the report uses the GDS figure) |
| C5 | `15a…`, `15b_task4_C5_staff_comparison.png` | Degree, PageRank, ArticleRank, betweenness, closeness and harmonic equal the replica to the decimals shown; eigenvector differs in the third decimal but ranks the staff identically | ✔ |
| C8–C9 | `16…`, `17_task4_C9_key_person_register.png` | Risk register identical to Table 6 of the report | ✔ |
| S0–S4 | `18…`, `19…`, `20…` | 24 profiles; Student–Subject graph 32 nodes / 94 relationships; profile graph 24 nodes | ✔ (GDS 2026.09 needs `targetNodeLabels: NULL, targetNodeProperties: NULL` in S4; the script now includes them) |
| S5 | `21_task5_S5_nodesimilarity_jaccard.png` | Same scores as the replica. Where several peers tie, GDS picks a different one (e.g. Amara Nkemelu, Chloe Barrett, Hunter Kelly, Isla Moreau) | ✔ — this is the tie problem reported in Section 7.3 |
| S6 | `22a…`, `22b_task5_S6_knn_euclidean.png` | Same scores as the replica. Lists differ only at ties, and for Priya Raman, where approximate KNN missed Samuel Otieno (0.187) | ✔ — S9 uses topK 23, so the recommendation step is exact |
| S9 | `23_task5_S9_placement_recommendations.png` | 8 recommendations and votes identical to the expected results | ✔ |
| S10 | `24_task5_S10_cold_start.png` | PRG103, 5 students; Ipswich Precision Metals and Northside Logistics Group never used | ✔ |

Not captured: C6, C7 and C10 (C7, the PageRank damping test, is reported from the replica), S1, S3, S7, S8 and
S11, and the optional PROFILE experiment.
