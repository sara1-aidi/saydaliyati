"""Saydaliyati REST API (FastAPI + SQLite).

Run:  uvicorn main:app --host 0.0.0.0 --port 8000 --reload
Docs: http://localhost:8000/docs   (interactive, handy to test every route)
"""
import secrets
import sqlite3
from contextlib import asynccontextmanager
from datetime import datetime, timedelta, timezone
from typing import Literal, Optional

from fastapi import (Depends, FastAPI, File, Header, HTTPException, Query,
                     Request, UploadFile)
from fastapi.exceptions import RequestValidationError
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from fastapi.staticfiles import StaticFiles
from pydantic import BaseModel, Field

from db import AVATARS_DIR, UPLOADS_DIR, get_conn, init_db
from security import (DUMMY_HASH, hash_password, hash_token, new_token,
                      verify_password)

SESSION_HOURS = 12
EMAIL_PATTERN = r"^[^@\s]+@[^@\s]+\.[^@\s]+$"
PHONE_PATTERN = r"^[0-9+()\-\s]*$"
MAX_AVATAR_BYTES = 2 * 1024 * 1024  # 2 MB

Category = Literal[
    "painFever", "coldFlu", "digestive", "vitamins", "antibiotics",
    "skinCare", "babyCare", "firstAid", "devices",
]


@asynccontextmanager
async def lifespan(app: FastAPI):
    init_db()  # creates the tables and seeds demo data on first run
    yield


app = FastAPI(title="Saydaliyati API", version="1.0.0", lifespan=lifespan)

# CORS: needed ONLY when the Flutter app runs in Chrome (web). The browser first
# sends an OPTIONS "preflight" request and refuses to continue unless the server
# allows it. Phones/emulators do not need this. We use a Bearer header (no
# cookies), so allowing all origins is acceptable for development.
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["*"],
    allow_headers=["*"],
)

# Profile pictures are served as plain files: GET /uploads/avatars/<name>.jpg
UPLOADS_DIR.mkdir(exist_ok=True)
app.mount("/uploads", StaticFiles(directory=UPLOADS_DIR), name="uploads")


@app.exception_handler(RequestValidationError)
async def validation_handler(request: Request, exc: RequestValidationError):
    """Return ONE readable message, e.g. {"detail": "price: Input should be ..."}"""
    err = exc.errors()[0]
    field = ".".join(str(p) for p in err["loc"] if p not in ("body", "query", "path"))
    msg = err.get("msg", "Invalid value")
    return JSONResponse(status_code=422, content={"detail": f"{field}: {msg}" if field else msg})


# ----------------------------------------------------------------- schemas
class RegisterIn(BaseModel):
    name: str = Field(min_length=2, max_length=80)
    email: str = Field(pattern=EMAIL_PATTERN, max_length=120)
    password: str = Field(min_length=6, max_length=64)


class LoginIn(BaseModel):
    email: str = Field(max_length=120)
    password: str = Field(max_length=64)


class ProfileIn(BaseModel):
    name: str = Field(min_length=2, max_length=80)
    email: str = Field(pattern=EMAIL_PATTERN, max_length=120)
    phone: str = Field(default="", pattern=PHONE_PATTERN, max_length=20)


class PasswordIn(BaseModel):
    current_password: str = Field(max_length=64)
    new_password: str = Field(min_length=6, max_length=64)


class AddressIn(BaseModel):
    address: str = Field(min_length=3, max_length=250)
    latitude: float = Field(ge=-90, le=90)
    longitude: float = Field(ge=-180, le=180)


class ProductIn(BaseModel):
    name: str = Field(min_length=1, max_length=100)
    brand: str = Field(default="", max_length=60)
    form: str = Field(default="", max_length=80)
    description: str = Field(default="", max_length=1000)
    price: int = Field(ge=0, le=10_000_000)
    old_price: Optional[int] = Field(default=None, ge=0, le=10_000_000)
    quantity: int = Field(ge=0, le=100_000)
    category: Category
    requires_prescription: bool = False

class OrderItemIn(BaseModel):
    product_id: int = Field(gt=0)
    quantity: int = Field(gt=0, le=1000)


class OrderIn(BaseModel):
    items: list[OrderItemIn] = Field(min_length=1)
# ----------------------------------------------------------------- helpers
def product_out(r: sqlite3.Row) -> dict:
    return {
        "id": r["id"], "name": r["name"], "brand": r["brand"], "form": r["form"],
        "description": r["description"], "price": r["price"],
        "old_price": r["old_price"], "quantity": r["quantity"],
        "category": r["category"],
        "requires_prescription": bool(r["requires_prescription"]),
    }


