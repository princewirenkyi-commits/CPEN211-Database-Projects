-- =====================================================================
-- CPEN 211 Project 2 - File 08: Database objects used by the application
-- Run AFTER 02_seed_data.sql (so the seed data is not billed twice) and
-- after 06_security.sql.
--   psql -d hospital_db -f sql/08_app_support.sql
-- =====================================================================

-- ---------------------------------------------------------------------
-- Automatic billing. A doctor has NO permission on bills, so these
-- trigger functions run as their owner (SECURITY DEFINER) - the doctor can
-- create a bill only indirectly, by recording a consultation/prescription.
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION trg_bill_new_consultation() RETURNS TRIGGER
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_patient INT; v_fee NUMERIC; v_spec VARCHAR; v_bill INT;
BEGIN
    SELECT a.patient_id, d.consultation_fee, d.specialization
    INTO   v_patient, v_fee, v_spec
    FROM   appointments a JOIN doctors d ON d.doctor_id = a.doctor_id
    WHERE  a.appointment_id = NEW.appointment_id;

    INSERT INTO bills (patient_id, consultation_id, bill_date, total_amount)
    VALUES (v_patient, NEW.consultation_id, NEW.consultation_date::date, v_fee)
    RETURNING bill_id INTO v_bill;

    INSERT INTO bill_items (bill_id, item_type, description, quantity, unit_price)
    VALUES (v_bill, 'Consultation', 'Consultation fee - ' || v_spec, 1, v_fee);

    UPDATE appointments SET status = 'Completed' WHERE appointment_id = NEW.appointment_id;
    RETURN NEW;
END $$;

CREATE OR REPLACE FUNCTION trg_bill_new_prescription() RETURNS TRIGGER
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_bill INT; v_name VARCHAR; v_price NUMERIC;
BEGIN
    SELECT bill_id INTO v_bill FROM bills WHERE consultation_id = NEW.consultation_id;
    IF v_bill IS NULL THEN RETURN NEW; END IF;
    SELECT medication_name || ' ' || strength, unit_price INTO v_name, v_price
    FROM   medications WHERE medication_id = NEW.medication_id;

    INSERT INTO bill_items (bill_id, item_type, description, quantity, unit_price)
    VALUES (v_bill, 'Medication', v_name, NEW.quantity, v_price);
    UPDATE bills SET total_amount = total_amount + NEW.quantity * v_price WHERE bill_id = v_bill;
    RETURN NEW;
END $$;

REVOKE ALL ON FUNCTION trg_bill_new_consultation(), trg_bill_new_prescription() FROM PUBLIC;

DROP TRIGGER IF EXISTS bill_on_consultation ON consultations;
CREATE TRIGGER bill_on_consultation AFTER INSERT ON consultations
FOR EACH ROW EXECUTE FUNCTION trg_bill_new_consultation();

DROP TRIGGER IF EXISTS bill_on_prescription ON prescriptions;
CREATE TRIGGER bill_on_prescription AFTER INSERT ON prescriptions
FOR EACH ROW EXECUTE FUNCTION trg_bill_new_prescription();

-- Admin runs payments through the safe routine from file 05
GRANT EXECUTE ON FUNCTION process_payment(INT, NUMERIC, VARCHAR, VARCHAR) TO hospital_admin;
