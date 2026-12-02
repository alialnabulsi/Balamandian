import '../data/repositories/scheduler_repository.dart';
import '../ui/scheduler/widgets/scheduler_screen.dart';
import '../data/repositories/calendar_repository.dart';
import '../ui/tools/view_models/tool_session.dart';
import '../ui/calendar/view_models/calendar_reminder_coordinator.dart';
import '../ui/calendar/widgets/campus_calendar_screen.dart';
import '../data/repositories/lost_found_repository.dart';
import '../ui/lost_found/widgets/lost_found_screen.dart';

import 'package:go_router/go_router.dart';
import 'package:flutter/widgets.dart';

import '../data/repositories/auth_repository.dart';
import '../data/repositories/community_repository.dart';
import '../data/repositories/marketplace_repository.dart';
import '../data/services/external_url_service.dart';
import '../data/repositories/profile_repository.dart';
import '../data/repositories/task_repository.dart';
import '../ui/tasks/widgets/task_planner_screen.dart';
import '../data/repositories/academic_repository.dart';
import '../ui/gpa/widgets/gpa_calculator_screen.dart';
import '../data/repositories/notes_repository.dart';
import '../data/services/note_draft_store.dart';
import '../data/services/note_file_service.dart';
import '../ui/notes/view_models/notes_session.dart';
import '../ui/notes/view_models/notes_exit_guard.dart';
import '../ui/notes/widgets/notes_browser_screen.dart';
import '../ui/notes/widgets/note_editor_screen.dart';
import '../domain/models/profile_models.dart';
import '../ui/profile/view_models/current_identity_view_model.dart';
import '../ui/profile/widgets/profile_screen.dart';
import '../ui/profile/widgets/edit_profile_screen.dart';
import '../ui/profile/widgets/member_list_screen.dart';
import '../ui/marketplace/widgets/marketplace_screen.dart';
import '../ui/marketplace/widgets/marketplace_image_access.dart';
import '../ui/marketplace/widgets/place_detail_screen.dart';
import '../domain/models/pending_registration.dart';
import '../domain/models/auth_session.dart';
import '../ui/core/ui/app_feature_placeholder.dart';
import '../ui/home/widgets/app_shell.dart';
import '../ui/home/widgets/shell_branch_container.dart';
import '../ui/core/ui/navigation/app_motion.dart';
import '../ui/home/widgets/home_screen.dart';
import '../ui/tools/widgets/tools_screen.dart';
import '../ui/community/view_models/community_inbox_model.dart';
import '../ui/community/widgets/community_composer.dart';
import '../ui/community/widgets/community_entry_screen.dart';
import '../ui/community/widgets/community_feed.dart';
import '../ui/community/widgets/community_inbox.dart';
import '../ui/community/widgets/community_settings.dart';
import '../ui/map/view_models/campus_map_view_model.dart';
import '../ui/map/widgets/campus_map_screen.dart';
import '../ui/auth/widgets/account_setup_screen.dart';
import '../ui/auth/widgets/credentials_screen.dart';
import '../ui/auth/widgets/getting_started_screen.dart';
import '../ui/auth/widgets/otp_screen.dart';
import '../ui/auth/view_models/session_view_model.dart';
import '../ui/auth/widgets/session_gate_screen.dart';
import '../ui/onboarding/widgets/splash_screen.dart';
import '../ui/onboarding/widgets/native_splash_reveal.dart';
import '../ui/onboarding/view_models/app_entry_view_model.dart';
import '../ui/onboarding/widgets/startup_flow.dart';
import '../ui/onboarding/widgets/tour_screen.dart';
import 'community_post_link.dart';
import '../ui/messaging/widgets/chat_thread.dart';
import '../ui/messaging/widgets/academic_discovery.dart';
import '../ui/messaging/widgets/study_room_editor.dart';
import '../ui/messaging/widgets/study_workspace.dart';
import '../ui/messaging/widgets/message_search.dart';
import '../ui/messaging/widgets/messaging_inbox.dart';
import '../ui/messaging/widgets/messaging_info.dart';
import '../ui/messaging/widgets/messaging_recipient.dart';
import 'startup_destination.dart';
import 'shell_destination.dart';

