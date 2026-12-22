#!/usr/bin/env python3
"""Opt-in catalogue setup. Default is dry run; no credentials needed for dry run.
Install firebase-admin only if applying. Use authorized Application Default Credentials.
Never put service-account credentials in this project.
"""
import argparse
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PROJECT = 'shopease-20cd4'


def load_products():
    data = json.loads((ROOT / 'data/products_seed.json').read_text())
    ids = set()
    for entry in data:
        slug = entry['id']
        if not slug or '/' in slug or slug in ids:
            raise ValueError(f'Invalid or duplicate product ID: {slug}')
        ids.add(slug)
        if not entry['name'].strip() or not isinstance(entry['price'], (int, float)) or entry['price'] < 0:
            raise ValueError(f'Invalid product: {slug}')
        if not (ROOT / entry['imageUrl']).is_file():
            raise ValueError(f'Missing product illustration: {slug}')
    return data


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--apply', action='store_true', help='Actually create missing product documents')
    parser.add_argument('--project', help=f'Required with --apply; must be {PROJECT}')
    args = parser.parse_args()
    products = load_products()
    if not args.apply:
        print(f'Dry run: {len(products)} products; no remote access or writes.')
        for p in products:
            print(f"products/{p['id']}: {p['name']} — Rs {p['price']}")
        return
    if args.project != PROJECT:
        parser.error(f'--apply requires --project {PROJECT}')
    import firebase_admin
    from firebase_admin import firestore
    from google.api_core.exceptions import AlreadyExists
    app = firebase_admin.initialize_app(options={'projectId': PROJECT})
    db = firestore.client(app)
    created = skipped = 0
    for entry in products:
        slug = entry['id']
        payload = {k: v for k, v in entry.items() if k != 'id'}
        try:
            # create() is atomic and cannot overwrite even if another writer races.
            db.collection('products').document(slug).create(payload)
            created += 1
            print(f'Created {slug}')
        except AlreadyExists:
            skipped += 1
            print(f'Skipped existing {slug}')
    print(f'Created: {created}; existing skipped: {skipped}')


if __name__ == '__main__':
    main()
