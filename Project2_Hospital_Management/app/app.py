"""
CPEN 211 Project 2 - Hospital Management web + mobile application (Flask).

Key idea: every user logs in with their OWN PostgreSQL account
(admin_kofi, dr_asante, reception_ama, ...). The app opens the database
connection AS that user, so the database's roles, column grants and
row-level security decide what each person can see and do - the app
cannot accidentally show a receptionist a diagnosis.

Run:   .venv/bin/python app.py      then open http://127.0.0.1:5050
"""
import os
import secrets
from contextlib import contextmanager
from datetime import date, datetime
from functools import wraps

import psycopg
from psycopg.rows import dict_row
from flask import (Flask, flash, g, redirect, render_template, request,
                   session, url_for)

DB_HOST = os.environ.get("HOSPITAL_DB_HOST", "localhost")
DB_PORT = int(os.environ.get("HOSPITAL_DB_PORT", "5432"))
DB_NAME = os.environ.get("HOSPITAL_DB_NAME", "hospital_db")

app = Flask(__name__)
app.secret_key = os.environ.get("FLASK_SECRET_KEY", secrets.token_hex(32))

# Passwords are kept only in server memory (never in the browser cookie).
_LOGINS: dict[str, dict] = {}

ROLE_LABEL = {"hospital_admin": "Administrator", "hospital_doctor": "Doctor",
              "hospital_receptionist": "Receptionist"}


# ------------------------------------------------------------------ database
def connect(user, password):
    return psycopg.connect(host=DB_HOST, port=DB_PORT, dbname=DB_NAME, user=user,
                           password=password, row_factory=dict_row, connect_timeout=5)


@contextmanager
def db():
    """Connection opened AS the logged-in user. Commits on success, rolls back on error."""
    login = _LOGINS[session["token"]]
    conn = connect(login["user"], login["password"])
    try:
        yield conn
        conn.commit()
    except Exception:
        conn.rollback()
        raise
    finally:
        conn.close()


def q(sql, params=(), one=False):
    with db() as conn:
        cur = conn.execute(sql, params)
        rows = cur.fetchall() if cur.description else []
    return (rows[0] if rows else None) if one else rows


def db_error_message(e):
    msg = getattr(getattr(e, "diag", None), "message_primary", None) or str(e)
    if "permission denied" in msg:
        return f"Access denied by the database: {msg}"
    return msg


# ------------------------------------------------------------------ auth
def login_required(*roles):
    def deco(fn):
        @wraps(fn)
        def wrapper(*a, **kw):
            tok = session.get("token")
            if not tok or tok not in _LOGINS:
                return redirect(url_for("login", next=request.path))
            g.user = _LOGINS[tok]
            if roles and g.user["role"] not in roles:
                flash(f"Your role ({ROLE_LABEL[g.user['role']]}) cannot open that page.", "error")
                return redirect(url_for("dashboard"))
            return fn(*a, **kw)
        return wrapper
    return deco


@app.context_processor
def inject():
    tok = session.get("token")
    u = _LOGINS.get(tok) if tok else None
    return {"me": u, "role_label": ROLE_LABEL, "today": date.today()}


@app.errorhandler(psycopg.Error)
def handle_db_error(e):
    flash(db_error_message(e), "error")
    return redirect(request.referrer or url_for("dashboard"))


@app.route("/login", methods=["GET", "POST"])
def login():
    if request.method == "POST":
        user = request.form["username"].strip()
        pw = request.form["password"]
        try:
            with connect(user, pw) as conn:
                r = conn.execute("""
                    SELECT CASE
                      WHEN pg_has_role(current_user, 'hospital_admin', 'MEMBER') THEN 'hospital_admin'
                      WHEN pg_has_role(current_user, 'hospital_doctor', 'MEMBER') THEN 'hospital_doctor'
                      WHEN pg_has_role(current_user, 'hospital_receptionist', 'MEMBER') THEN 'hospital_receptionist'
                    END AS role""").fetchone()
                doc = None
                if r["role"] == "hospital_doctor":
                    doc = conn.execute("SELECT doctor_id, first_name, last_name FROM doctors "
                                       "WHERE db_username = current_user").fetchone()
        except psycopg.Error as e:
            flash("Login failed: " + db_error_message(e).splitlines()[0], "error")
            return render_template("login.html")
        if not r["role"]:
            flash("This database account is not a hospital user.", "error")
            return render_template("login.html")
        tok = secrets.token_urlsafe(24)
        name = f"Dr {doc['first_name']} {doc['last_name']}" if doc else user
        _LOGINS[tok] = {"user": user, "password": pw, "role": r["role"], "name": name,
                        "doctor_id": doc["doctor_id"] if doc else None}
        session["token"] = tok
        return redirect(request.args.get("next") or url_for("dashboard"))
    return render_template("login.html")


