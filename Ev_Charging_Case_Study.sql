-- EV Charging: SETUP. Run this whole file once (it drops and rebuilds ev_charging).

-- ============ PHASE 3: tables ============
-- EV Charging Network Management System - Phase 3 (normalized tables, BCNF)
-- 11 tables, same as the Phase 2 ER diagram (9 entities, 10 relationships)
DROP DATABASE IF EXISTS ev_charging;
CREATE DATABASE ev_charging;
USE ev_charging;
 
CREATE TABLE Connector_Standard (
    Connector_Code VARCHAR(10) PRIMARY KEY,
    Standard_Name  VARCHAR(50) NOT NULL,
    Is_DC_Fast     BOOLEAN NOT NULL DEFAULT FALSE
);
 
CREATE TABLE Station_Operator (
    Operator_ID     INT AUTO_INCREMENT PRIMARY KEY,
    Legal_Name      VARCHAR(100) NOT NULL UNIQUE,
    Contact_Email   VARCHAR(100) NOT NULL,
    Status          VARCHAR(10) NOT NULL DEFAULT 'Active',
    CONSTRAINT chk_operator_status CHECK (Status IN ('Active','Inactive','Suspended'))
);
 
CREATE TABLE Driver (
    Driver_ID           INT AUTO_INCREMENT PRIMARY KEY,
    Full_Name           VARCHAR(100) NOT NULL,
    Email               VARCHAR(100) NOT NULL UNIQUE,
    Phone               VARCHAR(20) NOT NULL,
    Verification_Status VARCHAR(10) NOT NULL DEFAULT 'Pending',
    CONSTRAINT chk_driver_verif CHECK (Verification_Status IN ('Pending','Verified','Rejected','Suspended'))
);
 
CREATE TABLE Electric_Vehicle (
    Vehicle_ID           VARCHAR(17) PRIMARY KEY,   -- VIN
    License_Plate        VARCHAR(15) NOT NULL UNIQUE,
    Make                 VARCHAR(50) NOT NULL,
    Model                VARCHAR(50) NOT NULL,
    Battery_Capacity_kWh DECIMAL(6,2),
    CONSTRAINT chk_battery CHECK (Battery_Capacity_kWh > 0)
);
 
CREATE TABLE Charging_Station (
    Station_ID      INT AUTO_INCREMENT PRIMARY KEY,
    Operator_ID     INT NOT NULL,
    Station_Name    VARCHAR(100) NOT NULL,
    Location        VARCHAR(200) NOT NULL,
    Operating_Hours VARCHAR(50),
    CONSTRAINT fk_station_operator FOREIGN KEY (Operator_ID) REFERENCES Station_Operator(Operator_ID)
);
 
CREATE TABLE Charging_Port (
    Station_ID          INT NOT NULL,
    Port_Number         INT NOT NULL,
    Connector_Code      VARCHAR(10) NOT NULL,
    Power_Rating_kW     DECIMAL(6,2),
    Port_Status         VARCHAR(12) NOT NULL DEFAULT 'Available',
    Reservation_Enabled BOOLEAN NOT NULL DEFAULT FALSE,
    PRIMARY KEY (Station_ID, Port_Number),
    CONSTRAINT fk_port_station   FOREIGN KEY (Station_ID) REFERENCES Charging_Station(Station_ID) ON DELETE CASCADE,
    CONSTRAINT fk_port_connector FOREIGN KEY (Connector_Code) REFERENCES Connector_Standard(Connector_Code),
    CONSTRAINT chk_port_status CHECK (Port_Status IN ('Available','Occupied','Reserved','Faulty','Maintenance'))
);
 
CREATE TABLE Driver_Vehicle_Registration (
    Driver_ID         INT NOT NULL,
    Vehicle_ID        VARCHAR(17) NOT NULL,
    Ownership_Type    VARCHAR(20),
    Registration_Date DATE NOT NULL,
    Is_Primary_Driver BOOLEAN NOT NULL DEFAULT FALSE,
    PRIMARY KEY (Driver_ID, Vehicle_ID),
    CONSTRAINT fk_reg_driver  FOREIGN KEY (Driver_ID)  REFERENCES Driver(Driver_ID),
    CONSTRAINT fk_reg_vehicle FOREIGN KEY (Vehicle_ID) REFERENCES Electric_Vehicle(Vehicle_ID)
);
 
