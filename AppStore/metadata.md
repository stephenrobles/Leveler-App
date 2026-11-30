# Leveler — App Store listing

Everything entered in App Store Connect for 1.0, kept here as the source of truth.

## App Information

- **Name:** Leveler: Better Podcast Audio (as created in App Store Connect)
- **Apple ID:** 6819942965
- **Subtitle (30):** Even audio for your videos
- **Bundle ID:** fm.beard.Leveler (Mac + iOS, universal purchase)
- **Primary category:** Photo & Video
- **Secondary category:** Utilities
- **Content rights:** Does not contain, show, or access third-party content
- **Age rating:** 4+ (no questionnaire items apply)
- **Price:** Free, all territories
- **Copyright:** 2026 Stephen Robles

## Version Information (1.0)

**Promotional text (170):**
Drop in a video or recording and get a copy with smooth, consistent speech levels. No pumping, no re-encoding, done in seconds.

**Description (4000):**
Leveler evens out the audio in your videos and recordings. Drop in a file, and a few seconds later you have a copy with smooth, consistent speech levels. The video itself is never re-encoded.

It levels the way a careful audio engineer would: slowly, with a look ahead, and only when someone is speaking. Quiet passages come up, loud ones come down, and pauses stay quiet. There is no pumping, no breathing, and no squashed dynamics, because Leveler rides the level over seconds instead of reacting to every syllable.

WHAT IT DOES
• Levels MP4, MOV and M4V video, plus WAV, AIFF, M4A and MP3 audio
• Copies the video stream through untouched, byte for byte. Only the audio track is replaced, and the two stay perfectly in sync
• Lands on −16 LUFS with a −1 dBTP true-peak ceiling out of the box (the Apple Podcasts standard), with presets for YouTube, broadcast and more, or your own target
• Ignores room tone, breaths and gaps between sentences, so background noise never swells up when you stop talking
• Levels a 90-minute recording in seconds and queues several files at once

CLEAN-UP, IF YOU WANT IT
• Mouth De-click repairs lip smacks and saliva clicks without touching the words around them, with sensitivity, frequency skew and click-widening controls
• Breath Control finds breaths between phrases and turns them down to a target level or by a fixed amount, never below the room tone
• Voice Isolation (Apple's) reduces background noise and room sound
• Each one can be auditioned on its own, so you hear exactly what is being removed

OUTPUT
• A new file next to the original (Mac) or in the Files app (iPhone and iPad) with “leveled” added to the name
• Keep stereo as stereo, or mix down to mono
• Optionally save a WAV of the leveled audio alongside a video
• On iPhone and iPad, pick videos straight from your Photos library and save the leveled result back to Photos

WHAT IT DOESN’T DO
No EQ, no noise reduction, no compression. Just the level ride and a true-peak limiter at the ceiling you choose.

PRIVATE BY DESIGN
Everything happens on your device. Leveler has no account, no analytics and no network features.

**Keywords (100):**
audio,leveler,loudness,LUFS,normalize,volume,podcast,video,voice,speech,limiter,level,sound,breath

**Support URL:** https://beardfm.app/leveler/
**Marketing URL:** https://beardfm.app/leveler/
**Privacy Policy URL:** https://beardfm.app/leveler/privacy/

**What's New (1.3.1):**
Breath Control now leaves far fewer breaths. It acts after leveling, so the target is the level a breath has in the finished file, and it finds more of them, including bright, hissy breaths and breaths in long pauses. The leveler also holds its gain through long pauses, so breaths, room tone and a quick "yeah" are no longer lifted while someone else is talking.

## App Privacy

- **Data collection:** Data Not Collected
- Privacy policy URL as above

## App Review Information

- **Contact:** Stephen Robles (the email is passed to `Tools/appstore.mjs` as `ASC_EMAIL`, not kept here)
- **Sign-in required:** No
- **Notes:**
  Leveler processes video and audio files locally; there is no account or server. To test on Mac, drop any MP4/MOV or audio file on the window (or use ⌘O); the app asks once for permission to save next to the original, or change the save location in Settings. On iPhone/iPad, tap + and choose a file from Files or a video from Photos; the leveled copy is saved in the Files app under On My iPhone › Leveler, with a Share button on each row. Photos add-only access is requested only if “Also save leveled videos to Photos” is turned on in Settings.

## Export compliance

Uses only standard HTTPS/no custom encryption: answer **No** to “Does your app use encryption?” (or exempt). Future builds carry `ITSAppUsesNonExemptEncryption = NO` in Info.plist.

## Screenshots and header

- iPhone (1206×2622, the "Dynamic Island, medium display" slot): leveled list, empty state, settings
- iPad 13" (2064×2752): leveled list, empty state, settings
- Mac (2880×1800): leveled list, empty state, settings
- Product page header (5244×2950): `screenshots/header-5244x2950.png`

Files live in `AppStore/screenshots/`. On the simulator the app accepts file paths
and `--show-settings` as launch arguments (simulator builds only), which is how the
iPhone and iPad states were staged headlessly.

## Submitted

- 1.0 (1) for iOS and macOS submitted for review on 2026-10-07.
- 1.1 (2) for iOS and macOS: Voice Isolation. Managed with `node Tools/appstore.mjs` (status, metadata, attach, testflight, submit).
- 1.2 (4): iPhone Duo layout (fills both displays; hinge-aware split when partially open). Manual release.
- 1.3 (5) for iOS and macOS submitted for review on 2026-11-08: Mouth De-click and Breath Control. Automatic release; also in the "Primary Tech" TestFlight group. DMG 1.3 (5) published the same day.
- 1.3 (6) for iOS and macOS resubmitted on 2026-11-09 (the 1.3 (5) submissions were pulled): the Mac Settings window fits the screen and can be resized in height. Automatic release; TestFlight "Primary Tech"; DMG 1.3 (6) replaced 1.3 (5) on beardfm.app.
- 1.3.1 (7) for iOS and macOS submitted for review on 2026-11-12 (1.3 (6) went live in between): breath control after the leveler with a better detector, and the leveler holds its gain through long pauses. Automatic release; TestFlight "Primary Tech"; DMG 1.3.1 (7) and Sparkle update the same day.
