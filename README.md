# Algohire QA Engineer Take-Home Assessment

Assessment submission for the **QA Engineer (Fresher, 0–1 year)** role at Algohire Technologies.

## Repository Index

| Deliverable | Path | Description |
| :--- | :--- | :--- |
| Full QA Report | [report/report.pdf](report/report.pdf) | Parts 1, 2, 4 (written findings), 5 (summary), 6 (10 bug reports), and 7 (test strategy) |
| Test Cases (35) | [test-cases/test-cases.csv](test-cases/test-cases.csv) | 35 test cases across UI, UX, Functional, Negative/Edge, Integration, and Non-functional layers (8 marked Automate First) |
| API Collection | [api/collection.json](api/collection.json) | 17-request Postman Collection v2.1 (7-request chained flow + auth, negative, edge, docs mismatches, UI-API comparison; secrets blanked) |
| API Environment | [api/environment.json](api/environment.json) | Postman environment template with secret values blanked |
| SQL Verification | [sql/queries.sql](sql/queries.sql) | PostgreSQL 16 required queries, 6 data audit queries, app bug causes, and DB constraints |
| Evidence | [evidence/](evidence/) | 27 screenshots covering website/admin bugs, DevTools Network/Console, Postman runs, and SQL outputs |
| Bonus Automation | [automation/](automation/) | 3 Python `unittest` + `requests` tests reading credentials from environment variables |

## Scope & Environment

- **Websites Tested:** `https://automationintesting.online` (public site) and `/admin`
- **API Tested:** `https://restful-booker.herokuapp.com` (`/apidoc/index.html`)
- **Database:** Provided PostgreSQL 16 schema & seed data on `dbfiddle.uk` (reference `"now"`: `2026-03-01 00:00`)
- **Test Environment:** Windows 11 (64-bit), Chromium Browser v158.0.8127.108 (64-bit), Postman Desktop, Python 3.11.4
- **Test Data Policy:** Made-up test data only; zero tokens, passwords, or real personal details committed.

## Walkthrough Video

- **Video Link (<= 3 mins):** https://drive.google.com/file/d/1ShhyK8xzOw-TlHVGwhCOj45eZDloBRXa/view?usp=drivesdk

## AI Tools Note

Used Antigravity AI as a step-by-step QA guide to structure the report, test-case spreadsheet, SQL audit queries, and automation script. Every bug, DevTools Network/Console error, Postman assertion run, and PostgreSQL output was executed and verified firsthand against the live environments and captured in `evidence/`.
