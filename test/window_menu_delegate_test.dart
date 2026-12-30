import 'package:csviewer/src/services/window_menu_delegate.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('test/menu');

  test('só a janela ativa envia a barra de menus', () async {
    final sent = <String>[];
    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      final menus = (call.arguments as Map)['0'] as List;
      sent.add((menus.single as Map)['label'] as String);
      return null;
    });
    addTearDown(
      () => binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null),
    );

    final delegate = WindowMenuDelegate(channel: channel);
    delegate.setMenus(const [PlatformMenu(label: 'A', menus: [])]);
    await pumpEventQueue();
    expect(sent, isEmpty);

    delegate.active = true;
    await pumpEventQueue();
    expect(sent, ['A']);

    delegate.active = false;
    delegate.setMenus(const [PlatformMenu(label: 'B', menus: [])]);
    await pumpEventQueue();
    expect(sent, ['A']);

    // Ao voltar a ser a principal, reenvia o menu mais recente.
    delegate.active = true;
    await pumpEventQueue();
    expect(sent, ['A', 'B']);
  });
}
