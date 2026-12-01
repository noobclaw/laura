#!/usr/bin/env python3
"""Create/verify the three Lantern Bay tip in-app purchases in App Store Connect (idempotent).

Approved by the user on 2026-11-30: three consumable tips, USD base prices 0.99 / 2.99 / 4.99,
display names and descriptions in the game's 10 languages. Themes and chapter packs are NOT created
(content not ready). Runs only on the build machine with the ASC key from secrets; logs no keys.
"""
import json
import sys
import urllib.parse
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from ios_testflight import api, all_pages, app_record  # noqa: E402

APP = Path(__file__).resolve().parents[1]
WORDS = json.loads((APP / 'data/strings.json').read_text(encoding='utf-8'))
TIPS = [  # (store product id, game key, USD price, reference name)
    ('com.laura.lanternbay.tip.small', 'tip_small', '0.99', 'Tip small - tea'),
    ('com.laura.lanternbay.tip.medium', 'tip_medium', '2.99', 'Tip medium - gull'),
    ('com.laura.lanternbay.tip.large', 'tip_large', '4.99', 'Tip large - sailboat'),
]
LOCALES = {'en': 'en-US', 'zh': 'zh-Hans', 'zh_TW': 'zh-Hant', 'ja': 'ja', 'ko': 'ko',
           'de': 'de-DE', 'fr': 'fr-FR', 'es': 'es-ES', 'it': 'it', 'pt_BR': 'pt-BR'}
# Store descriptions are capped at 45 characters; these replace game strings that are longer.
SHORT = {
    ('en', 'tip_small'): 'A little harbor lantern. Decoration only.',
    ('en', 'tip_medium'): 'A cheerful gull for your harbor. Decor only.',
    ('en', 'tip_large'): 'A colorful little sailboat. Decoration only.',
    ('de', 'tip_medium'): 'Eine fröhliche Möwe für den Hafen. Nur Deko.',
    ('fr', 'tip_small'): 'Une petite lanterne du port. Pure déco.',
    ('fr', 'tip_medium'): 'Une joyeuse mouette pour le port. Déco.',
    ('es', 'tip_medium'): 'Una alegre gaviota para tu puerto. Adorno.',
    ('it', 'tip_small'): 'Una lanterna del porto. Solo decorazione.',
    ('it', 'tip_medium'): 'Un gabbiano allegro per il porto. Decoro.',
    ('it', 'tip_large'): 'Una barca a vela colorata. Solo decoro.',
    ('pt_BR', 'tip_small'): 'Uma lanterninha do porto. Só decoração.',
    ('pt_BR', 'tip_medium'): 'Uma gaivota alegre para o porto. Enfeite.',
    ('pt_BR', 'tip_large'): 'Um veleiro colorido. Apenas decoração.',
}
REVIEW_NOTE = ('Optional tip. Tapping the price in Bay Shop (bottom tab "Shop") buys it. It gives a purely '
               'decorative harbor item and a thank-you message; it does not affect gameplay or progress.')


def localized(language, key):
    name = WORDS[language][key + '_title']
    description = SHORT.get((language, key), WORDS[language][key + '_desc'])
    assert len(name) <= 30 and len(description) <= 45, (language, key, len(name), len(description))
    return name, description


def find_iap(app_id, product_id):
    rows = all_pages(f'/v1/apps/{app_id}/inAppPurchasesV2?' + urllib.parse.urlencode(
        {'filter[productId]': product_id, 'limit': 200}))
    rows = [r for r in rows if r['attributes'].get('productId') == product_id]
    return rows[0] if rows else None


def ensure_iap(app_id, product_id, reference):
    found = find_iap(app_id, product_id)
    if found:
        return found['id'], 'existing'
    body = {'data': {'type': 'inAppPurchases',
                     'attributes': {'name': reference, 'productId': product_id,
                                    'inAppPurchaseType': 'CONSUMABLE', 'reviewNote': REVIEW_NOTE,
                                    'familySharable': False},
                     'relationships': {'app': {'data': {'type': 'apps', 'id': app_id}}}}}
    return api('/v2/inAppPurchases', body, 'POST')['data']['id'], 'created'


