--
-- PostgreSQL database dump
--

\restrict M6dMRztR824wY3Cc7bTxJrSdWkeYOlhkQHqaQrBM2iozibLGePerD77VSQO2gS6

-- Dumped from database version 15.20 (Homebrew)
-- Dumped by pg_dump version 15.20 (Homebrew)

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: current_doctor_id(); Type: FUNCTION; Schema: public; Owner: oyes
--

CREATE FUNCTION public.current_doctor_id() RETURNS integer
    LANGUAGE sql STABLE
    SET search_path TO 'public'
    AS $$ SELECT doctor_id FROM doctors WHERE db_username = current_user $$;


ALTER FUNCTION public.current_doctor_id() OWNER TO oyes;

--
-- Name: process_payment(integer, numeric, character varying, character varying); Type: FUNCTION; Schema: public; Owner: oyes
--

CREATE FUNCTION public.process_payment(p_bill_id integer, p_amount numeric, p_method character varying, p_reference character varying) RETURNS TABLE(out_payment_id integer, out_total numeric, out_amount_paid numeric, out_balance numeric, out_status character varying)
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_bill       bills%ROWTYPE;
    v_payment_id INT;
BEGIN
    -- 1. Duplicate check (the UNIQUE constraint on payment_reference is the final guard)
    IF EXISTS (SELECT 1 FROM payments p WHERE p.payment_reference = p_reference) THEN
        RAISE EXCEPTION 'Duplicate payment refused: reference % was already processed', p_reference
              USING ERRCODE = 'unique_violation';
    END IF;

    -- 2. Lock the bill so no other session can change it until we COMMIT/ROLLBACK
    SELECT * INTO v_bill FROM bills b WHERE b.bill_id = p_bill_id FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Bill % does not exist', p_bill_id;
    END IF;

    -- 3. Business rules
    IF p_amount <= 0 THEN
        RAISE EXCEPTION 'Payment amount must be positive';
    END IF;
    IF p_amount > v_bill.balance THEN
        RAISE EXCEPTION 'Payment of GH₵% exceeds outstanding balance of GH₵% on bill %',
              p_amount, v_bill.balance, p_bill_id;
    END IF;

    -- 4. Record the payment
    INSERT INTO payments (bill_id, amount, payment_method, payment_reference)
    VALUES (p_bill_id, p_amount, p_method, p_reference)
    RETURNING payment_id INTO v_payment_id;

    -- 5. Update the outstanding balance (balance/status are generated columns)
    UPDATE bills b SET amount_paid = b.amount_paid + p_amount WHERE b.bill_id = p_bill_id;

    RETURN QUERY
    SELECT v_payment_id, b.total_amount, b.amount_paid, b.balance, b.status
    FROM   bills b WHERE b.bill_id = p_bill_id;
END;
$$;


ALTER FUNCTION public.process_payment(p_bill_id integer, p_amount numeric, p_method character varying, p_reference character varying) OWNER TO oyes;

SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: appointments; Type: TABLE; Schema: public; Owner: oyes
--

CREATE TABLE public.appointments (
    appointment_id integer NOT NULL,
    patient_id integer NOT NULL,
    doctor_id integer NOT NULL,
    scheduled_at timestamp without time zone NOT NULL,
    reason character varying(200),
    status character varying(12) DEFAULT 'Scheduled'::character varying NOT NULL,
    created_at timestamp without time zone DEFAULT now() NOT NULL,
    CONSTRAINT appointments_status_check CHECK (((status)::text = ANY ((ARRAY['Scheduled'::character varying, 'Completed'::character varying, 'Cancelled'::character varying, 'No-Show'::character varying])::text[])))
);


ALTER TABLE public.appointments OWNER TO oyes;

--
-- Name: appointments_appointment_id_seq; Type: SEQUENCE; Schema: public; Owner: oyes
--

CREATE SEQUENCE public.appointments_appointment_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER TABLE public.appointments_appointment_id_seq OWNER TO oyes;

--
-- Name: appointments_appointment_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: oyes
--

ALTER SEQUENCE public.appointments_appointment_id_seq OWNED BY public.appointments.appointment_id;


--
-- Name: bill_items; Type: TABLE; Schema: public; Owner: oyes
--

CREATE TABLE public.bill_items (
    bill_item_id integer NOT NULL,
    bill_id integer NOT NULL,
    item_type character varying(15) NOT NULL,
    description character varying(150) NOT NULL,
    quantity smallint DEFAULT 1 NOT NULL,
    unit_price numeric(10,2) NOT NULL,
    line_total numeric(10,2) GENERATED ALWAYS AS (((quantity)::numeric * unit_price)) STORED,
    CONSTRAINT bill_items_item_type_check CHECK (((item_type)::text = ANY ((ARRAY['Consultation'::character varying, 'Medication'::character varying, 'Laboratory'::character varying, 'Procedure'::character varying])::text[]))),
    CONSTRAINT bill_items_quantity_check CHECK ((quantity > 0)),
    CONSTRAINT bill_items_unit_price_check CHECK ((unit_price >= (0)::numeric))
);


ALTER TABLE public.bill_items OWNER TO oyes;

--
-- Name: bill_items_bill_item_id_seq; Type: SEQUENCE; Schema: public; Owner: oyes
--

