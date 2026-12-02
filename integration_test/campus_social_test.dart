import 'package:balamandian/app.dart';
import 'package:balamandian/data/repositories/campus_location_repository.dart';
import 'package:balamandian/data/repositories/campus_repository.dart';
import 'package:balamandian/data/repositories/community_repository.dart';
import 'package:balamandian/data/repositories/messaging_repository.dart';
import 'package:balamandian/data/services/community_api_service.dart';
import 'package:balamandian/domain/models/auth_session.dart';
import 'package:balamandian/domain/models/campus/navigation_fix.dart';
import 'package:balamandian/ui/map/mapbox/campus_map_configuration.dart';
import 'package:balamandian/ui/map/mapbox/campus_friend_markers.dart';
import 'package:balamandian/ui/map/view_models/campus_friends_view_model.dart';
import 'package:balamandian/ui/map/view_models/campus_map_view_model.dart';
import 'package:balamandian/ui/map/widgets/campus_map_screen.dart';
import 'package:balamandian/ui/map/widgets/campus_sharing_settings.dart';
import 'package:balamandian/ui/messaging/widgets/campus_message_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';

import '../test/auth_test_support.dart';
import '../test/campus_test_support.dart';
import '../test/profile_test_support.dart';

final _origin = Uri.parse('http://10.0.2.2:3114');
const _thread = String.fromEnvironment('CAMPUS_THREAD');
const _library = 'Issam Fares Library Learning Center';
const _libraryId = 'uob-survey-b09-place';

class _FixtureProfiles extends FakeProfileRepository {
  _FixtureProfiles(String id, String name, this.token) {
    ownData = {...profileJson(id: id), 'displayName': name};
  }
  final String token;
  int avatarLoads = 0;
  @override
  Future<Uint8List> avatar(String path) async {
    final response = await http.get(
      _origin.resolve(path),
      headers: {'Authorization': 'Bearer $token'},
    );
    if (response.statusCode != 200) {
      throw StateError('Fixture avatar unavailable');
    }
    avatarLoads++;
    return response.bodyBytes;
  }
}

class _Account {
  _Account(this.id, this.token, this.name) {
    profiles = _FixtureProfiles(id, name, token);
    auth = AuthTestHarness(
      (_) async => success({
        ...sessionData(),
        'user': {...(sessionData()['user'] as Map<String, Object>), 'id': id},
      }, 200),
    );
    auth.store.session = IssuedSession(
      token: token,
      expiresAt: DateTime.now().add(const Duration(hours: 1)),
    );
    media = CommunityRepository(
      CommunityApiService(http.Client(), _origin),
      auth.repository,
    );
    messaging = MessagingRepository(
      CommunityApiService(http.Client(), _origin, area: 'messaging'),
      auth.repository,
      media,
    );
    friends = CampusFriendsViewModel(messaging, loadAvatar: profiles.avatar);
    map = CampusMapViewModel(
      repository: AssetCampusRepository(read: rootBundle.loadString),
      location: CampusLocationRepository(gps),
      friends: friends,
    );
  }
  final String id, token, name;
  final gps = FakeCampusLocationService();
  late final _FixtureProfiles profiles;
  late final AuthTestHarness auth;
  late final CommunityRepository media;
  late final MessagingRepository messaging;
  late final CampusFriendsViewModel friends;
  late final CampusMapViewModel map;

  MainApp app({String location = '/map', bool dark = false}) => MainApp(
    key: ValueKey(id),
    authRepository: auth.repository,
    onboardingRepository: testOnboardingRepository(completed: true),
    profileRepository: profiles,
    messagingRepository: messaging,
    campusMap: map,
    initialLocation: location,
    themeMode: dark ? ThemeMode.dark : ThemeMode.light,
  );