CREATE TABLE Vehicle_Connector_Compatibility (
    Vehicle_ID     VARCHAR(17) NOT NULL,
    Connector_Code VARCHAR(10) NOT NULL,
    PRIMARY KEY (Vehicle_ID, Connector_Code),
    CONSTRAINT fk_vcc_vehicle   FOREIGN KEY (Vehicle_ID)     REFERENCES Electric_Vehicle(Vehicle_ID),
    CONSTRAINT fk_vcc_connector FOREIGN KEY (Connector_Code) REFERENCES Connector_Standard(Connector_Code)
);
 
CREATE TABLE Charging_Session (
    Session_ID          INT AUTO_INCREMENT PRIMARY KEY,
    Driver_ID           INT NOT NULL,
    Vehicle_ID          VARCHAR(17) NOT NULL,
    Station_ID          INT NOT NULL,
    Port_Number         INT NOT NULL,
    Start_Time          DATETIME NOT NULL,
    End_Time            DATETIME,
    Energy_Consumed_kWh DECIMAL(8,2),
    Session_Status      VARCHAR(12) NOT NULL DEFAULT 'Initiated',
    -- the driver must be registered for this vehicle (R1)
    CONSTRAINT fk_session_registration FOREIGN KEY (Driver_ID, Vehicle_ID)
        REFERENCES Driver_Vehicle_Registration(Driver_ID, Vehicle_ID),
    CONSTRAINT fk_session_port FOREIGN KEY (Station_ID, Port_Number)
        REFERENCES Charging_Port(Station_ID, Port_Number),
    CONSTRAINT chk_session_status CHECK (Session_Status IN ('Initiated','Active','Completed','Interrupted','Cancelled')),
    CONSTRAINT chk_session_energy CHECK (Energy_Consumed_kWh IS NULL OR Energy_Consumed_kWh >= 0),
    CONSTRAINT chk_session_time   CHECK (End_Time IS NULL OR End_Time > Start_Time)
);
 
CREATE TABLE Payment (
    Payment_ID     INT AUTO_INCREMENT PRIMARY KEY,
    Session_ID     INT NOT NULL,
    Amount_Due     DECIMAL(10,2) NOT NULL,
    Payment_Method VARCHAR(15) NOT NULL,
    Payment_Status VARCHAR(10) NOT NULL DEFAULT 'Pending',
    CONSTRAINT fk_payment_session FOREIGN KEY (Session_ID) REFERENCES Charging_Session(Session_ID),
    CONSTRAINT chk_amount CHECK (Amount_Due >= 0),
    CONSTRAINT chk_method CHECK (Payment_Method IN ('Credit_Card','Debit_Card','Wallet','RFID_Account','App_Balance')),
    CONSTRAINT chk_pay_status CHECK (Payment_Status IN ('Pending','Successful','Failed','Refunded'))
);
 
CREATE TABLE Reservation (
    Reservation_ID     INT AUTO_INCREMENT PRIMARY KEY,
    Driver_ID          INT NOT NULL,
    Station_ID         INT NOT NULL,
    Port_Number        INT NOT NULL,
    Reservation_Start  DATETIME NOT NULL,
    Reservation_End    DATETIME NOT NULL,
    Reservation_Status VARCHAR(10) NOT NULL DEFAULT 'Active',
    -- (Station_ID, Port_Number, Reservation_Start) is a second candidate key
    CONSTRAINT uq_res_port_start UNIQUE (Station_ID, Port_Number, Reservation_Start),
    CONSTRAINT fk_res_driver FOREIGN KEY (Driver_ID) REFERENCES Driver(Driver_ID),
    CONSTRAINT fk_res_port   FOREIGN KEY (Station_ID, Port_Number) REFERENCES Charging_Port(Station_ID, Port_Number),
    CONSTRAINT chk_res_time   CHECK (Reservation_End > Reservation_Start),
    CONSTRAINT chk_res_status CHECK (Reservation_Status IN ('Active','Fulfilled','Expired','Cancelled'))
);

-- ============ PHASE 3: sample data ============
USE ev_charging;
 
