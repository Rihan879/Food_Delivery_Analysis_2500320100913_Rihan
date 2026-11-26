# Software Requirements Specification (SRS)
## Food Delivery Analysis & Restaurant Performance Ranking System

**Project ID:** Project 19 | **Author:** Rihan (Roll No. 2500320100913, CSE 24)  
**Repository:** https://github.com/Rihan879/Food_Delivery_Analysis_2500320100913_Rihan

---

### 1. Introduction
#### 1.1 Purpose
This Software Requirements Specification (SRS) defines the functional, data, and analytical requirements for the **Food Delivery Analysis** system. The system processes raw food-delivery order logs, enforces data-quality rules, structures data into a Star Schema, reconciles metrics between Python and SQL, and produces executive visual reports.

#### 1.2 Scope
The platform analyzes **5,090 raw order records** (Apr–Sep 2026) across **40 restaurants**, **800 customers**, and **160 delivery partners** in major Indian cities (Bengaluru, Delhi NCR, Mumbai, Hyderabad, Pune). Out of 5,090 raw rows, **4,970 clean orders** are loaded into the Star Schema and **120 anomalous rows** are quarantined.

---

### 2. System Architecture & Data Model
The analytical warehouse follows a **Star Schema** design:
- **Fact Table:** `fact_food_delivery_orders` (4,970 rows, grain: one row per clean order)
- **Dimension Tables:**
  - `dim_restaurants` (40 rows: `restaurant_id`, `restaurant_name`, `city`, `zone`, `cuisine_type`, `price_tier`, `partner_tier`, `is_active`)
  - `dim_customers` (800 rows: `customer_id`, `customer_segment`, `city`, `membership_flag`)
  - `dim_delivery_partners` (160 rows: `partner_id`, `partner_name`, `vehicle_type`, `experience_months`, `partner_base_city`)
  - `dim_date` (183 rows: `date_key`, `full_date`, `year`, `quarter`, `month_name`, `day_name`, `is_weekend`)

---

### 3. Functional Requirements
| ID | Requirement | Description |
|---|---|---|
| **FR-01** | Data Ingestion | Load raw CSVs (`food_delivery_orders_raw.csv` and master dimension CSVs) into `Food_Delivery_Analysis.ipynb`. |
| **FR-02** | Deduplication | Remove exact/whitespace-padded `order_id` duplicates (75 rows) and near-duplicate retries within 60 seconds (15 rows). |
| **FR-03** | Anomaly Quarantine | Quarantine impossible delivery times (`<5` or `>240` min; 24 rows) and invalid order amounts (`<= 0`; 6 rows) into `quarantined_anomalies.csv`. |
| **FR-04** | Standardization | Parse mixed date formats (`DD/MM/YYYY` and ISO), trim string drift, and nullify dirty/out-of-range ratings outside `[1, 5]`. |
| **FR-05** | SQLite & SQL Reconciliation | Load cleaned tables into `food_delivery.db` and verify `max |Python - SQL| == 0.00` across all 40 restaurants. |
| **FR-06** | KPI & Ranking Engine | Compute delivery time, SLA compliance %, rating average, cancellation rate, and composite Performance Score (0–100). |
| **FR-07** | Visual Reporting | Generate charts, PowerPoint presentation (`.pptx`), and Master PDF report (`<= 30` pages). |

---

### 4. KPI Definitions & Formulas
1. **Completed Orders:** `order_status IN ('Delivered', 'Delayed')` (excludes `Cancelled`).
2. **SLA Breach (`is_sla_breached`):** `1` if `delivery_time_min > promised_sla_min` (38 / 45 / 54 min for `<=4` / `<=7.5` / `>7.5` km), else `0`.
3. **SLA Compliance (%):** `(On-Time Completed Orders / Completed Orders) * 100`.
4. **Performance Score (0–100):**
   $$\text{Score} = 0.50 \times \left(\frac{\text{Avg Rating}}{5}\right) \times 100 + 0.35 \times \text{SLA\%} + 0.15 \times \text{clip}\left(1 - \frac{\text{Avg Time} - 20}{40}, 0, 1\right) \times 100$$

---

### 5. Non-Functional Requirements
- **Accuracy:** Zero discrepancy (`0.00`) between Python (pandas) and SQLite/Oracle SQL aggregations.
- **Reproducibility:** Entire pipeline runs end-to-end inside `Food_Delivery_Analysis.ipynb`.
- **Auditability:** All 120 rejected records are preserved in `data/processed/quarantined_anomalies.csv` with rejection reasons.
- **Portability:** Standard CSV, SQLite, `.ipynb`, `.pptx`, and `.pdf` deliverables.
