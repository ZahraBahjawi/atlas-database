"""
Atlas — Flask application factory.
"""
from flask import Flask

from .config import Config
from . import db, auth, routes, plants, compounds, proteins, docking, search


def create_app() -> Flask:
    app = Flask(__name__)
    app.config.from_object(Config)

    db.init_app(app)

    auth.login_manager.init_app(app)
    auth.login_manager.login_view = "auth.login"
    auth.login_manager.login_message_category = "info"

    app.register_blueprint(routes.bp)
    app.register_blueprint(auth.bp,      url_prefix="/auth")
    app.register_blueprint(plants.bp)
    app.register_blueprint(compounds.bp)
    app.register_blueprint(proteins.bp)
    app.register_blueprint(docking.bp)
    app.register_blueprint(search.bp)

    return app
