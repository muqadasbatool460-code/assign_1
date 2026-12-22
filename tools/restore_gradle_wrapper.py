#!/usr/bin/env python3
"""Restore missing wrapper files from a trusted local Flutter SDK or generated app.
Never downloads code, replaces Gradle configuration, or overwrites wrapper files.
"""
import argparse
import shutil
import stat
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
FILES = ('gradlew', 'gradlew.bat', 'gradle/wrapper/gradle-wrapper.jar')


def restore(source, destination):
    source, destination = Path(source), Path(destination)
    missing = [name for name in FILES if not (destination / name).is_file()]
    if not missing:
        return []
    # Validate the complete source before copying anything.
    for name in FILES:
        if not (source / name).is_file():
            raise FileNotFoundError(f'Missing trusted wrapper file: {source / name}')
    with zipfile.ZipFile(source / FILES[-1]) as jar:
        if jar.testzip() is not None or 'org/gradle/wrapper/GradleWrapperMain.class' not in jar.namelist():
            raise ValueError('Source is not an intact Gradle wrapper JAR.')
    for name in missing:
        target = destination / name
        target.parent.mkdir(parents=True, exist_ok=True)
        # Exclusive creation protects an existing local wrapper.
        with (source / name).open('rb') as src, target.open('xb') as dst:
            shutil.copyfileobj(src, dst)
        if name == 'gradlew':
            target.chmod(target.stat().st_mode | stat.S_IXUSR)
    return missing


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source', type=Path, help='Trusted directory containing gradlew, gradlew.bat and gradle/wrapper/gradle-wrapper.jar')
    args = parser.parse_args()
    copied = restore(args.source, ROOT / 'android')
    print('Restored: ' + (', '.join(copied) if copied else 'nothing; wrapper already present'))
    print('Gradle wrapper properties and all app files were left unchanged.')


if __name__ == '__main__':
    main()
