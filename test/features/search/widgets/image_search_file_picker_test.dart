import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/features/search/widgets/image_search_file_picker.dart';
import 'package:sakuramedia/l10n/app_localizations_zh.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _RecordingFilePicker recordingFilePicker;
  late FilePickerPlatform originalFilePicker;

  setUp(() {
    recordingFilePicker = _RecordingFilePicker();
    originalFilePicker = FilePickerPlatform.instance;
    FilePickerPlatform.instance = recordingFilePicker;
  });

  tearDown(() {
    FilePickerPlatform.instance = originalFilePicker;
    debugDefaultTargetPlatformOverride = null;
    debugImageSearchDownloadsDirectoryProvider = null;
    debugImageSearchDocumentsDirectoryProvider = null;
    debugImageSearchEnvironmentLookup = null;
    debugImageSearchDirectoryExists = null;
    debugMobileImageSearchFilePicker = null;
  });

  test('pickMobileImageSearchFile reads selected file bytes', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    recordingFilePicker.selectedFile = _SelectedFile(
      bytes: Uint8List.fromList([1, 2, 3]),
    );

    final result = await pickMobileImageSearchFile(l10n: AppLocalizationsZh());

    expect(result!.bytes, [1, 2, 3]);
    expect(result.fileName, 'photo.png');
    expect(result.mimeType, 'image/png');
  });

  test(
    'pickMobileImageSearchFile rejects empty and unreadable files',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      recordingFilePicker.selectedFile = _SelectedFile(bytes: Uint8List(0));
      await expectLater(
        pickMobileImageSearchFile(l10n: AppLocalizationsZh()),
        throwsA(isA<ImageSearchFilePickerException>()),
      );

      recordingFilePicker.selectedFile = _SelectedFile();
      await expectLater(
        pickMobileImageSearchFile(l10n: AppLocalizationsZh()),
        throwsA(
          isA<ImageSearchFilePickerException>().having(
            (error) => error.message,
            'message',
            AppLocalizationsZh().imageSearchPickUnreadable,
          ),
        ),
      );
    },
  );

  test(
    'pickImageSearchFile resolves initial directory across platforms',
    () async {
      const cases = <(TargetPlatform, String?, String?, String?, String)>[
        (
          TargetPlatform.macOS,
          '/Users/test/Downloads',
          null,
          null,
          '/Users/test/Downloads',
        ),
        (
          TargetPlatform.android,
          '/storage/emulated/0/Download',
          null,
          null,
          '/storage/emulated/0/Download',
        ),
        (
          TargetPlatform.iOS,
          null,
          '/var/mobile/Documents',
          null,
          '/var/mobile/Documents',
        ),
        (
          TargetPlatform.windows,
          null,
          null,
          r'C:\Users\tester',
          r'C:\Users\tester',
        ),
      ];

      debugImageSearchDirectoryExists = (_) => true;
      for (final (platform, downloads, documents, userProfile, expected)
          in cases) {
        debugDefaultTargetPlatformOverride = platform;
        debugImageSearchDownloadsDirectoryProvider = () async => downloads;
        debugImageSearchDocumentsDirectoryProvider = () async => documents;
        debugImageSearchEnvironmentLookup = (name) =>
            name == 'USERPROFILE' ? userProfile : null;

        await pickImageSearchFile(l10n: AppLocalizationsZh());
        expect(recordingFilePicker.pickFileInitialDirectory, expected);
      }
    },
  );

  test(
    'supports heic/heif extensions on desktop and guesses mime types',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      debugImageSearchDownloadsDirectoryProvider = () async => null;
      debugImageSearchEnvironmentLookup = (_) => null;

      await pickImageSearchFile(l10n: AppLocalizationsZh());

      expect(
        recordingFilePicker.pickFileAllowedExtensions,
        containsAll(<String>[
          'jpg',
          'jpeg',
          'png',
          'gif',
          'webp',
          'heic',
          'heif',
        ]),
      );
      expect(guessImageMimeType('IMG_0001.HEIC'), 'image/heic');
      expect(guessImageMimeType('photo.heif'), 'image/heif');
    },
  );

  test(
    'pickMobileImageSearchFile passes image type without compression on Android',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;

      await pickMobileImageSearchFile(l10n: AppLocalizationsZh());

      expect(recordingFilePicker.pickFileType, FileType.image);
      expect(recordingFilePicker.pickFileInitialDirectory, isNull);
      expect(recordingFilePicker.pickFileCompressionQuality, 0);
    },
  );
}

class _RecordingFilePicker extends FilePickerPlatform {
  String? pickFileInitialDirectory;
  FileType? pickFileType;
  int? pickFileCompressionQuality;
  List<String>? pickFileAllowedExtensions;
  PlatformFile? selectedFile;

  @override
  Future<PlatformFile?> pickFile({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    pickFileInitialDirectory = initialDirectory;
    pickFileType = type;
    pickFileCompressionQuality = compressionQuality;
    pickFileAllowedExtensions = allowedExtensions;
    return selectedFile;
  }
}

final class _SelectedFile extends PlatformFile {
  _SelectedFile({this.bytes});

  final Uint8List? bytes;

  @override
  String get name => 'photo.png';

  @override
  Future<Uint8List> readAsBytes() async {
    if (bytes == null) throw StateError('Cannot read selected file');
    return bytes!;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