INSERT INTO Connector_Standard VALUES
 ('CCS2','Combined Charging System 2',TRUE),
 ('Type2','IEC Type 2',FALSE),
 ('CHAdeMO','CHAdeMO',TRUE);
 
INSERT INTO Station_Operator (Legal_Name,Contact_Email) VALUES
 ('VoltGrid Energy','ops@voltgrid.com'),
 ('GreenPlug Networks','hello@greenplug.com');
 
INSERT INTO Driver (Full_Name,Email,Phone,Verification_Status) VALUES
 ('Aarav Mehta','aarav@example.com','9900000001','Verified'),
 ('Simran Kaur','simran@example.com','9900000002','Verified'),
 ('Rohan Verma','rohan@example.com','9900000003','Verified'),
 ('Neha Sharma','neha@example.com','9900000004','Pending');
 
INSERT INTO Electric_Vehicle VALUES
 ('MA1TA2EV9L1000001','PB65AB1234','Tata','Nexon EV',40.5),
 ('MA3ZB5EV7M2000002','CH01CD5678','MG','ZS EV',50.3),
 ('KMHK3811AP3000003','PB10EF9012','Hyundai','Kona Electric',39.2);
 
INSERT INTO Charging_Station (Operator_ID,Station_Name,Location,Operating_Hours) VALUES
 (1,'VoltGrid Sector 17','Sector 17, Chandigarh','24/7'),
 (2,'GreenPlug Mall Road','Mall Road, Ludhiana','06:00-23:00');
 
INSERT INTO Charging_Port (Station_ID,Port_Number,Connector_Code,Power_Rating_kW,Port_Status,Reservation_Enabled) VALUES
 (1,1,'CCS2',60,'Available',FALSE),
 (1,2,'Type2',22,'Available',TRUE),
 (2,1,'CHAdeMO',50,'Available',TRUE),
 (2,2,'CCS2',120,'Faulty',FALSE);
 
INSERT INTO Driver_Vehicle_Registration VALUES
 (1,'MA1TA2EV9L1000001','Owner','2026-02-01',TRUE),
 (2,'MA1TA2EV9L1000001','Family','2026-02-05',FALSE),
 (2,'MA3ZB5EV7M2000002','Owner','2026-03-10',TRUE),
 (3,'KMHK3811AP3000003','Owner','2026-04-02',TRUE);
 
INSERT INTO Vehicle_Connector_Compatibility VALUES
 ('MA1TA2EV9L1000001','CCS2'),('MA1TA2EV9L1000001','Type2'),
 ('MA3ZB5EV7M2000002','CCS2'),
 ('KMHK3811AP3000003','CHAdeMO');
 
INSERT INTO Charging_Session (Driver_ID,Vehicle_ID,Station_ID,Port_Number,Start_Time,End_Time,Energy_Consumed_kWh,Session_Status) VALUES
 (1,'MA1TA2EV9L1000001',1,1,'2026-10-10 09:00:00','2026-10-10 09:45:00',25.00,'Completed'),
 (2,'MA3ZB5EV7M2000002',1,1,'2026-10-11 18:00:00','2026-10-11 18:30:00',10.00,'Completed'),
 (3,'KMHK3811AP3000003',2,1,'2026-10-12 11:00:00','2026-10-12 11:30:00',20.00,'Completed');
 
-- Session 3 had a failed first attempt, then a successful retry (R8: one session, many payments)
INSERT INTO Payment (Session_ID,Amount_Due,Payment_Method,Payment_Status) VALUES
 (1,470.00,'Wallet','Successful'),
 (2,200.00,'Credit_Card','Successful'),
 (3,345.00,'App_Balance','Failed'),
 (3,345.00,'Debit_Card','Successful');
 
INSERT INTO Reservation (Driver_ID,Station_ID,Port_Number,Reservation_Start,Reservation_End) VALUES
 (1,1,2,'2026-10-20 10:00:00','2026-10-20 11:00:00'),
 (3,2,1,'2026-10-21 15:00:00','2026-10-21 16:00:00');

-- ============ PHASE 4: support tables ============
CREATE TABLE Payment_Audit (
    Audit_ID    INT AUTO_INCREMENT PRIMARY KEY,
    Payment_ID  INT NOT NULL,
    Old_Status  VARCHAR(10),
    New_Status  VARCHAR(10),
    Old_Amount  DECIMAL(10,2),
    New_Amount  DECIMAL(10,2),
    Changed_By  VARCHAR(100) NOT NULL,
    Changed_At  DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_audit_payment FOREIGN KEY (Payment_ID) REFERENCES Payment(Payment_ID)
);
 
