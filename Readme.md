# Engine Component Failure & Supplier Delay Analyzer

An end-to-end supply chain and warranty analytics portfolio project built with **Python**, **MySQL 8.0**, and **Power BI Desktop**. It analyzes a 4-table synthetic engine manufacturing dataset (`2,000` shipments, `1,000` batches, `15,000` engines, `2,468` warranty claims) to separate inbound supplier delays, plant/shift quality defects, and sensor-level anomalies driving Cost of Poor Quality (COPQ).

> **Note:** All datasets are synthetically generated for analytical and portfolio demonstration. Real-world operational drivers below reflect typical engine-manufacturing failure modes modeled in the data rather than physical plant records.

---

## Why This Problem Arises

In engine manufacturing, rising warranty costs and chronic supplier delays often persist—and get misdiagnosed—for four interconnected reasons:

1. **Siloed Operational Data:** Procurement tracks delivery metrics (OTIF, lead time) separately from shop-floor assembly logs (plant, shift, batch) and field warranty records (claims, repair cost, telematics). Without linking those four layers end to end, teams see separate symptoms rather than the combined root cause.
2. **High Single-Vendor Concentration:** Relying heavily on one supplier for a high-cost part amplifies disruption risk. In this dataset, `Vendor_TurboTech` accounts for `56.0%` of all `Turbocharger` shipments (`377 / 673`) and alone drives `57.6%` of all non-OTIF shipments (`441 / 766`), `61.8%` of late shipments (`434 / 702`), and `70.5%` of short shipments (`153 / 217`).
3. **Off-Shift Process Drift *(typical shop-floor driver)*:** Night shifts commonly face thinner supervision, fatigue, skipped handovers, or tooling/calibration drift. In this dataset, `Phaltan_Megasite — Night` mirrors that pattern with a sharp thermal and lubrication shift—averaging `+65.5°C` hotter exhaust temperature (`534.7°C` vs. `469.2°C`) and `-12.8 psi` lower oil pressure (`40.1` vs. `52.9 psi`) than the other 8 plant × shift lines.
4. **Delayed Feedback & Correlation Traps:** Warranty claims surface months after assembly (`2024-07` to `2026-08` for `2024-06` to `2025-11` builds). Looking only at headline charts—`Turbocharger` driving `50.56%` of COPQ and `Vendor_TurboTech` sitting at `2.43%` OTIF—makes it tempting to blame late deliveries for field failures without testing confounders across plant, shift, and part type.

---

## What We Solved

