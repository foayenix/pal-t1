import { escape, page, written, type Publisher } from "./page.ts";
import pulldown from "./pulldown.json" with { type: "json" };

/** Where people get the app. Without a store the page looks for testers, on iPhone with the public link from TestFlight. */
export type Stores = { play?: string; apple?: string; testflight?: string };

type Site = { publisher: Publisher; stores?: Stores; origin: string };

const title = "Point and Lift (PAL) tells you what to lift";
const description =
  "PAL remembers what you lifted last time and tells you which weight to pick today. Point your phone at a machine and it shows you how to use it.";

/**
 * What the app says about the machines in the picture, from left to right, on
 * a Tuesday after 26 weeks of made-up training. The app's
 * test/screens/website_test.dart compares these, and the week below.
 */
const machines: Record<string, { name: string; label: string; exercise?: string; goal?: string; load?: string; why: string }> = {
  lat_pulldown: {
    name: "Lat pulldown",
    label: "In today's workout",
    goal: "3 sets of 8 to 12 reps",
    load: "50 kg",
    why: "Every set reached 12 and felt easy at 45 kg. Up to 50 kg, back to 8 reps or more.",
  },
  dumbbells: {
    name: "Dumbbells",
    label: "In today's workout",
    exercise: "Dumbbell Curl",
    goal: "4 sets of 10 to 20 reps",
    load: "6 kg",
    why: "You got 15, 15, 15, 15. The next step up is 33% heavier, so build to 20 reps first.",
  },
  leg_press: {
    name: "Leg press",
    label: "Not for today",
    why: "It trains quads and glutes. Your plan does that on Thursday, in Legs + Glutes + Core.",
  },
  squat_rack: {
    name: "Squat rack",
    label: "Fits today",
    exercise: "Inverted Row",
    goal: "3 sets of 8 to 15 reps",
    why: "It trains upper back and lats, which you train today.",
  },
};

/** The plan the app makes for these four days. A star marks a compound lift. */
const week = [
  {
    day: "Monday",
    name: "Arms + Shoulders",
    lifts: [
      "*Close-grip Bench Press|3 × 6 to 10",
      "*Barbell Overhead Press|3 × 6 to 10",
      "Triceps Pushdown|3 × 10 to 15",
      "Barbell Curl|3 × 10 to 15",
      "Cable Overhead Extension|2 × 10 to 15",
      "Dumbbell Lateral Raise|3 × 10 to 15",
      "Face Pull|3 × 10 to 15",
    ],
    note: "More triceps than biceps here. Your biceps get their main work on Tuesday, with your back.",
  },
  {
    day: "Tuesday",
    name: "Back + Arms",
    lifts: [
      "*Lat Pulldown|3 × 8 to 12",
      "*Seated Cable Row|4 × 8 to 12",
      "*Barbell Row|3 × 6 to 10",
      "Back Extension|3 × 10 to 15",
      "Dumbbell Shrug|3 × 10 to 15",
      "Dumbbell Curl|4 × 10 to 15",
    ],
    note: "More biceps than triceps here. Your triceps get their main work on Monday.",
  },
  {
    day: "Thursday",
    name: "Legs + Glutes + Core",
    lifts: [
      "*Barbell Back Squat|3 × 6 to 10",
      "*Romanian Deadlift|3 × 6 to 10",
      "*Bulgarian Split Squat|3 × 8 to 12",
      "Seated Leg Curl|3 × 10 to 15",
      "Standing Calf Raise|3 × 10 to 15",
      "Cable Crunch|4 × 10 to 15",
    ],
  },
  {
    day: "Friday",
    name: "Chest + Shoulders",
    lifts: [
      "*Barbell Bench Press|3 × 6 to 10",
      "*Incline Dumbbell Press|3 × 8 to 12",
      "Cable Fly|3 × 10 to 15",
      "Cable Lateral Raise|4 × 10 to 15",
      "Reverse Pec Deck|4 × 10 to 15",
      "Machine Lateral Raise|3 × 10 to 15",
    ],
  },
];

/** The stack goes up in steps of 5 kg. The first plate has the number 0 here. */
const plates = Array.from({ length: 20 }, (_, i) => (i + 1) * 5);
const plateOf = (kg: number) => kg / 5 - 1;

