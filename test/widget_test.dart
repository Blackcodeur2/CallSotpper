import 'package:call_stoper/main.dart';
import 'package:call_stoper/models/shield_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('CallStoperApp renders dashboard with both modes', (tester) async {
    await tester.pumpWidget(const CallStoperApp());
    await tester.pumpAndSettle();

    expect(find.text('CallStoper'), findsOneWidget);
    expect(find.text('Tout bloquer'), findsOneWidget);
    expect(find.text('Liste noire'), findsOneWidget);
    expect(find.text('Appels classiques (GSM / 4G)'), findsOneWidget);
    expect(find.text('Appels WhatsApp & Business'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Renvoi opérateur en jeu (4G)'),
      250,
    );
    expect(find.text('Renvoi opérateur en jeu (4G)'), findsOneWidget);
    expect(find.text('Activer (**21*)'), findsOneWidget);
    expect(find.text('Couper (##21#)'), findsOneWidget);
  });

  test('ShieldState parses platform payload properly', () {
    final state = ShieldState.fromMap({
      'isActive': true,
      'mode': 'BLOCK_LIST',
      'blockClassicCalls': true,
      'blockWhatsappCalls': true,
      'blockAllNotifications': false,
      'enableDnd': true,
      'sessionBlockedCount': 3,
      'forwardTargetNumber': '950',
      'isCallForwardActive': true,
      'blacklist': [
        {'id': '1', 'name': 'Mon Ami', 'phone': '+225 07 12 34 56 78'},
      ],
      'whitelist': const [],
      'logs': [
        {
          'id': 'log1',
          'timestamp': 1700000000000,
          'callerName': 'Mon Ami',
          'callerNumber': '+2250712345678',
          'source': 'WHATSAPP',
          'action': 'DECLINED',
          'mode': 'BLOCK_LIST',
        },
      ],
      'permissions': {
        'callScreening': true,
        'notificationListener': true,
        'dndAccess': true,
        'batteryOptimization': false,
        'postNotifications': true,
        'callPhone': true,
      },
      'androidSdkInt': 31,
    });

    expect(state.isActive, isTrue);
    expect(state.mode, ShieldMode.blockList);
    expect(state.forwardTargetNumber, '950');
    expect(state.isCallForwardActive, isTrue);
    expect(state.permissions.callPhone, isTrue);
    expect(state.blacklist.length, 1);
    expect(state.blacklist.first.name, 'Mon Ami');
    expect(state.logs.first.source, 'WHATSAPP');
    expect(state.permissions.hasEssentialPermissions, isTrue);
  });
}