CREATE SEQUENCE public.bill_items_bill_item_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER TABLE public.bill_items_bill_item_id_seq OWNER TO oyes;

--
-- Name: bill_items_bill_item_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: oyes
--

ALTER SEQUENCE public.bill_items_bill_item_id_seq OWNED BY public.bill_items.bill_item_id;


--
-- Name: bills; Type: TABLE; Schema: public; Owner: oyes
--

CREATE TABLE public.bills (
    bill_id integer NOT NULL,
    patient_id integer NOT NULL,
    consultation_id integer,
    bill_date date DEFAULT CURRENT_DATE NOT NULL,
    total_amount numeric(10,2) NOT NULL,
    amount_paid numeric(10,2) DEFAULT 0 NOT NULL,
    balance numeric(10,2) GENERATED ALWAYS AS ((total_amount - amount_paid)) STORED,
    status character varying(15) GENERATED ALWAYS AS (
CASE
    WHEN (amount_paid = (0)::numeric) THEN 'Unpaid'::text
    WHEN (amount_paid < total_amount) THEN 'Partially Paid'::text
    ELSE 'Paid'::text
END) STORED,
    CONSTRAINT bills_amount_paid_check CHECK ((amount_paid >= (0)::numeric)),
    CONSTRAINT bills_total_amount_check CHECK ((total_amount >= (0)::numeric)),
    CONSTRAINT chk_not_overpaid CHECK ((amount_paid <= total_amount))
);


ALTER TABLE public.bills OWNER TO oyes;

--
-- Name: bills_bill_id_seq; Type: SEQUENCE; Schema: public; Owner: oyes
--

CREATE SEQUENCE public.bills_bill_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER TABLE public.bills_bill_id_seq OWNER TO oyes;

--
-- Name: bills_bill_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: oyes
--

ALTER SEQUENCE public.bills_bill_id_seq OWNED BY public.bills.bill_id;


--
-- Name: consultations; Type: TABLE; Schema: public; Owner: oyes
--

CREATE TABLE public.consultations (
    consultation_id integer NOT NULL,
    appointment_id integer NOT NULL,
    consultation_date timestamp without time zone NOT NULL,
    symptoms text,
    diagnosis character varying(200) NOT NULL,
    notes text,
    temperature_c numeric(4,1),
    blood_pressure character varying(7),
    CONSTRAINT consultations_blood_pressure_check CHECK (((blood_pressure)::text ~ '^[0-9]{2,3}/[0-9]{2,3}$'::text)),
    CONSTRAINT consultations_temperature_c_check CHECK (((temperature_c >= (30)::numeric) AND (temperature_c <= (45)::numeric)))
);


ALTER TABLE public.consultations OWNER TO oyes;

--
-- Name: consultations_consultation_id_seq; Type: SEQUENCE; Schema: public; Owner: oyes
--

CREATE SEQUENCE public.consultations_consultation_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER TABLE public.consultations_consultation_id_seq OWNER TO oyes;

--
-- Name: consultations_consultation_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: oyes
--

ALTER SEQUENCE public.consultations_consultation_id_seq OWNED BY public.consultations.consultation_id;


--
-- Name: departments; Type: TABLE; Schema: public; Owner: oyes
--

CREATE TABLE public.departments (
    department_id integer NOT NULL,
    department_name character varying(80) NOT NULL,
    location character varying(80) NOT NULL,
    phone_extension character varying(10)
);


ALTER TABLE public.departments OWNER TO oyes;

--
-- Name: departments_department_id_seq; Type: SEQUENCE; Schema: public; Owner: oyes
--

CREATE SEQUENCE public.departments_department_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER TABLE public.departments_department_id_seq OWNER TO oyes;

--
-- Name: departments_department_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: oyes
--

ALTER SEQUENCE public.departments_department_id_seq OWNED BY public.departments.department_id;


--
-- Name: doctors; Type: TABLE; Schema: public; Owner: oyes
--

CREATE TABLE public.doctors (
    doctor_id integer NOT NULL,
    staff_number character varying(12) NOT NULL,
    first_name character varying(50) NOT NULL,
    last_name character varying(50) NOT NULL,
    specialization character varying(80) NOT NULL,
    email character varying(100) NOT NULL,
    phone character varying(20) NOT NULL,
    consultation_fee numeric(10,2) NOT NULL,
    hire_date date NOT NULL,
    is_active boolean DEFAULT true NOT NULL,
    db_username character varying(63),
    department_id integer NOT NULL,
    CONSTRAINT doctors_consultation_fee_check CHECK ((consultation_fee >= (0)::numeric)),
    CONSTRAINT doctors_email_check CHECK (((email)::text ~~ '%@%'::text))
);


ALTER TABLE public.doctors OWNER TO oyes;

--
-- Name: doctors_doctor_id_seq; Type: SEQUENCE; Schema: public; Owner: oyes
--

CREATE SEQUENCE public.doctors_doctor_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER TABLE public.doctors_doctor_id_seq OWNER TO oyes;

--
-- Name: doctors_doctor_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: oyes
--

ALTER SEQUENCE public.doctors_doctor_id_seq OWNED BY public.doctors.doctor_id;


--
-- Name: medications; Type: TABLE; Schema: public; Owner: oyes
--

