-- EV Charging: DEMO. Run one statement at a time, top to bottom, in the same session.
-- Run the Setup file first. ERROR messages in the constraint and trigger tests are the expected result.
-- If you run the Phase 3 failing inserts first, later Session IDs are one higher than in the Phase 4 report
-- (a failed insert still uses up an AUTO_INCREMENT number).

-- ============ PHASE 3 screenshots: tables and structure ============
USE ev_charging;
SHOW TABLES;
DESCRIBE Charging_Session;

SELECT 'Driver' AS Table_Name, COUNT(*) AS Total_Rows FROM Driver
UNION ALL SELECT 'Electric_Vehicle', COUNT(*) FROM Electric_Vehicle
UNION ALL SELECT 'Charging_Session', COUNT(*) FROM Charging_Session
UNION ALL SELECT 'Payment', COUNT(*) FROM Payment;

SELECT * FROM Driver;
SELECT * FROM Charging_Session;
SELECT * FROM Payment;

-- ============ PHASE 3 screenshots: constraint tests (all must fail), joins, lossless join, FD checks ============
-- B. Constraint tests: every statement below MUST fail
INSERT INTO Driver (Driver_ID, Full_Name, Email, Phone) VALUES (1,'Dup Id','new@example.com','9000000000');           -- PK
INSERT INTO Charging_Port (Station_ID, Port_Number, Connector_Code) VALUES (1,1,'CCS2');                               -- composite PK
-- With Phase 4 loaded, the trigger runs before the foreign key: ERROR 1644 Driver does not exist
INSERT INTO Charging_Session (Driver_ID,Vehicle_ID,Station_ID,Port_Number,Start_Time)
  VALUES (99,'MA1TA2EV9L1000001',1,1,'2026-10-15 10:00:00');                                                           -- FK
INSERT INTO Charging_Session (Driver_ID,Vehicle_ID,Station_ID,Port_Number,Start_Time)
  VALUES (1,'MA3ZB5EV7M2000002',1,1,'2026-10-15 10:00:00');                                                           -- driver 1 not registered for this vehicle
DELETE FROM Driver WHERE Driver_ID = 1;                                                                                 -- parent row in use
INSERT INTO Driver (Full_Name, Email, Phone) VALUES ('Same Email','aarav@example.com','9000000001');                    -- UNIQUE
INSERT INTO Reservation (Driver_ID,Station_ID,Port_Number,Reservation_Start,Reservation_End)
  VALUES (1,1,2,'2026-12-01 11:00:00','2026-12-01 10:00:00');                                                           -- CHECK
 
-- C. JOIN queries
-- JOIN 1: session details
SELECT s.Session_ID, d.Full_Name AS Driver, CONCAT(v.Make,' ',v.Model) AS Vehicle,
       st.Station_Name, s.Port_Number AS Port, c.Standard_Name AS Connector, s.Energy_Consumed_kWh AS kWh
FROM Charging_Session s
JOIN Driver d ON s.Driver_ID = d.Driver_ID
JOIN Electric_Vehicle v ON s.Vehicle_ID = v.Vehicle_ID
JOIN Charging_Port p ON s.Station_ID = p.Station_ID AND s.Port_Number = p.Port_Number
JOIN Charging_Station st ON p.Station_ID = st.Station_ID
JOIN Connector_Standard c ON p.Connector_Code = c.Connector_Code;
 
-- JOIN 2: payments with driver, station and operator
SELECT p.Payment_ID, d.Full_Name AS Driver, st.Station_Name, o.Legal_Name AS Operator,
       p.Amount_Due, p.Payment_Status
FROM Payment p
JOIN Charging_Session s ON p.Session_ID = s.Session_ID
JOIN Driver d ON s.Driver_ID = d.Driver_ID
JOIN Charging_Station st ON s.Station_ID = st.Station_ID
JOIN Station_Operator o ON st.Operator_ID = o.Operator_ID;
 
-- JOIN 3: ports per station (GROUP BY)
SELECT st.Station_Name, o.Legal_Name AS Operator, COUNT(p.Port_Number) AS Total_Ports
FROM Charging_Station st
JOIN Station_Operator o ON st.Operator_ID = o.Operator_ID
JOIN Charging_Port p ON p.Station_ID = st.Station_ID
GROUP BY st.Station_ID, st.Station_Name, o.Legal_Name;
 
