// Version history shown on the download page. Newest first.
// Small fix releases are grouped with the version they came with. Keep in step with README.md.
window.EVOTER_HISTORY = [
  {
    versions: "2.0.9",
    date: "December 9, 2026",
    title: "Clearer voter lists and student filters",
    changes: [
      "The web activity log now counts up from seconds to minutes, hours and days instead of staying at 0 seconds ago.",
      "The Voters screen shows turnout and the password email and export tools side by side on wide screens. Filter voters by status, grade and section, sort them, and clear filters in one tap.",
      "Student Manager filters by school level, then grade, Senior High strand or track, tertiary course and section. Lists opened from a season can switch between the season audience and all students."
    ]
  },
  {
    versions: "2.0.7 – 2.0.8",
    date: "December 6, 2026",
    title: "Clearer season audience filters",
    changes: [
      "The audience form starts with All students or Choose levels, shows grades only under selected school levels, and places the audience filters on the right in wide or landscape forms.",
      "The web activity log preserves each row's age across refreshes, advances every second, and converts to minutes and hours. Web app files revalidate so browsers load the current fix.",
      "Narrow voters by school level, grade, SHS strand or track, tertiary course, and active student section."
    ]
  },
  {
    versions: "2.0.4 – 2.0.6",
    date: "December 5, 2026",
    title: "Try eVoter in your browser",
    changes: [
      "Open STI eVoter in a browser from the download page. iOS is listed as coming soon.",
      "Admin activity records successful sign-ins and sign-outs, identifies phone, web and PC clients, and shows a bold timestamp with a relative age.",
      "Super-admin usernames are blue text in the activity log. Candidate buttons now say Nominate.",
      "Admin activity descriptions now cover position, candidate, voter, season, history, student, program, club, party-list, and account changes. Regular admin names are green; super-admin names remain blue.",
      "Activity ages use server time and update each second. Activity rows identify this device versus other devices, and the Admin Activity Log button signals new actions by other admins."
    ]
  },
  {
    versions: "2.0.2 – 2.0.3",
    date: "December 4, 2026",
    title: "Flexible ballots and clearer admin tools",
    changes: [
      "Candidate cards now show a large image, name, motto and grade/section. Party-list controls sit beside position controls, with larger logos and stronger party colors.",
      "Position groups collapse from their header. Admins can allow multiple selections per position and set the maximum; students can tap a selected candidate again to unselect it before submitting.",
      "Season form errors appear beside the club field. Loading screens use skeleton placeholders and show connection errors with retry options.",
      "Student rows no longer fade in after loading. History removes finished seasons without voters or candidates and refreshes with admin data.",
      "Super-admin names use a rounded yellow label in the activity log; a red dot marks new log entries by other admins."
    ]
  },
  {
    versions: "2.0.1",
    date: "December 4, 2026",
    title: "Admin activity and candidate tools",
    changes: [
      "Review readable admin activity from the Admins screen, with super-admin actions highlighted.",
      "Browse activity in pages of 50 entries so the log stays responsive as it grows.",
      "Manage party lists and candidates together with colored sections, candidate photo cards, and collapsible positions.",
      "See live turnout for open seasons and validate ballot receipt reference numbers from the dashboard.",
      "Student lists opened from Voters stay focused on that season's grade levels; Student Manager supports filtering multiple grades."
    ]
  },
  {
    versions: "1.1.9 – 2.0.0",
    date: "December 3, 2026",
    title: "Simultaneous elections and candidate groups",
    changes: [
      "Voting seasons can run at the same time. The calendar marks shared dates more strongly when several seasons overlap.",
      "Students no longer see a live tally. Student home screens update automatically as voting opens or closes, while turnout and tallies stay in the admin area.",
      "Candidates are organized by position and party list on one screen. Add party lists, choose their colors and logos, add candidates, and edit candidate photos there.",
      "Save and load position sets on the device used to manage the election. Candidate search shows active students who are eligible for that season and have not voted in it.",
      "Voter and student records stay in one column at every window size. The Voters screen now links directly to Student Manager.",
      "Admins can review a log of changes. Season time selection flags invalid closing times on same-day elections, and sign out now asks for confirmation."
    ]
  },
  {
    versions: "1.1.8",
    date: "December 3, 2026",
    title: "Get your password",
    changes: [
      "Students can tap Get password on the sign-in screen, enter their student number and pick a season to have that season's password emailed to their school address.",
      "BSBA is now BSBAOM (Business Administration major in Operations Management), and BSAIS (Accounting Information System) is added."
    ]
  },
  {
    versions: "1.1.5 – 1.1.7",
    date: "December 2, 2026",
    title: "Ballot receipts and candidate cards",
    changes: [
      "After voting you get an official ballot receipt with your choices, the time cast and a reference number. Open it again from the home screen while voting is open.",
      "Tap a candidate to see a popup card with their photo, name, position, party list and motto.",
      "Admin screens and the season, candidate and student forms use two or three columns on wide windows and phones held sideways.",
      "Add a candidate's photo while adding the candidate.",
      "When candidates cannot vote, the voter count leaves them out; they are listed under a new Candidates category and can still get their password.",
      "Seasons that end with nobody voting are deleted automatically."
    ]
  },
  {
    versions: "1.1.4",
    date: "November 29, 2026",
    title: "Student name editing",
    changes: [
      "Editing an imported student puts the middle name in the Middle name field instead of First name.",
      "Clearer message when email sending is not set up on the server."
    ]
  },
  {
    versions: "1.1.3",
    date: "November 29, 2026",
    title: "Candidate voting option",
    changes: [
      "Organizers choose per season whether candidates can vote. By default, students running in a season cannot vote in it.",
      "The admin dashboard lists only seasons that have candidates."
    ]
  },
  {
    versions: "1.1.1 – 1.1.2",
    date: "November 29, 2026",
    title: "Senior high strands and tracks",
    changes: [
      "Grade 11 and 12 students get a Traditional strand or a Modern track (ACAD or TECH), picked with a toggle when adding a student.",
      "Excel import can convert strands to modern tracks: ABM, ASSH, BE, STEM and HUMSS become ACAD; MAWD and ICT become TECH.",
      "Grade 7 to 10 students are saved as JHS, and import files may write levels as plain numbers like 11.",
      "Windows: in-app updates now install. If you are on 1.1.1 or older, download this version here once and extract it over your old folder; later updates install from the app."
    ]
  },
  {
    versions: "1.1.0",
    date: "November 29, 2026",
    title: "Season reminders and public results",
    changes: [
      "Receive in-app reminders 72, 48 and 24 hours before voting starts, plus an announcement when voting opens.",
      "See finalized election results when they are announced, including from the sign-in screen history.",
      "Candidates cannot vote in the season they are running in.",
      "Student dashboards focus on seasons that have candidates."
    ]
  },
  {
    versions: "1.0.9",
    date: "November 27, 2026",
    title: "Season email progress",
    changes: [
      "Track emailed passwords and remaining students in the season voter list.",
      "A live countdown shows when the next Gmail batch can run after reaching the rolling 24-hour limit.",
      "Continue with students who have not received their password yet, without resending the previous batch."
    ]
  },
  {
    versions: "1.0.7 – 1.0.8",
    date: "November 25, 2026",
    title: "Landscape and student editing",
    changes: [
      "Works on phones held sideways, including a full-height student list.",
      "The super admin can edit student details. Student numbers and full names must be unique.",
      "Positions are created right in the Add candidate dialog, and Create voting season is a floating button."
    ]
  },
  {
    versions: "1.0.6",
    date: "November 25, 2026",
    title: "One season per sign-in",
    changes: [
      "Signing in opens only the season your password belongs to.",
      "Seasons with no candidates are removed automatically when voting opens.",
      "Students from past school years are updated when they are added again for the new school year."
    ]
  },
  {
    versions: "1.0.4 – 1.0.5",
    date: "November 25, 2026",
    title: "Seasons on the sign-in screen",
    changes: [
      "See seasons voting now and coming up on the sign-in screen, with live countdowns.",
      "New calendar for season dates: the chosen days are joined in blue, and days taken by another season are circled in red.",
      "Seasons are locked once voting starts."
    ]
  },
  {
    versions: "1.0.1 – 1.0.3",
    date: "November 25, 2026",
    title: "Minor fixes",
    minor: true,
    changes: [
      "New app icon with the STI eVoter logo.",
      "Fixed the Windows app closing right after it opens. If you installed 1.0.1 on Windows, download the app again.",
      "The app version is shown on the sign-in screen."
    ]
  },
  {
    versions: "1.0.0",
    date: "November 25, 2026",
    title: "First release",
    changes: [
      "Sign in with your student number and season password, vote once per position, and see the results after the tally.",
      "Season passwords can be emailed to your school address.",
      "Light and dark mode, and updates from inside the app."
    ]
  }
];

(function () {
  var list = document.getElementById("history-list");
  if (!list || !window.EVOTER_HISTORY) return;

  window.EVOTER_HISTORY.forEach(function (entry, i) {
    var item = document.createElement("details");
    item.className = "release";
    if (i === 0) item.open = true;

    var summary = document.createElement("summary");
    var version = document.createElement("span");
    version.className = "release-version";
    version.textContent = entry.versions;
    var title = document.createElement("span");
    title.className = "release-title";
    title.textContent = entry.title;
    summary.appendChild(version);
    summary.appendChild(title);
    if (i === 0 || entry.minor) {
      var tag = document.createElement("span");
      tag.className = "release-tag" + (i === 0 ? " latest" : "");
      tag.textContent = i === 0 ? "Latest" : "Fixes";
      summary.appendChild(tag);
    }
    var date = document.createElement("span");
    date.className = "release-date";
    date.textContent = entry.date;
    summary.appendChild(date);
    item.appendChild(summary);

    var ul = document.createElement("ul");
    entry.changes.forEach(function (text) {
      var li = document.createElement("li");
      li.textContent = text;
      ul.appendChild(li);
    });
    item.appendChild(ul);
    list.appendChild(item);
  });
})();
