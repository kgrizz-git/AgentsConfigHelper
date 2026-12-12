import 'package:agents_config_helper/theme/app_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('both themes keep the legacy dialog barrier', () {
    expect(AppTheme.darkTheme.dialogTheme.barrierColor, Colors.black54);
    expect(AppTheme.lightTheme.dialogTheme.barrierColor, Colors.black54);
  });
}
