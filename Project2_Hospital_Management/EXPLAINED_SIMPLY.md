# Project 2 in Plain English
### A hospital's record system, explained without jargon

## The story
A hospital in Accra was struggling:
- Patient files were hard to find, and some patients were registered twice.
- The computer was slow.
- Appointment books were messy.
- Staff could see information they shouldn't.
- Nobody was sure who had paid what.
- Nobody was making proper backups.

We built a **digital filing system** (a PostgreSQL database) and a **website/phone app** on top of it to fix all of that.

## The filing cabinets (tables)
Picture ten labelled drawers:

| Drawer | What's in it |
|---|---|
| Departments | Paediatrics, Surgery, Eye Clinic, … |
| Doctors | Each doctor's name, speciality and fee |
| Patients | Each patient's card: name, phone, blood group, NHIS number |
| Appointments | "Patient X sees Doctor Y on Tuesday at 10:15" |
| Consultations | What the doctor found: symptoms, diagnosis, blood pressure |
| Medications | The pharmacy price list |
| Prescriptions | "Give this patient Paracetamol, twice daily, for 5 days" |
| Bills | What each visit costs, how much is paid, and how much is left |
| Bill items | The lines on the bill (consultation fee, each drug) |
| Payments | Each payment received (cash, MoMo, card) with its receipt number |

All patients and doctors are **made up**. We created 20,000 fake patients and 200,000 fake appointments so the system has realistic amounts of data to work with.

## The 10 questions (Task 2)
We taught the database to answer questions like:
- "Show me everything that has happened to this patient."
- "Which doctor is the busiest?"
- "How much money did each department bring in?"
- "Who still owes us money?"
- "How much did we earn each month, and is it going up or down?"

Some of these need fancy techniques ("window functions" and "CTEs"). Think of them as the database **ranking** things or keeping a **running total**, the way a scoreboard does.

## Making it fast (Task 3): "indexes"
Imagine finding every mention of "Mensah" in a 1,000-page book with no index. You'd have to read every page. A book's **index** at the back tells you "Mensah: pages 12, 87, 340" and you jump straight there.

Database indexes work the same way. We timed five common searches before and after adding indexes:

| Search | Before | After |
|---|---|---|
| Open a patient's history | 10.2 thousandths of a second | 0.04 thousandths, **about 240× faster** |
| Show the items on a bill | 23.6 | 0.007, **about 3,000× faster** |

Those numbers sound tiny. But a busy hospital runs these searches thousands of times a day, often all at once, so the savings add up.

## Payments that can't go wrong (Task 4): "transactions"
When a patient pays GH₵500, two things must happen:
1. Write down the payment.
2. Reduce what they owe.

If the computer crashed between step 1 and step 2, the books wouldn't balance. A **transaction** is a promise: **both steps happen, or neither does.** Think of a vending machine. Either you get your drink and it keeps your money, or it gives your money back. It never keeps the money without giving the drink.

We also tested **two cashiers taking payment on the same bill at the same instant**:
- **Without protection:** both cashiers looked at the bill ("nothing paid yet"), and each wrote "GH₵500 paid". The hospital received GH₵1,000, but the bill said only GH₵500. One payment was **lost**.
- **With protection** (a "lock"): the second cashier's screen waited about 2 seconds until the first one finished. Then it saw "GH₵500 paid" and correctly added its own GH₵500, making **GH₵1,000**. ✅

And if the same Mobile Money confirmation arrives twice (it happens!), the system recognises the receipt number and **refuses to count it twice**.

## Who can see what (Task 5): "security"
Like key cards in a building:

| Person | Can open | Cannot open |
|---|---|---|
| **Receptionist** | patient register, appointment book | diagnoses, bills, payments |
| **Doctor** | medical records, **but only for their own patients** | bills, Ghana Card numbers, other doctors' patients |
| **Administrator** | everything | — |

We proved it: when the receptionist tried to read a diagnosis, the database answered *"permission denied"*. When Dr Owusu tried to peek at Dr Asante's patients, she got **nothing back**, as if the records didn't exist for her.

We also showed **taking a key away**. Receptionists were given permission to delete patients, then it was **revoked**, and after that the delete was refused.

## Backups
Every night (or whenever you run the script), the whole database is copied into one file of about 14 MB. To prove the copy is good, we **restored it into a separate database** and compared the two. Every count matched, down to the last pesewa (GH₵51,690,396.50 of payments in both).

## The app
There's a simple website, `app/`, that works on a laptop **and on a phone** (you can "Add to Home Screen" like a real app):
- The **receptionist** registers patients and books appointments.
- The **doctor** sees today's patients, records the diagnosis and prescription, and the bill appears automatically.
- The **administrator** takes payments and views revenue reports.

Each person logs in with their own account. The database itself checks every request, so even the app can't show someone something they're not allowed to see.

## Where to look
- `README.md`: how to run everything.
- `docs/`: the formal reports for marking.
- `evidence/`: the real output from running every script.
- `DEMO_VIDEO_SCRIPT.md`: what to show in the demo video.
