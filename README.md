<div align="center">

<img src="icon.svg" width="120" alt="Kilt logo">

# Kilt

**A proper E926 client**

[![Flutter](https://img.shields.io/badge/Flutter-3.32.0+-02569B?style=flat-square&logo=flutter)](https://flutter.dev)
[![Version](https://img.shields.io/gitlab/v/release/Openlyst/klit?sort=semver&style=flat-square&label=version)](https://gitlab.com/Openlyst/klit/-/releases)
[![Dart](https://img.shields.io/badge/Dart-3.8.0+-0175C2?style=flat-square&logo=dart)](https://dart.dev)
[![License](https://img.shields.io/badge/License-AGPL--3.0-yellow?style=flat-square)](LICENSE)

</div>

Kilt is a client for E926. It works on desktop and mobile.

## Prerequisites

- [Flutter](https://flutter.dev/docs/get-started/install) SDK 3.32.0 or higher
- Dart SDK 3.8.0 or higher
- Access to [e926.net](https://e926.net)


## Getting Started

### Clone the repository

```bash
git clone https://gitlab.com/Openlyst/klit.git
cd klit
```

### Install dependencies

```bash
flutter pub get
```


## Building

### Desktop builds

```bash
flutter build linux
flutter build windows
flutter build macos
```

### Mobile builds

```bash
flutter build apk
flutter build ios
```

## AltStore

Add this source in AltStore to install and update the iOS build:

```text
https://gitlab.com/Openlyst/klit/-/releases/permalink/latest/downloads/altstore.json
```

The source is generated during each release from the built IPA. Its bundle identifier, version, build number, permissions, size, and checksum are read from the IPA instead of being copied by hand.

## Configuration

Kilt connects to E926 by default.

## License

This project is licensed under the AGPL-3.0 License - see the [LICENSE](LICENSE) file for details.
