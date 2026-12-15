# EV Charging Network Management System

A relational database in MySQL for an electric vehicle charging network. It manages drivers, vehicles, station operators, charging stations and ports, charging sessions, payments and reservations, and lets the database itself enforce the network's business rules.

**Course:** Database Management Systems (CSL-406), Chitkara University
**Student:** Dilshaan Singh Gill | Roll No. 2510993515 | Section G10

## Problem

A charging network has to stop errors such as an unverified driver starting a charge, a vehicle plugged into a port whose connector does not fit, or two vehicles booked on the same port at the same time. If the application has to check these rules, wrong data can still get in through a manual query. This project puts the data and the rules in the database.

## Project phases

| Phase | Work | Result |
| --- | --- | --- |
| 1 | Requirements and case study | 11 entities, 14 relationships, 18 business rules |
| 2 | ER diagrams and table design | One ER diagram per relationship, then a combined diagram; 14 tables |
| 3 | Normalization and implementation | 42 attributes, 14 functional dependencies, 11 tables in BCNF |
| 4 | Stored programs | 2 procedures, 2 functions, 2 triggers, 2 cursor programs |

## Repository contents

| File | Contents |
| --- | --- |
| `Ev_Charging_Case_Study.sql` | Creates the `ev_charging` database: all tables and constraints, sample data, support tables, procedures, functions and triggers |
| `EV-Charging.sql` | Joins, the lossless-join view, constraint tests and Phase 4 test calls |
| `EV Charging DBMS Phases 1 to 4.pdf` | Full report of all four phases, with ER diagrams and MySQL screenshots |

## Database design

### Tables (11 main, in BCNF)

| Table | Primary key | Purpose |
| --- | --- | --- |
| Driver | Driver_ID | Driver details and verification status |
| Electric_Vehicle | Vehicle_ID (VIN) | Vehicle details |
| Station_Operator | Operator_ID | Companies that run stations |
| Charging_Station | Station_ID | Station name, location and hours |
| Charging_Port | Station_ID, Port_Number | Weak entity: connector, power and status of each port |
| Connector_Standard | Connector_Code | Connector types (CCS2, Type2, CHAdeMO) |
| Driver_Vehicle_Registration | Driver_ID, Vehicle_ID | M:N between drivers and vehicles |
| Vehicle_Connector_Compatibility | Vehicle_ID, Connector_Code | M:N between vehicles and connectors |
| Charging_Session | Session_ID | One charging event |
| Payment | Payment_ID | One payment attempt for a session |
| Reservation | Reservation_ID | Associative entity: a driver booking a port |

Phase 4 adds two support tables: `Payment_Audit` (history of payment changes) and `Station_Revenue_Report` (totals per station per period).

Pricing_Plan, Station_Pricing_Assignment and Maintenance_Record from Phase 2 are not part of the implementation.

### Normalization

A single relation of 42 attributes was decomposed step by step:

- **1NF:** the multi-valued supported connector moved to its own table.
- **2NF:** partial dependencies on the composite key were removed.
- **3NF:** transitive dependencies (for example Session_ID → Driver_ID → Full_Name) were removed, giving 11 tables.
- **BCNF:** every determinant in every table is a superkey.

The decomposition is lossless (proved with the `EV_Master_Payment` view) and dependency preserving.

## Stored programs

| Type | Name | What it does |
| --- | --- | --- |
| Procedure | `sp_start_session` | Starts a session in a transaction, locks the port with `FOR UPDATE` and marks it Occupied |
| Procedure | `sp_end_session` | Ends a session, frees the port and creates the bill |
| Function | `fn_session_cost` | Session cost: Rs 18/kWh (DC) or Rs 12/kWh (AC), plus Rs 20 |
| Function | `fn_is_compatible` | Returns 1 if the vehicle supports the port's connector |
| Trigger | `trg_session_before_insert` | Blocks a session if the driver is not Verified, the port is Faulty or under Maintenance, the connector does not fit, or the port is busy |
| Trigger | `trg_payment_before_update` | Allows only valid status changes, locks paid amounts and writes `Payment_Audit` |
| Cursor | `sp_station_revenue_report` | Sessions, energy and revenue per station for a period |
| Cursor | `sp_expire_reservations` | Expires old reservations and frees held ports |

Errors are handled with `DECLARE ... HANDLER`, named conditions, `SIGNAL SQLSTATE '45000'`, `RESIGNAL`, `GET DIAGNOSTICS` and `ROLLBACK`.

## DBMS concepts covered

ER modelling · weak and associative entities · normalization to BCNF · PK, FK, UNIQUE and CHECK constraints · joins and subqueries · views · stored procedures and functions · triggers · cursors · transactions (COMMIT / ROLLBACK) · exception handling

## How to run

Requires MySQL 8.0 or later.

```bash
# build the database (drops and recreates ev_charging)
mysql -u root -p < Ev_Charging_Case_Study.sql

# open it
mysql -u root -p ev_charging
```

Then try, for example:

```sql
SHOW TABLES;
CALL sp_station_revenue_report('2026-10-01', '2026-10-31');
SELECT Session_ID, fn_session_cost(Session_ID) AS Cost FROM Charging_Session;
```

Run the statements in `EV-Charging.sql` one at a time. Several of them are meant to fail, to show the constraints and triggers at work; `ERROR 1644 (45000)` is the database rejecting a rule violation on purpose.

## Known limitations

- Overlapping reservations are blocked only when the start time is identical.
- Another driver can still start a session on a Reserved port.
- The session trigger checks inserts only, not updates.