CREATE TABLE Station_Revenue_Report (
    Period_From      DATE NOT NULL,
    Period_To        DATE NOT NULL,
    Station_ID       INT NOT NULL,
    Station_Name     VARCHAR(100) NOT NULL,
    Operator_Name    VARCHAR(100) NOT NULL,
    Total_Sessions   INT NOT NULL,
    Total_Energy_kWh DECIMAL(10,2) NOT NULL,
    Total_Revenue    DECIMAL(12,2) NOT NULL,
    Generated_At     DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (Period_From, Period_To, Station_ID),
    CONSTRAINT fk_report_station FOREIGN KEY (Station_ID)
        REFERENCES Charging_Station(Station_ID)
);

-- ============ 2.1 sp_station_revenue_report ============
DELIMITER $$
CREATE PROCEDURE sp_station_revenue_report(IN p_from DATE, IN p_to DATE)
BEGIN
    DECLARE v_done      INT DEFAULT 0;
    DECLARE v_station   INT;
    DECLARE v_name      VARCHAR(100);
    DECLARE v_operator  VARCHAR(100);
    DECLARE v_sessions  INT;
    DECLARE v_energy    DECIMAL(10,2);
    DECLARE v_revenue   DECIMAL(12,2);
    DECLARE v_count     INT DEFAULT 0;
    DECLARE v_msg       TEXT;
 
    DECLARE cur_station CURSOR FOR
        SELECT st.Station_ID, st.Station_Name, o.Legal_Name
          FROM Charging_Station st
          JOIN Station_Operator o ON st.Operator_ID = o.Operator_ID
         ORDER BY st.Station_ID;
 
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = 1;
 
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1 v_msg = MESSAGE_TEXT;
        ROLLBACK;
        SELECT CONCAT('Report failed: ', v_msg) AS Error_Message;
    END;
 
    IF p_from IS NULL OR p_to IS NULL OR p_from > p_to THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Invalid report period';
    END IF;
 
    START TRANSACTION;
    OPEN cur_station;
 
    station_loop: LOOP
        FETCH cur_station INTO v_station, v_name, v_operator;
        IF v_done = 1 THEN
            LEAVE station_loop;
        END IF;
 
        -- completed sessions and energy of this station in the period
        SELECT COUNT(*), COALESCE(SUM(Energy_Consumed_kWh), 0)
          INTO v_sessions, v_energy
          FROM Charging_Session
         WHERE Station_ID = v_station AND Session_Status = 'Completed'
           AND DATE(Start_Time) BETWEEN p_from AND p_to;
 
        -- money actually received (successful payments only)
        SELECT COALESCE(SUM(p.Amount_Due), 0)
          INTO v_revenue
          FROM Payment p
          JOIN Charging_Session s ON p.Session_ID = s.Session_ID
         WHERE s.Station_ID = v_station AND p.Payment_Status = 'Successful'
           AND DATE(s.Start_Time) BETWEEN p_from AND p_to;
 
        INSERT INTO Station_Revenue_Report
            (Period_From, Period_To, Station_ID, Station_Name, Operator_Name,
             Total_Sessions, Total_Energy_kWh, Total_Revenue)
        VALUES (p_from, p_to, v_station, v_name, v_operator,
                v_sessions, v_energy, v_revenue)
        ON DUPLICATE KEY UPDATE
            Total_Sessions = VALUES(Total_Sessions),
            Total_Energy_kWh = VALUES(Total_Energy_kWh),
            Total_Revenue = VALUES(Total_Revenue),
            Generated_At = CURRENT_TIMESTAMP;
 
        SET v_count = v_count + 1;
    END LOOP;
 
    CLOSE cur_station;
    COMMIT;
 
    SELECT CONCAT(v_count, ' stations processed') AS Status;
    SELECT Station_ID, Station_Name, Total_Sessions, Total_Energy_kWh, Total_Revenue
      FROM Station_Revenue_Report
     WHERE Period_From = p_from AND Period_To = p_to
     ORDER BY Station_ID;