  void dispose() {
    map.dispose();
    messaging.dispose();
    media.dispose();
    profiles.dispose();
    gps.dispose();
    auth.close();
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'Campus recents, friend privacy and campus chat cards on Android',
    (tester) async {
      const a = String.fromEnvironment('CAMPUS_A_ID');
      const b = String.fromEnvironment('CAMPUS_B_ID');
      expect(a, isNotEmpty, reason: 'Use the isolated campus fixture.');
      final aya = _Account(
        a,
        const String.fromEnvironment('CAMPUS_A_TOKEN'),
        'Aya Demo',
      );
      final rami = _Account(
        b,
        const String.fromEnvironment('CAMPUS_B_TOKEN'),
        'Rami Demo',
      );
      addTearDown(aya.dispose);
      addTearDown(rami.dispose);
      CampusMapConfiguration.initialize();
      await rami.auth.repository.restoreSession();
      await tester.runAsync(
        () => rami.messaging.object(
          'conversations/$_thread/messages/${CommunityRepository.newId()}',
          method: 'PUT',
          data: {'text': 'Where is the library?'},
        ),
      );
      await tester.pumpWidget(aya.app());
      await const MethodChannel('balamandian/splash')
          .invokeMethod<void>('reveal');

      Future<void> frames(int count) async {
        for (var i = 0; i < count; i++) {
          await tester.pump(const Duration(milliseconds: 100));
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 100)),
          );
        }
      }

      Future<void> until(bool Function() ready, String label) async {
        for (var i = 0; i < 170 && !ready(); i++) {
          await frames(1);
        }
        expect(ready(), isTrue, reason: label);
      }

      Future<void> tap(Finder finder) async {
        await until(() => finder.evaluate().isNotEmpty, finder.toString());
        await tester.ensureVisible(finder.first);
        final target = finder.first.hitTestable();
        await until(() => target.evaluate().isNotEmpty, 'reachable $finder');
        await tester.tap(target);
        await frames(5);
      }

      Future<void> capture(String name) async {
        await frames(8);
        expect(tester.takeException(), isNull);
        debugPrint('CAMPUS_SOCIAL_CAPTURE $name');
        await frames(10);
      }

      await until(
        () =>
            aya.map.mapAttached &&
            !aya.map.mapLoading &&
            aya.friends.initialized,
        'native campus ready',
      );
      await tap(find.byTooltip('Campus Friends'));
      await until(
        () => find.text('Rami Demo').evaluate().isNotEmpty,
        'authorized friend',
      );
      await capture('friends-list');
      await tap(find.text('Show friends on map'));
      await tap(find.text('Rami Demo'));
      await capture('friend-details');
      await tester.binding.handlePopRoute();
      await until(
        () => aya.profiles.avatarLoads > 0,
        'authenticated avatar bytes',
      );
      await until(
        () => find.byType(CampusFriendAvatarMarker).evaluate().isNotEmpty,
        'avatar projected over the campus map',
      );
      await capture('avatar-marker');

      await tap(find.byTooltip('Campus Friends'));
      await tap(find.text('Location sharing'));
      await capture('sharing-default');
      await tap(find.text('Selected friends'));
      await until(
        () => find.byType(CheckboxListTile).evaluate().isNotEmpty,
        'mutual follower picker',
      );
      await tap(find.byType(CheckboxListTile));
      await capture('sharing-audience');
      aya.gps.state = LocationAccess.denied;
      await tap(find.text('Start sharing'));
      final sharingRetry = find.descendant(
        of: find.byType(CampusSharingSettings),
        matching: find.text('Retry location'),
      );
      await until(
        () => sharingRetry.evaluate().isNotEmpty,
        'permission-denied feedback within sharing settings',
      );
      await capture('sharing-denied');
      aya.gps.state = LocationAccess.ready;
      await tap(sharingRetry);
      await until(() => aya.gps.tracking, 'location acquisition');
      aya.gps.controller.add(
        NavigationFix(
          point: aya.map.data!.nodes['walk-main-gate-court']!.point,
          accuracy: 4,
          time: DateTime.now(),
        ),
      );
      await capture('sharing-active');
      final receiving = await tester.runAsync(
        () => rami.messaging.object('campus'),
      );
      expect((receiving!['friends'] as List).single['member']['id'], a);
      await tap(find.text('Stop sharing'));
      final stopped = await tester.runAsync(
        () => rami.messaging.object('campus'),
      );
      expect(stopped!['friends'], isEmpty);
      await tester.binding.handlePopRoute();
      await frames(6);

      await aya.map.openPlace(_libraryId);
      await frames(10);
      await tap(find.byTooltip('Search campus'));
      await capture('recent-places');
      await tap(find.text(_library));
      await capture('destination-actions');
      await tap(find.text('Share'));
      await capture('share-recipient');
      await tap(find.text('Rami Demo'));
      await until(
        () => find.byType(CampusMapScreen).evaluate().isNotEmpty,
        'returned to map',
      );
      await tap(find.text('Meet up'));
      await tap(find.text('Rami Demo'));
      await capture('meetup-composer');
      await tap(find.text('Invite Rami Demo'));
      await until(
        () => find.byType(CampusMapScreen).evaluate().isNotEmpty,
        'invitation sent',
      );

      final mapContext = tester.element(find.byType(CampusMapScreen));
      GoRouter.of(mapContext).push('/messages/$_thread');
      await until(
        () => find.byType(CampusMessageCard).evaluate().length >= 2,
        'campus chat cards',
      );
      await capture('campus-chat');
      await tester.pumpWidget(
        rami.app(location: '/messages/$_thread', dark: true),
      );
      await tap(find.text('Accept'));
      await capture('accepted-meetup-dark');
      await tap(find.text('Open on map'));
      await until(
        () => rami.map.selected?.id == _libraryId,
        'message opens the campus destination',
      );
      await capture('shared-place-dark');
      GoRouter.of(tester.element(find.byType(CampusMapScreen)))
          .push('/messages/$_thread');
      await tap(find.text('Get directions'));
      await until(
        () => rami.gps.tracking,
        'shared destination requests current location',
      );
      rami.gps.controller.add(
        NavigationFix(
          point: rami.map.data!.nodes['walk-main-gate-court']!.point,
          accuracy: 4,
          time: DateTime.now(),
        ),
      );
      await until(
        () => rami.map.plannedRoute != null,
        'GPS start produces a route preview',
      );
      await capture('shared-directions-dark');
      await tester.pumpWidget(const SizedBox.shrink());
      await frames(3);
    },
    timeout: const Timeout(Duration(minutes: 6)),
  );
}