@app.route("/logout")
def logout():
    _LOGINS.pop(session.pop("token", None), None)
    return redirect(url_for("login"))


# ------------------------------------------------------------------ dashboard
@app.route("/")
@login_required()
def dashboard():
    role = g.user["role"]
    stats, today_appts = {}, []
    today = date.today()
    if role in ("hospital_admin", "hospital_receptionist"):
        stats["Registered patients"] = q("SELECT COUNT(*) n FROM patients", one=True)["n"]
    stats["Appointments today" if role != "hospital_doctor" else "My appointments today"] = q(
        "SELECT COUNT(*) n FROM appointments WHERE scheduled_at::date = %s", (today,), one=True)["n"]
    if role == "hospital_doctor":
        stats["My consultations (all time)"] = q("SELECT COUNT(*) n FROM consultations", one=True)["n"]
    if role == "hospital_admin":
        r = q("""SELECT COALESCE(SUM(amount),0) n FROM payments
                 WHERE paid_at >= date_trunc('month', CURRENT_DATE)""", one=True)
        stats["Revenue this month (GH₵)"] = f"{r['n']:,.2f}"
        r = q("SELECT COALESCE(SUM(balance),0) n FROM bills WHERE balance > 0", one=True)
        stats["Outstanding bills (GH₵)"] = f"{r['n']:,.2f}"
    today_appts = q("""
        SELECT a.appointment_id, a.scheduled_at, a.status, a.reason,
               p.hospital_number, p.first_name || ' ' || p.last_name AS patient, p.patient_id,
               d.first_name || ' ' || d.last_name AS doctor
        FROM appointments a JOIN patients p USING (patient_id) JOIN doctors d USING (doctor_id)
        WHERE a.scheduled_at::date = %s ORDER BY a.scheduled_at LIMIT 40""", (today,))
    return render_template("dashboard.html", stats=stats, appts=today_appts)


# ------------------------------------------------------------------ patients
@app.route("/patients")
@login_required()
def patients():
    term = request.args.get("q", "").strip()
    rows = []
    if term:
        like = f"%{term.lower()}%"
        rows = q("""SELECT patient_id, hospital_number, first_name, last_name, gender, date_of_birth, phone
                    FROM patients
                    WHERE lower(hospital_number) = %s OR phone = %s
                       OR lower(last_name) LIKE %s OR lower(first_name || ' ' || last_name) LIKE %s
                    ORDER BY last_name, first_name LIMIT 50""", (term.lower(), term, like, like))
    return render_template("patients.html", rows=rows, term=term)


@app.route("/patients/new", methods=["GET", "POST"])
@login_required("hospital_admin", "hospital_receptionist")
def patient_new():
    if request.method == "POST":
        f = request.form
        with db() as conn:
            nxt = conn.execute("SELECT 'HSP' || lpad((COALESCE(MAX(substr(hospital_number,4)::int),0)+1)::text, 7, '0') AS h "
                               "FROM patients").fetchone()["h"]
            r = conn.execute("""
                INSERT INTO patients (hospital_number, first_name, last_name, gender, date_of_birth, phone,
                                      email, address, nhis_number, blood_group, emergency_contact_name,
                                      emergency_contact_phone)
                VALUES (%s,%s,%s,%s,%s,%s,NULLIF(%s,''),NULLIF(%s,''),NULLIF(%s,''),NULLIF(%s,''),NULLIF(%s,''),NULLIF(%s,''))
                RETURNING patient_id, hospital_number""",
                (nxt, f["first_name"].strip(), f["last_name"].strip(), f["gender"], f["date_of_birth"],
                 f["phone"].strip(), f.get("email", ""), f.get("address", ""), f.get("nhis_number", ""),
                 f.get("blood_group", ""), f.get("emergency_contact_name", ""),
                 f.get("emergency_contact_phone", ""))).fetchone()
        flash(f"Patient registered with hospital number {r['hospital_number']}.", "ok")
        return redirect(url_for("patient_detail", pid=r["patient_id"]))
    return render_template("patient_new.html")


