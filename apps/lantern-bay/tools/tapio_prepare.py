#!/usr/bin/env python3
"""taptap.io Android build only (CI, never committed): points the game at TapTap instead of the App Store.

- data/tapio.json      TapTap client id/token for code/commerce_gateway.gd (git-ignored)
- data/store.json      share and review links go to the TapTap page
- data/strings.json    the two lines that name the App Store name TapTap; fails if any "App Store" is left
The iOS build never runs this.
"""
import json
import os
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TAPTAP_PAGE = 'https://www.taptap.io/app/34302933'

WAITING = {
    'zh': '正在打开 TapTap…', 'zh_TW': '正在開啟 TapTap…', 'en': 'Opening TapTap…', 'ja': 'TapTap を開いています…',
    'ko': 'TapTap을 여는 중…', 'de': 'TapTap wird geöffnet …', 'fr': 'Ouverture de TapTap…', 'es': 'Abriendo TapTap…',
    'it': 'Apertura di TapTap…', 'pt_BR': 'Abrindo o TapTap…',
}
REVIEW = {
    'zh': '评分功能暂未开放，正式上线后即可在 TapTap 评分。', 'zh_TW': '評分功能暫未開放，正式上線後即可在 TapTap 評分。',
    'en': 'Ratings are not open yet. You can rate the game on TapTap once it is released.',
    'ja': '評価はまだできません。配信開始後に TapTap で評価できます。',
    'ko': '아직 평가할 수 없습니다. 출시 후 TapTap에서 평가할 수 있어요.',
    'de': 'Bewertungen sind noch nicht möglich. Nach dem Start kannst du das Spiel auf TapTap bewerten.',
    'fr': "Les avis ne sont pas encore ouverts. Vous pourrez noter le jeu sur TapTap après sa sortie.",
    'es': 'Las valoraciones aún no están disponibles. Podrás valorar el juego en TapTap cuando se publique.',
    'it': 'Le recensioni non sono ancora aperte. Potrai valutare il gioco su TapTap dopo l’uscita.',
    'pt_BR': 'As avaliações ainda não estão abertas. Você poderá avaliar o jogo no TapTap após o lançamento.',
}


def main():
    cid, token = os.environ.get('TAPIO_CLIENT_ID', ''), os.environ.get('TAPIO_CLIENT_TOKEN', '')
    if not cid or not token:
        sys.exit('TAPIO_CLIENT_ID / TAPIO_CLIENT_TOKEN missing')
    (ROOT / 'data/tapio.json').write_text(json.dumps({'clientId': cid, 'clientToken': token}))

    store_path = ROOT / 'data/store.json'
    store = json.loads(store_path.read_text())
    store['share_url'] = TAPTAP_PAGE
    store['review_url'] = TAPTAP_PAGE
    for p in store['products']:
        if p.get('content_ready') and not p.get('platform_ids', {}).get('android'):
            sys.exit('sellable product without an android id: ' + p['id'])
    store_path.write_text(json.dumps(store, ensure_ascii=False, indent=2) + '\n')

    strings_path = ROOT / 'data/strings.json'
    strings = json.loads(strings_path.read_text())
    for lang, table in strings.items():
        if lang not in WAITING:
            sys.exit('no TapTap wording for language ' + lang)
        table['shop_purchase_waiting'] = WAITING[lang]
        table['review_preview'] = REVIEW[lang]
    left = [(lang, k) for lang, t in strings.items() for k, v in t.items() if isinstance(v, str) and 'App Store' in v]
    if left:
        sys.exit('App Store still named in: ' + repr(left))
    strings_path.write_text(json.dumps(strings, ensure_ascii=False, indent=2) + '\n')
    print('tapio_prepare: client id', cid, '| links ->', TAPTAP_PAGE, '| strings updated for', len(strings), 'languages')


if __name__ == '__main__':
    main()