CREATE TABLE public.medications (
    medication_id integer NOT NULL,
    medication_name character varying(80) NOT NULL,
    dosage_form character varying(20) NOT NULL,
    strength character varying(20) NOT NULL,
    unit_price numeric(10,2) NOT NULL,
    CONSTRAINT medications_dosage_form_check CHECK (((dosage_form)::text = ANY ((ARRAY['Tablet'::character varying, 'Capsule'::character varying, 'Syrup'::character varying, 'Injection'::character varying, 'Cream'::character varying, 'Inhaler'::character varying])::text[]))),
    CONSTRAINT medications_unit_price_check CHECK ((unit_price >= (0)::numeric))
);


ALTER TABLE public.medications OWNER TO oyes;

--
-- Name: medications_medication_id_seq; Type: SEQUENCE; Schema: public; Owner: oyes
--

CREATE SEQUENCE public.medications_medication_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER TABLE public.medications_medication_id_seq OWNER TO oyes;

--
-- Name: medications_medication_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: oyes
--

ALTER SEQUENCE public.medications_medication_id_seq OWNED BY public.medications.medication_id;


--
-- Name: patients; Type: TABLE; Schema: public; Owner: oyes
--

CREATE TABLE public.patients (
    patient_id integer NOT NULL,
    hospital_number character varying(12) NOT NULL,
    first_name character varying(50) NOT NULL,
    last_name character varying(50) NOT NULL,
    gender character(1) NOT NULL,
    date_of_birth date NOT NULL,
    phone character varying(20) NOT NULL,
    email character varying(100),
    address character varying(150),
    ghana_card_number character varying(20),
    nhis_number character varying(20),
    blood_group character varying(3),
    emergency_contact_name character varying(100),
    emergency_contact_phone character varying(20),
    registered_at timestamp without time zone DEFAULT now() NOT NULL,
    CONSTRAINT patients_blood_group_check CHECK (((blood_group)::text = ANY ((ARRAY['A+'::character varying, 'A-'::character varying, 'B+'::character varying, 'B-'::character varying, 'AB+'::character varying, 'AB-'::character varying, 'O+'::character varying, 'O-'::character varying])::text[]))),
    CONSTRAINT patients_date_of_birth_check CHECK ((date_of_birth <= CURRENT_DATE)),
    CONSTRAINT patients_email_check CHECK (((email)::text ~~ '%@%'::text)),
    CONSTRAINT patients_gender_check CHECK ((gender = ANY (ARRAY['M'::bpchar, 'F'::bpchar])))
);


ALTER TABLE public.patients OWNER TO oyes;

--
-- Name: patients_patient_id_seq; Type: SEQUENCE; Schema: public; Owner: oyes
--

CREATE SEQUENCE public.patients_patient_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER TABLE public.patients_patient_id_seq OWNER TO oyes;

--
-- Name: patients_patient_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: oyes
--

ALTER SEQUENCE public.patients_patient_id_seq OWNED BY public.patients.patient_id;


--
-- Name: payments; Type: TABLE; Schema: public; Owner: oyes
--

CREATE TABLE public.payments (
    payment_id integer NOT NULL,
    bill_id integer NOT NULL,
    amount numeric(10,2) NOT NULL,
    payment_method character varying(15) NOT NULL,
    payment_reference character varying(40) NOT NULL,
    paid_at timestamp without time zone DEFAULT now() NOT NULL,
    received_by character varying(63) DEFAULT CURRENT_USER NOT NULL,
    CONSTRAINT payments_amount_check CHECK ((amount > (0)::numeric)),
    CONSTRAINT payments_payment_method_check CHECK (((payment_method)::text = ANY ((ARRAY['Cash'::character varying, 'Mobile Money'::character varying, 'Card'::character varying, 'NHIS'::character varying, 'Bank Transfer'::character varying])::text[])))
);


ALTER TABLE public.payments OWNER TO oyes;

--
-- Name: payments_payment_id_seq; Type: SEQUENCE; Schema: public; Owner: oyes
--

CREATE SEQUENCE public.payments_payment_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER TABLE public.payments_payment_id_seq OWNER TO oyes;

--
-- Name: payments_payment_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: oyes
--

ALTER SEQUENCE public.payments_payment_id_seq OWNED BY public.payments.payment_id;


--
-- Name: prescriptions; Type: TABLE; Schema: public; Owner: oyes
--

CREATE TABLE public.prescriptions (
    prescription_id integer NOT NULL,
    consultation_id integer NOT NULL,
    medication_id integer NOT NULL,
    dosage character varying(50) NOT NULL,
    frequency character varying(50) NOT NULL,
    duration_days smallint NOT NULL,
    quantity smallint NOT NULL,
    CONSTRAINT prescriptions_duration_days_check CHECK (((duration_days >= 1) AND (duration_days <= 365))),
    CONSTRAINT prescriptions_quantity_check CHECK ((quantity > 0))
);


ALTER TABLE public.prescriptions OWNER TO oyes;

--
-- Name: prescriptions_prescription_id_seq; Type: SEQUENCE; Schema: public; Owner: oyes
--

CREATE SEQUENCE public.prescriptions_prescription_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER TABLE public.prescriptions_prescription_id_seq OWNER TO oyes;

--
-- Name: prescriptions_prescription_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: oyes
--