def user_out(user: sqlite3.Row) -> dict:
    avatar = user["avatar_path"]
    return {
        "id": user["id"], "name": user["name"], "email": user["email"],
        "role": user["role"], "phone": user["phone"], "address": user["address"],
        "latitude": user["latitude"], "longitude": user["longitude"],
        # Relative URL: the app adds its own server address in front.
        "avatar_url": f"/uploads/avatars/{avatar}" if avatar else None,
    }


def auth_out(user: sqlite3.Row, token: str) -> dict:
    return {**user_out(user), "token": token}


def load_user(conn: sqlite3.Connection, user_id: int) -> sqlite3.Row:
    return conn.execute("SELECT * FROM users WHERE id = ?", (user_id,)).fetchone()


def image_extension(data: bytes) -> Optional[str]:
    """Trust the file's first bytes, not its name or the Content-Type header."""
    if data.startswith(b"\xff\xd8\xff"):
        return "jpg"
    if data.startswith(b"\x89PNG\r\n\x1a\n"):
        return "png"
    if data[:4] == b"RIFF" and data[8:12] == b"WEBP":
        return "webp"
    return None


def delete_avatar_file(filename: Optional[str]) -> None:
    if filename:
        (AVATARS_DIR / filename).unlink(missing_ok=True)


def create_session(conn: sqlite3.Connection, user_id: int) -> str:
    token = new_token()
    expires = datetime.now(timezone.utc) + timedelta(hours=SESSION_HOURS)
    conn.execute(
        "INSERT INTO login_sessions (user_id, token_hash, expires_at) VALUES (?, ?, ?)",
        (user_id, hash_token(token), expires.isoformat()),
    )
    conn.commit()
    return token


def escape_like(text: str) -> str:
    return text.replace("\\", "\\\\").replace("%", "\\%").replace("_", "\\_")


# ------------------------------------------------------------ auth guards
def current_user(
    authorization: Optional[str] = Header(default=None),
    conn: sqlite3.Connection = Depends(get_conn),
) -> sqlite3.Row:
    if not authorization or not authorization.lower().startswith("bearer "):
        raise HTTPException(401, "Authentication required.")
    token = authorization[7:].strip()
    row = conn.execute(
        """SELECT u.*, s.id AS session_id, s.expires_at
           FROM login_sessions s JOIN users u ON u.id = s.user_id
           WHERE s.token_hash = ?""",
        (hash_token(token),),
    ).fetchone()
    if row is None:
        raise HTTPException(401, "Your session is invalid. Please sign in again.")
    if datetime.fromisoformat(row["expires_at"]) < datetime.now(timezone.utc):
        conn.execute("DELETE FROM login_sessions WHERE id = ?", (row["session_id"],))
        conn.commit()
        raise HTTPException(401, "Your session has expired. Please sign in again.")
    return row


def require_pharmacist(user: sqlite3.Row = Depends(current_user)) -> sqlite3.Row:
    if user["role"] != "pharmacist":
        raise HTTPException(403, "Only the pharmacist can do this.")
    return user


# -------------------------------------------------------------------- auth
@app.get("/")
def health():
    return {"status": "ok", "app": "Saydaliyati API"}


@app.post("/auth/register", status_code=201)
def register(data: RegisterIn, conn: sqlite3.Connection = Depends(get_conn)):
    name = data.name.strip()
    email = data.email.strip().lower()
    if len(name) < 2:
        raise HTTPException(422, "name: Please enter your full name.")
    if conn.execute("SELECT 1 FROM users WHERE email = ?", (email,)).fetchone():
        raise HTTPException(409, "An account with this email already exists.")
    # Self-registration ALWAYS creates a client. Pharmacist accounts are created by the admin.
    cur = conn.execute(
        "INSERT INTO users (name, email, password_hash, role) VALUES (?, ?, ?, 'client')",
        (name, email, hash_password(data.password)),
    )
    conn.commit()
    user = conn.execute("SELECT * FROM users WHERE id = ?", (cur.lastrowid,)).fetchone()
    return auth_out(user, create_session(conn, user["id"]))


@app.post("/auth/login")
def login(data: LoginIn, conn: sqlite3.Connection = Depends(get_conn)):
    user = conn.execute(
        "SELECT * FROM users WHERE email = ?", (data.email.strip().lower(),)
    ).fetchone()
    if user is None:
        verify_password(data.password, DUMMY_HASH)  # same cost as a real check
        raise HTTPException(401, "Invalid email or password.")
    if not verify_password(data.password, user["password_hash"]):
        raise HTTPException(401, "Invalid email or password.")
    return auth_out(user, create_session(conn, user["id"]))


