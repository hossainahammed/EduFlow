import 'package:flutter_test/flutter_test.dart';

import 'package:edu_flow/core/constants/app_constants.dart';

void main() {
  test('AppConstants exposes expected app name', () {
    expect(AppConstants.appName, 'EduFlow');
  });
}