@app.route("/patients/<int:pid>")
@login_required()
def patient_detail(pid):
    cols = ("patient_id, hospital_number, first_name, last_name, gender, date_of_birth, blood_group, phone, "
            "emergency_contact_name, emergency_contact_phone")
    if g.user["role"] != "hospital_doctor":
        cols += ", email, address, nhis_number"
    p = q(f"SELECT {cols} FROM patients WHERE patient_id = %s", (pid,), one=True)
    if not p:
        flash("Patient not found.", "error")
        return redirect(url_for("patients"))
    appts = q("""SELECT a.appointment_id, a.scheduled_at, a.status, a.reason,
                        d.first_name || ' ' || d.last_name AS doctor, d.doctor_id
                 FROM appointments a JOIN doctors d USING (doctor_id)
                 WHERE a.patient_id = %s ORDER BY a.scheduled_at DESC LIMIT 50""", (pid,))
    consults, bills = [], []
    if g.user["role"] in ("hospital_doctor", "hospital_admin"):
        consults = q("""SELECT c.consultation_date, c.diagnosis, c.blood_pressure, c.temperature_c,
                               (SELECT string_agg(m.medication_name, ', ') FROM prescriptions pr
                                JOIN medications m USING (medication_id) WHERE pr.consultation_id = c.consultation_id) AS meds
                        FROM consultations c JOIN appointments a USING (appointment_id)
                        WHERE a.patient_id = %s ORDER BY c.consultation_date DESC LIMIT 20""", (pid,))
    if g.user["role"] == "hospital_admin":
        bills = q("SELECT bill_id, bill_date, total_amount, amount_paid, balance, status FROM bills "
                  "WHERE patient_id = %s ORDER BY bill_date DESC LIMIT 20", (pid,))
    doctors = q("SELECT doctor_id, first_name, last_name, specialization FROM doctors WHERE is_active ORDER BY last_name") \
        if g.user["role"] != "hospital_doctor" else []
    return render_template("patient_detail.html", p=p, appts=appts, consults=consults, bills=bills, doctors=doctors)


# ------------------------------------------------------------------ appointments
@app.route("/appointments")
@login_required()
def appointments():
    day = request.args.get("day") or date.today().isoformat()
    rows = q("""SELECT a.appointment_id, a.scheduled_at, a.status, a.reason, p.patient_id,
                       p.hospital_number, p.first_name || ' ' || p.last_name AS patient,
                       d.first_name || ' ' || d.last_name AS doctor
                FROM appointments a JOIN patients p USING (patient_id) JOIN doctors d USING (doctor_id)
                WHERE a.scheduled_at::date = %s ORDER BY a.scheduled_at, doctor LIMIT 300""", (day,))
    return render_template("appointments.html", rows=rows, day=day)


@app.route("/appointments/book", methods=["POST"])
@login_required("hospital_admin", "hospital_receptionist")
def appointment_book():
    f = request.form
    when = datetime.fromisoformat(f["scheduled_at"])
    with db() as conn:
        r = conn.execute("""INSERT INTO appointments (patient_id, doctor_id, scheduled_at, reason)
                            VALUES (%s, %s, %s, %s) RETURNING appointment_id""",
                         (f["patient_id"], f["doctor_id"], when, f.get("reason") or None)).fetchone()
    flash(f"Appointment #{r['appointment_id']} booked for {when:%d %b %Y %H:%M}.", "ok")
    return redirect(url_for("patient_detail", pid=f["patient_id"]))


@app.route("/appointments/<int:aid>/status", methods=["POST"])
@login_required()
def appointment_status(aid):
    new = request.form["status"]
    with db() as conn:
        cur = conn.execute("UPDATE appointments SET status = %s WHERE appointment_id = %s AND status = 'Scheduled'",
                           (new, aid))
        changed = cur.rowcount
    flash(f"Appointment #{aid} marked {new}." if changed else "Appointment not changed (not visible or not scheduled).",
          "ok" if changed else "error")
    return redirect(request.referrer or url_for("appointments"))


@app.route("/appointments/<int:aid>/consult", methods=["GET", "POST"])
@login_required("hospital_doctor")
def consult(aid):
    a = q("""SELECT a.*, p.first_name || ' ' || p.last_name AS patient, p.hospital_number, p.date_of_birth,
                    p.gender, p.blood_group
             FROM appointments a JOIN patients p USING (patient_id) WHERE a.appointment_id = %s""", (aid,), one=True)
    if not a:
        flash("That appointment is not one of yours.", "error")
        return redirect(url_for("appointments"))
    meds = q("SELECT medication_id, medication_name, strength, dosage_form FROM medications ORDER BY medication_name")
    if request.method == "POST":
        f = request.form
        with db() as conn:  # ONE transaction: consultation + prescriptions (+ automatic bill)
            c = conn.execute("""INSERT INTO consultations (appointment_id, consultation_date, symptoms, diagnosis,
                                                           notes, temperature_c, blood_pressure)
                                VALUES (%s, now(), %s, %s, %s, NULLIF(%s,'')::numeric, NULLIF(%s,''))
                                RETURNING consultation_id""",
                             (aid, f.get("symptoms"), f["diagnosis"], f.get("notes"),
                              f.get("temperature_c", ""), f.get("blood_pressure", ""))).fetchone()
            for i in range(1, 4):
                mid = f.get(f"med{i}")
                if mid:
                    conn.execute("""INSERT INTO prescriptions (consultation_id, medication_id, dosage, frequency,
                                                               duration_days, quantity)
                                    VALUES (%s, %s, %s, %s, %s, %s)""",
                                 (c["consultation_id"], mid, f.get(f"dose{i}") or "1 unit",
                                  f.get(f"freq{i}") or "twice daily", int(f.get(f"days{i}") or 5),
                                  int(f.get(f"qty{i}") or 10)))
        flash("Consultation saved. The bill was created automatically.", "ok")
        return redirect(url_for("patient_detail", pid=a["patient_id"]))
    return render_template("consult.html", a=a, meds=meds)