END$$
DELIMITER ;

-- ============ 2.2 sp_expire_reservations ============
DELIMITER $$
CREATE PROCEDURE sp_expire_reservations(IN p_as_of DATETIME, INOUT p_expired_count INT)
BEGIN
    DECLARE v_done    INT DEFAULT 0;
    DECLARE v_res_id  INT;
    DECLARE v_station INT;
    DECLARE v_port    INT;
    DECLARE v_msg     TEXT;
 
    DECLARE cur_res CURSOR FOR
        SELECT Reservation_ID, Station_ID, Port_Number
          FROM Reservation
         WHERE Reservation_Status = 'Active'
           AND Reservation_End < p_as_of
         ORDER BY Reservation_ID;
 
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = 1;
 
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1 v_msg = MESSAGE_TEXT;
        ROLLBACK;
        SET v_msg = CONCAT('Expiry rolled back: ', v_msg);
        RESIGNAL SET MESSAGE_TEXT = v_msg;
    END;
 
    SET p_as_of = COALESCE(p_as_of, NOW());
    SET p_expired_count = COALESCE(p_expired_count, 0);
 
    START TRANSACTION;
    OPEN cur_res;
 
    res_loop: LOOP
        FETCH cur_res INTO v_res_id, v_station, v_port;
        IF v_done = 1 THEN
            LEAVE res_loop;
        END IF;
 
        UPDATE Reservation SET Reservation_Status = 'Expired'
         WHERE Reservation_ID = v_res_id;
 
        -- free the port only if no other active reservation still holds it
        UPDATE Charging_Port SET Port_Status = 'Available'
         WHERE Station_ID = v_station AND Port_Number = v_port
           AND Port_Status = 'Reserved'
           AND NOT EXISTS (SELECT 1 FROM Reservation
                            WHERE Station_ID = v_station AND Port_Number = v_port
                              AND Reservation_Status = 'Active');
 
        SET p_expired_count = p_expired_count + 1;
    END LOOP;
 
    CLOSE cur_res;
    COMMIT;
END$$
DELIMITER ;

-- ============ 3.1 sp_start_session ============
DELIMITER $$
CREATE PROCEDURE sp_start_session(
    IN  p_driver_id   INT,
    IN  p_vehicle_id  VARCHAR(17),
    IN  p_station_id  INT,
    IN  p_port_number INT,
    IN  p_start_time  DATETIME,      -- NULL = now
    OUT p_session_id  INT,
    OUT p_message     VARCHAR(200))
BEGIN
    DECLARE v_port_status VARCHAR(12);
    DECLARE v_msg  TEXT;
    DECLARE not_registered CONDITION FOR 1452;   -- foreign key error
 
    -- driver is not registered for this vehicle (composite FK of Phase 3)
    DECLARE EXIT HANDLER FOR not_registered
    BEGIN
        ROLLBACK;
        SET p_session_id = NULL;
        SET p_message = 'Failed: driver is not registered for this vehicle';
    END;
 
    -- any other error, including SIGNALs from trg_session_before_insert
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1 v_msg = MESSAGE_TEXT;
        ROLLBACK;
        SET p_session_id = NULL;
        SET p_message = CONCAT('Failed: ', v_msg);
    END;
 
    START TRANSACTION;
 
    -- lock the port row so two drivers cannot take the same port together
    SELECT Port_Status INTO v_port_status
      FROM Charging_Port
     WHERE Station_ID = p_station_id AND Port_Number = p_port_number
       FOR UPDATE;
 
    IF v_port_status IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Charging port does not exist';
    END IF;
 
    INSERT INTO Charging_Session
        (Driver_ID, Vehicle_ID, Station_ID, Port_Number, Start_Time, Session_Status)
    VALUES (p_driver_id, p_vehicle_id, p_station_id, p_port_number,
            COALESCE(p_start_time, NOW()), 'Active');
 
    SET p_session_id = LAST_INSERT_ID();
 
    UPDATE Charging_Port SET Port_Status = 'Occupied'
     WHERE Station_ID = p_station_id AND Port_Number = p_port_number;
 
    COMMIT;
    SET p_message = CONCAT('Session ', p_session_id, ' started on port ',
                           p_station_id, '-', p_port_number);
END$$
DELIMITER ;

