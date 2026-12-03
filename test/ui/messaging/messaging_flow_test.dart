import 'dart:convert';
import 'dart:io';

import 'package:balamandian/app.dart';
import 'package:balamandian/data/repositories/community_repository.dart';
import 'package:balamandian/data/repositories/messaging_repository.dart';
import 'package:balamandian/data/services/community_api_service.dart';
import 'package:balamandian/ui/messaging/widgets/chat_thread.dart';
import 'package:balamandian/ui/messaging/widgets/messaging_recipient.dart';
import 'package:balamandian/ui/messaging/widgets/study_room_editor.dart';
import 'package:balamandian/ui/core/ui/navigation/app_bottom_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:go_router/go_router.dart';

import '../../auth_test_support.dart';
import '../../marketplace_test_support.dart';
import '../../profile_test_support.dart';
import '../../refinement_capture.dart';
import '../home/home_shell_test.dart' show loadHomeFonts;
import '../startup_test_support.dart';

const threadId = 'b0000000-0000-4000-8000-000000000001';
const firstId = 'b0000000-0000-4000-8000-000000000002';
const studyId = 'b0000000-0000-4000-8000-000000000003';
const availableStudyId = 'b0000000-0000-4000-8000-000000000004';
const channelId = 'b0000000-0000-4000-8000-000000000005';
const photoId = 'b0000000-0000-4000-8000-000000000006';

class MessagingFixture {
  MessagingFixture({
    this.pending = false,
    this.official = false,
    this.hub = false,
    this.checkRequests = true,
  });
  bool pending;
  final bool official;
  final bool hub;
  final bool checkRequests;
  bool privateAccount = false;
  final creations = <(String, Map<String, Object?>)>[];
  bool failSend = true;
  bool unavailable = false;
  final sends = <String>[];
  String? lastMessage;
  final date = DateTime.now().toIso8601String();

  Map<String, Object?> get thread => {
    'id': threadId,
    'kind': official ? 'channel' : 'direct',
    'title': official ? 'Computer Science' : '',
    'description': '',
    'peer': official ? null : profileJson(id: otherId, own: false),
    if (official) 'departmentName': 'Faculty of Science',
    'activityAt': date,
    'state': 'active',
    'role': 'member',
    'requestState': pending ? 'pending' : 'accepted',
    'initiated': false,
    'unread': 1,
    'memberCount': 2,
    'lastSeq': lastMessage == null ? '1' : '2',
    'readSeq': '0',
    'peerDelivered': '0',
    'peerRead': '0',
    for (final key in ['sendPolicy', 'invitePolicy', 'editPolicy', 'pinPolicy'])
      key: 'members',
    'latest': {'text': lastMessage ?? 'Meet at the library after class.'},
  };

  Map<String, Object?> message(String id, String body, bool own) => {
    'id': id,
    'seq': own ? '2' : '1',
    'senderId': own ? ownId : otherId,
    'sender': profileJson(id: own ? ownId : otherId, own: own),
    'body': body,
    'createdAt': date,
    'images': [],
    'reactions': [],
  };

  http.Response ok(Object? data) => http.Response(
    jsonEncode({'data': data}),
    200,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );

  Future<http.Response> respond(http.Request request) async {
    final parts = request.url.pathSegments.skip(3).join('/');
    if (checkRequests) {
      expect(request.headers['authorization'], startsWith('Bearer '));
    }
    if (parts == 'sync') {
      return ok({
        'revision': unavailable ? 'unavailable' : 'revision',
        'version': 'revision',
        'visibility': '0',
        'threadVersion': '1',
        'unread': 1,
        'threadAvailable': !unavailable,
        'typing': [],
        'online': false,
      });
    }
    if (parts == 'conversations') {
      if (hub) {
        final q = request.url.queryParameters;
        final result = switch (q['mode']) {
          'requests' => [
            {
              ...thread,
              'id': firstId,
              'kind': 'group',
              'title': 'Private project invitation',
              'state': 'invited',
            },
          ],
          'archived' => [
            {
              ...thread,
              'id': channelId,
              'kind': 'group',
              'title': 'Archived project',
            },
          ],
          _ => [
            if (q['kind'] == null || q['kind'] == 'direct') thread,
            if (q['kind'] == null || q['kind'] == 'study')
              {
                ...thread,
                'id': studyId,
                'kind': 'study',
                'title': 'Biology review',
              },
            if (q['kind'] == null || q['kind'] == 'channel')
              {
                ...thread,
                'id': channelId,
                'kind': 'channel',
                'title': 'Library announcements',
              },
          ],
        };
        return ok({'items': result, 'next': null});
      }
      return ok({
        'items': [thread],
        'next': null,
      });
    }
    if (parts == 'academic/spaces') {
      if (hub) {
        final study = request.url.queryParameters['kind'] == 'study';
        return ok({
          'items': [
            {
              'id': study ? studyId : channelId,
              'kind': study ? 'study' : 'channel',
              'title': study ? 'Biology review' : 'Library announcements',
              'description': 'Campus academic community',
              'memberCount': 12,
              'joined': true,
              'canJoin': true,
            },
            {
              'id': availableStudyId,
              'kind': study ? 'study' : 'channel',
              'title': study ? 'Biology lab practice' : 'Library events',
              'description': 'Additional space',
              'memberCount': 5,
              'joined': false,
              'canJoin': true,
            },
          ],
          'next': null,
        });
      }
      return ok({
        'items': [
          if (request.url.queryParameters['kind'] == 'channel')
            {
              'id': threadId,
              'kind': 'channel',
              'title': 'Computer Science',
              'description': 'Official department news',
              'affiliation': 'Faculty of Science',
              'memberCount': 2,
              'joined': false,
              'canJoin': true,
            },
        ],
        'next': null,
      });
    }
    if (parts == 'academic/spaces/$threadId/join') return ok({'id': threadId});
    if (parts == 'academic/capabilities') return ok({'canCreateRoom': hub});
    if (hub && parts == 'academic/courses') {
      return ok({
        'items': [
          {
            'code': 'BIOL 101',
            'name': 'Introductory Biology',
            'department': 'Science',
          },
        ],
        'next': null,
      });
    }
    if (hub && parts == 'media' && request.method == 'POST') {
      expect(request.headers['content-type'], 'image/jpeg');
      expect(request.bodyBytes.isNotEmpty, isTrue);
      return ok({'id': photoId, 'width': 300, 'height': 200});
    }
    if (hub &&
        (parts.startsWith('academic/rooms/') || parts.startsWith('groups/')) &&
        request.method == 'PUT') {
      creations.add((
        request.url.pathSegments.last,
        (jsonDecode(utf8.decode(request.bodyBytes)) as Map)
            .cast<String, Object?>(),
      ));
      return ok({'id': creations.last.$1});
    }
    if (hub &&
        creations.isNotEmpty &&
        parts.startsWith('conversations/${creations.last.$1}')) {
      final saved = creations.last;
      return ok({
        'thread': {
          ...thread,
          'id': saved.$1,
          'kind': saved.$2.containsKey('course') ? 'study' : 'group',
          'title': saved.$2['title'],
          'lastSeq': '0',
          'latest': null,
        },
        'items': [],
        'next': null,
      });
    }
    if (parts == 'settings' && hub) {
      if (request.method == 'PATCH') {
        privateAccount =
            (jsonDecode(request.body) as Map)['privateAccount'] == true;
      }
      return ok({
        'privateAccount': privateAccount,
        'storyAudience': 'followers',
        'storyLikes': true,
        'postComments': true,
        'notifyInteractions': true,
        'notifyRelationships': true,
      });
    }
    if (parts == 'conversations/$threadId/messages') {
      final announcement =
          request.url.queryParameters['section'] == 'announcement';
      return ok({
        'thread': thread,
        'items': [
          if (lastMessage != null) message(sends.last, lastMessage!, true),
          if (official && announcement)
            {
              ...message(firstId, 'Department tutorial this Thursday.', false),
              'section': 'announcement',
            }
          else
            message(firstId, 'Meet at the library after class.', false),
        ],
        'next': null,
      });
    }
    if (parts == 'conversations/$threadId/request') {
      pending = false;
      return ok({'ok': true});
    }
    if (parts == 'conversations/$threadId/ack' ||
        parts == 'conversations/$threadId/typing') {
      return ok({'ok': true});
    }
    if (parts.startsWith('conversations/$threadId/messages/')) {
      sends.add(request.url.pathSegments.last);
      if (failSend) return http.Response('{}', 503);
      lastMessage =
          (jsonDecode(utf8.decode(request.bodyBytes)) as Map)['text'] as String;
      return ok({'id': sends.last, 'seq': '2'});
    }
    if (parts == 'notifications' || parts == 'notifications/sync') {
      return ok({
        'items': [],
        'unread': 0,
        'next': null,
        'revision': 'none',
        'visibility': '0',
      });
    }
    if (checkRequests) fail('Unexpected fixture request $parts');
    return http.Response('{}', 404);
  }
}

