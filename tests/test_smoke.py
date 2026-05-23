"""
Atlas — smoke tests.
Verify every public route renders and protected routes redirect when
the user is not signed in.
"""


def test_index_loads(client):
    rv = client.get("/")
    assert rv.status_code == 200
    assert b"Atlas" in rv.data


def test_login_page_loads(client):
    rv = client.get("/auth/login")
    assert rv.status_code == 200
    assert b"Sign in" in rv.data


def test_signup_page_loads(client):
    rv = client.get("/auth/signup")
    assert rv.status_code == 200
    assert b"Register" in rv.data or b"Create" in rv.data


def test_plants_redirects_when_logged_out(client):
    rv = client.get("/plants/", follow_redirects=False)
    assert rv.status_code == 302
    assert "/auth/login" in rv.headers.get("Location", "")


def test_docking_redirects_when_logged_out(client):
    rv = client.get("/docking/", follow_redirects=False)
    assert rv.status_code == 302
    assert "/auth/login" in rv.headers.get("Location", "")


def test_search_efficacy_redirects_when_logged_out(client):
    rv = client.get("/search/efficacy", follow_redirects=False)
    assert rv.status_code == 302
    assert "/auth/login" in rv.headers.get("Location", "")


def test_404_on_nonsense_route(client):
    rv = client.get("/this-route-does-not-exist")
    assert rv.status_code == 404