const lastTime = pulldown.log.at(-2)!;

/** The headline and the reason for every answer to "Where would your pin go?" */
const answers = Object.fromEntries(
  pulldown.answers.map(({ reps, felt, kg, why }) => {
    const say = kg > lastTime.kg ? "Move the pin to" : kg < lastTime.kg ? "Drop the pin to" : "Leave the pin at";
    return [`${reps} ${felt}`, { say, kg, why }];
  }),
);
const asked = { reps: pulldown.max, felt: "easy" };
const shown = answers[`${asked.reps} ${asked.felt}`]!;

function opening(live: boolean): string {
  const reps = [...new Set(pulldown.answers.map((answer) => answer.reps))];
  return `<section class="open" style="--at:${plateOf(shown.kg)}">
<div class="steel" aria-hidden="true">
<ol>${plates.map((kg, i) => `<li style="--i:${i}"${kg === shown.kg ? ' class="on"' : ""}>${kg}</li>`).join("")}</ol>
<img class="pin" src="/img/pin.webp" width="2112" height="1232" alt="">
</div>
<div class="say">
<h1><span id="say">${shown.say}</span> <span id="kg">${shown.kg}.</span></h1>
<p>PAL, short for Point and Lift, remembers your last workout and tells you what to lift today. Point your phone at a machine and it shows you how to use it, too.</p>
<a class="button" href="#get">${live ? "Get the app" : "Become a tester"}</a>
</div>
<form class="try" id="try" data-answers="${escape(JSON.stringify(answers))}">
<h2>Where would your pin go?</h2>
<p>Say it was ${lastTime.kg} kg on the lat pulldown last Tuesday: ${pulldown.sets} sets, with ${pulldown.min} to ${pulldown.max} reps as the goal. How did it go?</p>
<noscript><p><strong>${asked.reps} reps in every set, and it felt easy.</strong></p></noscript>
<fieldset class="reps scripted">
<legend>Reps in every set</legend>
${reps
  .map(
    (count) =>
      `<label><input type="radio" name="reps" value="${count}"${count === asked.reps ? " checked" : ""}><span>${count}</span></label>`,
  )
  .join("\n")}
</fieldset>
<fieldset class="felt scripted">
<legend>How it felt</legend>
${pulldown.felt
  .map(
    ({ id, label, detail }) =>
      `<label><input type="radio" name="felt" value="${id}"${id === asked.felt ? " checked" : ""}><span><strong>${label}</strong> <span>${detail}</span></span></label>`,
  )
  .join("\n")}
</fieldset>
<output for="try"><strong id="answer">${shown.say} ${shown.kg} kg.</strong> <span id="why">${shown.why}</span></output>
<p class="small">A made-up workout. The rule is the one in the app.</p>
</form>
</section>`;
}

const point = `<section class="point">
<div class="head">
<h2>First, show it the machine</h2>
<p>Take a photo. PAL says what it is and whether it fits today's workout. When it isn't sure, it shows what it could be, and you choose.</p>
</div>
<div class="floor" tabindex="0" role="group" aria-label="Four machines and what PAL says about them">
<div class="row">
<img src="/img/machines.webp" width="3000" height="780" alt="A lat pulldown, a rack of dumbbells, a leg press and a squat rack next to each other" loading="lazy">
<svg class="frame" viewBox="0 0 100 100" preserveAspectRatio="none" aria-hidden="true"><path d="M0 16V0H16M84 0H100V16M100 84V100H84M16 100H0V84"/></svg>
<ul>
${Object.values(machines)
  .map(
    ({ name, label, exercise, goal, load, why }) => `<li>
<h3>${name}</h3>
<p class="fit">${label}</p>
${goal ? `<p class="goal">${exercise ? `${exercise}, ` : ""}${goal}${load ? ` <strong>at ${load}</strong>` : ""}</p>` : ""}
<p>${why}</p>
</li>`,
  )
  .join("\n")}
</ul>
</div>
</div>
<p class="small">What PAL answers on an example Tuesday, when the plan says back and arms.</p>
</section>`;

