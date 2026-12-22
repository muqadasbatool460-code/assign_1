"""Verify historical SHA-256 manifests through explicit phase-change chains."""
import hashlib
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def verify_preserved(test, manifest):
    changesets = [json.loads(path.read_text()) for path in
                  sorted((ROOT / 'docs').glob('phase*_intentional_changes.json'))]
    for name, expected in manifest.items():
        # A manifest can describe any earlier checkpoint, so skip changes
        # predating that checkpoint until its exact digest is encountered.
        for changes in changesets:
            if name in changes and expected == changes[name]['before']:
                expected = changes[name]['after']
        test.assertEqual(digest(ROOT / name), expected, name)
