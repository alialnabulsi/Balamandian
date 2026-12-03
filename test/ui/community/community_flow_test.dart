import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:balamandian/app.dart';
import 'package:balamandian/data/repositories/community_repository.dart';
import 'package:balamandian/data/repositories/messaging_repository.dart';
import 'package:balamandian/data/services/community_api_service.dart';
import 'package:balamandian/data/services/own_story_view_store.dart';
import 'package:balamandian/ui/community/widgets/community_actions.dart';
import 'package:balamandian/ui/community/widgets/community_composer.dart';
import 'package:balamandian/ui/community/widgets/community_entry_screen.dart';
import 'package:balamandian/ui/community/widgets/community_post_card.dart';
import 'package:balamandian/ui/community/widgets/community_stories.dart';
import 'package:balamandian/ui/community/widgets/story_viewer_chrome.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../../auth_test_support.dart';
import '../../marketplace_test_support.dart';
import '../../profile_test_support.dart';
import '../home/home_shell_test.dart' show loadHomeFonts;
import '../startup_test_support.dart';

const _postId = '33333333-3333-4333-8333-333333333333';
const _storyId = '44444444-4444-4444-8444-444444444444';
const _secondStoryId = '47474747-4747-4747-8747-474747474747';
const _ownStoryId = '48484848-4848-4848-8848-484848484848';
const _newOwnStoryId = '49494949-4949-4949-8949-494949494949';
const _nextPostId = '46464646-4646-4646-8646-464646464646';
const _mediaId = '55555555-5555-4555-8555-555555555555';
const _secondMediaId = '66666666-6666-4666-8666-666666666666';

