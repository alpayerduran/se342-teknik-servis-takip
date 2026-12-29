"""Uygulamayı başlatır:  python uygulama.py  →  http://localhost:5000"""
import os

from servis import create_app

if __name__ == "__main__":
    create_app().run(host="127.0.0.1", port=int(os.environ.get("PORT", 5000)))