ALTER SEQUENCE public.prescriptions_prescription_id_seq OWNED BY public.prescriptions.prescription_id;


--
-- Name: appointments appointment_id; Type: DEFAULT; Schema: public; Owner: oyes
--

ALTER TABLE ONLY public.appointments ALTER COLUMN appointment_id SET DEFAULT nextval('public.appointments_appointment_id_seq'::regclass);


--
-- Name: bill_items bill_item_id; Type: DEFAULT; Schema: public; Owner: oyes
--

ALTER TABLE ONLY public.bill_items ALTER COLUMN bill_item_id SET DEFAULT nextval('public.bill_items_bill_item_id_seq'::regclass);


--
-- Name: bills bill_id; Type: DEFAULT; Schema: public; Owner: oyes
--

ALTER TABLE ONLY public.bills ALTER COLUMN bill_id SET DEFAULT nextval('public.bills_bill_id_seq'::regclass);


--
-- Name: consultations consultation_id; Type: DEFAULT; Schema: public; Owner: oyes
--

ALTER TABLE ONLY public.consultations ALTER COLUMN consultation_id SET DEFAULT nextval('public.consultations_consultation_id_seq'::regclass);


--
-- Name: departments department_id; Type: DEFAULT; Schema: public; Owner: oyes
--

ALTER TABLE ONLY public.departments ALTER COLUMN department_id SET DEFAULT nextval('public.departments_department_id_seq'::regclass);


--
-- Name: doctors doctor_id; Type: DEFAULT; Schema: public; Owner: oyes
--

ALTER TABLE ONLY public.doctors ALTER COLUMN doctor_id SET DEFAULT nextval('public.doctors_doctor_id_seq'::regclass);


--
-- Name: medications medication_id; Type: DEFAULT; Schema: public; Owner: oyes
--

ALTER TABLE ONLY public.medications ALTER COLUMN medication_id SET DEFAULT nextval('public.medications_medication_id_seq'::regclass);


--
-- Name: patients patient_id; Type: DEFAULT; Schema: public; Owner: oyes
--

ALTER TABLE ONLY public.patients ALTER COLUMN patient_id SET DEFAULT nextval('public.patients_patient_id_seq'::regclass);


--
-- Name: payments payment_id; Type: DEFAULT; Schema: public; Owner: oyes
--

ALTER TABLE ONLY public.payments ALTER COLUMN payment_id SET DEFAULT nextval('public.payments_payment_id_seq'::regclass);


--
-- Name: prescriptions prescription_id; Type: DEFAULT; Schema: public; Owner: oyes
--

ALTER TABLE ONLY public.prescriptions ALTER COLUMN prescription_id SET DEFAULT nextval('public.prescriptions_prescription_id_seq'::regclass);


--
-- Name: appointments appointments_pkey; Type: CONSTRAINT; Schema: public; Owner: oyes
--

ALTER TABLE ONLY public.appointments
    ADD CONSTRAINT appointments_pkey PRIMARY KEY (appointment_id);


--
-- Name: bill_items bill_items_pkey; Type: CONSTRAINT; Schema: public; Owner: oyes
--

ALTER TABLE ONLY public.bill_items
    ADD CONSTRAINT bill_items_pkey PRIMARY KEY (bill_item_id);


--
-- Name: bills bills_consultation_id_key; Type: CONSTRAINT; Schema: public; Owner: oyes
--

ALTER TABLE ONLY public.bills
    ADD CONSTRAINT bills_consultation_id_key UNIQUE (consultation_id);


--
-- Name: bills bills_pkey; Type: CONSTRAINT; Schema: public; Owner: oyes
--

ALTER TABLE ONLY public.bills
    ADD CONSTRAINT bills_pkey PRIMARY KEY (bill_id);


--
-- Name: consultations consultations_appointment_id_key; Type: CONSTRAINT; Schema: public; Owner: oyes
--

ALTER TABLE ONLY public.consultations
    ADD CONSTRAINT consultations_appointment_id_key UNIQUE (appointment_id);


--
-- Name: consultations consultations_pkey; Type: CONSTRAINT; Schema: public; Owner: oyes
--

ALTER TABLE ONLY public.consultations
    ADD CONSTRAINT consultations_pkey PRIMARY KEY (consultation_id);


--
-- Name: departments departments_department_name_key; Type: CONSTRAINT; Schema: public; Owner: oyes
--

ALTER TABLE ONLY public.departments
    ADD CONSTRAINT departments_department_name_key UNIQUE (department_name);


--
-- Name: departments departments_phone_extension_key; Type: CONSTRAINT; Schema: public; Owner: oyes
--

ALTER TABLE ONLY public.departments
    ADD CONSTRAINT departments_phone_extension_key UNIQUE (phone_extension);


--
-- Name: departments departments_pkey; Type: CONSTRAINT; Schema: public; Owner: oyes
--

ALTER TABLE ONLY public.departments
    ADD CONSTRAINT departments_pkey PRIMARY KEY (department_id);


--
-- Name: doctors doctors_db_username_key; Type: CONSTRAINT; Schema: public; Owner: oyes
--

ALTER TABLE ONLY public.doctors
    ADD CONSTRAINT doctors_db_username_key UNIQUE (db_username);


--
-- Name: doctors doctors_email_key; Type: CONSTRAINT; Schema: public; Owner: oyes
--

