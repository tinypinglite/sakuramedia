import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

Future<String?> resolvePlatformDownloadsDirectoryPath() async {
  try {
    return (await getDownloadsDirectory())?.path;
  } on MissingPluginException {
    return null;
  } on PlatformException {
    return null;
  } on UnsupportedError {
    return null;
  }
}

Future<String?> resolvePlatformDocumentsDirectoryPath() async {
  try {
    return (await getApplicationDocumentsDirectory()).path;
  } on MissingPluginException {
    return null;
  } on PlatformException {
    return null;
  } on UnsupportedError {
    return null;
  }
}

bool platformDirectoryExists(String path) => Directory(path).existsSync();

String? lookupPlatformEnvironment(String key) => Platform.environment[key];