@app.post("/auth/logout", status_code=204)
def logout(user: sqlite3.Row = Depends(current_user),
           conn: sqlite3.Connection = Depends(get_conn)):
    conn.execute("DELETE FROM login_sessions WHERE id = ?", (user["session_id"],))
    conn.commit()


# ----------------------------------------------------------- my profile
@app.get("/users/me")
def get_profile(user: sqlite3.Row = Depends(current_user)):
    return user_out(user)


@app.put("/users/me")
def update_profile(data: ProfileIn, user: sqlite3.Row = Depends(current_user),
                   conn: sqlite3.Connection = Depends(get_conn)):
    name = data.name.strip()
    email = data.email.strip().lower()
    if len(name) < 2:
        raise HTTPException(422, "name: Please enter your full name.")
    taken = conn.execute(
        "SELECT 1 FROM users WHERE email = ? AND id != ?", (email, user["id"])
    ).fetchone()
    if taken:
        raise HTTPException(409, "An account with this email already exists.")
    conn.execute(
        "UPDATE users SET name = ?, email = ?, phone = ? WHERE id = ?",
        (name, email, data.phone.strip(), user["id"]),
    )
    conn.commit()
    return user_out(load_user(conn, user["id"]))


@app.put("/users/me/password", status_code=204)
def change_password(data: PasswordIn, user: sqlite3.Row = Depends(current_user),
                    conn: sqlite3.Connection = Depends(get_conn)):
    if not verify_password(data.current_password, user["password_hash"]):
        raise HTTPException(400, "Your current password is incorrect.")
    if data.current_password == data.new_password:
        raise HTTPException(400, "The new password must be different from the current one.")
    conn.execute("UPDATE users SET password_hash = ? WHERE id = ?",
                 (hash_password(data.new_password), user["id"]))
    # Sign out every OTHER device: someone who knew the old password loses access.
    conn.execute("DELETE FROM login_sessions WHERE user_id = ? AND id != ?",
                 (user["id"], user["session_id"]))
    conn.commit()


@app.put("/users/me/address")
def update_address(data: AddressIn, user: sqlite3.Row = Depends(current_user),
                   conn: sqlite3.Connection = Depends(get_conn)):
    conn.execute(
        "UPDATE users SET address = ?, latitude = ?, longitude = ? WHERE id = ?",
        (data.address.strip(), data.latitude, data.longitude, user["id"]),
    )
    conn.commit()
    return user_out(load_user(conn, user["id"]))


@app.post("/users/me/avatar")
async def upload_avatar(file: UploadFile = File(...),
                        user: sqlite3.Row = Depends(current_user),
                        conn: sqlite3.Connection = Depends(get_conn)):
    data = await file.read(MAX_AVATAR_BYTES + 1)
    if len(data) > MAX_AVATAR_BYTES:
        raise HTTPException(413, "The picture is too large (2 MB maximum).")
    ext = image_extension(data)
    if ext is None:
        raise HTTPException(415, "Please choose a JPEG, PNG or WebP picture.")
    # Random name: never reuses the uploaded file name, and changes on every
    # upload so the app does not show an old cached picture.
    filename = f"{user['id']}_{secrets.token_hex(8)}.{ext}"
    (AVATARS_DIR / filename).write_bytes(data)
    conn.execute("UPDATE users SET avatar_path = ? WHERE id = ?", (filename, user["id"]))
    conn.commit()
    delete_avatar_file(user["avatar_path"])
    return user_out(load_user(conn, user["id"]))


@app.delete("/users/me/avatar")
def delete_avatar(user: sqlite3.Row = Depends(current_user),
                  conn: sqlite3.Connection = Depends(get_conn)):
    conn.execute("UPDATE users SET avatar_path = NULL WHERE id = ?", (user["id"],))
    conn.commit()
    delete_avatar_file(user["avatar_path"])
    return user_out(load_user(conn, user["id"]))


# ---------------------------------------------------------------- products
@app.get("/products")
def list_products(
    search: str = Query("", max_length=100),
    limit: int = Query(100, ge=1, le=100),  # hard cap = "search row limit" (Ex. 8)
    offset: int = Query(0, ge=0),
    conn: sqlite3.Connection = Depends(get_conn),
    user: sqlite3.Row = Depends(current_user),
):
    like = f"%{escape_like(search.strip())}%"
    rows = conn.execute(
        """SELECT * FROM products
           WHERE name LIKE ? ESCAPE '\\' OR brand LIKE ? ESCAPE '\\'
           ORDER BY id LIMIT ? OFFSET ?""",
        (like, like, limit, offset),
    ).fetchall()
    return [product_out(r) for r in rows]


