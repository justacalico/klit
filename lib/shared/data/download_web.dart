// SPDX-License-Identifier: AGPL-3.0

import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart';

abstract final class FileDownloader {
  static Future<String?> pickDirectory({String? initial}) async => null;

  static Future<void> forgetDirectory(String? directory) async {}

  static Future<void> downloadFile({
    required File file,
    required String? directory,
    String? folderName,
    String? fileName,
    void Function(String dir)? onDirectoryChanged,
  }) async {
    try {
      await FilePicker.saveFile(
        fileName: fileName ?? basename(file.path),
        bytes: await file.readAsBytes(),
      );
    } on Exception catch (e) {
      throw FileDownloadException.from(e);
    }
  }

  static Future<void> downloadImage({
    required File file,
    required String? directory,
    String? folderName,
    String? fileName,
    void Function(String dir)? onDirectoryChanged,
  }) => downloadFile(
    file: file,
    directory: directory,
    folderName: folderName,
    fileName: fileName,
    onDirectoryChanged: onDirectoryChanged,
  );
}

class FileDownloadException implements Exception {
  FileDownloadException(this.message) : inner = null;

  FileDownloadException.from(Object this.inner) : message = null;

  final String? message;
  final Object? inner;

  @override
  String toString() {
    if (message != null) {
      return 'FileDownloadException: $message';
    }
    if (inner != null) {
      if (inner is FileDownloadException) {
        return inner.toString();
      }
      return 'FileDownloadException: $inner';
    }
    return 'FileDownloadException: unknown cause!';
  }
}
