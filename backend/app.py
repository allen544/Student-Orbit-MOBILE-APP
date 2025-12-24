from flask import Flask, request, jsonify
from flask_cors import CORS
import requests  # Make sure this is at the top
from pymongo import MongoClient
import random, string, smtplib, os, time
from email.mime.text import MIMEText
from email.mime.multipart import MIMEMultipart
from bson import ObjectId
import json          
from google import genai  # ✅ New Gemini SDK      
from bs4 import BeautifulSoup      
import re
import google.generativeai as genai
import base64
from datetime import datetime
from flask import send_from_directory, abort, request
import mimetypes
import time
from flask import Response

app = Flask(__name__)
CORS(app)


UPLOAD_DIR = os.path.join(os.getcwd(), "uploads", "leave_proofs")
os.makedirs(UPLOAD_DIR, exist_ok=True)


# ---------------- Database ---------------- #
client = MongoClient("mongodb://localhost:27017/")
db = client["student_appsem3"]
students_collection = db["students"]

# In-memory store for OTPs { email: {otp, expiry} }
otp_store = {}




# ---------------------------------------------------------------------------------------------------- #
# ---------------------------------------------------------------------------------------------------- #



#ChatBot Section

# ---------------- Chatbot Setup ---------------- #
# ✅ Gemini API Configuration
GEMINI_API_KEY = "API_KEY"        # Replace with your actual Gemini API key   !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
genai.configure(api_key=GEMINI_API_KEY)                                        #!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!

# ✅ Load local knowledge base if available
try:
    with open("kristu_jayanti_kb.json", "r", encoding="utf-8") as f:
        kjc_kb = json.load(f)
except FileNotFoundError:
    kjc_kb = {"intro": "Kristu Jayanti College (Deemed to be University) is a top institution in Bangalore."}

# ✅ Convert KB JSON into readable text
def kb_to_text(kb):
    text = []
    for k, v in kb.items():
        if isinstance(v, dict):
            for sk, sv in v.items():
                text.append(f"{k} - {sk}: {sv}")
        else:
            text.append(f"{k}: {v}")
    return "\n".join(text)

# ✅ Scrape college website (for fallback info)
def fetch_college_site_info():
    url = ""                                           # Official college website link !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
    try:
        r = requests.get(url, timeout=5)
        r.raise_for_status()
        soup = BeautifulSoup(r.text, "html.parser")
        texts = []
        for tag in soup.find_all(["h1", "h2", "h3", "p"]):
            txt = tag.get_text(strip=True)
            if txt:
                texts.append(txt)
        return "\n".join(texts[:40])  # limit
    except Exception:
        return "Please visit the official college website: https://kristujayanti.edu.in/"

# ✅ Detect whether query is related to college
def is_college_related(query):
    college_keywords = [
        "kristu", "jayanti", "college", "admission", "course",
        "department", "fees", "campus", "placement", "event",
        "student", "faculty", "exam", "result", "semester",
        "principal", "hod", "bca", "bba", "mba", "mca", "library"
    ]
    for word in college_keywords:
        if re.search(rf"\b{word}\b", query.lower()):
            return True
    return False

# ✅ Gemini interaction
def ask_gemini(query, user_name="Student"):
    import google.generativeai as genai
    genai.configure(api_key=GEMINI_API_KEY)

    # --- Greeting responses ---
    greetings = ["hi", "hello", "hey", "hlo", "hai"]
    if query.strip().lower() in greetings:
        return (
            f"Hello {user_name}! 👋 "
            "I'm the Kristu Jayanti College virtual assistant. "
            "Ask me about courses, admissions, campus facilities, or events!"
        )

    # --- Simple college relevance filter ---
    if not is_college_related(query):
        return (
            "🤖 That question doesn’t seem related to Kristu Jayanti College. "
            "Please ask about admissions, courses, campus, or events."
        )

    # --- Build the prompt ---
    prompt = (
        f"You are an official chatbot for Kristu Jayanti College, Bangalore.\n"
        f"Answer this question clearly, factually, and briefly in 2–4 sentences.\n"
        f"Do NOT say 'check the website' unless truly necessary.\n"
        f"Question: {query}"
    )

    try:
        model = genai.GenerativeModel("models/gemini-2.5-pro")
        response = model.generate_content(prompt)

        # ✅ Safe extraction like your working check.py
        if response.candidates and response.candidates[0].content.parts:
            answer = "".join(
                p.text for p in response.candidates[0].content.parts if hasattr(p, "text")
            ).strip()
        else:
            answer = ""

        # --- Handle empty responses gracefully ---
        if not answer:
            return (
                "I'm sorry, I couldn't fetch that information right now 🤖.\n"
                "Please visit https://kristujayanti.edu.in/ for more details."
            )

        return answer

    except Exception as e:
        return f"Server/Gemini error: {e}"




# ✅ Flask route
@app.route("/chatbot", methods=["POST"])
def chatbot():
    try:
        data = request.get_json(force=True)
        query = data.get("query") or data.get("message", "")
        user_name = data.get("user") or data.get("name", "Student")

        if not query:
            return jsonify({"status": "error", "message": "Query is required."}), 400

        answer = ask_gemini(query, user_name)
        return jsonify({"status": "success", "answer": answer}), 200

    except Exception as e:
        return jsonify({"status": "error", "message": str(e)}), 500




#------------------------------------------------------------------------------------------------------#
#_---------------------------------------------------------------------------------------------------------------#




# ---------------- Helpers ----------------
def generate_temp_password(length=8):
    return ''.join(random.choices(string.ascii_letters + string.digits, k=length))