@app.get("/products/{product_id}")
def get_product(product_id: int, conn: sqlite3.Connection = Depends(get_conn),
                user: sqlite3.Row = Depends(current_user)):
    row = conn.execute("SELECT * FROM products WHERE id = ?", (product_id,)).fetchone()
    if row is None:
        raise HTTPException(404, "Product not found.")
    return product_out(row)


@app.post("/products", status_code=201)
def create_product(p: ProductIn, conn: sqlite3.Connection = Depends(get_conn),
                   user: sqlite3.Row = Depends(require_pharmacist)):
    cur = conn.execute(
        """INSERT INTO products (name, brand, form, description, price, old_price,
                                 quantity, category, requires_prescription)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)""",
        (p.name.strip(), p.brand.strip(), p.form.strip(), p.description.strip(),
         p.price, p.old_price, p.quantity, p.category, int(p.requires_prescription)),
    )
    conn.commit()
    row = conn.execute("SELECT * FROM products WHERE id = ?", (cur.lastrowid,)).fetchone()
    return product_out(row)


@app.put("/products/{product_id}")
def update_product(product_id: int, p: ProductIn,
                   conn: sqlite3.Connection = Depends(get_conn),
                   user: sqlite3.Row = Depends(require_pharmacist)):
    cur = conn.execute(
        """UPDATE products SET name = ?, brand = ?, form = ?, description = ?,
                  price = ?, old_price = ?, quantity = ?, category = ?,
                  requires_prescription = ?
           WHERE id = ?""",
        (p.name.strip(), p.brand.strip(), p.form.strip(), p.description.strip(),
         p.price, p.old_price, p.quantity, p.category,
         int(p.requires_prescription), product_id),
    )
    conn.commit()
    if cur.rowcount == 0:
        raise HTTPException(404, "Product not found.")
    row = conn.execute("SELECT * FROM products WHERE id = ?", (product_id,)).fetchone()
    return product_out(row)


@app.delete("/products/{product_id}", status_code=204)
def delete_product(product_id: int, conn: sqlite3.Connection = Depends(get_conn),
                   user: sqlite3.Row = Depends(require_pharmacist)):
    cur = conn.execute("DELETE FROM products WHERE id = ?", (product_id,))
    conn.commit()
    if cur.rowcount == 0:
        raise HTTPException(404, "Product not found.")


# -------------------------------------------------------------------- orders

@app.post("/orders", status_code=201)
def create_order(
    data: OrderIn,
    user: sqlite3.Row = Depends(current_user),
    conn: sqlite3.Connection = Depends(get_conn),
):
    # Only clients can place orders.
    if user["role"] != "client":
        raise HTTPException(403, "Only clients can place orders.")

    # Prevent duplicate product IDs in the same order.
    quantities = {}
    for item in data.items:
        quantities[item.product_id] = (
            quantities.get(item.product_id, 0) + item.quantity
        )

    try:
        conn.execute("BEGIN IMMEDIATE")

        order_items = []
        total = 0

        for product_id, quantity in quantities.items():
            product = conn.execute(
                "SELECT * FROM products WHERE id = ?",
                (product_id,),
            ).fetchone()

            if product is None:
                raise HTTPException(404, f"Product {product_id} not found.")

            if product["quantity"] < quantity:
                raise HTTPException(
                    400,
                    f"Not enough stock for {product['name']}. "
                    f"Available: {product['quantity']}.",
                )

            unit_price = product["price"]
            total += unit_price * quantity

            order_items.append({
                "product_id": product_id,
                "product_name": product["name"],
                "unit_price": unit_price,
                "quantity": quantity,
            })

        # Create the order.
        cursor = conn.execute(
            """
            INSERT INTO orders (user_id, total, status)
            VALUES (?, ?, 'pending')
            """,
            (user["id"], total),
        )

        order_id = cursor.lastrowid

        # Save each medicine and its quantity.
        for item in order_items:
            conn.execute(
                """
                INSERT INTO order_items
                (order_id, product_id, product_name, unit_price, quantity)
                VALUES (?, ?, ?, ?, ?)
                """,
                (
                    order_id,
                    item["product_id"],
                    item["product_name"],
                    item["unit_price"],
                    item["quantity"],
                ),
            )

            # Decrease stock.
            conn.execute(
                """
                UPDATE products
                SET quantity = quantity - ?
                WHERE id = ?
                """,
                (item["quantity"], item["product_id"]),
            )

        conn.commit()

        return {
            "id": order_id,
            "total": total,
            "status": "pending",
            "created_at": datetime.now(timezone.utc).isoformat(),
            "items": order_items,
        }

    except HTTPException:
        conn.rollback()
        raise
    except Exception:
        conn.rollback()
        raise


