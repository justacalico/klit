#!/usr/bin/env python3
import argparse
import hashlib
import json
import plistlib
import posixpath
import struct
import sys
import zipfile
from pathlib import Path

PROJECT_URL = 'https://gitlab.com/Openlyst/klit'
ICON_URL = f'{PROJECT_URL}/-/raw/main/assets/icon/app/icon.png'
TINT_COLOR = '#5A2590'


def fail(message):
    raise SystemExit(f'AltStore source validation failed: {message}')


def macho_slices(data):
    if data[:4] not in (b'\xca\xfe\xba\xbe', b'\xca\xfe\xba\xbf'):
        return [(0, len(data))]

    count = struct.unpack_from('>I', data, 4)[0]
    is_64_bit = data[:4] == b'\xca\xfe\xba\xbf'
    entry_size = 32 if is_64_bit else 20
    slices = []
    for index in range(count):
        offset = 8 + index * entry_size
        cpu_type = struct.unpack_from('>I', data, offset)[0]
        if is_64_bit:
            slice_offset, size = struct.unpack_from('>QQ', data, offset + 8)
        else:
            slice_offset, size = struct.unpack_from('>II', data, offset + 8)
        slices.append((cpu_type, slice_offset, size))
    return [(offset, size) for _, offset, size in slices]


def slice_entitlements(data):
    if data[:4] == b'\xcf\xfa\xed\xfe':
        endian = '<'
        header_size = 32
    elif data[:4] == b'\xce\xfa\xed\xfe':
        endian = '<'
        header_size = 28
    elif data[:4] == b'\xfe\xed\xfa\xcf':
        endian = '>'
        header_size = 32
    elif data[:4] == b'\xfe\xed\xfa\xce':
        endian = '>'
        header_size = 28
    else:
        raise ValueError('not a Mach-O executable')

    command_count = struct.unpack_from(f'{endian}I', data, 16)[0]
    position = header_size
    signature = None
    for _ in range(command_count):
        if position + 8 > len(data):
            raise ValueError('truncated Mach-O load commands')
        command, size = struct.unpack_from(f'{endian}II', data, position)
        if size < 8 or position + size > len(data):
            raise ValueError('invalid Mach-O load command size')
        if command == 0x1D:
            signature = struct.unpack_from(f'{endian}II', data, position + 8)
        position += size

    if signature is None:
        return {}

    signature_offset, signature_size = signature
    if signature_offset + signature_size > len(data):
        raise ValueError('truncated code signature')
    magic, _, count = struct.unpack_from('>III', data, signature_offset)
    if magic != 0xFADE0CC0:
        return {}

    for index in range(count):
        slot, offset = struct.unpack_from('>II', data, signature_offset + 12 + index * 8)
        if slot != 5:
            continue
        blob_offset = signature_offset + offset
        blob_magic, blob_size = struct.unpack_from('>II', data, blob_offset)
        if blob_magic != 0xFADE7171:
            continue
        payload = data[blob_offset + 8:blob_offset + blob_size]
        entitlements = plistlib.loads(payload)
        if not isinstance(entitlements, dict):
            raise ValueError('entitlements plist is not a dictionary')
        return entitlements
    return {}


def executable_entitlements(data):
    for offset, size in macho_slices(data):
        entitlements = slice_entitlements(data[offset:offset + size])
        if entitlements:
            return entitlements
    return {}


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

        bundles = [(info_names[0], plistlib.loads(archive.read(info_names[0])))]
        plugins_path = f'{posixpath.dirname(info_names[0])}/PlugIns/'
        extension_names = []
        for name in names:
            if not name.startswith(plugins_path) or not name.endswith('.appex/Info.plist'):
                continue
            if name[len(plugins_path):].count('/') != 1:
                continue
            extension_info = plistlib.loads(archive.read(name))
            has_name = extension_info.get('CFBundleDisplayName') or extension_info.get('CFBundleName')
            if has_name and extension_info.get('CFBundleIdentifier'):
                extension_names.append((name, extension_info))
        bundles.extend(extension_names)

        entitlement_keys = set()
        privacy = {}
        for info_name, bundle_info in bundles:
            for key, value in bundle_info.items():
                key = str(key)
                if key.find('UsageDescription') > 0:
                    privacy.setdefault(key, str(value))

            executable = bundle_info.get('CFBundleExecutable')
            if not executable or not isinstance(executable, str):
                fail(f'{info_name} is missing CFBundleExecutable')
            executable_name = posixpath.join(posixpath.dirname(info_name), executable)
            if executable_name not in names:
                fail(f'{info_name} executable {executable!r} is missing')
            try:
                entitlements = executable_entitlements(archive.read(executable_name))
            except (ValueError, struct.error, plistlib.InvalidFileException) as error:
                fail(f'could not read entitlements for {executable_name}: {error}')
            entitlement_keys.update(
                str(key)
                for key, value in entitlements.items()
                if key != 'get-task-allow' or value is not False
            )

        ignored = {'application-identifier', 'com.apple.developer.team-identifier'}
        entitlements = sorted(key for key in entitlement_keys if key not in ignored)

    return bundles[0][1], entitlements, privacy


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

    info, entitlements, privacy = read_ipa(ipa)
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