def send_email(to_email, content, subject="Student App Notification"):
    sender_email = os.getenv("SENDER_EMAIL", "") # Use your google app gmail here
    app_password = os.getenv("APP_PASSWORD", "") # Use your google app password here

    msg = MIMEMultipart()
    msg["From"] = sender_email
    msg["To"] = to_email
    msg["Subject"] = subject
    msg.attach(MIMEText(content, "plain"))

    try:
        server = smtplib.SMTP("smtp.gmail.com", 587)
        server.starttls()
        server.login(sender_email, app_password)
        server.sendmail(sender_email, to_email, msg.as_string())
        server.quit()
        print(f"✅ Email sent to {to_email}")
    except Exception as e:
        print("❌ Error sending email:", e)



        

# ---------------- Routes ----------------
@app.route("/register", methods=["POST"])
def register():
    try:
        data = request.json
        name = data.get("name")
        email = data.get("email")
        course = data.get("course")
        section = data.get("section")

        if not all([name, email, course, section]):
            return jsonify({"status": "error", "message": "All fields are required"}), 400

        if students_collection.find_one({"email": email}):
            return jsonify({"status": "error", "message": "Email already registered"}), 400

        temp_password = generate_temp_password()
        student = {
            "name": name,
            "email": email,
            "course": course,
            "section": section,
            "password": temp_password
        }
        students_collection.insert_one(student)

        send_email(
            email,
            f"Hello {name},\n\nYour temporary password is: {temp_password}\n\nPlease login and change it.",
            subject="Your Temporary Password"
        )

        return jsonify({"status": "success", "message": "Registered successfully. Check your email for the temp password."})
    except Exception as e:
        return jsonify({"status": "error", "message": str(e)}), 500

@app.route("/login", methods=["POST"])
def login():
    try:
        data = request.json
        email = data.get("email")
        password = data.get("password")

        student = students_collection.find_one({"email": email})
        if student and student["password"] == password:
            student_data = {
                "name": student["name"],
                "email": student["email"],
                "course": student["course"],
                "section": student["section"]
            }
            return jsonify({"status": "success", "message": "Login successful", "student": student_data})
        return jsonify({"status": "error", "message": "Invalid credentials"}), 401
    except Exception as e:
        return jsonify({"status": "error", "message": str(e)}), 500

@app.route("/change_password", methods=["POST"])
def change_password():
    try:
        data = request.json
        email = data.get("email")
        old_password = data.get("old_password")
        new_password = data.get("new_password")

        student = students_collection.find_one({"email": email})
        if student and student["password"] == old_password:
            students_collection.update_one({"email": email}, {"$set": {"password": new_password}})
            return jsonify({"status": "success", "message": "Password updated"})
        return jsonify({"status": "error", "message": "Invalid credentials"}), 401
    except Exception as e:
        return jsonify({"status": "error", "message": str(e)}), 500
    


    # ---------------- Public User Profile Lookup ----------------
@app.route("/users/by-email", methods=["GET"])
@app.route("/user/profile", methods=["GET"])
@app.route("/users", methods=["GET"])
def get_user_public_profile():
    try:
        email = request.args.get("email", "").strip().lower()
        if not email:
            return jsonify({"status": "error", "message": "Email parameter required"}), 400

        student = students_collection.find_one({"email": email})
        if not student:
            return jsonify({"status": "error", "message": "User not found"}), 404

        public_info = {
            "name": student.get("name"),
            "email": student.get("email"),
            "course": student.get("course"),
            "section": student.get("section")
        }

        return jsonify({"status": "success", "user": public_info}), 200

    except Exception as e:
        return jsonify({"status": "error", "message": str(e)}), 500
    

# ---------------- OTP Routes ----------------
@app.route("/send-otp", methods=["POST"])
def send_otp():
    try:
        data = request.json
        email = data.get("email")

        if not email:
            return jsonify({"status": "error", "message": "Email is required"}), 400

        if not students_collection.find_one({"email": email}):
            return jsonify({"status": "error", "message": "Email not registered"}), 400

        # Generate 6-digit OTP + expiry
        otp = str(random.randint(100000, 999999))
        otp_store[email] = {"otp": otp, "expiry": time.time() + 300}  # valid for 5 minutes

        send_email(
            email,
            f"Hello,\n\nYour OTP is: {otp}\n\nIt will expire in 5 minutes.",
            subject="Password Reset OTP"
        )

        return jsonify({"status": "success", "message": "OTP sent to email"})
    except Exception as e:
        return jsonify({"status": "error", "message": str(e)}), 500

@app.route("/verify-otp", methods=["POST"])
def verify_otp():
    try:
        data = request.json
        email = data.get("email")
        otp = data.get("otp")

        record = otp_store.get(email)
        if record and record["otp"] == otp and time.time() < record["expiry"]:
            return jsonify({"status": "success", "message": "OTP verified"})
        return jsonify({"status": "error", "message": "Invalid or expired OTP"}), 400
    except Exception as e:
        return jsonify({"status": "error", "message": str(e)}), 500

@app.route("/reset-password", methods=["POST"])
def reset_password():
    try:
        data = request.json
        email = data.get("email")
        new_password = data.get("new_password")

        record = otp_store.get(email)
        if not record:
            return jsonify({"status": "error", "message": "OTP verification required"}), 400

        students_collection.update_one({"email": email}, {"$set": {"password": new_password}})
        otp_store.pop(email, None)  # clear OTP after success

        return jsonify({"status": "success", "message": "Password reset successful"})
    except Exception as e:
        return jsonify({"status": "error", "message": str(e)}), 500

