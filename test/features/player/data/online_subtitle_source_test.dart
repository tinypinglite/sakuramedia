import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/features/player/data/online_subtitle_source.dart';

Map<String, dynamic> _item(String cid, String name, int durationMs) => {
  'cid': cid,
  'url': 'https://subtitle.example.com/$cid.srt',
  'ext': 'srt',
  'name': name,
  'duration': durationMs,
  'languages': ['简体'],
};

void main() {
  test('去重并过滤死链、串号、残片，按时长接近度排序', () {
    final subtitles = parseOnlineSubtitles(
      {
        'code': 0,
        'data': [
          _item('UNCUT', 'SSNI-888-uncut.srt', 9588870),
          _item('EXACT', 'SSNI-888.srt', 9485775),
          _item('EXACT', 'SSNI-888-dup.srt', 9485775),
          _item(
            '6903E0D2F8007F155317CE56DBD466AD0F9CAB49',
            '6903E0D2F8007F155317CE56DBD466AD0F9CAB49.srt',
            0,
          ),
          _item('SPAM', 'SSNI-999-promo.srt', 9485000),
          _item('SUBSTRING', 'SSNI-1888.srt', 9485000),
          _item('STUB', 'SSNI-888-trailer.srt', 15000),
        ],
      },
      movieNumber: 'SSNI-888',
      targetDurationSeconds: 9486,
    );

    expect(subtitles.map((s) => s.url), [
      'https://subtitle.example.com/EXACT.srt',
      'https://subtitle.example.com/UNCUT.srt',
    ]);
    expect(subtitles.first.label, '[简体·SRT·02:38:06] SSNI-888.srt');
  });
}