class _Fixture {
  _Fixture(this.photo);
  final Uint8List photo;
  bool liked = false, failLike = false, stories = true, multiplePhotos = false;
  bool offline = false, saved = false, paginate = false, ownStory = false;
  bool multipleStories = false, failComment = false, failStoryReply = false;
  bool newOwnStory = false;
  bool secondAuthor = false;
  Completer<void>? commentGate;
  int likeRequests = 0, saveRequests = 0, reportRequests = 0;
  final storyLikes = <String>{}, storyViews = <String>{};
  final posted = <Map<String, Object?>>[];
  final commentRequests = <String>[], storyReplyRequests = <String>[];
  final storyReplyBodies = <Map<String, dynamic>>[];
  final feedModes = <String>[];
  final collections = <String>[];
  Map<String, Object?> entry({bool story = false, String? id}) => {
    'id': id ?? (story ? _storyId : _postId),
    'kind': story ? 'story' : 'post',
    'caption': story
        ? switch (id) {
            _secondStoryId => 'The next campus story',
            _ownStoryId => 'My story from campus',
            _ => 'A quiet afternoon on campus',
          }
        : id == _nextPostId
        ? 'After class at the library.'
        : 'A small campus moment worth keeping.',
    'author': id == _ownStoryId || id == _newOwnStoryId
        ? profileJson()
        : secondAuthor && id == _secondStoryId
        ? {
            ...profileJson(
              id: '66666666-6666-4666-8666-666666666666',
              own: false,
            ),
            'displayName': 'Nour Salem',
            'username': 'nour.salem',
          }
        : profileJson(id: otherId, own: false),
    'createdAt': DateTime.now()
        .subtract(Duration(hours: id == _secondStoryId ? 0 : 1))
        .toIso8601String(),
    'expiresAt': story
        ? DateTime.now().add(const Duration(hours: 12)).toIso8601String()
        : null,
    'media': [
      {'id': _mediaId, 'width': 1200, 'height': 850},
      if (!story && multiplePhotos)
        {'id': _secondMediaId, 'width': 750, 'height': 1100},
    ],
    'isOwn': id == _ownStoryId || id == _newOwnStoryId,
    'liked': story ? storyLikes.contains(id ?? _storyId) : liked,
    'saved': !story && saved,
    'seen': story && storyViews.contains(id ?? _storyId),
    'likeCount': liked ? 5 : 4,
    'commentCount': 1 + posted.length,
    'canComment': true,
    'canLike': true,
  };
  http.Response json(Object data) =>
      http.Response(jsonEncode({'data': data}), 200);
  Future<http.Response> respond(http.Request request) async {
    final parts = request.url.pathSegments.skip(3).join('/');
    expect(request.headers['authorization'], startsWith('Bearer '));
    switch (parts) {
      case 'profiles/$ownId/posts' || 'saved' || 'archive':
        collections.add(parts);
        return json({
          'items': [entry()],
          'next': null,
        });
      case 'feed':
        if (offline) throw const SocketException('Fixture is offline');
        final mode = request.url.queryParameters['mode']!;
        feedModes.add(mode);
        final second = request.url.queryParameters['cursor'] != null;
        return json({
          'items': [entry(id: second ? _nextPostId : _postId)],
          'next': paginate && !second ? 'next-page' : null,
        });
      case 'stories':
        return json([
          if (newOwnStory) entry(story: true, id: _newOwnStoryId),
          if (ownStory) entry(story: true, id: _ownStoryId),
          if (stories && multipleStories)
            entry(story: true, id: _secondStoryId),
          if (stories) entry(story: true),
        ]);
      case 'entries/$_postId':
        return json(entry());
      case 'profiles/$otherId/stories':
        return json(stories ? [entry(story: true)] : []);
      case 'entries/$_storyId':
        return json(entry(story: true));
      case 'entries/$_secondStoryId':
        return json(entry(story: true, id: _secondStoryId));
      case 'entries/$_ownStoryId':
        if (request.method == 'DELETE') ownStory = false;
        return json(entry(story: true, id: _ownStoryId));
      case 'stories/$_ownStoryId/viewers':
        final later = request.url.queryParameters.containsKey('cursor');
        return json({
          'items': [
            {
              'id': otherId,
              'member': profileJson(id: otherId, own: false),
              'liked': true,
            },
            if (later)
              {
                'id': 'another-viewer',
                'member': {...profileJson(), 'displayName': 'Another member'},
                'liked': false,
              },
          ],
          'next': later ? null : otherId,
        });
      case 'media/$_mediaId' || 'media/$_secondMediaId':
        return http.Response.bytes(
          photo,
          200,
          headers: {'content-type': 'image/webp'},
        );
      case 'entries/$_postId/like':
        likeRequests++;
        if (failLike) {
          return http.Response('{"error":{"code":"MEDIA_UNAVAILABLE"}}', 503);
        }
        liked = request.method == 'PUT';
        return json({'ok': true});
      case 'entries/$_postId/save':
        saveRequests++;
        saved = request.method == 'PUT';
        return json({'ok': true});
      case 'entries/$_storyId/like':
        if (request.method == 'PUT') {
          storyLikes.add(_storyId);
        } else {
          storyLikes.remove(_storyId);
        }
        return json({'ok': true});
      case 'entries/$_postId/comments':
        final reply = request.url.queryParameters['parent'] == 'one';
        return json({
          'items': [
            ...posted.where((item) => (item['parentId'] == 'one') == reply),
            {
              'id': reply ? 'two' : 'one',
              'body': reply
                  ? 'We stopped to take photos too.'
                  : 'I love this corner of campus.',
              'author': profileJson(id: otherId, own: false),
              'isOwn': false,
              'liked': false,
              'likeCount': 0,
              'replyCount': reply ? 0 : 1,
              'createdAt': '2026-11-26T12:00:00Z',
            },
          ],
          'next': null,
        });
      case 'notifications' || 'notifications/sync':
        return json({
          'items': [],
          'next': null,
          'unread': 0,
          'revision': 'revision',
          'visibility': '0',
        });
      case 'settings':
        return json({
          'privateAccount': false,
          'storyAudience': 'followers',
          'storyLikes': true,
          'postComments': true,
          'notifyInteractions': true,
          'notifyRelationships': true,
        });
      case 'entries/$_storyId/seen' || 'entries/$_secondStoryId/seen':
        storyViews.add(request.url.pathSegments[4]);
        return json({'ok': true});
      case 'entries/$_postId/seen' || 'entries/$_nextPostId/seen':
        return json({'ok': true});
      case 'reports':
        reportRequests++;
        return json({'ok': true});
      case final path when path.startsWith('entries/$_postId/comments/'):
        final id = request.url.pathSegments.last;
        commentRequests.add(id);
        await commentGate?.future;
        if (failComment) {
          return http.Response('{"error":{"code":"TEMPORARY"}}', 503);
        }
        final input = jsonDecode(request.body) as Map<String, dynamic>;
        if (!posted.any((item) => item['id'] == id)) {
          posted.insert(0, {
            'id': id,
            'body': input['text'],
            'parentId': input['parentId'],
            'author': profileJson(),
            'isOwn': true,
            'likeCount': 0,
            'replyCount': 0,
            'createdAt': DateTime.now().toIso8601String(),
          });
        }
        return json({'id': id});
      default:
        fail('Unexpected community request $parts');
    }
  }