# --- Utility route: Get all students (for testing only)
@app.route("/students", methods=["GET"])
def get_students():
    students = list(students_collection.find({}, {"_id": 0, "password": 0}))  # hide password
    return jsonify({"status": "success", "students": students})



# -------------------------------------------------------------------------------------------------------------------- #
# -------------------------------------------------------------------------------------------------------------------- #

#Leave Appliction for students 

# ---------------- Leave Applications ----------------#

#Helper---------#
def _normalize_base64(b64str: str) -> str:
    if not b64str:
        return b64str
    # strip data:*/*;base64, prefix if present
    if ',' in b64str and b64str[:100].startswith('data:'):
        return b64str.split(',', 1)[1]
    return b64str





#leave starts here-----------#
leave_collection = db["leave_applications"]

@app.route("/leave", methods=["POST"])
def submit_leave():
    try:
        data = request.json or {}
        name = data.get("name")
        email = data.get("email")
        course = data.get("course")
        section = data.get("section")
        from_date = data.get("fromDate")
        to_date = data.get("toDate")
        reason = data.get("reason")
        leave_type = data.get("type")
        proof_raw = data.get("proof")            # data URI or raw base64
        proof_filename = data.get("proof_filename")

        if not all([name, email, course, section, from_date, to_date, reason, leave_type]):
            return jsonify({"status": "error", "message": "All fields are required"}), 400

        proof_b64 = _normalize_base64(proof_raw) if proof_raw else None

        if leave_type == "OD" and proof_b64:
            if not isinstance(proof_b64, str) or len(proof_b64.strip()) == 0:
                return jsonify({"status": "error", "message": "Invalid proof data"}), 400
            # size check (decoded bytes)
            try:
                decoded_len = len(base64.b64decode(proof_b64))
                MAX_BYTES = 5 * 1024 * 1024  # 5 MB
                if decoded_len > MAX_BYTES:
                    return jsonify({"status": "error", "message": "Proof too large (max 5MB)"}), 400
            except Exception:
                return jsonify({"status": "error", "message": "Invalid base64 proof"}), 400

        leave_doc = {
            "name": name,
            "email": email,
            "course": course,
            "section": section,
            "from_date": from_date,
            "to_date": to_date,
            "reason": reason,
            "type": leave_type,
            "proof_base64": proof_b64 if (leave_type == "OD" and proof_b64) else None,
            "proof_filename": proof_filename,
            "status": "Pending",
            "appliedAt": time.strftime("%Y-%m-%d %H:%M:%S")
        }

        leave_collection.insert_one(leave_doc)
        return jsonify({"status": "success", "message": "Leave/OD application submitted"}), 200

    except Exception as e:
        print("❌ Error in /leave:", e)
        return jsonify({"status": "error", "message": str(e)}), 500
    

@app.route("/leave/history", methods=["GET"])
def leave_history():
    try:
        email = request.args.get("email")
        if not email:
            print("❌ Leave history fetch failed: No email provided")
            return jsonify({"status": "error", "message": "Email is required"}), 400

        # include proof_base64 in output
        applications = list(leave_collection.find({"email": email}, {"_id": 0}))
        print(f"📜 Leave history fetched for {email} → {len(applications)} applications")
        return jsonify({"status": "success", "applications": applications})
    except Exception as e:
        print("❌ Error in /leave/history:", e)
        return jsonify({"status": "error", "message": str(e)}), 500


@app.route("/leave/all", methods=["GET"])
def leave_all():
    try:
        # return all non-hidden records; include proof_base64
        applications = list(leave_collection.find({"hiddenFromAdmin": {"$ne": True}}, {"_id": 0}))
        print(f"📋 Admin fetched ALL leave applications → {len(applications)} records (excluding hidden)")
        return jsonify({"status": "success", "applications": applications})
    except Exception as e:
        print("❌ Error in /leave/all:", e)
        return jsonify({"status": "error", "message": str(e)}), 500



@app.route("/leave/updateStatus", methods=["POST"])
def update_leave_status():
    try:
        data = request.json
        email = data.get("email")
        appliedAt = data.get("appliedAt")  # unique timestamp ID
        status = data.get("status")        # "Approved" or "Declined"

        if not all([email, appliedAt, status]):
            print("❌ Leave status update failed: Missing fields")
            return jsonify({"status": "error", "message": "Missing fields"}), 400

        application = leave_collection.find_one({"email": email, "appliedAt": appliedAt})
        if not application:
            print(f"❌ Application not found for {email} at {appliedAt}")
            return jsonify({"status": "error", "message": "Application not found"}), 404

        # update status
        leave_collection.update_one(
            {"email": email, "appliedAt": appliedAt},
            {"$set": {"status": status}}
        )

        # notify student by email
        student = students_collection.find_one({"email": email})
        if student:
            send_email(
                email,
                f"Hello {student['name']},\n\nYour leave/OD application "
                f"from {application['from_date']} to {application['to_date']} "
                f"has been {status.upper()} by the admin.\n\nRegards,\nCollege Admin",
                subject="Leave/OD Application Update"
            )

        print(f"✅ Application for {email} ({application['from_date']} → {application['to_date']}) updated to {status.upper()}")
        return jsonify({"status": "success", "message": f"Application {status}"})
    except Exception as e:
        print("❌ Error in /leave/updateStatus:", e)
        return jsonify({"status": "error", "message": str(e)}), 500



