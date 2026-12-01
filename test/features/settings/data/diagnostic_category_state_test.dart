import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/features/settings/data/system_diagnostics_dto.dart';

void main() {
  const cases = <(String, List<DiagnosticItemStatus>, DiagnosticItemStatus)>[
    (
      '空列表 → notTested',
      <DiagnosticItemStatus>[],
      DiagnosticItemStatus.notTested,
    ),
    (
      '任一 unhealthy → unhealthy',
      <DiagnosticItemStatus>[
        DiagnosticItemStatus.healthy,
        DiagnosticItemStatus.unhealthy,
        DiagnosticItemStatus.warning,
      ],
      DiagnosticItemStatus.unhealthy,
    ),
    (
      '无 unhealthy 有 warning → warning',
      <DiagnosticItemStatus>[
        DiagnosticItemStatus.healthy,
        DiagnosticItemStatus.warning,
      ],
      DiagnosticItemStatus.warning,
    ),
    (
      '全 healthy → healthy',
      <DiagnosticItemStatus>[
        DiagnosticItemStatus.healthy,
        DiagnosticItemStatus.healthy,
      ],
      DiagnosticItemStatus.healthy,
    ),
    (
      '全 blocked → blocked',
      <DiagnosticItemStatus>[
        DiagnosticItemStatus.blocked,
        DiagnosticItemStatus.blocked,
      ],
      DiagnosticItemStatus.blocked,
    ),
    (
      'healthy + blocked 混合 → warning（半通半挡属于告警语义）',
      <DiagnosticItemStatus>[
        DiagnosticItemStatus.healthy,
        DiagnosticItemStatus.blocked,
      ],
      DiagnosticItemStatus.warning,
    ),
    (
      '有 probing 且无更强态 → probing',
      <DiagnosticItemStatus>[
        DiagnosticItemStatus.probing,
        DiagnosticItemStatus.notTested,
      ],
      DiagnosticItemStatus.probing,
    ),
    (
      '全 disabled → disabled',
      <DiagnosticItemStatus>[
        DiagnosticItemStatus.disabled,
        DiagnosticItemStatus.disabled,
      ],
      DiagnosticItemStatus.disabled,
    ),
    (
      'disabled 与 healthy 混合时不压低整体状态',
      <DiagnosticItemStatus>[
        DiagnosticItemStatus.disabled,
        DiagnosticItemStatus.healthy,
      ],
      DiagnosticItemStatus.healthy,
    ),
    (
      'disabled 与 unhealthy 混合仍为 unhealthy',
      <DiagnosticItemStatus>[
        DiagnosticItemStatus.disabled,
        DiagnosticItemStatus.unhealthy,
      ],
      DiagnosticItemStatus.unhealthy,
    ),
  ];

  group('mergeDiagnosticStatuses', () {
    for (final (name, statuses, expected) in cases) {
      test(name, () {
        expect(mergeDiagnosticStatuses(statuses), expected);
      });
    }
  });
}
