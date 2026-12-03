import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/activity/data/activity_dto.dart';
import 'package:sakuramedia/features/activity/widgets/activity_task_format.dart';
import 'package:sakuramedia/l10n/app_localizations_en.dart';
import 'package:sakuramedia/l10n/app_localizations_zh.dart';

void main() {
  final zh = AppLocalizationsZh();
  final en = AppLocalizationsEn();

  group('activityJobIcon', () {
    test('maps strm_export_sync to dedicated export icon', () {
      expect(activityJobIcon('strm_export_sync'), Icons.output_rounded);
      expect(
        activityJobIcon('strm_export_sync', isPlugin: true),
        Icons.extension_outlined,
      );
    });
  });

  group('activityHumanizeCron', () {
    test('formats common cron schedules in Chinese and English', () {
      expect(activityHumanizeCron('', zh), '手动任务');
      expect(activityHumanizeCron('   ', en), 'Manual job');
      expect(activityHumanizeCron('*/5 * * * *', zh), '每 5 分钟');
      expect(activityHumanizeCron('*/5 * * * *', en), 'Every 5 min');
      expect(activityHumanizeCron('0 */6 * * *', zh), '每 6 小时');
      expect(activityHumanizeCron('0 */6 * * *', en), 'Every 6 hr');
      expect(activityHumanizeCron('15 * * * *', zh), '每小时 :15');
      expect(activityHumanizeCron('5 * * * *', en), 'Hourly at :05');
      expect(activityHumanizeCron('0 4 * * *', zh), '每日 04:00');
      expect(activityHumanizeCron('30 18 * * *', en), 'Daily at 18:30');
      expect(activityHumanizeCron('0 3 * * 0', zh), '每周日 03:00');
      expect(activityHumanizeCron('0 3 * * 7', zh), '每周日 03:00');
      expect(activityHumanizeCron('30 6 * * 1', en), 'Weekly Mon 06:30');
    });

    test('preserves unsupported or non-standard expressions as-is', () {
      expect(activityHumanizeCron('0 2 1 * *', zh), '0 2 1 * *');
      expect(activityHumanizeCron('invalid', en), 'invalid');
    });
  });

  group('activityFormatDuration', () {
    test('formats seconds, minutes+seconds and hours+minutes', () {
      final start = DateTime(2026, 12, 3, 10, 0, 0);
      expect(
        activityFormatDuration(
          start,
          start.add(const Duration(seconds: 12)),
          zh,
        ),
        '12秒',
      );
      expect(
        activityFormatDuration(
          start,
          start.add(const Duration(minutes: 3, seconds: 5)),
          zh,
        ),
        '3分05秒',
      );
      expect(
        activityFormatDuration(
          start,
          start.add(const Duration(minutes: 3, seconds: 5)),
          en,
        ),
        '3m 05s',
      );
      expect(
        activityFormatDuration(
          start,
          start.add(const Duration(hours: 1, minutes: 24, seconds: 40)),
          zh,
        ),
        '1小时24分',
      );
      expect(
        activityFormatDuration(
          start,
          start.subtract(const Duration(seconds: 1)),
          zh,
        ),
        isNull,
      );
      expect(activityFormatDuration(null, start, zh), isNull);
    });
  });

  group('activityDateGroupLabel', () {
    test('labels today, yesterday and earlier dates', () {
      final now = DateTime(2026, 12, 3, 21, 0);
      expect(
        activityDateGroupLabel(DateTime(2026, 12, 3, 8, 30), zh, now: now),
        '今天 · 2026 年 12 月 3 日',
      );
      expect(
        activityDateGroupLabel(DateTime(2026, 12, 2, 23, 59), zh, now: now),
        '昨天 · 2026 年 12 月 2 日',
      );
      expect(
        activityDateGroupLabel(DateTime(2026, 11, 28, 12, 0), zh, now: now),
        '2026 年 11 月 28 日',
      );
      expect(
        activityDateGroupLabel(DateTime(2026, 12, 3, 8, 30), en, now: now),
        'Today · 2026/12/3',
      );
    });
  });

  group('activityCleanProgressText', () {
    test(
      'strips trailing redundant counter when determinate progress exists',
      () {
        final run = TaskRunDto(
          id: 1,
          taskKey: 'media_thumbnail_generation',
          taskName: '媒体缩略图生成',
          triggerType: 'scheduled',
          state: 'running',
          progressCurrent: 37,
          progressTotal: 52,
          progressText: '正在抽取 START-498 剧情关键帧 (37/52)',
          resultText: null,
          resultSummary: null,
          errorMessage: null,
          startedAt: null,
          finishedAt: null,
          createdAt: null,
          updatedAt: null,
        );
        expect(activityCleanProgressText(run), '正在抽取 START-498 剧情关键帧');
      },
    );

    test('keeps text untouched when progress is indeterminate', () {
      final run = TaskRunDto(
        id: 2,
        taskKey: 'image_search_index',
        taskName: '以图搜片向量索引',
        triggerType: 'manual',
        state: 'pending',
        progressCurrent: null,
        progressTotal: null,
        progressText: '等待队列释放 (1/2)',
        resultText: null,
        resultSummary: null,
        errorMessage: null,
        startedAt: null,
        finishedAt: null,
        createdAt: null,
        updatedAt: null,
      );
      expect(activityCleanProgressText(run), '等待队列释放 (1/2)');
    });
  });
}