@app.route("/leave/hide", methods=["POST"])
def hide_leave():
    try:
        data = request.json
        email = data.get("email")
        appliedAt = data.get("appliedAt")

        if not all([email, appliedAt]):
            return jsonify({"status": "error", "message": "Missing fields"}), 400

        result = leave_collection.update_one(
            {"email": email, "appliedAt": appliedAt},
            {"$set": {"hiddenFromAdmin": True}}
        )

        if result.modified_count > 0:
            print(f"🗑️ Application for {email} at {appliedAt} hidden from admin")
            return jsonify({"status": "success", "message": "Application hidden from admin"})
        else:
            return jsonify({"status": "error", "message": "Application not found"}), 404
    except Exception as e:
        print("❌ Error in /leave/hide:", e)
        return jsonify({"status": "error", "message": str(e)}), 500


@app.route("/leave/proof_db", methods=["GET"])
def serve_proof_from_db():
    try:
        email = request.args.get("email")
        appliedAt = request.args.get("appliedAt")
        if not appliedAt:
            return jsonify({"status": "error", "message": "appliedAt is required"}), 400

        query = {"appliedAt": appliedAt}
        if email:
            query["email"] = email

        doc = leave_collection.find_one(query, {"_id": 0, "proof_base64": 1, "proof_filename": 1})
        if not doc:
            return jsonify({"status": "error", "message": "Application not found"}), 404

        b64 = doc.get("proof_base64")
        filename = doc.get("proof_filename") or ""

        if not b64:
            return jsonify({"status": "error", "message": "No proof stored in DB for this application"}), 404

        try:
            decoded = base64.b64decode(b64)
        except Exception:
            return jsonify({"status": "error", "message": "Invalid stored base64"}), 400

        # guess mime (robust checks with length guards)
        mime = None
        if filename:
            mime, _ = mimetypes.guess_type(filename)

        if not mime:
            # check magic bytes safely
            if len(decoded) >= 4 and decoded[:4] == b'%PDF':
                mime = 'application/pdf'
            elif len(decoded) >= 4 and decoded[:4] == b'\x89PNG':
                mime = 'image/png'
            elif len(decoded) >= 3 and decoded[:3] == b'\xff\xd8\xff':
                mime = 'image/jpeg'
            elif len(decoded) >= 3 and decoded[:3] == b'GIF':
                mime = 'image/gif'
            else:
                mime = 'application/octet-stream'

        headers = {}
        if filename:
            # suggest inline display with filename for browser/phone viewers
            headers['Content-Disposition'] = f'inline; filename="{filename}"'

        # Response is imported from flask at top; returns raw bytes with correct content-type
        return Response(decoded, mimetype=mime, headers=headers)
    except Exception as e:
        print("❌ Error in /leave/proof_db:", e)
        return jsonify({"status": "error", "message": str(e)}), 500

#------------------------------------------------------------------------------------------------------------------------------#
#------------------------------------------------------------------------------------------------------------------------------#




#Student list controls for admin

#student List
# ---------------- Admin: Update Student ----------------
@app.route("/students/update", methods=["PUT"])
def update_student():
    try:
        data = request.json
        email = data.get("email")  # identifier
        updates = data.get("updates", {})

        if not email or not updates:
            return jsonify({"status": "error", "message": "Email and updates are required"}), 400

        student = students_collection.find_one({"email": email})
        if not student:
            return jsonify({"status": "error", "message": "Student not found"}), 404

        students_collection.update_one({"email": email}, {"$set": updates})

        # Send notification email
        send_email(
            email,
            f"Hello {student['name']},\n\nYour profile details have been updated by the admin.\n"
            f"Updated fields: {', '.join(updates.keys())}\n\nRegards,\nCollege Admin",
            subject="Profile Update Notification"
        )

        return jsonify({"status": "success", "message": "Student updated"})
    except Exception as e:
        return jsonify({"status": "error", "message": str(e)}), 500


# ---------------- Admin: Delete Student ----------------
@app.route("/students/delete", methods=["DELETE"])
def delete_student():
    try:
        data = request.json
        email = data.get("email")

        if not email:
            return jsonify({"status": "error", "message": "Email is required"}), 400

        student = students_collection.find_one({"email": email})
        if not student:
            return jsonify({"status": "error", "message": "Student not found"}), 404

        students_collection.delete_one({"email": email})

        # Send notification email
        send_email(
            email,
            f"Hello {student['name']},\n\nYour account has been deleted by the admin.\n\nRegards,\nCollege Admin",
            subject="Account Deletion Notification"
        )

        return jsonify({"status": "success", "message": "Student deleted"})
    except Exception as e:
        return jsonify({"status": "error", "message": str(e)}), 500



# ---------------- Get single student ----------------
# ---------------- Get student by email ----------------
@app.route("/students/email/<email>", methods=["GET"])
def get_student(email):
    try:
        student = students_collection.find_one(
            {"email": email},
            {"_id": 0, "password": 0}
        )

        if not student:
            return jsonify({"status": "error", "message": "Student not found"}), 404

        return jsonify(student), 200
    except Exception as e:
        return jsonify({"status": "error", "message": str(e)}), 500




#---------------------------------------------------------------------------------------------------------------------------#
#---------------------------------------------------------------------------------------------------------------------------#






# ---------------- Forum (NEW) ----------------
forum_collection = db["forum_posts"]

# Create Post
@app.route("/forum", methods=["POST"])
def create_post():
    try:
        data = request.json
        author = data.get("author")
        email = data.get("email")
        content = data.get("content")
        image = data.get("image", None)  # optional base64 string

        if not all([author, email, content]):
            return jsonify({"status": "error", "message": "Author, email and content are required"}), 400

        post = {
            "author": author,
            "email": email,
            "content": content,
            "image": image,
            "replies": [],
            "likes": [],
            "createdAt": time.strftime("%Y-%m-%d %H:%M:%S")
        }

        forum_collection.insert_one(post)
        return jsonify({"status": "success", "message": "Post created"}), 201
    except Exception as e:
        return jsonify({"status": "error", "message": str(e)}), 500


