# Balamandian Android App

Balamandian is an Android campus companion developed for a University of Balamand senior project. It brings together the Al Koura campus map, campus community, University Guide, Marketplace and student tools.

![Balamandian system architecture spanning Android, the application API, SIS and the Expo website](Docs/architecture/Balamandian-High-Level-Architecture.png)

[System and feature architecture](Docs/architecture/README.md) · [Technical documentation](Docs/README.md)

## Application capabilities

| Area | What the app provides |
| --- | --- |
| [Campus map](Docs/campus-stage-2-1.md) | Mapbox renders 2D and 3D views. Bundled GeoJSON, a pedestrian graph and GLB models support local destination search and route previews. GPS can provide a starting position and Campus Friends adds member sharing controls. |
| [Community and communication](Docs/community-messaging.md) | Members use the feed, posts, stories, profiles, chat requests and groups. Voice calls use WebRTC with API signaling. Activity and unread updates synchronize through the API, while Android handles calendar reminders locally. |
| [University Guide and AI Assistant](Docs/architecture/README.md#feature-diagrams) | The app browses curated Guide content and displays source links for supported assistant responses. Retrieval and streamed responses run through Balamandian-API. |
| [Marketplace](Docs/marketplace.md) and [campus tools](Docs/remaining-tools.md) | Members can browse places and updates, save favorites and use Notes, Tasks, Calendar and Lost & Found. Eligible accounts can import GPA inputs and use Scheduler drafts based on SIS data. |

Guest mode covers selected public and local surfaces, including the campus map. Member features require an application session and use feature-specific role checks. The app submits institutional credentials to Balamandian-API, which verifies them through SIS-API. The client stores its application session in secure storage. An expired session requires sign-in again. [Authentication and session lifecycle](Docs/auth-session-lifecycle.md)

## Architecture and repository layout

The app uses Flutter and Dart with MVVM, GoRouter and Android integrations in Kotlin. Views compose reusable widgets. View models coordinate screen state and commands. Repositories and services handle API, storage, campus data and platform access. Domain models and services hold shared rules such as route planning.

| Path | Responsibility |
| --- | --- |
| [lib/ui/](lib/ui/) | Feature views, widgets and view models, with shared components under [lib/ui/core/ui/](lib/ui/core/ui/). |
| [lib/data/](lib/data/), [lib/domain/](lib/domain/) and [lib/routing/](lib/routing/) | Repositories and services, domain models and routing logic, and session-aware navigation. |
| [android/](android/) | Gradle build, app resources, signing interface and native audio, file handling and reminders. |
| [assets/](assets/) and [tool/](tool/) | Bundled maps, artwork, fonts and tooling for validation and device development. |
| [test/](test/), [integration_test/](integration_test/) and [test_driver/](test_driver/) | Unit and widget regressions and Android map verification. |

## Develop on Android

Use Flutter 3.47.5 with Dart 3.13.4, JDK 17, the Android SDK and platform tools, and an emulator or USB-connected Android device. Run Balamandian-API separately. Copy [the map configuration example](config/mapbox.example.json) to an ignored `dev-config.json` and provide these build definitions:

```json
{
  "API_BASE_URL": "http://10.0.2.2:3000",
  "MAPBOX_ACCESS_TOKEN": "YOUR_PUBLIC_MAPBOX_TOKEN"
}
```

```sh
flutter doctor
flutter pub get
flutter run --dart-define-from-file=dev-config.json
```

For a USB device, use `http://127.0.0.1:3000` as `API_BASE_URL` and run `adb reverse tcp:3000 tcp:3000`, or use [the PowerShell launcher](tool/run_phone.ps1). The API URL is an origin without an `/api` suffix. Debug HTTP is limited to emulator and loopback hosts. Profile and release builds require an explicit HTTPS origin. Build definitions carry public client configuration. Service keys belong on the server.

```sh
flutter analyze --no-pub
flutter test --no-pub
dart run tool/validate_campus.dart
dart run tool/validate_campus.dart assets/maps/fixtures
```

For a release, use an ignored release define file and Android signing settings supplied privately through `android/key.properties` and a keystore. The Expo distribution workflow serves the approved signed APK from private storage. [Flutter Android release guide](https://docs.flutter.dev/deployment/android)

## Implemented limits

- The bundled outdoor dataset has mapped approaches for 19 of 56 destinations. It supports previews and simulation on connected paths. Indoor navigation and field-approved live guidance are outside current coverage.
- Activity and calling rely on foreground connectivity. Android reminders are device-local. Reliable remote push and background incoming-call wake-up are outside current coverage.
- GPA projections are estimates. Scheduler creates personal drafts and uses available SIS records, offerings and configured registration windows.

## Related repositories

- [Balamandian-API](https://github.com/alialnabulsi/Balamandian-API) owns app accounts, sessions and feature data.
- [SIS-API](https://github.com/alialnabulsi/SIS-API) provides institutional identity, catalog and academic records.
- [Balamandian-Webpage](https://github.com/mohamadAbouNaasse-cs/Balamandian-Webpage) serves the Expo visitor workflow.