-- JOIN 4: connectors per vehicle and its registered drivers (two M:N tables)
SELECT v.Make, v.Model,
       (SELECT GROUP_CONCAT(vc.Connector_Code) FROM Vehicle_Connector_Compatibility vc WHERE vc.Vehicle_ID = v.Vehicle_ID) AS Connectors_Supported,
       (SELECT GROUP_CONCAT(d.Full_Name) FROM Driver_Vehicle_Registration r JOIN Driver d ON r.Driver_ID = d.Driver_ID WHERE r.Vehicle_ID = v.Vehicle_ID) AS Registered_Drivers
FROM Electric_Vehicle v;
 
-- JOIN 5: reservations with driver, station and port connector
SELECT r.Reservation_ID, d.Full_Name AS Driver, st.Station_Name, r.Port_Number AS Port,
       p.Connector_Code, r.Reservation_Start
FROM Reservation r
JOIN Driver d ON r.Driver_ID = d.Driver_ID
JOIN Charging_Port p ON r.Station_ID = p.Station_ID AND r.Port_Number = p.Port_Number
JOIN Charging_Station st ON p.Station_ID = st.Station_ID;
 
-- D. Lossless join: rebuild the payment-side rows of the combined relation
CREATE OR REPLACE VIEW EV_Master_Payment AS
SELECT p.Payment_ID, p.Amount_Due, p.Payment_Method, p.Payment_Status,
       s.Session_ID, s.Start_Time, s.End_Time, s.Energy_Consumed_kWh, s.Session_Status,
       d.Driver_ID, d.Full_Name, d.Email, d.Phone, d.Verification_Status,
       v.Vehicle_ID, v.License_Plate, v.Make, v.Model, v.Battery_Capacity_kWh,
       r.Ownership_Type, r.Registration_Date, r.Is_Primary_Driver,
       st.Station_ID, st.Station_Name, st.Location, st.Operating_Hours,
       o.Operator_ID, o.Legal_Name, o.Contact_Email, o.Status AS Operator_Status,
       po.Port_Number, po.Power_Rating_kW, po.Port_Status, po.Reservation_Enabled,
       c.Connector_Code, c.Standard_Name, c.Is_DC_Fast
FROM Payment p
JOIN Charging_Session s ON p.Session_ID = s.Session_ID
JOIN Driver_Vehicle_Registration r ON s.Driver_ID = r.Driver_ID AND s.Vehicle_ID = r.Vehicle_ID
JOIN Driver d ON r.Driver_ID = d.Driver_ID
JOIN Electric_Vehicle v ON r.Vehicle_ID = v.Vehicle_ID
JOIN Charging_Port po ON s.Station_ID = po.Station_ID AND s.Port_Number = po.Port_Number
JOIN Charging_Station st ON po.Station_ID = st.Station_ID
JOIN Station_Operator o ON st.Operator_ID = o.Operator_ID
JOIN Connector_Standard c ON po.Connector_Code = c.Connector_Code;
 
SELECT (SELECT COUNT(*) FROM Payment) AS Payments,
       (SELECT COUNT(*) FROM EV_Master_Payment) AS Rebuilt_Rows;
 
-- E. FD checks on the rebuilt rows: each query must return an empty set
SELECT Driver_ID  FROM EV_Master_Payment GROUP BY Driver_ID  HAVING COUNT(DISTINCT Email) > 1 OR COUNT(DISTINCT Full_Name) > 1;
SELECT Station_ID FROM EV_Master_Payment GROUP BY Station_ID HAVING COUNT(DISTINCT Operator_ID) > 1 OR COUNT(DISTINCT Location) > 1;
SELECT Vehicle_ID FROM EV_Master_Payment GROUP BY Vehicle_ID HAVING COUNT(DISTINCT License_Plate) > 1 OR COUNT(DISTINCT Model) > 1;

-- ============ PHASE 4: 2.1 revenue report ============
CALL sp_station_revenue_report('2026-10-01', '2026-10-31');
CALL sp_station_revenue_report('2026-10-31', '2026-10-01');   -- invalid period

-- ============ PHASE 4: 2.2 expire reservations ============
-- setup: one future reservation, and port 1-2 held as Reserved
INSERT INTO Reservation (Driver_ID, Station_ID, Port_Number, Reservation_Start, Reservation_End)
VALUES (2, 2, 1, '2026-12-20 09:00:00', '2026-12-20 10:00:00');
UPDATE Charging_Port SET Port_Status = 'Reserved' WHERE Station_ID = 1 AND Port_Number = 2;
 
SELECT Reservation_ID AS Res_ID, Reservation_End, Reservation_Status FROM Reservation;
SET @expired = 0;
CALL sp_expire_reservations('2026-12-09 12:00:00', @expired);
SELECT @expired AS Reservations_Expired;
SELECT Reservation_ID AS Res_ID, Reservation_End, Reservation_Status FROM Reservation;
SELECT Port_Status FROM Charging_Port WHERE Station_ID = 1 AND Port_Number = 2;