# Get All Posts
@app.route("/forum", methods=["GET"])
def get_posts():
    try:
        posts = list(forum_collection.find())
        for p in posts:
            p["_id"] = str(p["_id"])
            for r in p.get("replies", []):
                r["_id"] = str(r["_id"])
        return jsonify({"status": "success", "posts": posts})
    except Exception as e:
        return jsonify({"status": "error", "message": str(e)}), 500


# Delete Post (only owner can delete)
@app.route("/forum/<post_id>", methods=["DELETE"])
def delete_post(post_id):
    try:
        data = request.json
        email = data.get("email")

        if not email:
            return jsonify({"status": "error", "message": "Email required"}), 400

        result = forum_collection.delete_one(
            {"_id": ObjectId(post_id), "email": email}
        )

        if result.deleted_count == 0:
            return jsonify({"status": "error", "message": "Not found or not authorized"}), 403

        return jsonify({"status": "success", "message": "Post deleted"})
    except Exception as e:
        return jsonify({"status": "error", "message": str(e)}), 500


# ✅ Add Nested Reply (Reply to Post or Reply to another Reply)
@app.route("/forum/reply/<post_id>", methods=["POST"])
def add_reply(post_id):
    try:
        data = request.json
        author = data.get("author")
        email = data.get("email")
        content = data.get("content")
        parent_id = data.get("parentId")  # optional → reply to another reply

        if not author or not email or not content:
            return jsonify({"status": "error", "message": "Missing fields"}), 400

        reply = {
            "_id": ObjectId(),
            "author": author,
            "email": email,
            "content": content,
            "createdAt": time.strftime("%Y-%m-%d %H:%M:%S"),
            "replies": []  # ✅ nested replies
        }

        if parent_id:
            # Push reply inside a nested reply
            result = forum_collection.update_one(
                {"_id": ObjectId(post_id), "replies._id": ObjectId(parent_id)},
                {"$push": {"replies.$.replies": reply}}
            )
        else:
            # Normal reply to post
            result = forum_collection.update_one(
                {"_id": ObjectId(post_id)},
                {"$push": {"replies": reply}}
            )

        if result.modified_count == 0:
            return jsonify({"status": "error", "message": "Post or reply not found"}), 404

        return jsonify({"status": "success", "message": "Reply added"})
    except Exception as e:
        return jsonify({"status": "error", "message": str(e)}), 500


# ✅ Delete Reply (works for both direct + nested replies)
@app.route("/forum/reply/<post_id>/<reply_id>", methods=["DELETE"])
def delete_reply(post_id, reply_id):
    try:
        data = request.json
        email = data.get("email")

        if not email:
            return jsonify({"status": "error", "message": "Email required"}), 400

        # Try deleting top-level reply
        result = forum_collection.update_one(
            {"_id": ObjectId(post_id)},
            {"$pull": {"replies": {"_id": ObjectId(reply_id), "email": email}}}
        )

        # If not found, try nested replies
        if result.modified_count == 0:
            result = forum_collection.update_one(
                {"_id": ObjectId(post_id), "replies.replies._id": ObjectId(reply_id)},
                {"$pull": {"replies.$.replies": {"_id": ObjectId(reply_id), "email": email}}}
            )

        if result.modified_count == 0:
            return jsonify({"status": "error", "message": "Not found or not authorized"}), 403

        return jsonify({"status": "success", "message": "Reply deleted"})
    except Exception as e:
        return jsonify({"status": "error", "message": str(e)}), 500


# ✅ Toggle Like (Like / Unlike)
@app.route("/forum/like/<post_id>", methods=["POST"])
def toggle_like(post_id):
    try:
        data = request.json
        user_email = data.get("email")

        if not user_email:
            return jsonify({"status": "error", "message": "Email required"}), 400

        post = forum_collection.find_one({"_id": ObjectId(post_id)})
        if not post:
            return jsonify({"status": "error", "message": "Post not found"}), 404

        if user_email in post.get("likes", []):
            # Unlike
            forum_collection.update_one(
                {"_id": ObjectId(post_id)},
                {"$pull": {"likes": user_email}}
            )
            updated_post = forum_collection.find_one({"_id": ObjectId(post_id)})
            return jsonify({
                "status": "success",
                "message": "Post unliked",
                "likesCount": len(updated_post.get("likes", [])),
                "liked": False
            })
        else:
            # Like
            forum_collection.update_one(
                {"_id": ObjectId(post_id)},
                {"$push": {"likes": user_email}}
            )
            updated_post = forum_collection.find_one({"_id": ObjectId(post_id)})
            return jsonify({
                "status": "success",
                "message": "Post liked",
                "likesCount": len(updated_post.get("likes", [])),
                "liked": True
            })
    except Exception as e:
        return jsonify({"status": "error", "message": str(e)}), 500


#-------------------------------------------------------------#
#------------------------------------------------#




# ---------------- Time Table ---------------- #
timetable_collection = db["timetables"]
#Create / Upload a Timetable
@app.route("/timetable", methods=["POST"])
def create_timetable():
    try:
        data = request.json
        course = data.get("course")
        section = data.get("section")
        timetable = data.get("timetable")  # [{day, periods:[{time,subject,faculty}]}]

        if not all([course, section, timetable]):
            return jsonify({"status": "error", "message": "Course, section and timetable are required"}), 400

        # remove old timetable if exists (replace)
        timetable_collection.delete_one({"course": course, "section": section})

        doc = {
            "course": course,
            "section": section,
            "timetable": timetable,
            "updatedAt": time.strftime("%Y-%m-%d %H:%M:%S")
        }
        timetable_collection.insert_one(doc)

        return jsonify({"status": "success", "message": "Timetable saved"}), 201
    except Exception as e:
        return jsonify({"status": "error", "message": str(e)}), 500
    
