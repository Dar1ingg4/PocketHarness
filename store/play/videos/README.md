# Play listing videos (not stored in git)

Two screen recordings for the Google Play **Foreground service permissions**
declarations. They are ignored by git (`*.mp4`); upload them to YouTube as
Unlisted (or Google Drive with link access) and paste the links into the Play
Console forms. Use case texts are in [`docs/play/GOOGLE_PLAY.md`](../../../docs/play/GOOGLE_PLAY.md).

| File | FGS type | Length | What it shows |
| --- | --- | --- | --- |
| `fgs-media-projection.mp4` | `mediaProjection` | 26 s | Phone host screen → **Allow** → Android MediaProjection dialog → **Start** → shade shows "Screen is available to your PC" with **Stop** → back to the app → **Stop hosting** → shade shows "No notifications" (the service and its notification end with hosting) |
| `fgs-special-use.mp4` | `specialUse` | 42 s | Session → send a task → Home → ongoing notification "PocketHarness · Connected to Workstation · agent is working" updates to "Agent finished" with the answer preview → back to the app → menu → **Disconnect** → connect screen |