* **Unified 4-Table Relational Model & BI Layer:** Modeled `shipments` → `production_batches` → `engine_telematics` → `warranty_claims` in MySQL 8.0 (with PK/FK/`CHECK` constraints and grouping indexes) and built a 2-page interactive Power BI dashboard with 5 custom DAX measures (`OTIF %`, `Avg Delay Days`, `Claim Rate %`, `MTBF (Hours)`, `Total COPQ (INR)`).
* **Ruled Out a False Root Cause (Delivery Delays):** Isolated `delivery_status` inside each plant × shift and supplier group. Excluding `Vendor_TurboTech`, delayed shipments showed no elevated failure rate—`9.84%` vs. `11.51%` on normal lines and `39.11%` vs. `41.33%` on `Phaltan_Megasite — Night`—stopping teams from wasting effort treating delivery schedules as the warranty fix.
* **Separated & Quantified Two Distinct Quality Cost Pools *(estimated excess above baseline)*:**
  * **Primary — `Phaltan_Megasite — Night` process anomaly:** `~628` excess claims above the `12.26%` rate on the other 8 lines (`~25.5%` of all claims), representing roughly **`₹22.95M–₹23.19M` (`~₹2.3 Cr`, ~`25%` of total COPQ)** in potentially addressable warranty cost if brought to normal-line performance *(depending on cost-per-engine vs. cost-per-claim basis)*.
  * **Secondary — `Vendor_TurboTech × Turbocharger` defect gap:** `~131` excess claims on normal lines (`16.45%` vs. `11.36%` for the other 4 Turbocharger vendors, roughly **`~₹5.01M`** at that segment's `₹38,299` avg repair cost), plus `~17` excess claims on `Phaltan_Megasite — Night` (`47.47%` vs. `44.06%`).
* **Isolated the Delivery Bottleneck:** Pinpointed `Vendor_TurboTech` (`2.43%` OTIF, `8.27` avg delay days) against a `79.01%` combined OTIF benchmark across the other 4 suppliers (`75.12%–81.79%`).
* **Enabled Proactive Early-Warning Thresholds:** Replaced lagging claim review with batch-level sensor limits (`>500°C` avg exhaust temp or `<46 psi` avg oil pressure) positioned inside the empty gap separating healthy batches from the `Phaltan_Megasite — Night` cluster.

---

## Dashboard Preview

### Page 1 — Supply Chain Health (Supplier Delivery & OTIF)
![Supply Chain Health Dashboard](dashboard/dashboardpage1.png)

### Page 2 — Warranty Root Cause (Plant, Shift & Sensor Diagnostics)
![Warranty Root Cause Dashboard](dashboard/dashboardpage2.png)

---

## Repository Structure

```text
├── data/
│   ├── shipments.csv                 # 2,000 inbound supplier shipments (2024-06 to 2025-10)
│   ├── production_batches.csv        # 1,000 batches across 3 plants x 3 shifts (15 engines/batch)
│   ├── engine_telematics.csv         # 15,000 engine sensor & operating-hour logs
│   └── warranty_claims.csv           # 2,468 warranty claims (2024-07 to 2026-08; max 1/engine)
├── script/
│   └── generate_data.py              # Synthetic relational CSV generator (numpy, pandas)
├── sql/
│   ├── 01_schema.sql                 # MySQL 8.0 DDL (PK/FK, CHECK constraints, 3 indexes)
│   ├── 02_load_data.sql              # Bulk CSV import via LOAD DATA LOCAL INFILE
│   ├── 02_kpi_analysis.sql           # 5 core KPI queries (CTEs, JOINs, window functions)
│   └── 03_root_cause_isolation.sql   # COPQ audit, part mix, delay vs. on-time & supplier isolation
├── dashboard/
│   ├── Engine_Warranty_Analytics.pbix
│   ├── dashboardpage1.png
│   └── dashboardpage2.png
└── README.md
```

---

## Verified Key Findings

| Metric | Value | Key Takeaway |
| :--- | :---: | :--- |
| **Overall Fleet OTIF %** | `61.7%` | Dragged down by `Vendor_TurboTech` (`2.43%` OTIF, `8.27` avg delay days) vs. `75.12%–81.79%` for other 4 vendors (`79.01%` combined). |
| **Overall Claim Rate / MTBF** | `16.45%` / `19,228.5 hrs` | `2,468` claims across `15,000` engines (`47,456,039` total operating hours; max `1` claim/engine). |
| **Total COPQ** | `₹92,559,720.89` (`₹9.26 Cr`) | `Turbocharger` alone drives `50.56%` (`₹46.79M`, `₹61,815` avg repair cost). |
| **`Phaltan_Megasite — Night`** | `42.40%` claim rate (`6,266.6 hrs` MTBF) | `13.9%` of engines (`2,085`) generate `35.8%` of claims (`884`) and `35.24%` of COPQ (`₹32.62M`); MTBF is `4.22×` lower than other 8 lines (`26,462.4 hrs`). |
| **Sensor Separation (Batch Avg)** | `512.7–551.8°C` / `35.6–44.5 psi` | Zero overlap vs. other 861 batches (`451.2–487.0°C` / `48.9–57.0 psi`). |
| **Top 10 Worst Batches** | `99 / 150` engines (`66.0%`) | All `10` batches (`1%` of total) came from `Phaltan_Megasite — Night`, totaling `₹4.13M` (`4.46%` of COPQ). |

### Root-Cause Isolation (Confounder Check)
Cross-checking `delivery_status`, `supplier_id`, `part_type`, and `line_group` in `sql/03_root_cause_isolation.sql` shows:
1. **Plant/Shift Effect (Primary):** Every supplier spikes `+25.8` to `+34.2` percentage points on `Phaltan_Megasite — Night` (`42.40%` vs. `12.26%` across the other 8 lines).
2. **`Vendor_TurboTech × Turbocharger` Defect Premium (Secondary):** On normal lines, `Vendor_TurboTech` Turbocharger batches fail at `16.45%` (`422 / 2,565`) vs. `11.36%` (`201 / 1,770`) for the other 4 suppliers' Turbochargers (`+5.09` pts, *p* = 3.2 × 10⁻⁶). On `EGR Valve` batches, there is no gap (`12.04%` vs. `12.31%`, *p* = 0.94).
3. **No Delay-to-Claim Link:** Excluding `Vendor_TurboTech`, delayed shipments do not show higher claim rates than on-time shipments—neither on normal lines (`9.84%` vs. `11.51%`) nor on `Phaltan_Megasite — Night` (`39.11%` vs. `41.33%`). *(Delivery status flags late arrival `actual_delivery_date > promised_date`.)*

### Component COPQ Breakdown
| Component | Claims | Total COPQ (INR) | Share | Avg Cost (INR) |
| :--- | :---: | :---: | :---: | :---: |
| Turbocharger | 757 | ₹46,794,237.27 | 50.56% | ₹61,815.37 |
| Oil Pump | 607 | ₹16,201,986.62 | 17.50% | ₹26,691.91 |
| Fuel Injector | 477 | ₹15,270,406.84 | 16.50% | ₹32,013.43 |
| Cooling Module | 364 | ₹8,696,952.85 | 9.40% | ₹23,892.73 |
| EGR Valve | 263 | ₹5,596,137.31 | 6.05% | ₹21,278.09 |

---

## Recommendations
1. **Audit `Phaltan_Megasite` Night Shift:** Investigate assembly torque specs, tooling calibration, and shift supervision before attributing warranty costs solely to suppliers.
2. **Issue Corrective Action (SCAR) to `Vendor_TurboTech`:** Separate delivery SLA recovery (`2.43%` OTIF, `8.27` avg delay days) from incoming quality inspection specifically on **Turbocharger** shipments, and evaluate dual-sourcing with the other 4 vendors (`75%–82%` OTIF).
3. **Add Batch-Level Telematics Alerts:** Flag batches trending above **`500°C` avg exhaust temp** or below **`46 psi` avg oil pressure**—both sit cleanly in the empty band between healthy and `Phaltan_Night` distributions.

---

## How to Reproduce
1. Run `sql/01_schema.sql` in MySQL 8.0+ to create `engine_warranty_analytics`, tables, constraints, and indexes.
2. Update `<repo_path>/data/` in `sql/02_load_data.sql` to your local `data/` directory (enable `OPT_LOCAL_INFILE=1` in MySQL Workbench and change `'\r\n'` to `'\n'` on macOS/Linux), then run parent-to-child imports.
3. Run `sql/02_kpi_analysis.sql` and `sql/03_root_cause_isolation.sql` to reproduce every KPI and isolation check.
4. Open `dashboard/Engine_Warranty_Analytics.pbix` in Power BI Desktop and re-point CSV paths under **Transform data → Data source settings** if needed.