# Get Timetable for a Student (Course + Section)
@app.route("/timetable", methods=["GET"])
def get_timetable():
    try:
        # 🔹 Trim incoming params to avoid space issues
        course = request.args.get("course", "").strip()
        section = request.args.get("section", "").strip()

        if not course or not section:
            return jsonify({"status": "error", "message": "Course and section required"}), 400

        # Fetch timetable document from MongoDB
        doc = timetable_collection.find_one(
            {"course": course, "section": section},
            {"_id": 0}  # exclude MongoDB _id
        )

        if not doc or "timetable" not in doc:
            return jsonify({"status": "error", "message": "No timetable found"}), 404

        timetable_array = doc.get("timetable", [])

        print(f"📄 Fetched timetable for {course}-{section}: {timetable_array}")  # debug

        return jsonify({"status": "success", "timetable": timetable_array})

    except Exception as e:
        print(f"❌ Error fetching timetable: {e}")  # debug
        return jsonify({"status": "error", "message": str(e)}), 500


#Get All Timetables (Admin View)
@app.route("/timetable/all", methods=["GET"])
def get_all_timetables():
    try:
        timetables = list(timetable_collection.find({}, {"_id": 0}))
        return jsonify({"status": "success", "timetables": timetables})
    except Exception as e:
        return jsonify({"status": "error", "message": str(e)}), 500

#Delete Timetable
@app.route("/timetable/delete", methods=["DELETE"])
def delete_timetable():
    try:
        data = request.json
        course = data.get("course")
        section = data.get("section")

        if not all([course, section]):
            return jsonify({"status": "error", "message": "Course and section required"}), 400

        result = timetable_collection.delete_one({"course": course, "section": section})

        if result.deleted_count == 0:
            return jsonify({"status": "error", "message": "Timetable not found"}), 404

        return jsonify({"status": "success", "message": "Timetable deleted"})
    except Exception as e:
        return jsonify({"status": "error", "message": str(e)}), 500
  






#-------------------------------------------------------------------------------------------#
#QUEUE-------------------------------------------------------------------------------------------------#

queue_collection = db["queues"]

# Create a new queue (Admin)
# Create a new queue (Admin)
@app.route("/create_queue", methods=["POST"])
def create_queue():
    data = request.json
    queue_name = data.get("queue_name")

    if not queue_name:
        return jsonify({"status": "error", "message": "Queue name is required"})

    if queue_collection.find_one({"queue_name": queue_name}):
        return jsonify({"status": "error", "message": "Queue already exists"})

    queue_collection.insert_one({
        "queue_name": queue_name,
        "tokens": [],
        "current_token": 0
    })
    return jsonify({"status": "success", "message": f"Queue '{queue_name}' created"})

# Join queue
@app.route("/join_queue", methods=["POST"])
def join_queue():
    data = request.json
    queue_name = data.get("queue_name")
    email = data.get("email")
    name = data.get("name")

    queue = queue_collection.find_one({"queue_name": queue_name})
    if not queue:
        return jsonify({"status": "error", "message": "Queue not found"})

    # Prevent duplicate joins
    for t in queue["tokens"]:
        if t["email"] == email and t["status"] == "waiting":
            return jsonify({"status": "error", "message": "Already in queue"})

    token_no = len(queue["tokens"]) + 1
    new_token = {
        "email": email,
        "name": name,
        "status": "waiting",
        "token_no": token_no
    }

    queue_collection.update_one({"queue_name": queue_name}, {"$push": {"tokens": new_token}})
    return jsonify({"status": "success", "token_no": token_no})

# Get position in queue
@app.route("/get_position", methods=["POST"])
def get_position():
    data = request.json
    queue_name = data.get("queue_name")
    email = data.get("email")

    queue = queue_collection.find_one({"queue_name": queue_name})
    if not queue:
        return jsonify({"status": "error", "message": "Queue not found"})

    for t in queue["tokens"]:
        if t["email"] == email:
            # ✅ If student is being served
            if t["token_no"] == queue["current_token"] and t["status"] == "in_progress":
                return jsonify({
                    "status": "success",
                    "queue_id": str(queue["_id"]),
                    "name": t["name"],
                    "position": 0,
                    "token_no": t["token_no"],
                    "queue_status": "serving"
                })
            # ✅ If student is waiting
            elif t["status"] == "waiting":
                position = t["token_no"] - queue["current_token"]
                return jsonify({
                    "status": "success",
                    "queue_id": str(queue["_id"]),
                    "name": t["name"],
                    "position": position,
                    "token_no": t["token_no"],
                    "queue_status": "waiting"
                })
            # ✅ If student is already done
            elif t["status"] == "done":
                return jsonify({
                    "status": "success",
                    "queue_id": str(queue["_id"]),
                    "name": t["name"],
                    "position": -1,   # special value → not in queue anymore
                    "token_no": t["token_no"],
                    "queue_status": "done"
                })

    return jsonify({"status": "error", "message": "Not in queue"})

