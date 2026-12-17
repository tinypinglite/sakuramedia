import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/features/media/data/media_transfer_dto.dart';
import 'package:sakuramedia/l10n/app_localizations_en.dart';
import 'package:sakuramedia/l10n/app_localizations_zh.dart';

void main() {
  final zh = AppLocalizationsZh();
  final en = AppLocalizationsEn();

  test('describeMediaTransferReason maps missing hash and target miss codes', () {
    expect(
      describeMediaTransferReason('source_missing_sha1', zh),
      zh.mediaTransferReasonSourceMissingSha1,
    );
    expect(
      describeMediaTransferReason('source_missing_md5', zh),
      zh.mediaTransferReasonSourceMissingMd5,
    );
    expect(
      describeMediaTransferReason('target_not_available', zh),
      zh.mediaTransferReasonTargetNotAvailable,
    );
    expect(
      describeMediaTransferReason('source_missing_sha1', en),
      en.mediaTransferReasonSourceMissingSha1,
    );
    expect(
      describeMediaTransferReason('source_missing_md5', en),
      en.mediaTransferReasonSourceMissingMd5,
    );
    expect(describeMediaTransferReason('', zh), zh.mediaTransferReasonUnknown);
    expect(describeMediaTransferReason('custom_reason', zh), 'custom_reason');
  });
}
