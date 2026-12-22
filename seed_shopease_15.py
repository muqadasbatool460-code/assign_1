#!/usr/bin/env python3
"""Populate 15 valid demo products in your ShopEase Firestore catalogue.

Run from the directory containing pubspec.yaml. With no --apply, this is a
local dry run. Apply requires a matching project ID and a service-account
file kept OUTSIDE the project, or preconfigured Application Default Credentials.
Existing documents are never overwritten or deleted.
"""
from __future__ import annotations

import argparse
import json
import math
import os
import re
import sys
from pathlib import Path

PROJECT = "shopease-20cd4"

# Distinct generated fictional studio photographs, bundled with the app.
# Prices and descriptions are fictional classroom catalogue data in PKR.
CATALOGUE = (
    ("wireless-headphones", "Wireless Headphones", 3499, "Over-ear wireless headphones with padded ear cups and an adjustable headband.", "headphones"),
    ("smart-watch", "Smart Watch", 5999, "A lightweight smartwatch with a clear display and adjustable strap.", "smart-watch"),
    ("everyday-backpack", "Everyday Backpack", 2499, "A versatile backpack with a main compartment, front pocket and padded straps.", "backpack"),
    ("casual-sneakers", "Casual Sneakers", 4299, "Comfortable lace-up sneakers for everyday wear.", "sneakers"),
    ("portable-speaker", "Portable Speaker", 2899, "Compact wireless speaker for listening at home or on the go.", "speaker"),
    ("insulated-bottle", "Insulated Water Bottle", 1499, "Reusable insulated bottle with a secure screw-top lid.", "bottle"),
    ("wireless-mouse", "Wireless Mouse", 1799, "Ergonomic wireless mouse with a scroll wheel and compact receiver.", "mouse"),
    ("led-desk-lamp", "LED Desk Lamp", 3199, "Minimalist adjustable desk lamp for a study or work area.", "lamp"),
    ("studio-headphones", "Studio Wireless Headphones", 6499, "Over-ear headphone variant for everyday listening and study sessions.", "headphones"),
    ("fitness-watch", "Fitness Smart Watch", 7499, "Sports-style smartwatch variant with an adjustable wrist strap.", "smart-watch"),
    ("travel-backpack", "Travel Backpack", 3899, "Travel backpack variant for carrying daily essentials and accessories.", "backpack"),
    ("walking-sneakers", "Walking Sneakers", 4899, "Lightweight casual footwear variant intended for daily walks.", "sneakers"),
    ("mini-speaker", "Mini Bluetooth Speaker", 1999, "Small portable speaker variant suitable for a desk or travel.", "speaker"),
    ("travel-bottle", "Travel Insulated Bottle", 1899, "Reusable insulated bottle variant for carrying drinks while traveling.", "bottle"),
    ("compact-mouse", "Compact Wireless Mouse", 1299, "Compact mouse variant designed for a laptop bag or smaller desk.", "mouse"),
)


def project_root() -> Path:
    for root in (Path.cwd(), Path(__file__).resolve().parent, Path(__file__).resolve().parent.parent):
        if (root / "pubspec.yaml").is_file() and (root / "assets/products").is_dir():
            return root.resolve()
    raise ValueError("Open the ShopEase project root (the folder containing pubspec.yaml) first.")


def valid_payload(payload: dict) -> bool:
    # Match the current Flutter Product.fromMap requirements.
    name, price = payload.get("name"), payload.get("price")
    return (
        isinstance(name, str) and bool(name.strip())
        and type(price) in (int, float)
        and math.isfinite(price) and 0 <= price <= 1_000_000_000
        and abs(price * 100 - round(price * 100)) <= 0.0001
    )


