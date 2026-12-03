import 'dart:io';

import 'package:balamandian/data/repositories/messaging_repository.dart';
import 'package:balamandian/data/repositories/profile_repository.dart';
import 'package:balamandian/domain/models/calling.dart';
import 'package:balamandian/domain/models/messaging.dart';
import 'package:balamandian/ui/core/themes/app_theme.dart';
import 'package:balamandian/ui/messaging/view_models/calling_session.dart';
import 'package:balamandian/ui/messaging/view_models/messaging_session.dart';
import 'package:balamandian/ui/messaging/widgets/messaging_scope.dart';
import 'package:balamandian/ui/messaging/widgets/voice_call.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'profile_test_support.dart';
import 'refinement_capture.dart';
import 'ui/home/home_shell_test.dart' show loadHomeFonts;

void main() {
  var arabicFontLoaded = false;
  setUpAll(() async {
    await loadHomeFonts();
    if (!Platform.isWindows) return;
    final font = File(
      '${Platform.environment['WINDIR'] ?? r'C:\Windows'}\\Fonts\\arial.ttf',
    );
    if (!await font.exists()) return;
    final bytes = await font.readAsBytes();
    await (FontLoader(
      'VoiceArabicTest',
    )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    arabicFontLoaded = true;
  });

  testWidgets('incoming calls render and minimize above the navigator', (
    tester,
  ) async {
    final messaging = _IdleMessaging();
    final calls = CallingSession(_UnusedMessagingRepository())
      ..call = VoiceCall({
        'id': 'call',
        'conversationId': 'conversation',
        'kind': 'direct',
        'title': '',
        'callerId': otherId,
        'caller': profileJson(id: otherId, own: false),
        'state': 'invited',
        'epoch': 'epoch',
      });
    addTearDown(calls.dispose);
    addTearDown(messaging.dispose);

    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MessagingScope(
          session: messaging,
          profiles: _UnusedProfileRepository(),
          child: CallingHost(calls: calls, child: child!),
        ),
        home: const Scaffold(body: Text('Inbox')),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.byTooltip('Accept'), findsOneWidget);
    expect(find.text('Incoming voice call'), findsOneWidget);

    await tester.tap(find.byTooltip('Minimize voice call'));
    await tester.pump();
    expect(find.byTooltip('Accept'), findsNothing);
    await tester.tap(find.text('Maya Haddad'));
    await tester.pump();
    expect(find.byTooltip('Accept'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'group sheets use existing routes and members without moving call controls',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final messaging = _IdleMessaging();
      final calls = _FixtureCallSession()
        ..user = ownId
        ..call = VoiceCall({
          'id': 'call',
          'conversationId': 'conversation',
          'kind': 'group',
          'title': 'جلسة دراسة المجموعة',
          'state': 'joined',
          'epoch': 'epoch',
        });
      addTearDown(calls.dispose);
      addTearDown(messaging.dispose);
      final boundary = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: appDarkTheme.copyWith(
              textTheme: appDarkTheme.textTheme.apply(
                fontFamilyFallback: arabicFontLoaded
                    ? const ['VoiceArabicTest']
                    : null,
              ),
            ),
            builder: (context, child) => MessagingScope(
              session: messaging,
              profiles: _UnusedProfileRepository(),
              child: CallingHost(calls: calls, child: child!),
            ),
            home: const Scaffold(body: Text('Inbox')),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final output = find.byTooltip('Audio devices');
      final control = tester.getCenter(output);
      expect(control.dy, greaterThan(450));
      await captureRefinement(tester, boundary, 'calls/group');
      await tester.tap(output);
      await tester.pumpAndSettle();
      expect(tester.getCenter(output), control);
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
      expect(find.text('Earpiece'), findsOneWidget);
      final speaker = find.widgetWithText(ListTile, 'Speaker');
      expect(speaker, findsOneWidget);
      expect(find.byIcon(Icons.bluetooth_audio_rounded), findsNothing);
      await captureRefinement(tester, boundary, 'calls/audio-output');
      await tester.tap(speaker);
      await tester.pumpAndSettle();
      expect(calls.selectedRoute, 'speaker');
      await tester.tap(output);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<ListTile>(find.widgetWithText(ListTile, 'Speaker'))
            .selected,
        isTrue,
      );
      Navigator.pop(tester.element(speaker));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Invite'));
      await tester.pumpAndSettle();
      expect(tester.getCenter(output), control);
      expect(find.text('Ali Al Nabulsi'), findsNothing);
      await tester.tap(find.text('Maya Haddad'));
      await tester.pumpAndSettle();
      await captureRefinement(tester, boundary, 'calls/invite');
      await tester.tap(find.text('Send invitations'));
      await tester.pumpAndSettle();
      expect(calls.invited, [otherId]);
      expect(find.text('Invitations sent'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}

class _IdleMessaging extends ChangeNotifier implements MessagingSession {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _UnusedMessagingRepository implements MessagingRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _UnusedProfileRepository implements ProfileRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FixtureCallingRepository extends _UnusedMessagingRepository {
  @override
  Future<List<ChatMember>> members(String id) async => [
    for (final (id, own) in [(ownId, true), (otherId, false)])
      ChatMember({
        'identity': profileJson(id: id, own: own),
        'role': 'member',
        'state': 'active',
      }),
  ];
}

class _FixtureCallSession extends CallingSession {
  _FixtureCallSession() : super(_FixtureCallingRepository());

  String selectedRoute = 'earpiece';
  List<String> invited = [];

  @override
  bool get prepared => true;

  @override
  bool get connected => true;

  @override
  Future<List<VoiceAudioRoute>> get audioOutputs async => const [
    (id: 'earpiece', label: 'Earpiece', kind: 'earpiece'),
    (id: 'speaker', label: 'Speaker', kind: 'speaker'),
  ];

  @override
  Future<String?> get selectedOutput async => selectedRoute;

  @override
  Future<void> output(String id) async => selectedRoute = id;

  @override
  Future<void> invite(List<String> ids) async => invited = ids;
}