  Future<http.Response> messaging(http.Request request) async {
    final path = request.url.pathSegments.skip(3).join('/');
    if (path == 'sync') {
      return json({'revision': '0', 'version': '0', 'unread': 0, 'typing': []});
    }
    if (path == 'direct/$otherId') return json({'id': 'fixture-thread'});
    if (path.startsWith('conversations/fixture-thread/messages/')) {
      storyReplyRequests.add(path);
      storyReplyBodies.add(jsonDecode(request.body) as Map<String, dynamic>);
      if (failStoryReply) {
        return http.Response('{"error":{"code":"TEMPORARY"}}', 503);
      }
      return json({'ok': true});
    }
    if (path == 'presence') return json({'ok': true});
    fail('Unexpected messaging request $path');
  }
}

Future<_Fixture> _app(
  WidgetTester tester, {
  bool dark = false,
  Size size = const Size(390, 844),
  double scale = 1,
  bool stories = true,
  bool signedIn = true,
  bool multiplePhotos = false,
  bool paginate = false,
  bool ownStory = false,
  bool multipleStories = false,
  bool secondAuthor = false,
  bool motion = false,
  bool messaging = false,
  String location = '/',
}) async {
  mockNativeSplash(tester);
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      FakeAccessibilityFeatures(disableAnimations: !motion);
  final auth = AuthTestHarness((_) async => success(sessionData(), 200));
  addTearDown(auth.close);
  if (signedIn) await auth.repository.login('FICTION001', 'fictional');
  final photo = await rootBundle.load(
    'assets/onboarding/images/onboarding-main-campus.png',
  );
  final fixture = _Fixture(photo.buffer.asUint8List())
    ..stories = stories
    ..multiplePhotos = multiplePhotos
    ..paginate = paginate
    ..ownStory = ownStory
    ..multipleStories = multipleStories
    ..secondAuthor = secondAuthor;
  final repo = CommunityRepository(
    CommunityApiService(
      MockClient(fixture.respond),
      Uri.parse('https://api.example.test'),
    ),
    auth.repository,
  );
  final messages = messaging
      ? MessagingRepository(
          CommunityApiService(
            MockClient(fixture.messaging),
            Uri.parse('https://api.example.test'),
            area: 'messaging',
          ),
          auth.repository,
          repo,
        )
      : null;
  addTearDown(repo.dispose);
  if (messages != null) addTearDown(messages.dispose);
  addTearDown(() {
    tester.view.reset();
    tester.platformDispatcher.clearAllTestValues();
  });
  await tester.pumpWidget(
    RepaintBoundary(
      key: const ValueKey('community-capture'),
      child: MainApp(
        authRepository: auth.repository,
        profileRepository: FakeProfileRepository(),
        marketplaceRepository: FakeMarketplaceRepository(),
        communityRepository: repo,
        messagingRepository: messages,
        onboardingRepository: testOnboardingRepository(completed: true),
        themeMode: dark ? ThemeMode.dark : ThemeMode.light,
        initialLocation: location,
      ),
    ),
  );
  await prepareAppSplash(tester);
  await tester.pumpAndSettle();
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 150)),
  );
  await tester.pumpAndSettle();
  return fixture;
}

const _refinementCaptures = 'build/story-assistant-create';

Future<void> _capture(
  WidgetTester tester,
  String name, {
  String directory = 'build/refinements-batch-3/after',
}) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const ValueKey('community-capture')),
  );
  if (const bool.fromEnvironment('CAPTURE_UI')) {
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1.5);
      final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!
          .buffer
          .asUint8List();
      final file = File('$directory/$name.png');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(bytes);
      image.dispose();
    });
  }
}