const how = `<section class="how">
<div>
<h2>Then it shows you how</h2>
<p>PAL knows 47 kinds of equipment and 113 exercises. No signal in the basement? Pick the machine from a list.</p>
<p>AI can be wrong, so check that the name fits before you load weight.</p>
</div>
<div class="screen">
<img src="/img/app-machine.webp" width="780" height="1640" alt="The app's page for the lat pulldown: today's sets and weight, how to set it up, a warning and two drawings of the lift" loading="lazy">
<ul>
<li style="--y:22.6%">Today's weight, and why</li>
<li style="--y:49.9%">Where the pads go, before you sit down</li>
<li style="--y:64.3%">What people get wrong</li>
<li style="--y:86.5%">The start and the end, drawn</li>
</ul>
</div>
</section>`;

const plan = `<section class="week" id="week">
<div class="head">
<h2>Say what each day is for. PAL loads it.</h2>
<p>Big plates are compound lifts: they train several muscles at once, so they come first, while you are fresh. Small plates train one muscle at a time.</p>
</div>
<ol>
${week
  .map(({ day, name, lifts, note }) => {
    const big = lifts.filter((lift) => lift.startsWith("*")).length;
    const small = lifts.length - big;
    return `<li>
<div class="day"><h3>${day}</h3><p>${name}</p></div>
<img src="/img/bar-${big}-${small}.webp" width="826" height="602" alt="A bar with ${big} big and ${small} small plates" loading="lazy">
<div class="lifts">
<ul>
${lifts
  .map((lift) => {
    const [text = "", sets = ""] = lift.replace("*", "").split("|");
    const compound = lift.startsWith("*");
    return `<li${compound ? ' class="compound"' : ""}><span>${text}${compound ? '<span class="unseen"> (compound)</span>' : ""}</span> <span>${sets}</span></li>`;
  })
  .join("\n")}
</ul>
${note ? `<p>${note}</p>` : ""}
</div>
</li>`;
  })
  .join("\n")}
</ol>
<p class="small">The week PAL makes for someone with a full gym and an hour a day. Machine taken? Swap it for a lift that trains the same.</p>
</section>`;

/** Half a year of one lift. Every dot sits on its date and at its weight. */
function halfYear(): string {
  const { log } = pulldown;
  const times = log.map(({ date }) => Date.parse(date));
  const [start, end] = [times[0]!, times.at(-1)!];
  const x = (date: string) => (((Date.parse(date) - start) / (end - start)) * 100).toFixed(2);
  const levels = [...new Set(log.map(({ kg }) => kg))].sort((a, b) => b - a);
  const y = (kg: number) => (((levels.indexOf(kg) + 0.5) / levels.length) * 100).toFixed(2);
  const today = log.at(-1)!;
  const moves = log.filter(({ kg }, i) => kg !== log[i - 1]?.kg).map(({ kg }) => kg);
  const months = log.filter(({ date }, i) => date.slice(0, 7) !== log[i - 1]?.date.slice(0, 7));
  const day = (date: string) => written(date, { day: "numeric", month: "long" });
  /** What the app said that day, without what comes after the comma. */
  const note = (date: string, row: number) =>
    `<li style="--x:${x(date)}%;--y:${y(row)}%"><strong>${day(date)}.</strong> ${log.find((entry) => entry.date === date)!.why.split(",")[0]}.</li>`;
  return `<section class="path">
<div class="head">
<h2><span>Up when you're ready.</span> <span>Down when you're stuck.</span></h2>
<p>Half a year of lat pulldowns, one dot for every Tuesday. PAL moved the pin up four times and down twice, and said why each time.</p>
</div>
<figure>
<div class="plot" style="--levels:${levels.length}">
<ol class="levels" aria-hidden="true">${levels.map((kg) => `<li>${kg}</li>`).join("")}</ol>
<div class="area" role="img" aria-label="The weight on the lat pulldown from September to March: ${moves.slice(0, -1).join(", ")} and today ${today.kg} kilograms">
<svg viewBox="0 0 100 100" preserveAspectRatio="none"><path d="M${log.map(({ date, kg }) => `${x(date)} ${y(kg)}`).join("L")}"/></svg>
${log
  .map((entry) => {
    const what = `${day(entry.date)}: ${entry.kg} kg${entry.reps ? `, ${entry.reps.join(", ")} reps` : ""}`;
    return `<i${entry === today ? ' class="now"' : ""} style="--x:${x(entry.date)}%;--y:${y(entry.kg)}%" title="${what}"></i>`;
  })
  .join("\n")}
</div>
<ol class="months" aria-hidden="true">${months.map(({ date }) => `<li style="--x:${x(date)}%">${written(date, { month: "short" })}</li>`).join("")}</ol>
<ul class="notes">
${note("2026-11-10", 55)}
${note("2027-01-05", 45)}
<li style="--y:${y(55)}%"><strong>Today.</strong> ${today.kg} kg.</li>
</ul>
</div>
<figcaption class="small">A made-up person, the app's real rule. Two Tuesdays are missing. That happens.</figcaption>
</figure>
</section>`;
}

