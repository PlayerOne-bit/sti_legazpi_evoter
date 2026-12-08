# STI Legazpi eVoter

A voting app for student elections at STI College Legazpi, for **Android**, **Windows** and **web**. Students vote from their own phone, a school PC or a browser during a voting season. Admins run seasons, candidates and voter lists, and get the results the moment a season closes.

- **Download page:** Cloudflare Worker `sti-legazpi-evoter` (see [CLOUDFLARE-DEPLOY.md](CLOUDFLARE-DEPLOY.md) for its assigned URL).
- **Tech stack, structure and services:** [DOCUMENTATION.md](DOCUMENTATION.md)
- **Server and maintenance:** see the backend repo, [`sti_legazpi_evoter_backend`](https://github.com/PlayerOne-bit/sti_legazpi_evoter_backend)

## For students

1. **Get the app** from the download page and sign in with your **student number** and the **season password**. The password is emailed to `lastname.XXXXXX@legazpi.sti.edu.ph` or given by your adviser. To get it yourself, tap **Get password** under **Sign in**, enter your student number, pick the season and send. Signing in opens only the season that password belongs to.
2. **Check what's on:** the sign-in screen shows seasons voting now and coming up, with countdowns. Open **Election results history** there to see announced winners.
3. **Vote:** use the Android or Windows app, or open the web app from the download page. Choose candidates within each position's selection limit, review your choices, then submit. You can vote once per season, and only while it is open.
4. **Get reminders:** in-app notices are timed for 72, 48 and 24 hours before a season opens, and at opening. They appear while the app is open or when it is reopened; they are not operating-system push notifications while the app is closed.
5. **See the results** after the season is closed and tallied. A candidate cannot vote in the season where they are running.

Each season has its own password, so last season's password does not work for the next one.

## For admins

Sign in with **Admin** on the sign-in screen.

| Screen | What it does |
|---|---|
| **Dashboard** | The current season, a live countdown, and turnout. |
| **Seasons** | Create a season: club, school year, voting dates and who can vote by grade level. The date calendar shows the chosen days in blue and days already used by another season circled in red. Upcoming seasons can be edited or deleted. Once voting starts a season is locked; end it with **Close season and tally votes**. A season without candidates when voting opens is deleted automatically; finished seasons without voters or candidates are removed from History. |
| **Candidates** | Manage positions, party lists and candidates together. Add party lists beside positions, edit party colors and logos, and use candidate cards to change photos. Positions can allow one vote or multiple selections up to a configured maximum. Position headers collapse the candidate list; saved position types can be loaded on this device. Editable until voting starts. |
| **Party lists** | Names, colors and logos. |
| **Voters** | The season's voter list with a password for each student. Send passwords by email one at a time or all at once, make a new password, or export the list to Excel. |
| **Students** | Add students by hand or import from Excel, mark them inactive (graduated, transferred and so on), filter by school year and grade level. When a new school year starts (June), last year's students become inactive automatically. Importing them again (same student number, or same name with a new number) updates their school year, level and section and makes them active again. Student numbers and full names must be unique; people may share a first, middle or last name. The super admin can also edit a student's details. Grade 7 to 10 students are always JHS. Grade 11 and 12 students pick a **Traditional** strand (ABM, ASSH, BE, STEM, HUMSS, MAWD, ICT) or a **Modern** track (ACAD, TECH); the Excel import asks which one to use and can convert strands to tracks. |
| **History** | Closed seasons with winners and polls. **Run again** copies a season's setup into a new one. |
| **Admins** | The super admin adds and removes other admins, and can turn on two-step sign-in by email. The activity log is paged and marks new changes made by other admins. |

The app checks for a new version on the sign-in screen and offers **Update** when one is out.

## Developing

You need Flutter (stable), Android Studio for the Android SDK, and Visual Studio with "Desktop development with C++" for Windows builds. Run the backend on your PC first (see its README).

```powershell
flutter pub get
flutter run -d windows                      # talks to http://localhost:5080
flutter run -d <android-device>             # emulator uses http://10.0.2.2:5080
flutter run -d windows --dart-define=API_URL=https://sti-legazpi-evoter-api.wakaione.com
```

| Folder | What is in it |
|---|---|
| `lib/screens/` | `auth.dart` (sign-in), `client/` (student home and voting), `admin/` (all admin screens). |
| `lib/widgets/` | Shared pieces: season cards, the date range calendar, candidate cards, the update dialog. |
| `lib/data/` | `api.dart` (server calls and clock sync), `mock.dart` (app state and models), `app_update.dart` (self-update), `excel_io.dart`. |
| `scripts/` | `build_release.ps1` and `create_keystore.ps1`. |
| `download-site/` | The Cloudflare-hosted download page, release history and browser app. |
| `wrangler.jsonc` | Deploys `download-site/` as Cloudflare Worker static assets. |
| `assets/` | The logo, also used for the app icon (`dart run flutter_launcher_icons` after changing it). |

## Releasing a new version

One-time setup on the release PC:

1. Install the GitHub CLI and run `gh auth login`.
2. Run `scripts\create_keystore.ps1` once. **Back up `android\key.properties` and `C:\Users\<you>\keys\sti-evoter-release.jks`.** Without them no update can install over the existing Android app.
3. Keep a few GB free on the C: drive; the builds need it.

Each release:

1. Stop any debug session of the app. The script refuses a Windows build that has the debug engine in it.
2. Raise `version:` in `pubspec.yaml`, for example `1.0.6+7`. The number after `+` must go up every time.
3. Add the version to the **Update history** below and to `download-site/history.js`.
4. Run:
   ```powershell
   .\scripts\build_release.ps1 -ApiUrl https://sti-legazpi-evoter-api.wakaione.com -Notes "What changed" -GitHubRelease
   ```
   This builds the APK and Windows zip, checks the Windows app opens, writes `version.json` with sizes and SHA-256 hashes, and publishes GitHub release `v1.0.6`.
5. Commit and push. Cloudflare republishes the download page from `master`; within 5 minutes installed apps show **Update**.

Add `-Mandatory` to force everyone to update. Always build both platforms, because the app only reads the newest release. To pull a bad release, delete it on GitHub; the one before becomes the newest again.

## Update history

Small fixes are grouped with the version they came with.

### 2.0.9 · December 9, 2026
- The web activity log counts up again. The browser build capped every age at 0 seconds, so it never reached minutes or hours.
- The Voters screen puts turnout beside one card for password emails and Excel export on wide screens. Voters can be filtered by status, grade and section, sorted by name, grade or most recent vote, and each row shows a colored status strip.
- Student Manager has a **Filters** panel: school level, then grade, then Senior High strand or track or tertiary course, then section. Lists opened from a season start on the **Season audience** and can be widened to all students.

### 2.0.7 – 2.0.8 · December 6, 2026
- The season audience form starts with **All students / Choose levels**, reveals grade options only for selected school levels, and places the audience card in the right column on Windows and landscape layouts. Optional strand, course and section filters stay searchable and compact.
- The web activity log preserves each row's age across refreshes, advances it every second, and converts seconds to minutes, hours and days. Web app entry files revalidate so browsers pick up the current bundle.
- Voting seasons can be narrowed by Junior High, Senior High or Tertiary, then by grade, SHS strand or track, tertiary course and active student section.

### 2.0.1 · December 4, 2026
- The Admins screen has a readable activity log with super-admin actions highlighted. Browse it 50 entries at a time.
- Candidate management has colored party-list sections, candidate photo cards and collapsible position groups.
- The dashboard shows live turnout for open seasons and can validate ballot receipt references.
- Student lists opened from Voters are limited to that season's grade levels. Student Manager can filter more than one grade.

### 2.0.2 – 2.0.3 · December 4, 2026
- Candidate cards now show a large image, name, motto and grade/section. Party-list controls sit beside position controls, with larger logos and stronger party colors.
- Position groups collapse from their header. Admins can allow multiple selections per position and set the maximum; students can tap a selected candidate again to unselect it before submitting.
- Season form errors appear beside the club field. Loading screens use skeleton placeholders and show connection errors with retry options.
- Student rows no longer fade in after loading. History removes finished seasons without voters or candidates and refreshes with admin data.
- Super-admin names use a rounded yellow label in the activity log; a red dot marks new log entries by other admins.

### 2.0.4 – 2.0.6 · December 5, 2026
- STI eVoter is available in a browser from the download page. iOS is listed as coming soon.
- The admin activity log records successful admin sign-ins and sign-outs, shows whether the action came from phone, web or PC, and displays a bold timestamp with a relative age.
- Super-admin usernames are blue text in the activity log. Candidate buttons now say **Nominate**.
- Admin activity descriptions now cover position, candidate, voter, season, history, student, program, club, party-list, and account changes. Regular admin names are green; super-admin names remain blue.
- Activity ages update each second. Each entry shows whether it came from this device or another device, and the Admin Activity Log button marks new actions by other admins.

### 1.1.8 · December 3, 2026
- The student sign-in screen has a **Get password** button. Students enter their student number and pick an ongoing or upcoming season; **Send my password** becomes pressable once a season is picked. The server checks that the student is on that season's voter list and emails the password to their school address, made from their last name and student number. A student can ask again after 5 minutes.
- The program **BSBA** is now **BSBAOM**, Bachelor of Science in Business Administration major in Operations Management. Students keep their program, and import files that still say BSBA are read as BSBAOM.
- New program **BSAIS**, Bachelor of Science in Accounting Information System, for adding and importing students.

### 1.1.9 – 2.0.0 · December 3, 2026
- Voting seasons can run simultaneously. The calendar marks dates more strongly as overlapping seasons increase.
- Students no longer see a live tally. Student home screens update automatically as a season opens or closes; turnout and tallies remain in the admin area.
- Candidates and party lists are managed together by position. Party lists have editable colors and logos, candidates show their image, name, section and motto, and their photos can be changed from the card.
- Add positions from the Candidates screen and save or load position sets on the current device. Candidate search is limited to active students eligible for the season who have not voted in it.
- Voter and student lists stay in one column at every window size. The Voters screen links to Student Manager.
- Admin write actions appear in an admin log. Same-day closing times cannot be set before opening times, and sign out asks for confirmation.

### 1.1.5 – 1.1.7 · December 2, 2026
- After voting, students get an **official ballot receipt** with their choices, the time cast and a reference number. It is kept on their device and can be opened again from the home screen with **View ballot receipt** while the season is open.
- Tapping a candidate opens a popup card with a large photo, name, position, party list and motto. On the ballot, the card also has a **Choose** button.
- Admin screens use the full width of a window or a phone held sideways: seasons, history, students, voters, candidates and admins are shown in two or three columns when there is room.
- The **Create voting season**, **Edit voting season**, **Add candidate** and **Add student** forms use two columns on a window or a phone held sideways, with less padding on short screens, so they fit without long scrolling. On a phone held upright they stay one column.
- **Add candidate** can set the candidate's photo before saving. The photo sits beside the fields on a window or sideways phone, and above them on a phone held upright. Photos can still be changed or removed later from the candidate's photo or menu.
- In a season where candidates cannot vote, the **Voters** count leaves candidates out. They are listed under a new **Candidates** category on the Voters screen, where their passwords can still be seen and emailed so they can sign in.
- A season whose voting ended with nobody voting is deleted automatically, from Seasons or from History.

### 1.1.4 · November 29, 2026
- Editing an imported student puts the last given name in **Middle name** (with Dela, De Los and similar), not in First name.
- The season voter screen says "Email sending is not set up" when the server has no email provider. It no longer names Gmail.

### 1.1.3 · November 29, 2026
- Creating or editing a season has a **Candidates can vote** switch. It is off by default, so students running in the season cannot vote unless an organizer turns it on.
- The admin dashboard lists only seasons that have candidates. Seasons without candidates are still in the Seasons tab.

### 1.1.1 – 1.1.2 · November 29, 2026
- Grade 11 and 12 students have a Traditional strand or a Modern track (ACAD or TECH), chosen with a toggle when adding or editing a student.
- The Excel import asks for the Grade 11 and 12 track. With Modern, ABM, ASSH, BE, STEM and HUMSS become ACAD, and MAWD and ICT become TECH.
- Grade 7 to 10 students are saved as JHS. Levels can be written as plain numbers like 11 in the import file.
- Windows in-app updates now install. Before 1.1.2, the updater was stopped when the app closed, so the app stayed on the old version. Windows users on 1.1.1 or older must download 1.1.2 from the download page once and extract it over the old folder; later updates install from the app. If an update cannot replace the files, a message now says so.

### 1.1.0 · November 29, 2026
- Student reminders for 72, 48 and 24 hours before voting starts, plus an opening notice.
- Announced winners appear in the sign-in screen's results history and as an in-app results notice.
- Students running as candidates are blocked from voting in that season.
- Student dashboards focus on seasons that have candidates.

### 1.0.9 · November 27, 2026
- Season voter list shows password-email progress, the number remaining, and students without a valid school email.
- When the rolling 24-hour send limit pauses a large batch, a live countdown shows when organizers can continue. The next batch skips students already emailed.

### 1.0.7 – 1.0.8 · November 25, 2026
- Works on phones held sideways: the admin menu moves to the side, and dialogs and the photo cropper fit the screen. On the Students screen the search and filters scroll away with the list, so the students get the full height.
- The note about season passwords on the Students screen wraps instead of being cut off.
- The super admin can edit students. Student numbers and full names must be unique.
- New positions are created right in the Add candidate dialog.
- **Create voting season** is now a floating button that stays clear of the season list.

### 1.0.6 · November 25, 2026
- A student's sign-in opens only the season their password belongs to.
- Seasons with no candidates are deleted automatically when voting opens, and the season card warns about it beforehand.
- Students from past school years become inactive automatically. The Excel import updates returning students (same number, or same name with a new number) instead of skipping them.

### 1.0.4 – 1.0.5 · November 25, 2026
- The sign-in screen shows seasons **voting now** and **coming up**, with live countdowns.
- New calendar for season dates: pick the first and last day on one calendar, joined in blue. Days taken by another season are circled in red and cannot be picked.
- Seasons are locked once voting starts (no more editing an open season).

### 1.0.1 – 1.0.3 · November 25, 2026
- New app icon with the STI eVoter logo on Android and Windows.
- Fixed the Windows app closing right after it opens (1.0.1 only). Windows users on 1.0.1 must download again from the download page.
- The app version is shown at the bottom left of the sign-in screen.

### 1.0.0 · November 25, 2026
First public release.
- Students sign in with their student number and a per-season password, vote once per position, and see results after the tally.
- Admins manage seasons, candidates with photos, party lists with logos, students (with Excel import), voter lists and passwords, history and other admins.
- Season passwords can be emailed to students' school addresses.
- Light and dark mode.
- Self-update from the sign-in screen, and a download page for Android and Windows.
