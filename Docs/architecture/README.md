# Balamandian system architecture

The Android app and Expo visitor website call Balamandian-API. The API owns application data in PostgreSQL and calls the independent SIS-API over authenticated HTTP. SIS-API alone accesses its institutional database. Guide and AI share the application database. The hosted paths use private Cloudflare R2 for media and authorized APK distribution.

![System architecture for Balamandian](Balamandian-High-Level-Architecture.png)

[Editable system diagram](Balamandian-High-Level-Architecture.drawio) · [Editable Draw.io collection with all 14 feature diagrams](Balamandian-Feature-Architectures.drawio)

## Feature diagrams

| Diagram | Responsibility |
| --- | --- |
| [Authentication and identity](features/01-authentication-identity.svg) | SIS verifies institutional credentials. Balamandian-API owns application accounts and sessions. |
| [Campus map and navigation](features/02-campus-map-navigation.svg) | Mapbox renders the campus. Flutter uses bundled geography and a device-local pedestrian graph. |
| [Community feed](features/03-community-feed.svg) | The API applies visibility and ranking for the Following and For You feeds. |
| [Posts and stories](features/04-posts-stories.svg) | Community owns publication and visibility. PostgreSQL stores records and private object storage can hold images. |
| [Notifications](features/05-notifications.svg) | In-app Activity uses durable events and bounded HTTP synchronization. Android handles reminders locally. |
| [Messaging and groups](features/06-messaging-groups.svg) | Permission-checked synchronization carries messages, receipts and transient presence. |
| [Voice calling](features/07-voice-calling.svg) | The API handles signaling. WebRTC carries audio between clients, with optional TURN relay. |
| [AI Assistant](features/08-ai-assistant.svg) | The backend retrieves Guide evidence and returns local replies or conditional streamed generation within budget. |
| [University Guide and knowledge indexing](features/09-university-guide-knowledge-indexing.svg) | Guide publishing and knowledge indexing share the application database and preserve source provenance. |
| [Marketplace](features/10-marketplace.svg) | The authenticated campus directory serves places and updates with permission-checked media. |
| [Academic integration and Scheduler](features/11-academic-integration-scheduler.svg) | SIS supplies institutional records. The app derives GPA estimates, timetable views and personal schedule drafts. |
| [Personal and campus tools](features/12-personal-campus-tools.svg) | Account and role checks protect server-backed tools. Android handles local drafts and alarms. |
| [Media management](features/13-media-management.svg) | Feature access checks protect uploads and reads. Expo APK delivery uses separate authorization. |
| [Expo reservation and APK distribution](features/14-demo-account-reservation-apk.svg) | A browser visitor reserves a synthetic account and requests an authorized APK download. First sign-in uses SIS verification. |

## Repository perspectives

- [Flutter technical documentation](../README.md)
- [Application API architecture](https://github.com/alialnabulsi/Balamandian-API/tree/dev/docs/architecture)
- [SIS-API and academic endpoints](https://github.com/alialnabulsi/SIS-API/blob/main/docs/academic-endpoints.md)
- [Expo visitor website](https://github.com/mohamadAbouNaasse-cs/Balamandian-Webpage)