const year = `<section class="year" id="year">
<div class="head">
<h2>Same spot, same pose, a year later</h2>
<p>An outline on the camera helps you stand in the same place every time. Slide between then and now, or play the whole year.</p>
</div>
<div class="screens" tabindex="0" role="group" aria-label="Three screens of the app">
<img src="/img/app-camera.webp" width="780" height="1702" alt="The app's camera with an outline to line up with your last photo" loading="lazy">
<img src="/img/app-photos.webp" width="780" height="1702" alt="Two photos under a slider, ten months apart" loading="lazy">
<img src="/img/app-check-in.webp" width="780" height="1702" alt="The app suggests two more sets of Machine Lateral Raise, with the reason, and asks yes or no" loading="lazy">
</div>
<div class="under">
<p class="small">Screens from the app, with drawings in place of a person.</p>
<p>Photos never set your weights. After four weeks you can compare them, by yourself or with AI. After eight, PAL can suggest more sets where an area stays behind. You say yes or no to every change.</p>
</div>
</section>`;

const privacy = `<section class="private">
<h2>PAL sends nothing unless you ask it to</h2>
<dl>
<div><dt>Stays on your phone</dt><dd>Your plan, your workouts, your body weight and your progress photos. There is no account.</dd></div>
<div><dt>Leaves it when you ask</dt><dd>A photo of a machine when you scan it, and progress photos if you want AI to compare them. They go through our server to Anthropic, the company behind that AI. PAL asks for your permission before the first one.</dd></div>
<div><dt>Does not happen</dt><dd>Ads, tracking, selling data. This website sets no cookies and counts no visitors either.</dd></div>
</dl>
<p><a href="/privacy">Read the privacy policy</a></p>
</section>`;

function mailTo(email: string, subject: string, lines: string[]): string {
  const text = lines.join("\r\n");
  return escape(`mailto:${email}?subject=${encodeURIComponent(subject)}&body=${encodeURIComponent(text)}`);
}