ALTER TABLE ONLY public.doctors
    ADD CONSTRAINT doctors_email_key UNIQUE (email);


--
-- Name: doctors doctors_pkey; Type: CONSTRAINT; Schema: public; Owner: oyes
--

ALTER TABLE ONLY public.doctors
    ADD CONSTRAINT doctors_pkey PRIMARY KEY (doctor_id);


--
-- Name: doctors doctors_staff_number_key; Type: CONSTRAINT; Schema: public; Owner: oyes
--

ALTER TABLE ONLY public.doctors
    ADD CONSTRAINT doctors_staff_number_key UNIQUE (staff_number);


--
-- Name: medications medications_pkey; Type: CONSTRAINT; Schema: public; Owner: oyes
--

ALTER TABLE ONLY public.medications
    ADD CONSTRAINT medications_pkey PRIMARY KEY (medication_id);


--
-- Name: patients patients_email_key; Type: CONSTRAINT; Schema: public; Owner: oyes
--

ALTER TABLE ONLY public.patients
    ADD CONSTRAINT patients_email_key UNIQUE (email);


--
-- Name: patients patients_ghana_card_number_key; Type: CONSTRAINT; Schema: public; Owner: oyes
--

ALTER TABLE ONLY public.patients
    ADD CONSTRAINT patients_ghana_card_number_key UNIQUE (ghana_card_number);


--
-- Name: patients patients_hospital_number_key; Type: CONSTRAINT; Schema: public; Owner: oyes
--

ALTER TABLE ONLY public.patients
    ADD CONSTRAINT patients_hospital_number_key UNIQUE (hospital_number);


--
-- Name: patients patients_nhis_number_key; Type: CONSTRAINT; Schema: public; Owner: oyes
--

ALTER TABLE ONLY public.patients
    ADD CONSTRAINT patients_nhis_number_key UNIQUE (nhis_number);


--
-- Name: patients patients_pkey; Type: CONSTRAINT; Schema: public; Owner: oyes
--

ALTER TABLE ONLY public.patients
    ADD CONSTRAINT patients_pkey PRIMARY KEY (patient_id);


--
-- Name: payments payments_payment_reference_key; Type: CONSTRAINT; Schema: public; Owner: oyes
--

ALTER TABLE ONLY public.payments
    ADD CONSTRAINT payments_payment_reference_key UNIQUE (payment_reference);


--
-- Name: payments payments_pkey; Type: CONSTRAINT; Schema: public; Owner: oyes
--

ALTER TABLE ONLY public.payments
    ADD CONSTRAINT payments_pkey PRIMARY KEY (payment_id);


--
-- Name: prescriptions prescriptions_pkey; Type: CONSTRAINT; Schema: public; Owner: oyes
--

ALTER TABLE ONLY public.prescriptions
    ADD CONSTRAINT prescriptions_pkey PRIMARY KEY (prescription_id);


--
-- Name: medications uq_medication; Type: CONSTRAINT; Schema: public; Owner: oyes
--

ALTER TABLE ONLY public.medications
    ADD CONSTRAINT uq_medication UNIQUE (medication_name, dosage_form, strength);


--
-- Name: patients uq_patient_identity; Type: CONSTRAINT; Schema: public; Owner: oyes
--

ALTER TABLE ONLY public.patients
    ADD CONSTRAINT uq_patient_identity UNIQUE (first_name, last_name, date_of_birth, phone);


--
-- Name: prescriptions uq_prescription; Type: CONSTRAINT; Schema: public; Owner: oyes
--

ALTER TABLE ONLY public.prescriptions
    ADD CONSTRAINT uq_prescription UNIQUE (consultation_id, medication_id);


--
-- Name: idx_appointments_doctor; Type: INDEX; Schema: public; Owner: oyes
--

CREATE INDEX idx_appointments_doctor ON public.appointments USING btree (doctor_id);


--
-- Name: idx_appointments_patient_time; Type: INDEX; Schema: public; Owner: oyes
--

CREATE INDEX idx_appointments_patient_time ON public.appointments USING btree (patient_id, scheduled_at DESC);


--
-- Name: idx_bill_items_bill; Type: INDEX; Schema: public; Owner: oyes
--

CREATE INDEX idx_bill_items_bill ON public.bill_items USING btree (bill_id);


--
-- Name: idx_bills_outstanding; Type: INDEX; Schema: public; Owner: oyes
--

CREATE INDEX idx_bills_outstanding ON public.bills USING btree (patient_id) WHERE (balance > (0)::numeric);


--
-- Name: idx_bills_patient; Type: INDEX; Schema: public; Owner: oyes
--

CREATE INDEX idx_bills_patient ON public.bills USING btree (patient_id);


--
-- Name: idx_patients_name_lower; Type: INDEX; Schema: public; Owner: oyes
--

CREATE INDEX idx_patients_name_lower ON public.patients USING btree (lower((last_name)::text), lower((first_name)::text));


--
-- Name: idx_payments_paid_at; Type: INDEX; Schema: public; Owner: oyes
--

CREATE INDEX idx_payments_paid_at ON public.payments USING btree (paid_at);


--
-- Name: uq_doctor_slot; Type: INDEX; Schema: public; Owner: oyes
--