# Admin: Call next
@app.route("/next_token", methods=["POST"])
def next_token():
    data = request.json
    queue_name = data.get("queue_name")

    queue = queue_collection.find_one({"queue_name": queue_name})
    if not queue:
        return jsonify({"status": "error", "message": "Queue not found"})

    current_token = queue.get("current_token", 0) + 1

    # Update current_token in the queue
    queue_collection.update_one(
        {"queue_name": queue_name},
        {"$set": {"current_token": current_token}}
    )

    # Update the status of the previous token (optional)
    if current_token > 1:
        queue_collection.update_one(
            {"queue_name": queue_name, "tokens.token_no": current_token - 1},
            {"$set": {"tokens.$.status": "done"}}
        )

    # Update the status of the new current token
    queue_collection.update_one(
        {"queue_name": queue_name, "tokens.token_no": current_token},
        {"$set": {"tokens.$.status": "in_progress"}}
    )

    return jsonify({"status": "success", "current_token": current_token})

# ---------------- Queue Details Route ----------------
@app.route("/get_queue_details", methods=["POST"])
def get_queue_details():
    try:
        data = request.json
        queue_name = data.get("queue_name")

        if not queue_name:
            return jsonify({"status": "error", "message": "Queue name is required"}), 400

        queue = db.queues.find_one({"queue_name": queue_name}, {"_id": 0})
        
        if not queue:
            return jsonify({"status": "error", "message": "Queue not found"}), 404

        return jsonify({"status": "success", "queue": queue}), 200

    except Exception as e:
        return jsonify({"status": "error", "message": str(e)}), 500

@app.route("/update_token", methods=["POST"])
def update_token():
    try:
        data = request.json
        queue_name = data.get("queue_name")
        new_token = data.get("current_token")

        if not queue_name or new_token is None:
            return jsonify({"status": "error", "message": "Queue name and new token are required"}), 400

        result = db.queues.update_one(
            {"queue_name": queue_name},
            {"$set": {"current_token": new_token}}
        )

        if result.modified_count == 0:
            return jsonify({"status": "error", "message": "Queue not found or no update"}), 404

        return jsonify({"status": "success", "message": "Token updated successfully"}), 200
    except Exception as e:
        return jsonify({"status": "error", "message": str(e)}), 500

# Get all queues
@app.route("/get_queues", methods=["GET"])
def get_queues():
    queues = queue_collection.find({}, {"queue_name": 1, "_id": 0})
    queue_list = [q["queue_name"] for q in queues]
    return jsonify({"status": "success", "queues": queue_list})

# ---------------- New: Delete a whole queue ----------------
@app.route("/delete_queue", methods=["POST"])
def delete_queue():
    try:
        data = request.json
        queue_name = data.get("queue_name")

        if not queue_name:
            return jsonify({"status": "error", "message": "Queue name is required"}), 400

        result = queue_collection.delete_one({"queue_name": queue_name})

        if result.deleted_count == 0:
            return jsonify({"status": "error", "message": "Queue not found"}), 404

        return jsonify({"status": "success", "message": f"Queue '{queue_name}' deleted"}), 200
    except Exception as e:
        return jsonify({"status": "error", "message": str(e)}), 500

# ---------------- New: Delete a single token from a queue ----------------
@app.route("/delete_token", methods=["POST"])
def delete_token():
    """
    Accepts:
      - queue_name (required)
      - token_no (preferred) OR email (optional)
    Behavior:
      - removes the token document from tokens array
      - re-numbers subsequent tokens' token_no to keep them contiguous (1..N)
      - adjusts current_token if required (makes sure it doesn't point past length)
    """
    try:
        data = request.json
        queue_name = data.get("queue_name")
        token_no = data.get("token_no')") if False else data.get("token_no")  # keep safe parsing
        email = data.get("email")

        if not queue_name:
            return jsonify({"status": "error", "message": "Queue name is required"}), 400

        queue = queue_collection.find_one({"queue_name": queue_name})
        if not queue:
            return jsonify({"status": "error", "message": "Queue not found"}), 404

        # Find index of token to remove
        remove_index = None
        if token_no is not None:
            for idx, t in enumerate(queue["tokens"]):
                if t.get("token_no") == token_no:
                    remove_index = idx
                    break
        elif email:
            for idx, t in enumerate(queue["tokens"]):
                if t.get("email") == email:
                    remove_index = idx
                    break
        else:
            return jsonify({"status": "error", "message": "Provide token_no or email to delete"}), 400

        if remove_index is None:
            return jsonify({"status": "error", "message": "Token not found"}), 404

        # Remove the token from the array
        removed_token = queue["tokens"].pop(remove_index)

        # Re-number token_no for remaining tokens to keep contiguous numbering starting at 1
        for i, t in enumerate(queue["tokens"]):
            t["token_no"] = i + 1

        # Ensure current_token consistency: if current_token > len(tokens) set to len(tokens)
        current_token = queue.get("current_token", 0)
        max_token_no = len(queue["tokens"])
        if current_token > max_token_no:
            current_token = max_token_no

        # If the removed token was before current_token, we should decrement current_token by 1
        # (because numbers shifted left). But we already renumbered, so handle based on previous token_no:
        prev_token_no = removed_token.get("token_no")
        if prev_token_no is not None and prev_token_no <= queue.get("current_token", 0):
            # decrement if possible
            current_token = max(0, queue.get("current_token", 0) - 1)

        # Save back the updated tokens array and current_token
        queue_collection.update_one(
            {"queue_name": queue_name},
            {"$set": {"tokens": queue["tokens"], "current_token": current_token}}
        )

        return jsonify({
            "status": "success",
            "message": "Token deleted",
            "deleted_token": removed_token,
            "current_token": current_token
        }), 200

    except Exception as e:
        return jsonify({"status": "error", "message": str(e)}), 500


#---------------------------------------------------#
#----------------------------------------------------#