-- ============ 3.2 sp_end_session ============
DELIMITER $$
CREATE PROCEDURE sp_end_session(
    IN  p_session_id  INT,
    IN  p_energy_kwh  DECIMAL(8,2),
    IN  p_method      VARCHAR(15),
    IN  p_end_time    DATETIME,      -- NULL = now
    OUT p_payment_id  INT,
    OUT p_amount      DECIMAL(10,2),
    OUT p_message     VARCHAR(200))
BEGIN
    DECLARE v_status  VARCHAR(12);
    DECLARE v_station INT;
    DECLARE v_port    INT;
    DECLARE v_msg     TEXT;
 
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1 v_msg = MESSAGE_TEXT;
        ROLLBACK;
        SET p_payment_id = NULL;
        SET p_amount = NULL;
        SET p_message = CONCAT('Failed: ', v_msg);
    END;
 
    IF p_energy_kwh IS NULL OR p_energy_kwh < 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Energy consumed must be 0 or more';
    END IF;
 
    START TRANSACTION;
 
    SELECT Session_Status, Station_ID, Port_Number
      INTO v_status, v_station, v_port
      FROM Charging_Session
     WHERE Session_ID = p_session_id
       FOR UPDATE;
 
    IF v_status IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Session does not exist';
    ELSEIF v_status NOT IN ('Initiated','Active') THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Session is not running, it cannot be ended again';
    END IF;
 
    UPDATE Charging_Session
       SET End_Time = COALESCE(p_end_time, NOW()),
           Energy_Consumed_kWh = p_energy_kwh,
           Session_Status = 'Completed'
     WHERE Session_ID = p_session_id;
 
    UPDATE Charging_Port SET Port_Status = 'Available'
     WHERE Station_ID = v_station AND Port_Number = v_port;
 
    SET p_amount = fn_session_cost(p_session_id);
 
    INSERT INTO Payment (Session_ID, Amount_Due, Payment_Method, Payment_Status)
    VALUES (p_session_id, p_amount, p_method, 'Pending');
 
    SET p_payment_id = LAST_INSERT_ID();
 
    COMMIT;
    SET p_message = CONCAT('Session ', p_session_id, ' completed, payment ',
                           p_payment_id, ' created');
END$$
DELIMITER ;

-- ============ 4.1 fn_session_cost ============
DELIMITER $$
CREATE FUNCTION fn_session_cost(p_session_id INT)
RETURNS DECIMAL(10,2)
READS SQL DATA
BEGIN
    DECLARE v_energy DECIMAL(8,2);
    DECLARE v_is_dc  BOOLEAN;
    DECLARE v_found  INT DEFAULT 1;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_found = 0;
 
    IF p_session_id IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Session ID cannot be NULL';
    END IF;
 
    SELECT s.Energy_Consumed_kWh, c.Is_DC_Fast
      INTO v_energy, v_is_dc
      FROM Charging_Session s
      JOIN Charging_Port p
        ON s.Station_ID = p.Station_ID AND s.Port_Number = p.Port_Number
      JOIN Connector_Standard c ON p.Connector_Code = c.Connector_Code
     WHERE s.Session_ID = p_session_id;
 
    IF v_found = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Session does not exist';
    END IF;
 
    -- session still running: nothing to bill yet
    IF v_energy IS NULL THEN
        RETURN 0.00;
    END IF;
 
    RETURN ROUND(v_energy * IF(v_is_dc, 18, 12) + 20, 2);
END$$
DELIMITER ;

-- ============ 4.2 fn_is_compatible ============
DELIMITER $$
CREATE FUNCTION fn_is_compatible(p_vehicle_id VARCHAR(17), p_station_id INT,
                                 p_port_number INT)
RETURNS TINYINT
READS SQL DATA
BEGIN
    DECLARE v_connector VARCHAR(10);
    DECLARE v_found     INT DEFAULT 1;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_found = 0;
 
    IF p_vehicle_id IS NULL OR p_station_id IS NULL OR p_port_number IS NULL THEN
        RETURN 0;
    END IF;
 
    IF NOT EXISTS (SELECT 1 FROM Electric_Vehicle WHERE Vehicle_ID = p_vehicle_id) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Vehicle does not exist';
    END IF;
 
    SELECT Connector_Code INTO v_connector
      FROM Charging_Port
     WHERE Station_ID = p_station_id AND Port_Number = p_port_number;
 
    IF v_found = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Charging port does not exist';
    END IF;
 
    IF EXISTS (SELECT 1 FROM Vehicle_Connector_Compatibility
                WHERE Vehicle_ID = p_vehicle_id AND Connector_Code = v_connector) THEN
        RETURN 1;
    END IF;
    RETURN 0;
