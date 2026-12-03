# Tools implementation status

Tools uses the shared app shell, account access gates and private application persistence.

| Feature | Current behavior |
| --- | --- |
| To-do | Owner CRUD, List/Kanban on one collection, progress, long-press dragging/edge scroll/status menu, confirmed server status, centered action labels |
| GPA | Compact numeric calculator, manual baseline, authenticated SIS-API grade import into private profile cache; derived values labelled accurately |
| My Notes | Private folders, text/formatting/drawings/files, local recovery/autosave, directly writable new note, Save returns to browser |
| Lost & Found | Blue/yellow/green entry choices, private reports/files, My reports, withdrawal/history, durable pending OSA events |
| Calendar | Official academic dates, protected university/personal events, category filters, distinct month surface, simple editor and native Android reminders |
| Schedule | SIS plan/sections/enrollment via authenticated SIS-API HTTP, app-side registration configuration, conflict-free alternatives, selected proposal and actual read-only timetable |

Flutter calls Balamandian-API. The backend uses authenticated SIS-API endpoints for academic data. If SIS is unavailable, the app preserves existing caches and manual GPA inputs.
Backend contracts: [academics](https://github.com/alialnabulsi/Balamandian-API/blob/dev/docs/academics.md),
[scheduler](https://github.com/alialnabulsi/Balamandian-API/blob/dev/docs/scheduler.md),
[calendar](https://github.com/alialnabulsi/Balamandian-API/blob/dev/docs/calendar.md),
[lost & found](https://github.com/alialnabulsi/Balamandian-API/blob/dev/docs/lost-found.md),
[notes](https://github.com/alialnabulsi/Balamandian-API/blob/dev/docs/notes.md), [tasks](https://github.com/alialnabulsi/Balamandian-API/blob/dev/docs/tasks.md).

OSA delivery remains pending without a configured recipient/worker; no real
university personnel were messaged. Native alarms use Android's inexact delivery
and require physical-device permission/background/reboot checks. Remote server
changes reconcile on the next app sync; no push provider was added.