def products(root: Path) -> list[tuple[str, dict]]:
    entries = []
    for slug, name, price, description, _art in CATALOGUE:
        doc_id = f"shopease-demo-{slug}"
        image = f"assets/products/photo-{slug}.jpg"
        payload = {"name": name, "price": price, "description": description, "imageUrl": image}
        if not re.fullmatch(r"[a-z0-9-]+", doc_id) or not valid_payload(payload):
            raise ValueError("Invalid generated product record.")
        if not (root / image).is_file():
            raise ValueError(f"Product illustration missing: {image}")
        entries.append((doc_id, payload))
    if len(entries) != 15 or len({doc_id for doc_id, _ in entries}) != 15:
        raise ValueError("Expected exactly 15 unique product IDs.")
    return entries


def seed(db, entries, already_exists):
    """Atomic create per ID. A rerun safely resumes a partial import."""
    collection = db.collection("products")
    created = skipped = changed = invalid = 0
    for doc_id, payload in entries:
        document = collection.document(doc_id)
        try:
            document.create(payload)
            created += 1
            print(f"CREATED  {doc_id}")
        except already_exists:
            existing = document.get().to_dict() or {}
            skipped += 1
            if not valid_payload(existing):
                invalid += 1
                print(f"SKIPPED  {doc_id} (existing record has invalid name/price)")
            elif existing != payload:
                changed += 1
                print(f"SKIPPED  {doc_id} (existing record preserved; differs from demo)")
            else:
                print(f"SKIPPED  {doc_id} (already present)")
    print(f"Created: {created}; existing preserved: {skipped}; differing valid: {changed}; invalid: {invalid}")
    print(f"Valid demo-ID records: {created + skipped - invalid}/15")
    return 2 if invalid else 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--apply", action="store_true", help="Create missing demo documents in Firestore.")
    parser.add_argument("--project", help=f"Required for writes; must be {PROJECT}.")
    parser.add_argument("--credentials", type=Path, help="Service-account JSON file outside the source tree. Omit for ADC.")
    args = parser.parse_args()
    if args.apply and args.project != PROJECT:
        parser.error(f"--apply requires --project {PROJECT}")
    if args.apply and os.environ.get("FIRESTORE_EMULATOR_HOST"):
        parser.error("FIRESTORE_EMULATOR_HOST is set. Unset it before importing to the intended live project.")
    try:
        root = project_root()
        entries = products(root)
    except ValueError as exc:
        parser.error(str(exc))

    if not args.apply:
        print(f"DRY RUN: {len(entries)} products for {PROJECT}/products. No remote access or writes.")
        for doc_id, payload in entries:
            print(f"{doc_id}: {payload['name']} - Rs {payload['price']:,}")
        print("To import, use --apply --project shopease-20cd4 and authorized credentials.")
        return 0

    try:
        # Import the admin package only when applying; dry-run needs no package.
        import firebase_admin
        from firebase_admin import credentials, firestore
        from google.api_core.exceptions import AlreadyExists
    except ImportError:
        print("Install the administrator SDK: py -m pip install firebase-admin", file=sys.stderr)
        return 1

    try:
        key_path = args.credentials
        if key_path is None and os.environ.get("GOOGLE_APPLICATION_CREDENTIALS"):
            key_path = Path(os.environ["GOOGLE_APPLICATION_CREDENTIALS"])
        if key_path is not None:
            key_path = key_path.expanduser().resolve()
            if key_path.is_relative_to(root):
                print("Keep the credential file outside the ShopEase project folder.", file=sys.stderr)
                return 1
            key_info = json.loads(key_path.read_text(encoding="utf-8-sig"))
            if key_info.get("type") != "service_account" or key_info.get("project_id") != PROJECT:
                print("The supplied service account does not belong to the intended Firebase project.", file=sys.stderr)
                return 1
            credential = credentials.Certificate(str(key_path))
        else:
            credential = credentials.ApplicationDefault()
        app = firebase_admin.initialize_app(credential, {"projectId": PROJECT})
        db = firestore.client(app)
        print(f"Importing to Firebase project: {PROJECT}, collection: products")
        return seed(db, entries, AlreadyExists)
    except Exception as exc:
        # Do not dump credential contents or raw exception details.
        print(f"Import stopped: {type(exc).__name__}. Check credentials, network and project access.", file=sys.stderr)
        print("Any successful earlier creates are preserved. Re-run after correcting the problem.", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
