import 'dart:io';

import 'package:csviewer/main.dart';
import 'package:csviewer/src/services/launch_files.dart';
import 'package:csviewer/src/services/window_menu_delegate.dart';
import 'package:csviewer/src/ui/home_page.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('os argumentos que não são opções são arquivos a abrir', () {
    expect(launchFiles(const []), isEmpty);
    expect(
      launchFiles(const [r'C:\dados\relatório 1.csv', '--verbose', '', 'b.csv']),
      [r'C:\dados\relatório 1.csv', 'b.csv'],
    );
  });

  testWidgets('o arquivo da linha de comando já abre com o app', (tester) async {
    final folder = Directory.systemTemp.createTempSync('csviewer');
    addTearDown(() => folder.deleteSync(recursive: true));
    final file = File('${folder.path}/dados.csv')..writeAsStringSync('nome,uf\nana,SP\n');

    await tester.runAsync(() async {
      await tester.pumpWidget(
        CsViewerApp(menus: WindowMenuDelegate(), initialFile: file.path),
      );
      final controller = tester.widget<HomePage>(find.byType(HomePage)).controller;
      for (var i = 0; i < 100 && !controller.hasDocument; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      expect(controller.filePath, file.path);
      expect(controller.totalRows, 1);
    });
    await tester.pumpWidget(const SizedBox());
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
}
