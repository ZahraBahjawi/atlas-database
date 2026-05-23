"""
Atlas — authentication flow tests.
Creates a test researcher, signs in, then deletes the test data so the
DB stays clean. Requires the `atlas` DB to have the seed data loaded
(so role_id=1 'Faculty' exists).
"""
import uuid

import psycopg
from atlas.config import Config


def _delete_test_user(email: str) -> None:
    with psycopg.connect(Config.DB_DSN) as conn:
        with conn.cursor() as cur:
            cur.execute(
                "DELETE FROM researcher WHERE res_aui_email = %s;",
                (email,),
            )
        conn.commit()


def test_signup_then_login_then_logout(client):
    # Use a unique email so reruns don't collide with prior failures.
    email = f"pytest_{uuid.uuid4().hex[:8]}@aui.ma"
    password = "pytest_password_123"

    try:
        # 1. Sign up.
        rv = client.post("/auth/signup", data={
            "email":      email,
            "first_name": "Pytest",
            "last_name":  "User",
            "role_id":    "1",                  # Faculty (first seeded role)
            "password":   password,
            "confirm":    password,
        }, follow_redirects=True)
        assert rv.status_code == 200
        assert b"Account created" in rv.data or b"Sign in" in rv.data

        # 2. Log in with the new credentials.
        rv = client.post("/auth/login", data={
            "email":    email,
            "password": password,
        }, follow_redirects=True)
        assert rv.status_code == 200
        assert b"Welcome" in rv.data or b"Pytest" in rv.data

        # 3. Hit a protected route — should now succeed.
        rv = client.get("/plants/")
        assert rv.status_code == 200
        assert b"Plant catalog" in rv.data

        # 4. Log out.
        rv = client.get("/auth/logout", follow_redirects=True)
        assert rv.status_code == 200

        # 5. Protected route should redirect again.
        rv = client.get("/plants/", follow_redirects=False)
        assert rv.status_code == 302

    finally:
        _delete_test_user(email)


def test_login_with_wrong_password_fails(client):
    rv = client.post("/auth/login", data={
        "email":    "nobody@aui.ma",
        "password": "wrong",
    }, follow_redirects=True)
    assert rv.status_code == 200
    assert b"Invalid email or password" in rv.data