# ------------------------------------------------------------------ billing (admin)
@app.route("/billing")
@login_required("hospital_admin")
def billing():
    term = request.args.get("q", "").strip()
    rows = q("""SELECT b.bill_id, b.bill_date, b.total_amount, b.amount_paid, b.balance, b.status,
                       p.hospital_number, p.first_name || ' ' || p.last_name AS patient, p.patient_id
                FROM bills b JOIN patients p USING (patient_id)
                WHERE b.balance > 0 AND (%s = '' OR lower(p.hospital_number) = lower(%s)
                                         OR lower(p.last_name) = lower(%s))
                ORDER BY b.bill_date DESC LIMIT 50""", (term, term, term))
    return render_template("billing.html", rows=rows, term=term)


@app.route("/billing/<int:bid>", methods=["GET", "POST"])
@login_required("hospital_admin")
def bill_detail(bid):
    if request.method == "POST":
        f = request.form
        with db() as conn:   # BEGIN ... COMMIT (or ROLLBACK on any error)
            r = conn.execute("SELECT * FROM process_payment(%s, %s, %s, %s)",
                             (bid, f["amount"], f["method"], f["reference"].strip())).fetchone()
        flash(f"Payment recorded. New balance GH₵{r['out_balance']:,.2f} ({r['out_status']}).", "ok")
        return redirect(url_for("bill_detail", bid=bid))
    b = q("""SELECT b.*, p.hospital_number, p.first_name || ' ' || p.last_name AS patient, p.patient_id
             FROM bills b JOIN patients p USING (patient_id) WHERE bill_id = %s""", (bid,), one=True)
    items = q("SELECT * FROM bill_items WHERE bill_id = %s ORDER BY bill_item_id", (bid,))
    pays = q("SELECT * FROM payments WHERE bill_id = %s ORDER BY paid_at", (bid,))
    ref = f"RCPT-{datetime.now():%Y%m%d%H%M%S}-{bid}"
    return render_template("bill_detail.html", b=b, items=items, pays=pays, ref=ref)


@app.route("/reports")
@login_required("hospital_admin")
def reports():
    monthly = q("""WITH m AS (SELECT date_trunc('month', paid_at)::date AS month, SUM(amount) AS revenue
                              FROM payments GROUP BY 1)
                   SELECT to_char(month,'YYYY Mon') AS month, revenue,
                          SUM(revenue) OVER (ORDER BY month) AS running_total
                   FROM m ORDER BY m.month DESC LIMIT 12""")
    dept = q("""SELECT dep.department_name, SUM(b.total_amount) billed, SUM(b.amount_paid) collected,
                       SUM(b.balance) outstanding
                FROM bills b JOIN consultations c USING (consultation_id) JOIN appointments a USING (appointment_id)
                JOIN doctors d USING (doctor_id) JOIN departments dep USING (department_id)
                GROUP BY 1 ORDER BY collected DESC""")
    docs = q("""SELECT RANK() OVER (ORDER BY COUNT(*) DESC) AS rank, d.first_name || ' ' || d.last_name AS doctor,
                       d.specialization, COUNT(*) AS consultations
                FROM consultations c JOIN appointments a USING (appointment_id) JOIN doctors d USING (doctor_id)
                GROUP BY d.doctor_id, doctor, d.specialization ORDER BY rank LIMIT 10""")
    return render_template("reports.html", monthly=monthly, dept=dept, docs=docs)


@app.route("/manifest.webmanifest")
def manifest():
    return app.send_static_file("manifest.webmanifest"), 200, {"Content-Type": "application/manifest+json"}


if __name__ == "__main__":
    app.run(host=os.environ.get("HOST", "127.0.0.1"), port=int(os.environ.get("PORT", "5050")), debug=False)
