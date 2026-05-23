"""
Atlas — pytest fixtures.
Tests run against the real `atlas` database (with the seed data loaded).
Tests that create data clean up after themselves.
"""
import sys
import pathlib

# Add project root to Python path so `import atlas` works.
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent.parent))

import pytest
from atlas import create_app


@pytest.fixture
def app():
    app = create_app()
    app.config.update(
        TESTING=True,
        WTF_CSRF_ENABLED=False,    # easier to POST forms in tests
    )
    return app


@pytest.fixture
def client(app):
    return app.test_client()