GoRouter createAppRouter({
  required AuthRepository authRepository,
  required MarketplaceRepository marketplaceRepository,
  required ProfileRepository profileRepository,
  required TaskRepository taskRepository,
  required AcademicRepository academicRepository,
  required NotesRepository notesRepository,
  LostFoundRepository? lostFoundRepository,
  CalendarRepository? calendarRepository,
  SchedulerRepository? schedulerRepository,
  GoRoute? guideRoute,
  GoRoute? aiRoute,
  ToolSession? calendarSession,
  CalendarReminderCoordinator? calendarCoordinator,
  required NotesSession notesSession,
  required NoteDraftStore noteDrafts,
  required NoteFileService noteFiles,
  required NotesExitGuard notesGuard,
  required CurrentIdentityViewModel identity,
  required ExternalUrlService externalUrls,
  required SessionViewModel session,
  required AppEntryViewModel entry,
  required CampusMapViewModel campusMap,
  CommunityRepository? community,
  CommunityInboxModel? inbox,
  bool messaging = false,
  bool holdSplash = false,
  Future<bool> Function()? onOnboardingCompleted,
}) {
  final rootNavigator = GlobalKey<NavigatorState>();
  assert(guideRoute == null || guideRoute.path == 'guide');
  assert(aiRoute == null || aiRoute.path == 'ai');
  final replacedRoutes = {
    if (guideRoute != null) ShellDestination.guide,
    if (aiRoute != null) ShellDestination.ai,
  };
  String? linkedPost(Uri uri) => community == null
      ? null
      : communityPostPath(uri.path) ??
            communityPostPath(uri.queryParameters[communityPostLinkParameter]);

  String withLinkedPost(String path, String? post) => post == null
      ? path
      : Uri(
          path: path,
          queryParameters: {communityPostLinkParameter: post},
        ).toString();

  return GoRouter(
    navigatorKey: rootNavigator,
    initialLocation: StartupDestination.splash.path,
    refreshListenable: Listenable.merge([authRepository, entry]),
    redirect: (context, state) {
      final path = state.uri.path;
      final post = linkedPost(state.uri);
      if (!entry.startupCompleted) {
        if (path == StartupDestination.splash.path) return null;
        if (!entry.startupReady) {
          return withLinkedPost(StartupDestination.splash.path, post);
        }
      } else if (path == StartupDestination.splash.path) {
        return post ??
            entry.destination ??
            StartupDestination.gettingStarted.path;
      }
      if (entry.error != null) {
        return path == '/session' ? null : withLinkedPost('/session', post);
      }
      final public =
          StartupDestination.values.any(
            (destination) => destination.path == path,
          ) &&
          path != StartupDestination.accountSetup.path;
      final authenticated =
          authRepository.status == SessionStatus.authenticated ||
          (authRepository.status == SessionStatus.signingOut &&
              authRepository.user != null);
      final blocked =
          authRepository.status == SessionStatus.initializing ||
          authRepository.status == SessionStatus.validationError ||
          (authRepository.status == SessionStatus.signingOut &&
              authRepository.user == null);
      if (blocked) {
        return path == '/session' ? null : withLinkedPost('/session', post);
      }
      if (authenticated) {
        if (authRepository.needsProfilePersonalization) {
          return path == StartupDestination.accountSetup.path
              ? null
              : withLinkedPost(StartupDestination.accountSetup.path, post);
        }
        return public ||
                path == '/session' ||
                path == StartupDestination.accountSetup.path
            ? post ?? '/'
            : null;
      }
      return public
          ? null
          : withLinkedPost(StartupDestination.signIn.path, post);
    },
    routes: [
      if (messaging) ...[
        GoRoute(
          path: '/messages',
          builder: (context, state) =>
              const NativeSplashReveal(child: MessagingInbox()),
        ),
        GoRoute(
          path: '/messages/new',
          builder: (context, state) => const MessagingRecipient(),
        ),
        GoRoute(
          path: '/messages/discover',
          builder: (context, state) => AcademicDiscovery(
            studyFirst: state.uri.queryParameters['tab'] == 'study',
          ),
        ),
        GoRoute(
          path: '/messages/study/new',
          builder: (context, state) => const StudyRoomEditor(),
        ),
        GoRoute(
          path: '/messages/new-group',
          builder: (context, state) => const MessagingRecipient(group: true),
        ),
        GoRoute(
          path: '/messages/privacy',
          builder: (context, state) => const MessagingPrivacy(),
        ),
        GoRoute(
          path: '/messages/campus/:place',
          builder: (context, state) => MessagingRecipient(
            campusPlace: state.pathParameters['place'],
            campusName: campusMap
                .data
                ?.destinations[state.pathParameters['place']]
                ?.name,
            meetup: state.uri.queryParameters['meetup'] == '1',
            campusPeer: state.uri.queryParameters['peer'],
          ),
        ),
        GoRoute(
          path: '/messages/share/:post',
          builder: (context, state) =>
              MessagingRecipient(post: state.pathParameters['post']),
        ),
        GoRoute(
          path: '/messages/forward/:message',
          builder: (context, state) =>
              MessagingRecipient(forward: state.pathParameters['message']),
        ),
        GoRoute(
          path: '/messages/:id/info',
          builder: (context, state) =>
              ConversationInfo(id: state.pathParameters['id']!),
        ),
        GoRoute(
          path: '/messages/:id/invite',
          builder: (context, state) =>
              MessagingRecipient(invitation: state.pathParameters['id']),
        ),
        GoRoute(
          path: '/messages/:id/permissions',
          builder: (context, state) =>
              GroupPermissions(id: state.pathParameters['id']!),
        ),
        GoRoute(
          path: '/messages/:id/search',
          builder: (context, state) => MessageSearch(
            thread: state.pathParameters['id']!,
            filter: state.uri.queryParameters['filter'],
            section: state.uri.queryParameters['section'],
          ),
        ),
        GoRoute(
          path: '/messages/:id/study',
          builder: (context, state) => StudyWorkspace(
            id: state.pathParameters['id']!,
            initial: state.uri.queryParameters['tab'] == 'sessions'
                ? StudyArea.sessions
                : StudyArea.resources,
          ),
        ),
        GoRoute(
          path: '/messages/:id',
          pageBuilder: (context, state) => appContentPage(
            state,
            NativeSplashReveal(
              child: ChatThreadScreen(
                key: state.pageKey,
                id: state.pathParameters['id']!,
                story: state.uri.queryParameters['story'],
                initialSection:
                    state.uri.queryParameters['section'] == 'announcement'
                    ? 'announcement'
                    : 'discussion',
                initialAnchor: int.tryParse(
                  state.uri.queryParameters['anchor'] ?? '',
                ),
              ),
            ),
          ),
        ),
      ],
      if (community != null) ...[
        GoRoute(
          path: '/posts/:id',
          pageBuilder: (context, state) => appContentPage(
            state,
            NativeSplashReveal(
              child: CommunityEntryScreen(
                key: state.pageKey,
                repository: community,
                id: state.pathParameters['id']!,
                initialPhoto:
                    int.tryParse(state.uri.queryParameters['photo'] ?? '') ?? 0,
                loadAvatar: identity.avatar,
              ),
            ),
          ),
        ),
        GoRoute(
          path: '/community/create/post',
          builder: (context, state) =>
              CommunityComposer(repository: community, story: false),
        ),
        GoRoute(
          path: '/community/create/story',
          builder: (context, state) =>
              CommunityComposer(repository: community, story: true),
        ),
        GoRoute(
          path: '/community/edit/:id',
          builder: (context, state) => CommunityEntryScreen(
            key: state.pageKey,
            repository: community,
            id: state.pathParameters['id']!,
            loadAvatar: identity.avatar,
            edit: true,
          ),
        ),
        GoRoute(
          path: '/community/stories/:id',
          builder: (context, state) => CommunityEntryScreen(
            key: state.pageKey,
            repository: community,
            id: state.pathParameters['id']!,
            loadAvatar: identity.avatar,
            story: true,
          ),
        ),
        GoRoute(
          path: '/community/saved',
          builder: (context, state) => CommunityFeed(
            repository: community,
            identity: identity,
            path: 'saved',
            title: 'Saved posts',
          ),
        ),
        GoRoute(
          path: '/community/archive',
          builder: (context, state) => CommunityFeed(
            repository: community,
            identity: identity,
            path: 'archive',
            title: 'Post archive',
          ),
        ),
        for (final kind in ['requests', 'blocked', 'muted'])
          GoRoute(
            path: '/community/$kind',
            builder: (context, state) => CommunityRelationships(
              repository: community,
              kind: kind,
              loadAvatar: identity.avatar,
            ),
          ),
        if (inbox != null)
          GoRoute(
            path: '/community/activity',
            builder: (context, state) =>
                CommunityInboxScreen(model: inbox, loadAvatar: identity.avatar),
          ),
      ],
      GoRoute(
        path: '/profile/edit',
        builder: (context, state) =>
            EditProfileScreen(repository: profileRepository),
      ),
      GoRoute(
        path: '/members',
        builder: (context, state) => MemberListScreen(
          repository: profileRepository,
          kind: MemberListKind.discover,
        ),
        routes: [
          GoRoute(
            path: ':userId',
            builder: (context, state) => ProfileScreen(
              key: state.pageKey,
              repository: profileRepository,
              userId: state.pathParameters['userId']!,
              community: community,
            ),
            routes: [
              for (final kind in [
                MemberListKind.followers,
                MemberListKind.following,
              ])
                GoRoute(
                  path: kind.name,
                  builder: (context, state) => MemberListScreen(
                    key: state.pageKey,
                    repository: profileRepository,
                    kind: kind,
                    userId: state.pathParameters['userId']!,
                  ),
                ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/session',
        builder: (context, state) => SessionGateScreen(
          model: session,
          entryError: entry.error,
          onRetry: entry.error == null
              ? null
              : () async {
                  await entry.retryPreferences();
                  if (context.mounted && entry.error == null) {
                    context.go(linkedPost(state.uri) ?? entry.destination!);
                  }
                },
          allowLocalSignOut: entry.error == null,
        ),
      ),
      StatefulShellRoute(
        navigatorContainerBuilder: (_, shell, branches) =>
            ShellBranchContainer(index: shell.currentIndex, branches: branches),
        builder: (context, state, navigationShell) => NativeSplashReveal(
          child: AppShell(
            navigationShell: navigationShell,
            location: state.uri.path,
            session: session,
            identity: identity,
            inbox: inbox,
            communityEnabled: community != null,
            mapNavigationFocus: campusMap.navigationFocus,
          ),
        ),
        branches: [
          for (final destination in ShellDestination.tabs)
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: destination.path,
                  builder: (context, state) =>
                      destination == ShellDestination.home
                      ? community == null
                            ? const HomeScreen()
                            : CommunityFeed(
                                repository: community,
                                identity: identity,
                              )
                      : destination == ShellDestination.market
                      ? MarketplaceImageAccess(
                          repository: marketplaceRepository,
                          child: MarketplaceScreen(
                            repository: marketplaceRepository,
                          ),
                        )
                      : destination == ShellDestination.profile
                      ? ProfileScreen(
                          repository: profileRepository,
                          auth: authRepository,
                          academics: academicRepository,
                          community: community,
                        )
                      : destination == ShellDestination.map
                      ? CampusMapScreen(
                          model: campusMap,
                          placeId: state.uri.queryParameters['place'],
                          placeRequest: state.uri.queryParameters['request'],
                          openDirections:
                              state.uri.queryParameters['directions'] == '1',
                        )
                      : AppFeaturePlaceholder(
                          title: '${destination.label} coming soon',
                          description: switch (destination) {
                            ShellDestination.map =>
                              'Your campus map will live here.',
                            _ => 'Your profile will live here.',
                          },
                          icon: destination.icon,
                        ),
                  routes: destination == ShellDestination.market
                      ? [
                          GoRoute(
                            path: ':placeId',
                            pageBuilder: (context, state) => appContentPage(
                              state,
                              MarketplaceImageAccess(
                                repository: marketplaceRepository,
                                child: PlaceDetailScreen(
                                  key: state.pageKey,
                                  placeId: state.pathParameters['placeId']!,
                                  repository: marketplaceRepository,
                                  externalUrls: externalUrls,
                                ),
                              ),
                            ),
                          ),
                        ]
                      : destination != ShellDestination.home
                      ? []
                      : [
                          ?guideRoute,
                          ?aiRoute,
                          for (final auxiliary
                              in ShellDestination.auxiliary.where(
                                (destination) =>
                                    !replacedRoutes.contains(destination),
                              ))
                            GoRoute(
                              // Children of '/' retain Home beneath them for back.
                              path: auxiliary.path.substring(1),
                              pageBuilder: (context, state) => appContentPage(
                                state,
                                auxiliary == ShellDestination.tools
                                    ? ToolsScreen(
                                        auth: authRepository,
                                        profiles: profileRepository,
                                        externalUrls: externalUrls,
                                      )
                                    : auxiliary == ShellDestination.settings &&
                                          community != null
                                    ? CommunitySettings(repository: community)
                                    : AppFeaturePlaceholder(
                                        title: '${auxiliary.label} coming soon',
                                        description: 'This part of Balamandian is planned for a future update.',
                                        icon: auxiliary.icon,
                                        onBack: () => context.go('/'),
                                      ),
                              ),
                              routes: auxiliary == ShellDestination.tools
                                  ? [
                                      GoRoute(
                                        path: 'scheduler',
                                        pageBuilder: (context, state) =>
                                            appContentPage(
                                              state,
                                              SchedulerScreen(
                                                auth: authRepository,
                                                profiles: profileRepository,
                                                repository:
                                                    schedulerRepository!,
                                                syncReminders: () =>
                                                    calendarCoordinator!
                                                        .refresh(
                                                          requestPermission:
                                                              true,
                                                        ),
                                                externalUrls: externalUrls,
                                              ),
                                            ),
                                      ),
                                      GoRoute(
                                        path: 'calendar',
                                        pageBuilder: (context, state) =>
                                            appContentPage(
                                              state,
                                              CampusCalendarScreen(
                                                repository: calendarRepository!,
                                                session: calendarSession!,
                                                reminders: calendarCoordinator!,
                                                externalUrls: externalUrls,
                                                eventId: state
                                                    .uri
                                                    .queryParameters['event'],
                                              ),
                                            ),
                                      ),
                                      GoRoute(
                                        path: 'lost-found',
                                        pageBuilder: (context, state) =>
                                            appContentPage(
                                              state,
                                              LostFoundScreen(
                                                auth: authRepository,
                                                profiles: profileRepository,
                                                repository:
                                                    lostFoundRepository!,
                                                files: noteFiles,
                                              ),
                                            ),
                                      ),
                                      GoRoute(
                                        path: 'notes',
                                        pageBuilder: (context, state) =>
                                            appContentPage(
                                              state,
                                              NotesBrowserScreen(
                                                session: notesSession,
                                                repository: notesRepository,
                                                drafts: noteDrafts,
                                              ),
                                            ),
                                        routes: [
                                          GoRoute(
                                            path: ':noteId',
                                            parentNavigatorKey: rootNavigator,
                                            onExit: (context, state) =>
                                                notesGuard.check(),
                                            pageBuilder: (context, state) =>
                                                appContentPage(
                                                  state,
                                                  NoteEditorScreen(
                                                    key: state.pageKey,
                                                    noteId: state
                                                        .pathParameters['noteId']!,
                                                    session: notesSession,
                                                    repository: notesRepository,
                                                    drafts: noteDrafts,
                                                    files: noteFiles,
                                                    guard: notesGuard,
                                                  ),
                                                ),
                                          ),
                                        ],
                                      ),
                                      GoRoute(
                                        path: 'gpa',
                                        pageBuilder: (context, state) =>
                                            appContentPage(
                                              state,
                                              GpaCalculatorScreen(
                                                auth: authRepository,
                                                profiles: profileRepository,
                                                repository: academicRepository,
                                                externalUrls: externalUrls,
                                              ),
                                            ),
                                      ),
                                      GoRoute(
                                        path: 'todo',
                                        pageBuilder: (context, state) =>
                                            appContentPage(
                                              state,
                                              TaskPlannerScreen(
                                                auth: authRepository,
                                                profiles: profileRepository,
                                                repository: taskRepository,
                                              ),
                                            ),
                                      ),
                                    ]
                                  : [],
                            ),
                        ],
                ),
              ],
            ),
        ],
      ),
      ShellRoute(
        builder: (context, state, child) => ListenableBuilder(
          listenable: entry,
          builder: (context, _) => StartupFlow(
            screen: StartupDestination.fromPath(state.uri.path),
            linkedPost: linkedPost(state.uri),
            onOnboardingCompleted: onOnboardingCompleted,
            onStartupCompleted: entry.completeStartup,
            onboardingError: entry.onboardingError,
            child: state.uri.path == StartupDestination.splash.path
                ? child
                : NativeSplashReveal(child: child),
          ),
        ),
        routes: [
          for (final destination in StartupDestination.values)
            GoRoute(
              path: destination.path,
              pageBuilder: (context, state) => NoTransitionPage(
                key: state.pageKey,
                child: switch (destination) {
                  StartupDestination.splash => ListenableBuilder(
                    listenable: entry,
                    builder: (context, _) => SplashScreen(
                      hold: holdSplash || !entry.startupReady,
                      nextPath:
                          linkedPost(state.uri) ??
                          (community == null
                              ? null
                              : communityPostPath(entry.initialLocation)) ??
                          entry.destination,
                      onAnimationCompleted: entry.animationCompleted,
                    ),
                  ),
                  StartupDestination.campus => const TourScreen(index: 0),
                  StartupDestination.community => const TourScreen(index: 1),
                  StartupDestination.assistant => const TourScreen(index: 2),
                  StartupDestination.gettingStarted =>
                    const GettingStartedScreen(),
                  StartupDestination.signIn => CredentialsScreen(
                    signingUp: false,
                    repository: authRepository,
                    notice: authRepository.sessionNotice,
                  ),
                  StartupDestination.signUp => CredentialsScreen(
                    signingUp: true,
                    repository: authRepository,
                  ),
                  StartupDestination.accountSetup => AccountSetupScreen(
                    repository: profileRepository,
                    onCompleted: authRepository.completeProfilePersonalization,
                  ),
                  StartupDestination.verifyEmail => OtpScreen(
                    repository: authRepository,
                    registration: state.extra is PendingRegistration
                        ? state.extra as PendingRegistration
                        : null,
                  ),
                },
              ),
            ),
        ],
      ),
    ],
  );
}
