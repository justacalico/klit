// SPDX-License-Identifier: AGPL-3.0

import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:file_picker/src/platform/file_picker_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kilt/shared/data/download_web.dart';

class FakeFilePickerPlatform extends FilePickerPlatform {
  String? fileName;
  Uint8List? bytes;
  Exception? error;

  @override
  Future<String?> saveFile({
    String? dialogTitle,
    String? fileName,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Uint8List? bytes,
    bool lockParentWindow = false,
  }) async {
    if (error case final error?) throw error;
    this.fileName = fileName;
    this.bytes = bytes;
    return null;
  }
}

void main() {
  late FilePickerPlatform originalPlatform;
  late FakeFilePickerPlatform picker;

  setUp(() {
    originalPlatform = FilePickerPlatform.instance;
    picker = FakeFilePickerPlatform();
    FilePickerPlatform.instance = picker;
  });

  tearDown(() => FilePickerPlatform.instance = originalPlatform);

  test('web downloads save bytes with the requested file name', () async {
    final file = File(
      '${Directory.systemTemp.path}/kilt_web_download_test.png',
    );
    file.writeAsBytesSync([1, 2, 3]);
    addTearDown(() async {
      if (file.existsSync()) file.deleteSync();
    });

    await FileDownloader.downloadImage(
      file: file,
      directory: null,
      fileName: 'artist - 1.png',
    );

    expect(picker.fileName, 'artist - 1.png');
    expect(picker.bytes, [1, 2, 3]);
  });

  test('web downloads use the source file name by default', () async {
    final file = File(
      '${Directory.systemTemp.path}/kilt_web_download_fallback.webp',
    );
    file.writeAsBytesSync([4, 5, 6]);
    addTearDown(() async {
      if (file.existsSync()) file.deleteSync();
    });

    await FileDownloader.downloadFile(file: file, directory: null);

    expect(picker.fileName, 'kilt_web_download_fallback.webp');
    expect(picker.bytes, [4, 5, 6]);
  });

  test('web download failures are wrapped', () async {
    picker.error = Exception('save failed');
    final file = File(
      '${Directory.systemTemp.path}/kilt_web_download_error.png',
    );
    file.writeAsBytesSync([1]);
    addTearDown(() async {
      if (file.existsSync()) file.deleteSync();
    });

    await expectLater(
      FileDownloader.downloadFile(file: file, directory: null),
      throwsA(isA<FileDownloadException>()),
    );
  });

  test('web directory selection is unavailable', () async {
    expect(await FileDownloader.pickDirectory(), isNull);
    await FileDownloader.forgetDirectory(null);
  });
}
