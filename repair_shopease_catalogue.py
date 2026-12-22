#!/usr/bin/env python3
"""Audit ShopEase products and repair only unambiguous legacy field formats.

Default is a read-only audit. --apply updates only reviewed, deterministic
format repairs in the products collection; it never creates/deletes documents,
changes existing valid fields, guesses prices, or reads customer collections.
"""
from __future__ import annotations

import argparse
import json
import os
import re
import sys
from decimal import Decimal, InvalidOperation
from pathlib import Path
from seed_shopease_15 import PROJECT, project_root, valid_payload

NAME_FIELDS = ("title", "productName", "product_name")
PRICE_FIELDS = ("productPrice", "product_price", "unitPrice", "unit_price")
IMAGE_FIELDS = ("image", "image_url", "photoUrl")
# Unambiguous rupee price strings, optionally using correct comma grouping.
AMOUNT = re.compile(
    r"(?:(?:PKR|Rs\.?)\s*)?([0-9]+(?:\.[0-9]{1,2})?|[0-9]{1,3}(?:,[0-9]{3})+(?:\.[0-9]{1,2})?)(?:\s*PKR)?",
    re.IGNORECASE | re.ASCII,
)

def text_value(value):
    return value.strip() if isinstance(value, str) and value.strip() else None

def parse_price(value):
    if type(value) in (int, float):
        return value if valid_payload({"name": "probe", "price": value}) else None
    if not isinstance(value, str) or len(value) > 70:
        return None
    match = AMOUNT.fullmatch(value.strip())
    if not match:
        return None
    try:
        amount = Decimal(match.group(1).replace(",", ""))
        if not Decimal(0) <= amount <= Decimal(1_000_000_000):
            return None
        return int(amount) if amount == amount.to_integral_value() else float(amount)
    except (InvalidOperation, ValueError):
        return None

def consistent_alias(data, keys, parser):
    candidates = [parser(data[key]) for key in keys if data.get(key) is not None]
    if not candidates or any(candidate is None for candidate in candidates):
        return None
    return candidates[0] if all(value == candidates[0] for value in candidates) else None

def image_value(value):
    value = text_value(value)
    if value is None:
        return None
    if re.fullmatch(r"assets/products/[A-Za-z0-9._-]+\.(?:png|jpg|jpeg|webp)", value):
        return value
    # Only explicit HTTPS links. Never reinterpret arbitrary text as an image.
    if re.fullmatch(r"https://[^\s/]+/[^\s]+", value) and '@' not in value.split('/', 3)[2]:
        return value
    return None

def repair_plan(data):
    """Return (status, changes, reasons); unresolved documents are untouched."""
    if valid_payload(data):
        return "valid", {}, []
    changes, reasons = {}, []
    if text_value(data.get("name")) is None:
        name = consistent_alias(data, NAME_FIELDS, text_value)
        if name is None:
            reasons.append("missing/ambiguous valid name or title")
        else:
            changes["name"] = name
    if not valid_payload({"name": "probe", "price": data.get("price")}):
        currency = data.get("currency")
        if currency is not None and (not isinstance(currency, str) or
                currency.strip().lower() not in ("pkr", "rs", "rs.")):
            reasons.append("currency is not confirmed as PKR")
        else:
            price = parse_price(data.get("price"))
            if price is None and data.get("price") in (None, ""):
                price = consistent_alias(data, PRICE_FIELDS, parse_price)
            if price is None:
                reasons.append("missing/ambiguous invalid price; owner must supply correct PKR amount")
            else:
                changes["price"] = price
    # Optional image alias is only ported when a required-field repair is already safe.
    # Never replace an existing nonempty imageUrl.
    if not text_value(data.get("imageUrl")):
        image = consistent_alias(data, IMAGE_FIELDS, image_value)
        if image is not None:
            changes["imageUrl"] = image
    if reasons or not changes or not valid_payload({**data, **changes}):
        return "manual", {}, reasons or ["requires owner review"]
    return "repair", changes, []

def audit(db, apply=False):
    counts = {"valid": 0, "repair": 0, "manual": 0, "updated": 0, "failed": 0}
    for snapshot in db.collection("products").stream():
        data = snapshot.to_dict() or {}
        status, changes, reasons = repair_plan(data)
        counts[status] += 1
        if status == "valid":
            continue
        if status == "manual":
            print(f"REVIEW {snapshot.id}: {'; '.join(reasons)}; field names: {', '.join(sorted(data))}")
            continue
        print(f"REPAIR {snapshot.id}: {json.dumps(changes, ensure_ascii=True)}")
        if apply:
            try:
                # Fail on concurrent modifications after the snapshot was read.
                option = db.write_option(last_update_time=snapshot.update_time)
                snapshot.reference.update(changes, option=option)
                counts["updated"] += 1
            except Exception as error:
                counts["failed"] += 1
                print(f"NOT UPDATED {snapshot.id}: {type(error).__name__}")
    print("Summary:", json.dumps(counts))
    if not apply:
        print("Read-only audit; no writes. Review the proposed corrections before adding --apply.")
    return 2 if counts["manual"] or counts["failed"] else 0

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--project", required=True, choices=[PROJECT])
    parser.add_argument("--credentials", required=True, type=Path)
    parser.add_argument("--apply", action="store_true")
    args = parser.parse_args()
    try:
        if os.environ.get("FIRESTORE_EMULATOR_HOST"):
            raise ValueError("Unset FIRESTORE_EMULATOR_HOST for the live project.")
        root = project_root()
        path = args.credentials.expanduser().resolve()
        if path.is_relative_to(root):
            raise ValueError("Keep the service-account key outside the project.")
        key = json.loads(path.read_text(encoding="utf-8-sig"))
        if key.get("type") != "service_account" or key.get("project_id") != PROJECT:
            raise ValueError("Service-account project mismatch.")
        import firebase_admin
        from firebase_admin import credentials, firestore
        app = firebase_admin.initialize_app(credentials.Certificate(str(path)), {"projectId": PROJECT})
        print(f"{'APPLY' if args.apply else 'AUDIT'}: {PROJECT}/products")
        return audit(firestore.client(app), args.apply)
    except Exception as error:
        # No raw exception/key contents in terminal logs.
        print(f"Stopped: {type(error).__name__}. Check project, key path and permissions.", file=sys.stderr)
        return 1

if __name__ == "__main__":
    raise SystemExit(main())