def ensure_localizations(iap_id, key):
    existing = {r['attributes']['locale']: r for r in all_pages(f'/v2/inAppPurchases/{iap_id}/inAppPurchaseLocalizations?limit=50')}
    done = []
    for language, locale in LOCALES.items():
        name, description = localized(language, key)
        if locale in existing:
            row = existing[locale]
            if row['attributes'].get('name') != name or row['attributes'].get('description') != description:
                api(f'/v1/inAppPurchaseLocalizations/{row["id"]}', {'data': {'type': 'inAppPurchaseLocalizations', 'id': row['id'],
                    'attributes': {'name': name, 'description': description}}}, 'PATCH')
                done.append(locale + ':updated')
            continue
        api('/v1/inAppPurchaseLocalizations', {'data': {'type': 'inAppPurchaseLocalizations',
            'attributes': {'name': name, 'locale': locale, 'description': description},
            'relationships': {'inAppPurchaseV2': {'data': {'type': 'inAppPurchases', 'id': iap_id}}}}}, 'POST')
        done.append(locale + ':created')
    return done


def ensure_price(iap_id, usd):
    try:
        schedule = api(f'/v2/inAppPurchases/{iap_id}/iapPriceSchedule')
        manual = api(f'/v1/inAppPurchasePriceSchedules/{schedule["data"]["id"]}/manualPrices?include=inAppPurchasePricePoint&limit=50')
        if manual.get('data'):
            prices = [p['attributes'].get('customerPrice') for p in manual.get('included', []) if p['type'] == 'inAppPurchasePricePoints']
            return 'existing ' + ','.join(str(p) for p in prices)
    except RuntimeError as error:
        if 'HTTP 404' not in str(error):
            raise
    points = all_pages(f'/v2/inAppPurchases/{iap_id}/pricePoints?filter[territory]=USA&limit=200')
    match = [p for p in points if p['attributes'].get('customerPrice') == usd]
    if len(match) != 1:
        raise RuntimeError(f'USD price point {usd} not found exactly once (found {len(match)})')
    body = {'data': {'type': 'inAppPurchasePriceSchedules', 'relationships': {
                'inAppPurchase': {'data': {'type': 'inAppPurchases', 'id': iap_id}},
                'baseTerritory': {'data': {'type': 'territories', 'id': 'USA'}},
                'manualPrices': {'data': [{'type': 'inAppPurchasePrices', 'id': '${price}'}]}}},
            'included': [{'type': 'inAppPurchasePrices', 'id': '${price}', 'attributes': {'startDate': None},
                          'relationships': {'inAppPurchasePricePoint': {'data': {'type': 'inAppPurchasePricePoints', 'id': match[0]['id']}}}}]}
    api('/v1/inAppPurchasePriceSchedules', body, 'POST')
    return 'created USD ' + usd


def ensure_availability(iap_id):
    try:
        current = api(f'/v2/inAppPurchases/{iap_id}/inAppPurchaseAvailability')
        if current.get('data'):
            return 'existing'
    except RuntimeError as error:
        if 'HTTP 404' not in str(error):
            raise
    territories = [{'type': 'territories', 'id': t['id']} for t in all_pages('/v1/territories?limit=200')]
    api('/v1/inAppPurchaseAvailabilities', {'data': {'type': 'inAppPurchaseAvailabilities',
        'attributes': {'availableInNewTerritories': True},
        'relationships': {'inAppPurchase': {'data': {'type': 'inAppPurchases', 'id': iap_id}},
                          'availableTerritories': {'data': territories}}}}, 'POST')
    return f'created {len(territories)} territories'


def main():
    for language in LOCALES:  # fail before touching Apple if any text is too long
        for _, key, _, _ in TIPS:
            localized(language, key)
    app_id = app_record()
    report = []
    for product_id, key, usd, reference in TIPS:
        iap_id, how = ensure_iap(app_id, product_id, reference)
        row = {'product_id': product_id, 'iap': how, 'localizations': ensure_localizations(iap_id, key),
               'price': ensure_price(iap_id, usd), 'availability': ensure_availability(iap_id)}
        state = api(f'/v2/inAppPurchases/{iap_id}')['data']['attributes']
        row.update({'state': state.get('state'), 'type': state.get('inAppPurchaseType')})
        report.append(row)
        print('IAP', json.dumps(row, ensure_ascii=False))
    print('IAP_SUMMARY', json.dumps([{'product_id': r['product_id'], 'state': r['state']} for r in report]))


if __name__ == '__main__':
    main()