Future<void> messagingApp(
  WidgetTester tester,
  MessagingFixture fixture,
  String path, {
  GlobalKey? boundary,
  ThemeMode themeMode = ThemeMode.light,
}) async {
  mockNativeSplash(tester);
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(() {
    tester.view.reset();
    tester.platformDispatcher.clearAllTestValues();
  });
  final auth = AuthTestHarness((_) async => success(sessionData(), 200));
  addTearDown(auth.close);
  await auth.repository.login('FICTION001', 'fixture');
  final origin = Uri.parse('https://api.example.test');
  final media = CommunityRepository(
    CommunityApiService(MockClient(fixture.respond), origin),
    auth.repository,
  );
  final messaging = MessagingRepository(
    CommunityApiService(MockClient(fixture.respond), origin, area: 'messaging'),
    auth.repository,
    media,
  );
  addTearDown(media.dispose);
  addTearDown(messaging.dispose);
  await tester.pumpWidget(
    RepaintBoundary(
      key: boundary,
      child: MainApp(
        authRepository: auth.repository,
        profileRepository: FakeProfileRepository(),
        marketplaceRepository: FakeMarketplaceRepository(),
        communityRepository: media,
        messagingRepository: messaging,
        onboardingRepository: testOnboardingRepository(completed: true),
        initialLocation: path,
        themeMode: themeMode,
      ),
    ),
  );
  await prepareAppSplash(tester);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadHomeFonts);
  testWidgets(
    'study rooms and private groups preview a selected photo and submit it',
    (tester) async {
      final fixture = MessagingFixture(hub: true);
      final boundary = GlobalKey();
      final gallery =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      const picker = MethodChannel('plugins.flutter.io/image_picker');
      gallery.setMockMethodCallHandler(picker, (call) async {
        expect(call.method, 'pickImage');
        return File('assets/marketplace/images/coffee.jpg').absolute.path;
      });
      addTearDown(() => gallery.setMockMethodCallHandler(picker, null));
      await messagingApp(tester, fixture, '/messages', boundary: boundary);

      for (final study in [true, false]) {
        final type = study ? 'room' : 'group';
        await tester.tap(find.byTooltip('Create conversation'));
        await tester.pumpAndSettle();
        await tester.tap(
          find.text(study ? 'Create study room' : 'Create private group'),
        );
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await tester.tap(find.byTooltip('Add $type photo'));
          await Future<void>.delayed(const Duration(milliseconds: 100));
        });
        await tester.pumpAndSettle();
        expect(find.byTooltip('Change $type photo'), findsOneWidget);
        if (study) {
          await tester.tap(find.text('Select a university course'));
          await tester.pumpAndSettle();
          await tester.tap(find.textContaining('Introductory Biology'));
          await tester.pumpAndSettle();
        } else {
          await tester.scrollUntilVisible(
            find.text('Maya Haddad'),
            140,
            scrollable: find
                .descendant(
                  of: find.byType(MessagingRecipient),
                  matching: find.byType(Scrollable),
                )
                .first,
          );
          await tester.tap(find.text('Maya Haddad'));
          await tester.pumpAndSettle();
        }
        final title = 'Biology $type';
        await tester.enterText(find.byType(TextField).first, title);
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        final submit = find.text(study ? 'Create study room' : 'Create group');
        if (study) {
          await tester.scrollUntilVisible(
            submit,
            160,
            scrollable: find
                .descendant(
                  of: find.byType(StudyRoomEditor),
                  matching: find.byType(Scrollable),
                )
                .first,
          );
        }
        await tester.tap(submit);
        await tester.pumpAndSettle();
        expect(fixture.creations.last.$2['title'], title);
        expect(fixture.creations.last.$2['image'], photoId);
        if (study) {
          expect(fixture.creations.last.$2['course'], 'BIOL 101');
        } else {
          expect(fixture.creations.last.$2['members'], [otherId]);
        }
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
      }
      expect(fixture.creations, hasLength(2));
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets(
    'the hub scopes searches, keeps archives and opens all three create routes',
    (tester) async {
      final boundary = GlobalKey();
      await messagingApp(
        tester,
        MessagingFixture(hub: true),
        '/messages',
        boundary: boundary,
      );
      expect(find.text('Biology review'), findsNothing);
      await captureRefinement(tester, boundary, 'messages/inbox');

      await tester.tap(find.text('Study rooms'));
      await tester.pumpAndSettle();
      expect(find.text('Biology review'), findsOneWidget);
      expect(find.text('Biology lab practice'), findsNothing);
      await tester.enterText(find.byType(TextField), 'Biology');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(find.text('Open'), findsOneWidget);
      expect(find.text('Join'), findsOneWidget);
      await captureRefinement(tester, boundary, 'messages/study-search');

      await tester.tap(find.text('Official channels'));
      await tester.pumpAndSettle();
      expect(find.text('Biology lab practice'), findsNothing);
      expect(find.text('Library announcements'), findsOneWidget);
      expect(find.text('Library events'), findsNothing);
      await tester.enterText(find.byType(TextField), 'Library');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(find.text('Library events'), findsOneWidget);
      await tester.tap(find.text('Requests'));
      await tester.pumpAndSettle();
      expect(find.text('Library events'), findsNothing);
      expect(find.text('Private project invitation'), findsOneWidget);
      await tester.tap(find.text('Inbox'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Archive'));
      await tester.pumpAndSettle();
      expect(find.text('Archived project'), findsOneWidget);
      expect(find.text('Search archived conversations'), findsOneWidget);

      for (final (action, title, photo) in [
        ('Create study room', 'New study room', 'Add room photo'),
        ('New message', 'New message', null),
        ('Create private group', 'New private group', 'Add group photo'),
      ]) {
        await tester.tap(find.byTooltip('Create conversation'));
        await tester.pumpAndSettle();
        await tester.tap(find.text(action));
        await tester.pumpAndSettle();
        expect(find.text(title), findsOneWidget);
        if (photo != null) expect(find.byTooltip(photo), findsOneWidget);
        await captureRefinement(
          tester,
          boundary,
          'messages/${action.replaceAll(' ', '-').toLowerCase()}',
        );
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Settings has focused navigation and still saves privacy preferences',
    (tester) async {
      final fixture = MessagingFixture(hub: true);
      final boundary = GlobalKey();
      await messagingApp(
        tester,
        fixture,
        '/settings',
        boundary: boundary,
        themeMode: ThemeMode.dark,
      );
      expect(find.text('Settings'), findsOneWidget);
      expect(find.byType(AppBottomBar), findsNothing);
      expect(find.byTooltip('Open quick actions'), findsNothing);
      await tester.tap(find.text('Private account'));
      await tester.pumpAndSettle();
      expect(fixture.privateAccount, isTrue);
      await captureRefinement(tester, boundary, 'settings/dark');
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(
        GoRouter.of(tester.element(find.byType(AppBottomBar))).canPop(),
        isFalse,
      );
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'inbox opens a chat and a failed send retries the same operation',
    (tester) async {
      final fixture = MessagingFixture();
      await messagingApp(tester, fixture, '/messages');
      expect(find.text('Messages'), findsOneWidget);
      await tester.tap(find.text('Meet at the library after class.'));
      await tester.pumpAndSettle();
      expect(find.byType(ChatThreadScreen), findsOneWidget);
      final composer = find.byType(TextField).last;
      await tester.enterText(composer, 'I’ll bring my camera.');
      final focus = tester.widget<TextField>(composer).focusNode!;
      await tester.pump();
      await tester.tap(find.byTooltip('Send message'));
      await tester.pumpAndSettle();
      expect(find.text('I’ll bring my camera.'), findsOneWidget);
      expect(fixture.sends, hasLength(1));
      expect(focus.hasFocus, isTrue);
      fixture.failSend = false;
      await tester.tap(find.byTooltip('Retry send'));
      await tester.pumpAndSettle();
      expect(fixture.sends, hasLength(2));
      expect(fixture.sends.first, fixture.sends.last);
      expect(find.text('I’ll bring my camera.'), findsOneWidget);
      expect(find.text('Meet at the library after class.'), findsOneWidget);
      expect(tester.widget<TextField>(composer).focusNode, same(focus));
      expect(focus.hasFocus, isTrue);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'accepting a request enables the composer and loss of access clears history',
    (tester) async {
      final fixture = MessagingFixture(pending: true);
      await messagingApp(tester, fixture, '/messages/$threadId');
      expect(find.byTooltip('Send message'), findsNothing);
      await tester.tap(find.text('Accept request'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Send message'), findsOneWidget);
      fixture.unavailable = true;
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.text('Conversation unavailable'), findsOneWidget);
      expect(find.text('Meet at the library after class.'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'discover and join an official department with separate sections',
    (tester) async {
      await messagingApp(
        tester,
        MessagingFixture(official: true),
        '/messages/discover',
      );
      expect(find.text('Official channels'), findsOneWidget);
      expect(find.text('Computer Science'), findsOneWidget);
      await tester.tap(find.text('Join'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Join').last);
      await tester.pumpAndSettle();
      expect(find.text('Department tutorial this Thursday.'), findsOneWidget);
      expect(find.byTooltip('Publish announcement'), findsNothing);
      await tester.tap(find.text('Discussion'));
      await tester.pumpAndSettle();
      expect(find.text('Meet at the library after class.'), findsOneWidget);
      expect(find.text('Department tutorial this Thursday.'), findsNothing);
      expect(find.byTooltip('Send message'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