@app.get("/orders")
def get_my_orders(
    user: sqlite3.Row = Depends(current_user),
    conn: sqlite3.Connection = Depends(get_conn),
):
    rows = conn.execute(
        """
        SELECT id, user_id, total, status, created_at
        FROM orders
        WHERE user_id = ?
        ORDER BY created_at DESC, id DESC
        """,
        (user["id"],),
    ).fetchall()

    result = []

    for order in rows:
        items = conn.execute(
            """
            SELECT product_id, product_name, unit_price, quantity
            FROM order_items
            WHERE order_id = ?
            ORDER BY id
            """,
            (order["id"],),
        ).fetchall()

        result.append({
            "id": order["id"],
            "user_id": order["user_id"],
            "total": order["total"],
            "status": order["status"],
            "created_at": order["created_at"],
            "items": [
                {
                    "product_id": item["product_id"],
                    "product_name": item["product_name"],
                    "unit_price": item["unit_price"],
                    "quantity": item["quantity"],
                    "subtotal": item["unit_price"] * item["quantity"],
                }
                for item in items
            ],
        })

    return result

# -------------------------------------------------------------------- orders

@app.post("/orders", status_code=201)
def create_order(
    data: OrderIn,
    user: sqlite3.Row = Depends(current_user),
    conn: sqlite3.Connection = Depends(get_conn),
):
    # Only clients can place orders.
    if user["role"] != "client":
        raise HTTPException(403, "Only clients can place orders.")

    # Prevent duplicate product IDs in the same order.
    quantities = {}
    for item in data.items:
        quantities[item.product_id] = (
            quantities.get(item.product_id, 0) + item.quantity
        )

    try:
        conn.execute("BEGIN IMMEDIATE")

        order_items = []
        total = 0

        for product_id, quantity in quantities.items():
            product = conn.execute(
                "SELECT * FROM products WHERE id = ?",
                (product_id,),
            ).fetchone()

            if product is None:
                raise HTTPException(404, f"Product {product_id} not found.")

            if product["quantity"] < quantity:
                raise HTTPException(
                    400,
                    f"Not enough stock for {product['name']}. "
                    f"Available: {product['quantity']}.",
                )

            unit_price = product["price"]
            total += unit_price * quantity

            order_items.append({
                "product_id": product_id,
                "product_name": product["name"],
                "unit_price": unit_price,
                "quantity": quantity,
            })

        # Create the order.
        cursor = conn.execute(
            """
            INSERT INTO orders (user_id, total, status)
            VALUES (?, ?, 'pending')
            """,
            (user["id"], total),
        )

        order_id = cursor.lastrowid

        # Save each medicine and its quantity.
        for item in order_items:
            conn.execute(
                """
                INSERT INTO order_items
                (order_id, product_id, product_name, unit_price, quantity)
                VALUES (?, ?, ?, ?, ?)
                """,
                (
                    order_id,
                    item["product_id"],
                    item["product_name"],
                    item["unit_price"],
                    item["quantity"],
                ),
            )

            # Decrease stock.
            conn.execute(
                """
                UPDATE products
                SET quantity = quantity - ?
                WHERE id = ?
                """,
                (item["quantity"], item["product_id"]),
            )

        conn.commit()

        return {
            "id": order_id,
            "total": total,
            "status": "pending",
            "created_at": datetime.now(timezone.utc).isoformat(),
            "items": order_items,
        }

    except HTTPException:
        conn.rollback()
        raise
    except Exception:
        conn.rollback()
        raise


@app.get("/orders")
def get_my_orders(
    conn: sqlite3.Connection = Depends(get_conn),
    user: sqlite3.Row = Depends(current_user),
):
    orders = conn.execute(
        """
        SELECT id, total, status, created_at
        FROM orders
        WHERE user_id = ?
        ORDER BY id DESC
        """,
        (user["id"],),
    ).fetchall()

    result = []

    for order in orders:
        items = conn.execute(
            """
            SELECT product_id, product_name, unit_price, quantity
            FROM order_items
            WHERE order_id = ?
            ORDER BY id
            """,
            (order["id"],),
        ).fetchall()

        result.append({
            "id": order["id"],
            "total": order["total"],
            "status": order["status"],
            "created_at": order["created_at"],
            "items": [dict(item) for item in items],
        })

    return result