CREATE UNIQUE INDEX uq_doctor_slot ON public.appointments USING btree (doctor_id, scheduled_at) WHERE ((status)::text <> 'Cancelled'::text);


--
-- Name: appointments appointments_doctor_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: oyes
--

ALTER TABLE ONLY public.appointments
    ADD CONSTRAINT appointments_doctor_id_fkey FOREIGN KEY (doctor_id) REFERENCES public.doctors(doctor_id) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- Name: appointments appointments_patient_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: oyes
--

ALTER TABLE ONLY public.appointments
    ADD CONSTRAINT appointments_patient_id_fkey FOREIGN KEY (patient_id) REFERENCES public.patients(patient_id) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- Name: bill_items bill_items_bill_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: oyes
--

ALTER TABLE ONLY public.bill_items
    ADD CONSTRAINT bill_items_bill_id_fkey FOREIGN KEY (bill_id) REFERENCES public.bills(bill_id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: bills bills_consultation_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: oyes
--

ALTER TABLE ONLY public.bills
    ADD CONSTRAINT bills_consultation_id_fkey FOREIGN KEY (consultation_id) REFERENCES public.consultations(consultation_id) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- Name: bills bills_patient_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: oyes
--

ALTER TABLE ONLY public.bills
    ADD CONSTRAINT bills_patient_id_fkey FOREIGN KEY (patient_id) REFERENCES public.patients(patient_id) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- Name: consultations consultations_appointment_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: oyes
--

ALTER TABLE ONLY public.consultations
    ADD CONSTRAINT consultations_appointment_id_fkey FOREIGN KEY (appointment_id) REFERENCES public.appointments(appointment_id) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- Name: doctors doctors_department_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: oyes
--

ALTER TABLE ONLY public.doctors
    ADD CONSTRAINT doctors_department_id_fkey FOREIGN KEY (department_id) REFERENCES public.departments(department_id) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- Name: payments payments_bill_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: oyes
--

ALTER TABLE ONLY public.payments
    ADD CONSTRAINT payments_bill_id_fkey FOREIGN KEY (bill_id) REFERENCES public.bills(bill_id) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- Name: prescriptions prescriptions_consultation_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: oyes
--

ALTER TABLE ONLY public.prescriptions
    ADD CONSTRAINT prescriptions_consultation_id_fkey FOREIGN KEY (consultation_id) REFERENCES public.consultations(consultation_id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: prescriptions prescriptions_medication_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: oyes
--

ALTER TABLE ONLY public.prescriptions
    ADD CONSTRAINT prescriptions_medication_id_fkey FOREIGN KEY (medication_id) REFERENCES public.medications(medication_id) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- Name: appointments admin_all; Type: POLICY; Schema: public; Owner: oyes
--

CREATE POLICY admin_all ON public.appointments TO hospital_admin USING (true) WITH CHECK (true);


--
-- Name: consultations admin_all; Type: POLICY; Schema: public; Owner: oyes
--

CREATE POLICY admin_all ON public.consultations TO hospital_admin USING (true) WITH CHECK (true);


--
-- Name: prescriptions admin_all; Type: POLICY; Schema: public; Owner: oyes
--

CREATE POLICY admin_all ON public.prescriptions TO hospital_admin USING (true) WITH CHECK (true);


--
-- Name: appointments; Type: ROW SECURITY; Schema: public; Owner: oyes
--

ALTER TABLE public.appointments ENABLE ROW LEVEL SECURITY;

--
-- Name: consultations; Type: ROW SECURITY; Schema: public; Owner: oyes
--

ALTER TABLE public.consultations ENABLE ROW LEVEL SECURITY;

--
-- Name: appointments doctor_own; Type: POLICY; Schema: public; Owner: oyes
--

CREATE POLICY doctor_own ON public.appointments TO hospital_doctor USING ((doctor_id = public.current_doctor_id()));


--
-- Name: consultations doctor_own; Type: POLICY; Schema: public; Owner: oyes
--

CREATE POLICY doctor_own ON public.consultations TO hospital_doctor USING ((appointment_id IN ( SELECT appointments.appointment_id
   FROM public.appointments
  WHERE (appointments.doctor_id = public.current_doctor_id())))) WITH CHECK ((appointment_id IN ( SELECT appointments.appointment_id
   FROM public.appointments
  WHERE (appointments.doctor_id = public.current_doctor_id()))));


--
-- Name: prescriptions doctor_own; Type: POLICY; Schema: public; Owner: oyes
--

CREATE POLICY doctor_own ON public.prescriptions TO hospital_doctor USING ((consultation_id IN ( SELECT consultations.consultation_id
   FROM public.consultations))) WITH CHECK ((consultation_id IN ( SELECT consultations.consultation_id
   FROM public.consultations)));


--
-- Name: prescriptions; Type: ROW SECURITY; Schema: public; Owner: oyes
--

ALTER TABLE public.prescriptions ENABLE ROW LEVEL SECURITY;

--
-- Name: appointments reception_all; Type: POLICY; Schema: public; Owner: oyes
--

CREATE POLICY reception_all ON public.appointments TO hospital_receptionist USING (true) WITH CHECK (true);


--
-- Name: SCHEMA public; Type: ACL; Schema: -; Owner: pg_database_owner
--

REVOKE USAGE ON SCHEMA public FROM PUBLIC;
GRANT ALL ON SCHEMA public TO hospital_admin;
GRANT USAGE ON SCHEMA public TO hospital_doctor;
GRANT USAGE ON SCHEMA public TO hospital_receptionist;


--
-- Name: FUNCTION current_doctor_id(); Type: ACL; Schema: public; Owner: oyes
--

REVOKE ALL ON FUNCTION public.current_doctor_id() FROM PUBLIC;
GRANT ALL ON FUNCTION public.current_doctor_id() TO hospital_doctor;
GRANT ALL ON FUNCTION public.current_doctor_id() TO hospital_admin;


--
-- Name: FUNCTION process_payment(p_bill_id integer, p_amount numeric, p_method character varying, p_reference character varying); Type: ACL; Schema: public; Owner: oyes
--

REVOKE ALL ON FUNCTION public.process_payment(p_bill_id integer, p_amount numeric, p_method character varying, p_reference character varying) FROM PUBLIC;
GRANT ALL ON FUNCTION public.process_payment(p_bill_id integer, p_amount numeric, p_method character varying, p_reference character varying) TO hospital_admin;


--
-- Name: TABLE appointments; Type: ACL; Schema: public; Owner: oyes
--

GRANT ALL ON TABLE public.appointments TO hospital_admin WITH GRANT OPTION;
GRANT SELECT,INSERT,UPDATE ON TABLE public.appointments TO hospital_receptionist;
GRANT SELECT ON TABLE public.appointments TO hospital_doctor;


--
-- Name: COLUMN appointments.status; Type: ACL; Schema: public; Owner: oyes
--

GRANT UPDATE(status) ON TABLE public.appointments TO hospital_doctor;


--
-- Name: SEQUENCE appointments_appointment_id_seq; Type: ACL; Schema: public; Owner: oyes
--

GRANT ALL ON SEQUENCE public.appointments_appointment_id_seq TO hospital_admin WITH GRANT OPTION;
GRANT USAGE ON SEQUENCE public.appointments_appointment_id_seq TO hospital_receptionist;


--
-- Name: TABLE bill_items; Type: ACL; Schema: public; Owner: oyes
--

GRANT ALL ON TABLE public.bill_items TO hospital_admin WITH GRANT OPTION;


--
-- Name: SEQUENCE bill_items_bill_item_id_seq; Type: ACL; Schema: public; Owner: oyes
--

GRANT ALL ON SEQUENCE public.bill_items_bill_item_id_seq TO hospital_admin WITH GRANT OPTION;


--
-- Name: TABLE bills; Type: ACL; Schema: public; Owner: oyes
--

GRANT ALL ON TABLE public.bills TO hospital_admin WITH GRANT OPTION;


--
-- Name: SEQUENCE bills_bill_id_seq; Type: ACL; Schema: public; Owner: oyes
--

GRANT ALL ON SEQUENCE public.bills_bill_id_seq TO hospital_admin WITH GRANT OPTION;


--
-- Name: TABLE consultations; Type: ACL; Schema: public; Owner: oyes
--

GRANT ALL ON TABLE public.consultations TO hospital_admin WITH GRANT OPTION;
GRANT SELECT,INSERT,UPDATE ON TABLE public.consultations TO hospital_doctor;


--
-- Name: SEQUENCE consultations_consultation_id_seq; Type: ACL; Schema: public; Owner: oyes
--

GRANT ALL ON SEQUENCE public.consultations_consultation_id_seq TO hospital_admin WITH GRANT OPTION;
GRANT USAGE ON SEQUENCE public.consultations_consultation_id_seq TO hospital_doctor;


--
-- Name: TABLE departments; Type: ACL; Schema: public; Owner: oyes
--

GRANT ALL ON TABLE public.departments TO hospital_admin WITH GRANT OPTION;
GRANT SELECT ON TABLE public.departments TO hospital_receptionist;
GRANT SELECT ON TABLE public.departments TO hospital_doctor;


--
-- Name: SEQUENCE departments_department_id_seq; Type: ACL; Schema: public; Owner: oyes
--

GRANT ALL ON SEQUENCE public.departments_department_id_seq TO hospital_admin WITH GRANT OPTION;


--
-- Name: TABLE doctors; Type: ACL; Schema: public; Owner: oyes
--

GRANT ALL ON TABLE public.doctors TO hospital_admin WITH GRANT OPTION;
GRANT SELECT ON TABLE public.doctors TO hospital_doctor;


--
-- Name: COLUMN doctors.doctor_id; Type: ACL; Schema: public; Owner: oyes
--

GRANT SELECT(doctor_id) ON TABLE public.doctors TO hospital_receptionist;


--
-- Name: COLUMN doctors.staff_number; Type: ACL; Schema: public; Owner: oyes
--

GRANT SELECT(staff_number) ON TABLE public.doctors TO hospital_receptionist;


--
-- Name: COLUMN doctors.first_name; Type: ACL; Schema: public; Owner: oyes
--

GRANT SELECT(first_name) ON TABLE public.doctors TO hospital_receptionist;


--
-- Name: COLUMN doctors.last_name; Type: ACL; Schema: public; Owner: oyes
--

GRANT SELECT(last_name) ON TABLE public.doctors TO hospital_receptionist;


--
-- Name: COLUMN doctors.specialization; Type: ACL; Schema: public; Owner: oyes
--

GRANT SELECT(specialization) ON TABLE public.doctors TO hospital_receptionist;


--
-- Name: COLUMN doctors.is_active; Type: ACL; Schema: public; Owner: oyes
--

GRANT SELECT(is_active) ON TABLE public.doctors TO hospital_receptionist;


--
-- Name: COLUMN doctors.department_id; Type: ACL; Schema: public; Owner: oyes
--

GRANT SELECT(department_id) ON TABLE public.doctors TO hospital_receptionist;


--
-- Name: SEQUENCE doctors_doctor_id_seq; Type: ACL; Schema: public; Owner: oyes
--

GRANT ALL ON SEQUENCE public.doctors_doctor_id_seq TO hospital_admin WITH GRANT OPTION;


--
-- Name: TABLE medications; Type: ACL; Schema: public; Owner: oyes
--

GRANT ALL ON TABLE public.medications TO hospital_admin WITH GRANT OPTION;
GRANT SELECT ON TABLE public.medications TO hospital_doctor;


--
-- Name: SEQUENCE medications_medication_id_seq; Type: ACL; Schema: public; Owner: oyes
--

GRANT ALL ON SEQUENCE public.medications_medication_id_seq TO hospital_admin WITH GRANT OPTION;


--
-- Name: TABLE patients; Type: ACL; Schema: public; Owner: oyes
--

GRANT ALL ON TABLE public.patients TO hospital_admin WITH GRANT OPTION;
GRANT SELECT,INSERT,UPDATE ON TABLE public.patients TO hospital_receptionist;


--
-- Name: COLUMN patients.patient_id; Type: ACL; Schema: public; Owner: oyes
--

GRANT SELECT(patient_id) ON TABLE public.patients TO hospital_doctor;


--
-- Name: COLUMN patients.hospital_number; Type: ACL; Schema: public; Owner: oyes
--

GRANT SELECT(hospital_number) ON TABLE public.patients TO hospital_doctor;


--
-- Name: COLUMN patients.first_name; Type: ACL; Schema: public; Owner: oyes
--

GRANT SELECT(first_name) ON TABLE public.patients TO hospital_doctor;


--
-- Name: COLUMN patients.last_name; Type: ACL; Schema: public; Owner: oyes
--

GRANT SELECT(last_name) ON TABLE public.patients TO hospital_doctor;


--
-- Name: COLUMN patients.gender; Type: ACL; Schema: public; Owner: oyes
--

GRANT SELECT(gender) ON TABLE public.patients TO hospital_doctor;


--
-- Name: COLUMN patients.date_of_birth; Type: ACL; Schema: public; Owner: oyes
--

GRANT SELECT(date_of_birth) ON TABLE public.patients TO hospital_doctor;


--
-- Name: COLUMN patients.phone; Type: ACL; Schema: public; Owner: oyes
--

GRANT SELECT(phone) ON TABLE public.patients TO hospital_doctor;


--
-- Name: COLUMN patients.blood_group; Type: ACL; Schema: public; Owner: oyes
--

GRANT SELECT(blood_group) ON TABLE public.patients TO hospital_doctor;


--
-- Name: COLUMN patients.emergency_contact_name; Type: ACL; Schema: public; Owner: oyes
--

GRANT SELECT(emergency_contact_name) ON TABLE public.patients TO hospital_doctor;


--
-- Name: COLUMN patients.emergency_contact_phone; Type: ACL; Schema: public; Owner: oyes
--

GRANT SELECT(emergency_contact_phone) ON TABLE public.patients TO hospital_doctor;


--
-- Name: SEQUENCE patients_patient_id_seq; Type: ACL; Schema: public; Owner: oyes
--

GRANT ALL ON SEQUENCE public.patients_patient_id_seq TO hospital_admin WITH GRANT OPTION;
GRANT USAGE ON SEQUENCE public.patients_patient_id_seq TO hospital_receptionist;


--
-- Name: TABLE payments; Type: ACL; Schema: public; Owner: oyes
--

GRANT ALL ON TABLE public.payments TO hospital_admin WITH GRANT OPTION;


--
-- Name: SEQUENCE payments_payment_id_seq; Type: ACL; Schema: public; Owner: oyes
--

GRANT ALL ON SEQUENCE public.payments_payment_id_seq TO hospital_admin WITH GRANT OPTION;


--
-- Name: TABLE prescriptions; Type: ACL; Schema: public; Owner: oyes
--

GRANT ALL ON TABLE public.prescriptions TO hospital_admin WITH GRANT OPTION;
GRANT SELECT,INSERT,UPDATE ON TABLE public.prescriptions TO hospital_doctor;


--
-- Name: SEQUENCE prescriptions_prescription_id_seq; Type: ACL; Schema: public; Owner: oyes
--

GRANT ALL ON SEQUENCE public.prescriptions_prescription_id_seq TO hospital_admin WITH GRANT OPTION;
GRANT USAGE ON SEQUENCE public.prescriptions_prescription_id_seq TO hospital_doctor;


--
-- PostgreSQL database dump complete
--

\unrestrict M6dMRztR824wY3Cc7bTxJrSdWkeYOlhkQHqaQrBM2iozibLGePerD77VSQO2gS6