void main() {
  setUpAll(loadHomeFonts);
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  testWidgets(
    'owner content tabs share one row and load their existing endpoints',
    (tester) async {
      final fixture = await _app(tester, location: '/profile');
      await _capture(tester, 'profile-own');
      for (final (label, endpoint) in [
        ('Saved', 'saved'),
        ('Archive', 'archive'),
        ('Posts', 'profiles/$ownId/posts'),
      ]) {
        final tab = find.widgetWithText(Tab, label);
        await tester.ensureVisible(tab);
        await tester.tap(tab);
        await tester.pumpAndSettle();
        expect(fixture.collections.last, endpoint);
        await _capture(tester, 'profile-$label');
        expect(find.byType(Tab), findsNWidgets(3));
      }
      final router = GoRouter.of(tester.element(find.byType(Tab).first));
      router.push('/members/$otherId');
      await tester.pumpAndSettle();
      expect(find.widgetWithText(Tab, 'Saved'), findsNothing);
      expect(find.widgetWithText(Tab, 'Archive'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
  for (final dark in [false, true]) {
    testWidgets(
      'community feed, creation and comment surfaces in ${dark ? 'dark' : 'light'} theme',
      (tester) async {
        final fixture = await _app(tester, dark: dark);
        final theme = dark ? 'dark' : 'light';
        expect(find.text('Campus moments'), findsNothing);
        expect(find.text('Maya Haddad'), findsWidgets);
        expect(find.text('For you'), findsNothing);
        expect(find.text('Following'), findsNothing);
        expect(fixture.feedModes, everyElement('for-you'));
        final semantics = tester.ensureSemantics();
        try {
          expect(find.bySemanticsLabel('Like post, 4'), findsOneWidget);
          expect(find.bySemanticsLabel('Comments, 1'), findsOneWidget);
        } finally {
          semantics.dispose();
        }
        await _capture(tester, 'feed-$theme');
        final like = find.byTooltip('Like post');
        await tester.ensureVisible(like);
        fixture.failLike = true;
        await tester.tap(like);
        await tester.pumpAndSettle();
        expect(find.byTooltip('Like post'), findsOneWidget);
        expect(fixture.likeRequests, 1);
        fixture.failLike = false;
        await tester.tap(like);
        await tester.pumpAndSettle();
        expect(find.byTooltip('Unlike post'), findsOneWidget);
        await tester.tap(find.byTooltip('Comments'));
        await tester.pumpAndSettle();
        expect(find.text('I love this corner of campus.'), findsOneWidget);
        await _capture(tester, 'comments-$theme');
        await tester.tap(find.byTooltip('Close comments'));
        await tester.pumpAndSettle();
        await tester.pump(const Duration(seconds: 5));
        tester
            .state<ScrollableState>(find.byType(Scrollable).first)
            .position
            .jumpTo(0);
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Create'));
        await tester.pumpAndSettle();
        final createMenu = find.byType(CommunityCreateMenu);
        final post = find.byTooltip('Create post');
        final story = find.byTooltip('Create story');
        expect(
          find.descendant(of: createMenu, matching: find.byType(IconButton)),
          findsNWidgets(2),
        );
        expect(find.text('Create post'), findsNothing);
        expect(find.text('Create story'), findsNothing);
        final postBounds = tester.getRect(post);
        final storyBounds = tester.getRect(story);
        expect(postBounds.size, const Size.square(56));
        expect(storyBounds.size, postBounds.size);
        expect(storyBounds.center.dy, postBounds.center.dy);
        expect(storyBounds.left, greaterThan(postBounds.right));
        final createSemantics = tester.ensureSemantics();
        await tester.pump();
        expect(tester.getSemantics(post).tooltip, 'Create post');
        expect(tester.getSemantics(story).tooltip, 'Create story');
        createSemantics.dispose();
        await _capture(tester, 'create-$theme', directory: _refinementCaptures);
        if (!dark) {
          await tester.tap(post);
          await tester.pumpAndSettle();
          expect(find.text('Add photos'), findsOneWidget);
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
          await tester.tap(find.byTooltip('Create'));
          await tester.pumpAndSettle();
        }
        await tester.tap(story);
        await tester.pumpAndSettle();
        expect(find.byType(CommunityComposer), findsOneWidget);
        expect(find.text('Choose a story photo'), findsOneWidget);
        await _capture(tester, 'composer-$theme');
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets('Create sheet slides in and out and dismisses without routing', (
    tester,
  ) async {
    await _app(tester, motion: true);
    final menu = find.byType(CommunityCreateMenu);
    await tester.tap(find.byTooltip('Create'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 90));
    final opening = tester.getTopLeft(menu).dy;
    await tester.pumpAndSettle();
    final expanded = tester.getTopLeft(menu).dy;
    expect(opening, greaterThan(expanded));
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 90));
    expect(tester.getTopLeft(menu).dy, greaterThan(expanded));
    await tester.pumpAndSettle();
    expect(menu, findsNothing);
    expect(find.byType(CommunityComposer), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('two-times text, unified pagination and own story creation', (
    tester,
  ) async {
    final fixture = await _app(
      tester,
      size: const Size(320, 720),
      scale: 2,
      stories: false,
      paginate: true,
    );
    expect(find.text('Your story'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('After class at the library.'),
      280,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(fixture.feedModes, ['for-you', 'for-you']);
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable).first);
    scroll.position.jumpTo(0);
    await tester.pumpAndSettle();
    await tester.tap(
      find
          .descendant(
            of: find.byType(StoryTile),
            matching: find.byType(InkWell),
          )
          .first,
    );
    await tester.pumpAndSettle();
    expect(find.byType(CommunityComposer), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('signed-in shared post link resolves through startup', (
    tester,
  ) async {
    await _app(tester, location: '/posts/$_postId');
    expect(find.text('A small campus moment worth keeping.'), findsOneWidget);
    expect(find.byTooltip('Close comments'), findsNothing);
    await tester.tap(find.byTooltip('Comments'));
    await tester.pumpAndSettle();
    expect(find.text('I love this corner of campus.'), findsOneWidget);
    await _capture(tester, 'post-detail-light');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('signed-out shared post link survives an interactive login', (
    tester,
  ) async {
    await _app(tester, location: '/posts/$_postId', signedIn: false);
    expect(find.text('Welcome back'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'FICTION001');
    await tester.enterText(find.byType(TextField).last, 'fictional');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.byType(CommunityEntryScreen), findsOneWidget);
    expect(find.text('A small campus moment worth keeping.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('opening a swiped carousel keeps the selected photo', (
    tester,
  ) async {
    await _app(tester, multiplePhotos: true);
    final gallery = find.byType(CommunityGallery);
    await tester.drag(gallery, const Offset(-330, 0));
    await tester.pumpAndSettle();
    expect(find.text('2/2'), findsOneWidget);
    await tester.tap(gallery);
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(find.byType(CommunityEntryScreen), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(CommunityEntryScreen),
        matching: find.text('2/2'),
      ),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('double taps set a like once and keep the carousel interactive', (
    tester,
  ) async {
    final fixture = await _app(tester, multiplePhotos: true);
    final gallery = find.byType(CommunityGallery);
    Future<void> likeMedia() async {
      await tester.tap(gallery);
      await tester.pump(const Duration(milliseconds: 70));
      await tester.tap(gallery);
      await tester.pumpAndSettle();
    }

    await likeMedia();
    expect(fixture.liked, isTrue);
    await likeMedia();
    expect(fixture.likeRequests, 1);
    expect(find.byTooltip('Unlike post'), findsOneWidget);
    await tester.drag(gallery, const Offset(-330, 0));
    await tester.pumpAndSettle();
    expect(find.text('2/2'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byTooltip('Save post').hitTestable(),
      140,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byTooltip('Save post'));
    await tester.pumpAndSettle();
    expect(fixture.saved, isTrue);
    await tester.tap(find.byTooltip('Remove from saved'));
    await tester.pumpAndSettle();
    expect(fixture.saved, isFalse);
    expect(fixture.saveRequests, 2);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('reply navigation preserves drafts and fits a narrow keyboard', (
    tester,
  ) async {
    await _app(
      tester,
      size: const Size(320, 720),
      scale: 1.5,
      location: '/posts/$_postId',
    );
    await tester.tap(find.byTooltip('Comments'));
    await tester.pumpAndSettle();
    expect(find.text('View reply'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Root draft');
    await tester.pumpAndSettle();
    await tester.tap(find.text('View reply'));
    await tester.pumpAndSettle();
    expect(find.text('We stopped to take photos too.'), findsOneWidget);
    expect(find.text('Root draft'), findsNothing);
    tester.view.viewInsets = const FakeViewPadding(bottom: 260);
    await tester.enterText(find.byType(TextField), 'Reply draft');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('Back to all comments'));
    await tester.pumpAndSettle();
    expect(find.text('Root draft'), findsOneWidget);
    expect(find.text('Reply draft'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  for (final sheet in [false, true]) {
    testWidgets(
      'failed and repeated comment sends keep focus in ${sheet ? 'the sheet' : 'post details'}',
      (tester) async {
        final fixture = await _app(
          tester,
          location: sheet ? '/' : '/posts/$_postId',
        );
        await tester.ensureVisible(find.byTooltip('Comments'));
        await tester.tap(find.byTooltip('Comments'));
        await tester.pumpAndSettle();
        final field = find.byType(TextField);
        await tester.enterText(field, 'A reply while the keyboard is open.');
        tester.view.viewInsets = const FakeViewPadding(bottom: 264);
        await tester.pumpAndSettle();
        final focus = tester.widget<TextField>(field).focusNode!;
        expect(focus.hasFocus, isTrue);
        expect(tester.testTextInput.isVisible, isTrue);
        fixture.failComment = true;
        await tester.tap(find.byTooltip('Send comment'));
        await tester.pumpAndSettle();
        expect(tester.widget<TextField>(field).controller!.text, isNotEmpty);
        expect(focus.hasFocus, isTrue);

        fixture.failComment = false;
        final gate = fixture.commentGate = Completer<void>();
        await tester.tap(find.byTooltip('Send comment'));
        await tester.pump();
        expect(tester.widget<TextField>(field).readOnly, isFalse);
        await tester.tap(find.byTooltip('Send comment'));
        expect(fixture.commentRequests, hasLength(2));
        expect(fixture.commentRequests.toSet(), hasLength(1));
        gate.complete();
        await tester.pumpAndSettle();
        expect(fixture.posted, hasLength(1));
        expect(
          find.text('A reply while the keyboard is open.'),
          findsOneWidget,
        );
        expect(tester.widget<TextField>(field).controller!.text, isEmpty);
        expect(focus.hasFocus, isTrue);
        expect(tester.testTextInput.isVisible, isTrue);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets(
    'Home shortcut opens and dismisses its panel and routes to every tool',
    (tester) async {
      await _app(tester, size: const Size(320, 720), scale: 1.5);
      final router = GoRouter.of(tester.element(find.byType(CommunityStories)));
      for (final (label, path) in [
        ('University Guide', '/guide'),
        ('AI Assistant', '/ai'),
        ('Academic tools', '/tools'),
      ]) {
        final shortcut = find.byTooltip('Open quick actions');
        await tester.tap(shortcut);
        await tester.pumpAndSettle();
        if (path == '/guide') {
          await _capture(tester, 'quick-actions-light');
          await tester.tap(find.byTooltip('Close quick actions').last);
          await tester.pumpAndSettle();
          expect(find.byTooltip(label), findsNothing);
          await tester.tap(shortcut);
          await tester.pumpAndSettle();
        }
        await tester.tap(find.byTooltip(label));
        await tester.pumpAndSettle();
        expect(router.routeInformationProvider.value.uri.path, path);
        router.go('/');
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'story seen status and likes persist, replies retry with the same identifier',
    (tester) async {
      final fixture = await _app(tester, dark: true, messaging: true);
      final semantics = tester.ensureSemantics();

      final unseen = find.bySemanticsLabel('Maya Haddad, unseen');
      await tester.tap(unseen);
      await tester.pumpAndSettle();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)),
      );
      await tester.pumpAndSettle();
      expect(fixture.storyViews, {_storyId});
      expect(find.byTooltip('Pause story'), findsNothing);
      expect(find.text('A quiet afternoon on campus'), findsOneWidget);
      await _capture(tester, 'story-viewer-dark');
      await tester.tap(find.byTooltip('Like story'));
      await tester.pumpAndSettle();
      expect(fixture.storyLikes, {_storyId});
      await tester.tap(find.byTooltip('Close story'));
      await tester.pumpAndSettle();
      final viewed = find.bySemanticsLabel('Maya Haddad, viewed');
      expect(viewed, findsOneWidget);
      await tester.tap(viewed);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Unlike story'));
      await tester.pumpAndSettle();
      expect(fixture.storyLikes, isEmpty);
      fixture.failStoryReply = true;
      await tester.enterText(
        find.byType(TextField),
        'Where on campus is this?',
      );
      await tester.pump();
      await tester.tap(find.byTooltip('Send story reply'));
      await tester.pumpAndSettle();
      expect(find.text('Where on campus is this?'), findsOneWidget);
      final replyFocus = tester
          .widget<TextField>(find.byType(TextField))
          .focusNode!;
      expect(replyFocus.hasFocus, isTrue);
      fixture.failStoryReply = false;
      await tester.tap(find.byTooltip('Send story reply'));
      await tester.pumpAndSettle();
      expect(fixture.storyReplyRequests, hasLength(2));
      expect(fixture.storyReplyRequests.toSet(), hasLength(1));
      expect(fixture.storyReplyBodies.last, {
        'text': 'Where on campus is this?',
        'referenceId': _storyId,
        'referenceKind': 'story',
      });
      expect(find.text('Reply sent'), findsOneWidget);
      expect(replyFocus.hasFocus, isFalse);
      await tester.tap(find.byTooltip('Story options'));
      await tester.pumpAndSettle();
      expect(find.text('Report story'), findsOneWidget);
      expect(find.text('Delete story'), findsNothing);
      await tester.tap(find.text('Report story'));
      await tester.pumpAndSettle();
      expect(find.text('Send report'), findsOneWidget);
      await tester.tap(find.text('Send report'));
      await tester.pumpAndSettle();
      expect(fixture.reportRequests, 1);
      semantics.dispose();
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Story borders follow persisted receipts for every active story',
    (tester) async {
      final fixture = await _app(tester, ownStory: true, multipleStories: true);
      final semantics = tester.ensureSemantics();
      final own = find.byType(StoryTile).first;
      final other = find.byType(StoryTile).last;
      final bounds = [tester.getRect(own), tester.getRect(other)];
      final colors = Theme.of(tester.element(own)).colorScheme;

      RoundedRectangleBorder outline(Finder tile) =>
          tester
                  .widget<Material>(
                    find
                        .descendant(of: tile, matching: find.byType(Material))
                        .first,
                  )
                  .shape!
              as RoundedRectangleBorder;

      void expectBorders(Color ownColor, Color otherColor) {
        expect(outline(own).side.color, ownColor);
        expect(outline(other).side.color, otherColor);
        expect(outline(own).borderRadius, outline(other).borderRadius);
        expect([tester.getRect(own), tester.getRect(other)], bounds);
      }

      Future<void> closeStory() async {
        await tester.tap(find.byTooltip('Close story'));
        await tester.pumpAndSettle();
      }

      Future<void> loadStory() async {
        await tester.pumpAndSettle();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 150)),
        );
        await tester.pumpAndSettle();
      }

      expectBorders(colors.tertiary, colors.tertiary);
      await _capture(
        tester,
        'stories-unviewed',
        directory: _refinementCaptures,
      );
      await tester.tap(find.bySemanticsLabel('Your story, unseen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('View story'));
      await loadStory();
      await closeStory();
      expectBorders(colors.outlineVariant, colors.tertiary);
      expect(find.bySemanticsLabel('Your story, viewed'), findsOneWidget);
      final receipts = OwnStoryViewStore();
      expect(await receipts.viewedIds(ownId), {_ownStoryId});
      expect(await receipts.viewedIds(otherId), isEmpty);
      expect(fixture.storyViews, isEmpty);

      await tester.tap(find.bySemanticsLabel('Maya Haddad, unseen'));
      await loadStory();
      await closeStory();
      expect(fixture.storyViews, {_storyId});
      expectBorders(colors.outlineVariant, colors.tertiary);
      await tester.tap(find.bySemanticsLabel('Maya Haddad, unseen'));
      await loadStory();
      await closeStory();
      expect(fixture.storyViews, {_storyId, _secondStoryId});
      expectBorders(colors.outlineVariant, colors.outlineVariant);
      await _capture(tester, 'stories-viewed', directory: _refinementCaptures);

      fixture.newOwnStory = true;
      await tester
          .widget<RefreshIndicator>(find.byType(RefreshIndicator).first)
          .onRefresh();
      await tester.pumpAndSettle();
      expectBorders(colors.tertiary, colors.outlineVariant);
      await _capture(
        tester,
        'stories-new-after-viewing',
        directory: _refinementCaptures,
      );
      await _capture(
        tester,
        'assistant-collapsed',
        directory: _refinementCaptures,
      );
      await tester.tap(find.byTooltip('Open quick actions'));
      await tester.pumpAndSettle();
      await _capture(
        tester,
        'assistant-expanded',
        directory: _refinementCaptures,
      );
      semantics.dispose();
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'holding a story pauses progress and edge taps work in both directions',
    (tester) async {
      final fixture = await _app(tester, multipleStories: true, motion: true);
      final semantics = tester.ensureSemantics();

      await tester.tap(find.bySemanticsLabel('Maya Haddad, unseen'));
      await tester.pump(const Duration(milliseconds: 360));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      final frame = find.byType(CommunityStoryFrame);
      final bounds = tester.getRect(frame);
      Offset point(double fraction) =>
          Offset(bounds.left + bounds.width * fraction, bounds.center.dy);
      final progress = find.byWidgetPredicate(
        (widget) =>
            widget is LinearProgressIndicator &&
            widget.semanticsLabel == 'Story 1 of 2',
      );
      for (
        var frame = 0;
        frame < 8 &&
            tester.widget<LinearProgressIndicator>(progress).value == 0;
        frame++
      ) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 60)),
        );
        await tester.pump(const Duration(milliseconds: 120));
      }
      expect(
        tester.widget<LinearProgressIndicator>(progress).value,
        greaterThan(0),
      );
      final gesture = await tester.startGesture(point(.5));
      await tester.pump(const Duration(milliseconds: 600));
      final held = tester.widget<LinearProgressIndicator>(progress).value;
      await tester.pump(const Duration(seconds: 2));
      expect(tester.widget<LinearProgressIndicator>(progress).value, held);
      await gesture.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      expect(
        tester.widget<LinearProgressIndicator>(progress).value,
        greaterThan(held!),
      );
      await tester.tapAt(point(.8));
      await tester.pump();
      await tester.pump();
      expect(find.text('The next campus story'), findsOneWidget);
      await tester.tapAt(point(.2));
      await tester.pump();
      await tester.pump();
      expect(find.text('A quiet afternoon on campus'), findsOneWidget);
      expect(fixture.storyViews, contains(_storyId));
      semantics.dispose();
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'the final story advances to another author and back returns to the first',
    (tester) async {
      await _app(tester, multipleStories: true, secondAuthor: true);
      final semantics = tester.ensureSemantics();
      await tester.tap(find.bySemanticsLabel('Maya Haddad, unseen'));
      await tester.pumpAndSettle();
      final frame = find.byType(CommunityStoryFrame);
      final bounds = tester.getRect(frame);
      await tester.tapAt(
        Offset(bounds.left + bounds.width * .85, bounds.center.dy),
      );
      await tester.pumpAndSettle();
      expect(find.text('The next campus story'), findsOneWidget);
      await tester.tapAt(
        Offset(bounds.left + bounds.width * .15, bounds.center.dy),
      );
      await tester.pumpAndSettle();
      expect(find.text('A quiet afternoon on campus'), findsOneWidget);
      semantics.dispose();
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'the problem report validates input and identifies demo submission',
    (tester) async {
      final fixture = await _app(tester, location: '/settings');
      final report = find.text('Report a Problem');
      await tester.scrollUntilVisible(report, 350);
      await tester.tap(report);
      await tester.pumpAndSettle();
      final submit = find.text('Submit demo report');
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(
        find.text('Describe the problem in at least 10 characters.'),
        findsOneWidget,
      );
      await tester.enterText(
        find.byType(TextFormField),
        'The page closes when I tap Save.',
      );
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(
        find.text('Demo form completed. No report was sent.'),
        findsOneWidget,
      );
      expect(fixture.reportRequests, 0);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('the member avatar opens its accessible story', (tester) async {
    await _app(tester);
    final home = tester.element(find.byType(CommunityPostCard).first);
    unawaited(GoRouter.of(home).push<void>('/members/$otherId'));
    await tester.pumpAndSettle();
    final semantics = tester.ensureSemantics();
    final picture = find.bySemanticsLabel('Maya Haddad profile picture');
    await tester.ensureVisible(picture);
    expect(find.text('View story'), findsNothing);
    await tester.tap(picture);
    await tester.pumpAndSettle();
    expect(find.text('A quiet afternoon on campus'), findsOneWidget);
    await tester.tap(find.byTooltip('Close story'));
    await tester.pumpAndSettle();
    expect(picture, findsOneWidget);
    semantics.dispose();
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'story owners see a deduplicated viewer count and can confirm deletion',
    (tester) async {
      final fixture = await _app(tester, ownStory: true);
      final semantics = tester.ensureSemantics();

      await tester.tap(find.bySemanticsLabel('Your story, unseen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('View story'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Like story'), findsNothing);
      await tester.tap(find.text('Viewers'));
      await tester.pumpAndSettle();
      expect(find.text('Story viewers (2)'), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Icon && widget.semanticLabel == 'Liked your story',
        ),
        findsOneWidget,
      );
      await _capture(tester, 'story-viewers-light');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Story options'));
      await tester.pumpAndSettle();
      expect(find.text('Report story'), findsNothing);
      await tester.tap(find.text('Delete story'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm'));
      await tester.pumpAndSettle();
      expect(fixture.ownStory, isFalse);
      expect(find.byType(CommunityStoryViewer), findsNothing);
      expect(find.bySemanticsLabel('Add your story'), findsOneWidget);
      semantics.dispose();
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('an offline feed refresh can recover through retry', (
    tester,
  ) async {
    final fixture = await _app(tester);
    fixture.offline = true;
    await tester
        .widget<RefreshIndicator>(find.byType(RefreshIndicator).first)
        .onRefresh();
    await tester.pumpAndSettle();
    expect(find.text('You’re offline'), findsOneWidget);
    fixture.offline = false;
    await tester.ensureVisible(find.text('Retry'));
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('A small campus moment worth keeping.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
