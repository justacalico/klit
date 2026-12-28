#!/usr/bin/env python3
import argparse
import hashlib
import json
import plistlib
import sys
import zipfile
from pathlib import Path

PROJECT_URL = 'https://gitlab.com/Openlyst/klit'
ICON_URL = f'{PROJECT_URL}/-/raw/main/assets/icon/app/icon.png'
TINT_COLOR = '#5A2590'


def fail(message):
    raise SystemExit(f'AltStore source validation failed: {message}')


def read_ipa(path):
    with zipfile.ZipFile(path) as archive:
        names = archive.namelist()
        info_names = [
            name
            for name in names
            if name.startswith('Payload/')
            and name.count('/') == 2
            and name.endswith('.app/Info.plist')
        ]
        if len(info_names) != 1:
            fail(f'expected one app Info.plist in {path}, found {len(info_names)}')
        info = plistlib.loads(archive.read(info_names[0]))

        entitlements = []
        provision_names = [
            name for name in names if name.endswith('embedded.mobileprovision')
        ]
        if provision_names:
            raw = archive.read(provision_names[0])
            start = raw.find(b'<?xml')
            end = raw.rfind(b'</plist>')
            if start != -1 and end != -1:
                provision = plistlib.loads(raw[start:end + len(b'</plist>')])
                ignored = {'application-identifier', 'com.apple.developer.team-identifier'}
                entitlements = sorted(
                    str(key)
                    for key in provision.get('Entitlements', {})
                    if str(key) not in ignored
                )

    return info, entitlements


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--ipa', required=True)
    parser.add_argument('--download-url', required=True)
    parser.add_argument('--output', required=True)
    parser.add_argument('--date', required=True)
    parser.add_argument('--version', required=True)
    parser.add_argument('--bundle-id', default='gitlab.openlyst.kilt')
    parser.add_argument('--description', default='')
    args = parser.parse_args()

    ipa = Path(args.ipa)
    if not ipa.is_file():
        fail(f'{ipa} does not exist')
    if ipa.suffix != '.ipa':
        fail(f'{ipa} is not an IPA')
    if not args.download_url.endswith('.ipa'):
        fail('downloadURL must point directly to an IPA')

    info, entitlements = read_ipa(ipa)
    bundle_id = info.get('CFBundleIdentifier')
    version = info.get('CFBundleShortVersionString')
    build_version = info.get('CFBundleVersion')
    min_os_version = info.get('MinimumOSVersion')

    if bundle_id != args.bundle_id:
        fail(f'IPA bundle identifier {bundle_id!r} does not match {args.bundle_id!r}')
    if not version or not isinstance(version, str):
        fail('IPA is missing CFBundleShortVersionString')
    if version != args.version:
        fail(f'IPA version {version!r} does not match release version {args.version!r}')
    if not build_version or not isinstance(build_version, str):
        fail('IPA is missing CFBundleVersion')

    privacy = {
        str(key): str(value)
        for key, value in sorted(info.items())
        if str(key).startswith('NS') and str(key).endswith('UsageDescription')
    }

    data = ipa.read_bytes()
    release = {
        'version': version,
        'buildVersion': build_version,
        'marketingVersion': f'{version} ({build_version})',
        'date': args.date,
        'downloadURL': args.download_url,
        'size': len(data),
        'sha256': hashlib.sha256(data).hexdigest(),
    }
    if args.description:
        release['localizedDescription'] = args.description
    if min_os_version:
        release['minOSVersion'] = str(min_os_version)

    source = {
        'name': 'Kilt',
        'identifier': 'com.gitlab.openlyst.kilt.source',
        'subtitle': 'Kilt releases',
        'description': 'Kilt is an E926 client for desktop and mobile.',
        'iconURL': ICON_URL,
        'website': PROJECT_URL,
        'tintColor': TINT_COLOR,
        'nsfw': False,
        'featuredApps': [bundle_id],
        'apps': [
            {
                'name': 'Kilt',
                'bundleIdentifier': bundle_id,
                'developerName': 'Openlyst',
                'subtitle': 'An E926 client',
                'localizedDescription': 'Kilt is an E926 client for desktop and mobile.',
                'iconURL': ICON_URL,
                'tintColor': TINT_COLOR,
                'category': 'entertainment',
                'versions': [release],
                'appPermissions': {
                    'entitlements': entitlements,
                    'privacy': privacy,
                },
            },
        ],
        'news': [],
    }

    output = Path(args.output)
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(json.dumps(source, indent=2) + '\n')


if __name__ == '__main__':
    try:
        main()
    except (KeyError, ValueError, plistlib.InvalidFileException, zipfile.BadZipFile) as error:
        print(f'AltStore source validation failed: {error}', file=sys.stderr)
        raise SystemExit(1)
