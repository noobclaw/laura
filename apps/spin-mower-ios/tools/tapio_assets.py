#!/usr/bin/env python3
"""taptap.io Android build: after prepare_assets.sh copied the iOS web build (apps/liberty-mower/index.html) into
assets/www, name the store "TapTap" instead of "App Store" in the payment texts of every language.

Only the copy inside assets/www changes; the game source and the iOS build keep "App Store".
Grammar-bearing forms first ("the App Store", "dem App Store", "l'App Store" ...), then the bare name.
Fails if any "App Store" is left, so a new string cannot slip through untranslated.
"""
import sys
from pathlib import Path

PAGE = Path(__file__).resolve().parent.parent / 'assets' / 'www' / 'index.html'

REPLACE = [
    ('Checking App Store for past purchases', 'Checking TapTap for past purchases'),
    ("Can't reach the App Store", "Can't reach TapTap"),
    ('Der App Store ist gerade nicht erreichbar', 'TapTap ist gerade nicht erreichbar'),
    ('Frühere Käufe im App Store', 'Frühere Käufe bei TapTap'),
    ('Verbinde mit dem App Store', 'Verbinde mit TapTap'),
    ('compras anteriores en el App Store', 'compras anteriores en TapTap'),
    ('conectar con el App Store', 'conectar con TapTap'),
    ('Conectando con el App Store', 'Conectando con TapTap'),
    ("sur l'App Store", 'sur TapTap'),
    ("joindre l'App Store", 'joindre TapTap'),
    ("Connexion à l'App Store", 'Connexion à TapTap'),
    ('App Store', 'TapTap'),
]


def main():
    text = PAGE.read_text(encoding='utf-8')
    before = text.count('App Store')
    for old, new in REPLACE:
        text = text.replace(old, new)
    left = text.count('App Store')
    if left:
        sys.exit(f'tapio_assets: {left} "App Store" left in {PAGE}')
    if 'apps.apple.com' in text:
        sys.exit('tapio_assets: an App Store link is in the page')
    PAGE.write_text(text, encoding='utf-8')
    print(f'tapio_assets: {before} "App Store" -> TapTap')


if __name__ == '__main__':
    main()