-- ============ PHASE 4: 3.1 start session ============
CALL sp_start_session(2, 'MA3ZB5EV7M2000002', 1, 1, '2026-12-09 10:00:00', @sid, @msg);
SELECT @sid AS Session_ID, @msg AS Message;
SELECT Port_Status FROM Charging_Port WHERE Station_ID = 1 AND Port_Number = 1;
CALL sp_start_session(3, 'MA1TA2EV9L1000001', 1, 2, NULL, @sid2, @msg2);  -- not registered
SELECT @sid2 AS Session_ID, @msg2 AS Message;
CALL sp_start_session(4, 'MA1TA2EV9L1000001', 1, 2, NULL, @sid3, @msg3);  -- driver Pending
SELECT @sid3 AS Session_ID, @msg3 AS Message;

-- ============ PHASE 4: 3.2 end session ============
CALL sp_end_session(@sid, 30.00, 'Wallet', '2026-12-09 10:40:00', @pid, @amt, @msg);
SELECT @pid AS Payment_ID, @amt AS Amount_Due, @msg AS Message;
SELECT Port_Status FROM Charging_Port WHERE Station_ID = 1 AND Port_Number = 1;
CALL sp_end_session(@sid, 30.00, 'Wallet', NULL, @pid2, @amt2, @msg2);    -- ended twice
SELECT @pid2 AS Payment_ID, @amt2 AS Amount_Due, @msg2 AS Message;

-- ============ PHASE 4: 4.1 session cost ============
SELECT Session_ID, Energy_Consumed_kWh, fn_session_cost(Session_ID) AS Cost
  FROM Charging_Session;
SELECT fn_session_cost(99);                                    -- fails: no such session

-- ============ PHASE 4: 4.2 compatibility ============
SELECT v.Model, p.Station_ID, p.Port_Number, p.Connector_Code,
       fn_is_compatible(v.Vehicle_ID, p.Station_ID, p.Port_Number) AS Compatible
  FROM Electric_Vehicle v CROSS JOIN Charging_Port p
 WHERE v.Model = 'Nexon EV';
SELECT fn_is_compatible('MA1TA2EV9L1000001', 9, 9);            -- fails: no such port

-- ============ PHASE 4: 5.1 session trigger ============
INSERT INTO Charging_Session (Driver_ID, Vehicle_ID, Station_ID, Port_Number, Start_Time)
VALUES (4, 'MA1TA2EV9L1000001', 1, 2, '2026-12-09 11:00:00');  -- fails: driver Pending
INSERT INTO Charging_Session (Driver_ID, Vehicle_ID, Station_ID, Port_Number, Start_Time)
VALUES (1, 'MA1TA2EV9L1000001', 2, 1, '2026-12-09 11:00:00');  -- fails: CHAdeMO port
INSERT INTO Charging_Session (Driver_ID, Vehicle_ID, Station_ID, Port_Number, Start_Time)
VALUES (2, 'MA3ZB5EV7M2000002', 2, 2, '2026-12-09 11:00:00');  -- fails: port Faulty
INSERT INTO Charging_Session (Driver_ID, Vehicle_ID, Station_ID, Port_Number, Start_Time)
VALUES (1, 'MA1TA2EV9L1000001', 1, 2, '2026-12-09 11:00:00');  -- valid
INSERT INTO Charging_Session (Driver_ID, Vehicle_ID, Station_ID, Port_Number, Start_Time)
VALUES (2, 'MA1TA2EV9L1000001', 1, 2, '2026-12-09 11:05:00');  -- fails: port in use
CALL sp_end_session(LAST_INSERT_ID(), 8.00, 'RFID_Account', '2026-12-09 11:30:00',
                    @p, @a, @m);                               -- tidy up

-- ============ PHASE 4: 5.2 payment trigger ============
UPDATE Payment SET Payment_Status = 'Successful' WHERE Payment_ID = @pid;  -- allowed
UPDATE Payment SET Payment_Status = 'Refunded'   WHERE Payment_ID = @pid;  -- allowed
UPDATE Payment SET Payment_Status = 'Successful' WHERE Payment_ID = 3;     -- fails
UPDATE Payment SET Amount_Due = 500.00           WHERE Payment_ID = 1;     -- fails
SELECT Audit_ID, Payment_ID, Old_Status, New_Status, Changed_By FROM Payment_Audit;
