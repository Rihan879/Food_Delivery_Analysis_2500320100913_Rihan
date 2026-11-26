# Food Delivery Analysis (Project 19)

**Author:** Rihan | **Roll No.:** 2500320100913 | **Section:** CSE 24 (ABES)  
**GitHub Repository:** https://github.com/Rihan879/Food_Delivery_Analysis_2500320100913_Rihan

## Overview
End-to-end data analytics project evaluating restaurant delivery performance, SLA compliance, and delay root causes across **5,090 raw orders** (4,970 clean orders, 120 quarantined anomalies) and **40 restaurants**.

## Repository Contents
- `Food_Delivery_Analysis.ipynb` — Compact, executed Jupyter Notebook (data cleaning, SQLite star-schema reconciliation, KPIs, and charts)
- `SRS_Food_Delivery_Analysis.md` — Software Requirements Specification (SRS)
- `Food_Delivery_Analysis_Presentation.pptx` — 10-slide Executive Presentation
- `Master_Project_Report.pdf` — Complete Master PDF (<= 30 pages) containing SRS, CSV dataset samples, `.ipynb` code + outputs, and PPT summary
- `data/` — Raw CSVs (`data/raw/`), Star-Schema processed CSVs (`data/processed/`), and SQLite database (`data/food_delivery.db`)
- `sql/` — Oracle & SQLite analytical queries and DDL scripts
- `docs/images/` — Generated analytical charts

## Key Results
- **Completed Orders:** 4,836 | **Avg Delivery Time:** 36.58 min | **SLA Compliance:** 77.44%
- **Avg Customer Rating:** 4.28 / 5.0 | **Cancellation Rate:** 2.70% | **Net Revenue:** ₹31.30 Lakh
- **Top Restaurant:** Kayani Bakery & Cafe (Score: 87.51) | **Bottom:** Punjabi Tadka Hub (Score: 45.83)
- **Primary Delay Drivers:** Weather/Heavy Rain (30.1%) and Traffic (25.8%); Dinner Peak (19–22h) has 68.4% SLA.
