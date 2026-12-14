import 'package:material_ui/material_ui.dart';

bool get usesAppWindowsCaption => false;

class AppWindowsCaption extends StatelessWidget {
  const AppWindowsCaption({
    super.key,
    this.standalone = false,
    this.overlay = false,
  });

  final bool standalone;
  final bool overlay;

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
