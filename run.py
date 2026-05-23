"""
Atlas — application entry point.
Run with:  python run.py
"""
from atlas import create_app

app = create_app()

if __name__ == "__main__":
    # Dev server: auto-reloads on code changes, prints debug tracebacks.
    app.run(host="127.0.0.1", port=5000, debug=True)