END$$
DELIMITER ;

-- ============ 5.1 trg_session_before_insert ============
DELIMITER $$
CREATE TRIGGER trg_session_before_insert
BEFORE INSERT ON Charging_Session
FOR EACH ROW
BEGIN
    DECLARE v_verification VARCHAR(10);
    DECLARE v_port_status  VARCHAR(12);
    DECLARE v_msg          VARCHAR(128);
 
    -- Rule 1: only a Verified driver can charge
    SELECT Verification_Status INTO v_verification
      FROM Driver WHERE Driver_ID = NEW.Driver_ID;
    IF v_verification IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Driver does not exist';
    ELSEIF v_verification <> 'Verified' THEN
        SET v_msg = CONCAT('Driver ', NEW.Driver_ID, ' is ', v_verification,
                           ', only Verified drivers can charge');
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
    END IF;
 
    -- Rule 2: the port must be usable
    SELECT Port_Status INTO v_port_status
      FROM Charging_Port
     WHERE Station_ID = NEW.Station_ID AND Port_Number = NEW.Port_Number;
    IF v_port_status IN ('Faulty','Maintenance') THEN
        SET v_msg = CONCAT('Port ', NEW.Station_ID, '-', NEW.Port_Number, ' is ',
                           v_port_status);
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
    END IF;
 
    -- Rule 3: vehicle connector must match the port connector
    IF fn_is_compatible(NEW.Vehicle_ID, NEW.Station_ID, NEW.Port_Number) = 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Vehicle does not support the connector of this port';
    END IF;
 
    -- Rule 4: only one running session per port
    IF EXISTS (SELECT 1 FROM Charging_Session
                WHERE Station_ID = NEW.Station_ID AND Port_Number = NEW.Port_Number
                  AND Session_Status IN ('Initiated','Active')) THEN
        SET v_msg = CONCAT('Port ', NEW.Station_ID, '-', NEW.Port_Number,
                           ' already has a running session');
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
    END IF;
END$$
DELIMITER ;

-- ============ 5.2 trg_payment_before_update ============
DELIMITER $$
CREATE TRIGGER trg_payment_before_update
BEFORE UPDATE ON Payment
FOR EACH ROW
BEGIN
    DECLARE v_msg VARCHAR(128);
 
    IF NEW.Session_ID <> OLD.Session_ID THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'A payment cannot be moved to another session';
    END IF;
 
    -- allowed: Pending -> Successful/Failed, Successful -> Refunded
    IF NEW.Payment_Status <> OLD.Payment_Status AND NOT (
           (OLD.Payment_Status = 'Pending' AND NEW.Payment_Status IN ('Successful','Failed'))
        OR (OLD.Payment_Status = 'Successful' AND NEW.Payment_Status = 'Refunded')) THEN
        SET v_msg = CONCAT('Invalid status change for payment ', OLD.Payment_ID, ': ',
                           OLD.Payment_Status, ' -> ', NEW.Payment_Status);
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
    END IF;
 
    -- the billed amount is frozen once the payment is no longer Pending
    IF NEW.Amount_Due <> OLD.Amount_Due AND OLD.Payment_Status <> 'Pending' THEN
        SET v_msg = CONCAT('Amount of payment ', OLD.Payment_ID, ' is locked (status ',
                           OLD.Payment_Status, ')');
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
    END IF;
 
    IF NEW.Payment_Status <> OLD.Payment_Status OR NEW.Amount_Due <> OLD.Amount_Due THEN
        INSERT INTO Payment_Audit
            (Payment_ID, Old_Status, New_Status, Old_Amount, New_Amount, Changed_By)
        VALUES (OLD.Payment_ID, OLD.Payment_Status, NEW.Payment_Status,
                OLD.Amount_Due, NEW.Amount_Due, CURRENT_USER());
    END IF;
END$$
DELIMITER ;