function testers({ email }: Publisher, testflight?: string): string {
  const join =
    email &&
    mailTo(email, "I want to test Point and Lift", [
      "Hi, I would like to test Point and Lift.",
      "",
      "The Google account on my phone, if it is not the address I write from:",
      "",
      "My phone:",
      "",
    ]);
  if (testflight) {
    return `<section class="get" id="get">
<h2>Try it before it is in the stores</h2>
<div>
<p>We are looking for people who lift, have an iPhone and say so when something annoys them. The test costs nothing. You have to be 18&nbsp;or&nbsp;older.</p>
<p class="acts"><a class="button" href="${escape(testflight)}">Test it on your iPhone</a></p>
</div>
<ol>
<li><strong>Tap the button on your iPhone.</strong> It leads to TestFlight, Apple&rsquo;s free app for test versions.</li>
<li><strong>Install Point and Lift there.</strong> New versions arrive in TestFlight too.</li>
<li><strong>Train with it.</strong> When something goes wrong, take a picture of the screen and send it to us from TestFlight.</li>
</ol>
<p class="small">On Android? ${join ? `<a href="${join}">Write to us</a> from the Google account on your phone.` : "That test comes later."}</p>
</section>`;
  }
  if (!email || !join) {
    return `<section class="get" id="get">
<h2>Try it before it is in the stores</h2>
<div>
<p>Soon we will look for people who lift, have an Android phone and say so when something annoys them. You cannot sign up yet. How to do that will be here.</p>
</div>
</section>`;
  }
  const later = mailTo(email, "Tell me when Point and Lift is on iPhone", ["Please write to me when the iPhone version is there."]);
  return `<section class="get" id="get">
<h2>Try it before it is in the stores</h2>
<div>
<p>We are looking for people who lift, have an Android phone and say so when something annoys them. The test costs nothing. You have to be 18&nbsp;or&nbsp;older.</p>
<p class="acts"><a class="button" href="${join}">Write to us</a> <button type="button" class="button clear" id="copy" data-text="${escape(email)}" hidden>Copy the address</button></p>
<p class="address">${escape(email)}</p>
</div>
<ol>
<li><strong>Write from the Google account on your phone.</strong> Google needs that address to let you in.</li>
<li><strong>Get a link.</strong> It installs the test version from Google Play.</li>
<li><strong>Train with it, and stay in the test for at least 14 days.</strong> Tell us what went wrong.</li>
</ol>
<p class="small">We put your address on the list of testers at Google Play, ask you how it went, and delete it when the test is over. On an iPhone? That version comes later. <a href="${later}">Ask us to tell you when</a>.</p>
</section>`;
}

function download({ play, apple }: Stores): string {
  return `<section class="get" id="get">
<h2>Make your first plan today</h2>
<div>
<p>Say which days you train and what each day is for. You have to be 18&nbsp;or&nbsp;older.</p>
<p class="acts">${play ? `<a class="button" href="${escape(play)}">Get it on Google Play</a>` : ""} ${apple ? `<a class="button" href="${escape(apple)}">Download on the App Store</a>` : ""}</p>
</div>
</section>`;
}

function questions(live: boolean, email?: string, testflight?: string): string {
  const items: [string, string][] = [
    ...(live
      ? []
      : ([
          ["When will it be in the stores?", testflight ? "After the test." : "After the test, on Google Play first. iPhone comes later."],
        ] as [string, string][])),
    [
      "Can the scanner get a machine wrong?",
      "Yes. That is why PAL asks whether the name fits before it shows you anything. If it does not, pick the right one from the list.",
    ],
    ["Does it work without a connection?", "Yes, everything but scanning and the AI comparison."],
    ["Do I need a full gym?", "No. Tell PAL what you have, even if it is one pair of dumbbells, and it plans with that."],
    ["Kilograms or pounds?", "Either. You can switch under You."],
    [
      "How do I move to a new phone?",
      "Under You, save a backup. It is one file with your plan, your log and your photos. Restore it on the new phone.",
    ],
    [
      "How do I delete everything?",
      "Under You, tap Delete everything, or remove the app. We have no copy. A backup that you or your phone made stays until you delete it.",
    ],
    ["Is this medical advice?", "No. Ask your doctor first if you are pregnant, injured or have a health problem."],
    ...(email
      ? ([["Something else?", `Write to <a href="mailto:${escape(email)}">${escape(email)}</a>.`]] as [string, string][])
      : []),
  ];
  return `<section class="questions" id="questions">
<h2>Questions</h2>
<div>
${items.map(([question, answer]) => `<details><summary>${question}</summary><p>${answer}</p></details>`).join("\n")}
</div>
</section>`;
}

export function homePage({ publisher, stores = {}, origin }: Site): string {
  const live = Boolean(stores.play ?? stores.apple);
  return page({
    title,
    description,
    origin,
    publisher,
    menu: '<nav aria-label="On this page"><a href="#week">Your week</a> <a href="#year">Your year</a> <a href="#questions">Questions</a></nav>',
    early: ["/img/plates.webp", "/img/pin.webp"],
    body: [
      opening(live),
      point,
      how,
      plan,
      halfYear(),
      year,
      privacy,
      live ? download(stores) : testers(publisher, stores.testflight),
      questions(live, publisher.email, stores.testflight),
    ].join("\n"),
  });
}
