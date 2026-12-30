// SPDX-License-Identifier: AGPL-3.0

import 'dart:ffi';

String currentArchitecture() => switch (Abi.current()) {
  Abi.macosArm64 ||
  Abi.iosArm64 ||
  Abi.windowsArm64 ||
  Abi.linuxArm64 ||
  Abi.androidArm64 => 'arm64',
  _ => 'x86_64',
};
