"""Locate the installed desktop Chrome, without relying on Playwright downloads."""
import os
from pathlib import Path
from shutil import which


def chrome_path():
    for path in (os.getenv("CHROME_PATH"),
                 "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
                 "/usr/bin/google-chrome", which("google-chrome"), which("chromium")):
        if path and Path(path).is_file() and os.access(path, os.X_OK):
            return path
    raise FileNotFoundError("Chrome not found. Set CHROME_PATH to its executable.")