#----------------------Event-------------------------#



events_collection = db["events"]
rsvp_collection = db["rsvps"]


@app.route("/events", methods=["POST"])
def create_event():
    try:
        data = request.json
        required = ["event_name", "event_desc", "event_date", "event_time", "event_location", "department", "contact_email"]
        if not all(field in data for field in required):
            return jsonify({"status": "error", "message": "Missing required fields"}), 400

        data["created_at"] = time.strftime("%Y-%m-%d %H:%M:%S")
        data["updated_at"] = data["created_at"]
        data["event_status"] = data.get("event_status", "active")
        data["image"] = data.get("image", None)  # base64 or URL

        events_collection.insert_one(data)
        return jsonify({"status": "success", "message": "Event created successfully"}), 201
    except Exception as e:
        return jsonify({"status": "error", "message": str(e)}), 500
    

@app.route("/events", methods=["GET"])
def get_events():
    try:
        filters = {}
        status = request.args.get("status")
        department = request.args.get("department")

        if status:
            filters["event_status"] = status
        if department:
            filters["department"] = department

        events = list(events_collection.find(filters))
        for e in events:
            e["_id"] = str(e["_id"])
        return jsonify({"status": "success", "events": events})
    except Exception as e:
        return jsonify({"status": "error", "message": str(e)}), 500


@app.route("/events/<id>", methods=["GET"])
def get_event_by_id(id):
    try:
        event = events_collection.find_one({"_id": ObjectId(id)})
        if not event:
            return jsonify({"status": "error", "message": "Event not found"}), 404
        event["_id"] = str(event["_id"])
        return jsonify({"status": "success", "event": event})
    except Exception as e:
        return jsonify({"status": "error", "message": str(e)}), 500

@app.route("/rsvp", methods=["POST"])
def create_rsvp():
    try:
        data = request.json
        required = ["event_id", "student_name", "student_email", "status"]
        if not all(k in data for k in required):
            return jsonify({"status": "error", "message": "Missing required fields"}), 400

        event = events_collection.find_one({"_id": ObjectId(data["event_id"])})
        if not event:
            return jsonify({"status": "error", "message": "Event not found"}), 404

        # ✅ Include event_name in RSVP for admin clarity
        event_name = event.get("event_name", "Unnamed Event")

        # Upsert RSVP
        rsvp_doc = {
            "event_id": data["event_id"],
            "event_name": event_name,  # ✅ Added event name
            "student_name": data["student_name"],
            "student_email": data["student_email"],
            "status": data["status"],
            "timestamp": time.strftime("%Y-%m-%d %H:%M:%S")
        }

        rsvp_collection.update_one(
            {"event_id": data["event_id"], "student_email": data["student_email"]},
            {"$set": rsvp_doc},
            upsert=True
        )

        # ✅ Send confirmation email
        subject = f"RSVP Confirmation: {event_name}"
        message = f"""
Hello {data['student_name']},

You have successfully RSVP'd for "{event_name}".
Status: {data['status'].capitalize()}
Date: {event['event_date']} at {event['event_time']}
Location: {event['event_location']}

If you have questions, contact {event['contact_email']}.

- Student Orbit Team
"""
        send_email(data["student_email"], message, subject)

        # Optional: Notify admin
        send_email(
            event["contact_email"],
            f"{data['student_name']} ({data['student_email']}) RSVP'd as {data['status']}",
            f"New RSVP for {event_name}"
        )

        return jsonify({"status": "success", "message": "RSVP recorded and confirmation email sent."})

    except Exception as e:
        return jsonify({"status": "error", "message": str(e)}), 500



@app.route("/events/<id>", methods=["DELETE"])
def delete_event(id):
    try:
        result = events_collection.delete_one({"_id": ObjectId(id)})
        if result.deleted_count == 0:
            return jsonify({"status": "error", "message": "Event not found"}), 404

        return jsonify({"status": "success", "message": "Event deleted successfully"}), 200

    except Exception as e:
        return jsonify({"status": "error", "message": str(e)}), 500


@app.route("/events/<id>", methods=["PUT"])
def update_event(id):
    try:
        data = request.json
        # Only allow updating certain keys to avoid accidentally overwriting internal fields
        allowed = {"event_name", "event_desc", "event_date", "event_time", "event_location",
                   "department", "contact_email", "event_status", "image"}
        update_doc = {k: data[k] for k in data if k in allowed}

        if not update_doc:
            return jsonify({"status": "error", "message": "No updatable fields provided"}), 400

        # set updated time
        update_doc["updated_at"] = time.strftime("%Y-%m-%d %H:%M:%S")

        result = events_collection.update_one({"_id": ObjectId(id)}, {"$set": update_doc})

        if result.matched_count == 0:
            return jsonify({"status": "error", "message": "Event not found"}), 404

        # Return the updated document for convenience
        event = events_collection.find_one({"_id": ObjectId(id)})
        event["_id"] = str(event["_id"])
        return jsonify({"status": "success", "message": "Event updated successfully", "event": event}), 200

    except Exception as e:
        return jsonify({"status": "error", "message": str(e)}), 500




@app.route("/rsvp/<event_id>", methods=["GET"])
def get_rsvps(event_id):
    try:
        # ✅ Only fetch students who marked "going"
        rsvps = list(rsvp_collection.find({"event_id": event_id, "status": "going"}))
        for r in rsvps:
            r["_id"] = str(r["_id"])
        return jsonify({"status": "success", "rsvps": rsvps})
    except Exception as e:
        return jsonify({"status": "error", "message": str(e)}), 500



# ---------------- Main ----------------
if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000, debug=True)