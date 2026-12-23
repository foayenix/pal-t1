import { gym, spots, type Machine } from "./gym.ts";
import { escape, page, type Publisher } from "./page.ts";

/** Where people get the app. Without any, the page looks for testers. */
export type Stores = { play?: string; apple?: string };

type Site = { publisher: Publisher; stores?: Stores; origin: string };

const title = "Point and Lift: a gym plan that explains the machines";
const description =
  "Take a photo of a machine and learn how to use it. Get a plan for your training days that says when to add weight, and see your year in photos.";

/**
 * What the app itself says for the week below, on a Tuesday after 26 weeks of
 * made-up training. The app's test/screens/website_test.dart compares them.
 */
const answers: Record<Machine, { fits: boolean; label: string; exercise?: string; goal: string; load?: string; why: string }> = {
  leg_press: {
    fits: false,
    label: "Not for today",
    goal: "3 sets of 8 to 12 reps",
    why: "It trains quads and glutes. Your plan does that on Thursday, in Legs + Glutes + Core.",
  },
  dumbbells: {
    fits: true,
    label: "In today's workout",
    exercise: "Dumbbell Curl",
    goal: "4 sets of 10 to 20 reps",
    load: "6 kg",
    why: "You got 15, 15, 15, 15. The next step up is 33% heavier, so build to 20 reps first.",
  },
  lat_pulldown: {
    fits: true,
    label: "In today's workout",
    goal: "3 sets of 8 to 12 reps",
    load: "50 kg",
    why: "Every set reached 12 and felt easy at 45 kg. Up to 50 kg, back to 8 reps or more.",
  },
  squat_rack: {
    fits: true,
    label: "Fits today",
    exercise: "Inverted Row",
    goal: "3 sets of 8 to 15 reps",
    why: "It trains upper back and lats, which you train today.",
  },
};

const first: Machine = "lat_pulldown";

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

const next = [
  {
    lift: "Lat Pulldown",
    from: "45",
    to: "50 kg",
    why: "Every set reached 12 and felt easy at 45 kg. Up to 50 kg, back to 8 reps or more.",
  },
  {
    lift: "Dumbbell Curl",
    from: "15",
    to: "20 reps",
    why: "You got 15, 15, 15, 15. The next step up is 33% heavier, so build to 20 reps first.",
  },
  {
    lift: "Seated Cable Row",
    from: "47.5",
    to: "42.5 kg",
    why: "Three sessions at 47.5 kg without an extra rep. Down to 42.5 kg, then build back up past it.",
  },
];

function mailTo(email: string, subject: string, lines: string[]): string {
  const text = lines.join("\r\n");
  return escape(`mailto:${email}?subject=${encodeURIComponent(subject)}&body=${encodeURIComponent(text)}`);
}

function hero(live: boolean): string {
  const machines = Object.keys(spots) as Machine[];
  const place = (machine: Machine) => {
    const { x, y, w, h } = spots[machine];
    return `--x:${x}%;--y:${y}%;--w:${w}%;--h:${h}%`;
  };
  return `<section class="hero">
<div class="wall" aria-hidden="true"></div>
<div class="wrap">
<div class="say">
<h1>Point at a machine.<br>Know what to lift.</h1>
<p>Take a photo of a machine. Point and Lift, PAL for short, says what it is, shows you how to use it and where it fits in today's workout.</p>
<p class="acts"><a class="button dark" href="#get">${live ? "Get the app" : "Become a tester"}</a> <a class="quiet" href="#how">How it works</a></p>
</div>
<div class="answers" aria-live="polite">
<p class="day">An example day: Back + Arms</p>
${machines
  .map((machine) => {
    const { fits, label, exercise, goal, load, why } = answers[machine];
    return `<div class="answer${fits ? " fits" : ""}${machine === first ? " on" : ""}" data-for="${machine}">
<p class="label">${label}</p>
<p class="name">${spots[machine].name}</p>
${exercise ? `<p class="exercise">${exercise}</p>` : ""}
<p class="goal"><span>${goal}</span>${load ? `<strong>${load}</strong>` : ""}</p>
<p>${why}</p>
</div>`;
  })
  .join("\n")}
</div>
</div>
<div class="scene">
<div class="view">
<div class="stage" style="${place(first)}">
${gym()}
<div class="frame" aria-hidden="true">${'<svg viewBox="0 0 48 48"><path d="M4 44V18A14 14 0 0 1 18 4H44"/></svg>'.repeat(4)}</div>
${machines
  .map(
    (machine) =>
      `<button type="button" class="spot" data-spot="${machine}" style="${place(machine)}" aria-pressed="${machine === first}"><span>${spots[machine].name}</span></button>`,
  )
  .join("\n")}
</div>
</div>
</div>
</section>`;
}

const how = `<section id="how" class="how">
<div class="wrap">
<div>
<h2>Then it shows you how</h2>
<p>How to set the machine up, what to watch out for, and every step of the lift. Most lifts have a drawing of the start and the end.</p>
<dl>
<div><dt>47</dt><dd>kinds of equipment, from dumbbells to the hack squat machine</dd></div>
<div><dt>113</dt><dd>exercises with their steps, common mistakes and where you should feel them</dd></div>
</dl>
<p>Not sure what it sees? Then it shows what it could be, and you choose. No signal in the basement? Pick the machine from a list. AI can be wrong, so check that the name fits before you load weight.</p>
</div>
<div class="phone"><img src="/img/machine.webp" width="780" height="1688" alt="The app's page for the lat pulldown: today's sets and weight, how to set it up, a warning, and two drawings of the lift"></div>
</div>
</section>`;

const plan = `<section id="week" class="plan">
<div class="wrap">
<h2>Say what each day is for. PAL fills it in.</h2>
<div class="two">
<p>Arms on two days? Then your triceps get Monday and your biceps get Tuesday, with your back. Two days in a row for the same muscles? PAL tells you.</p>
<p>Compound lifts, which train several muscles at once, come first while you are fresh. Machine taken? Swap it for a lift that trains the same.</p>
</div>
</div>
<ol class="week">
${week
  .map(
    ({ day, name, lifts, note }) => `<li>
<p class="day">${day}</p>
<h3>${name}</h3>
<ul>
${lifts
  .map((lift) => {
    const [text = "", sets = ""] = lift.replace("*", "").split("|");
    return `<li${lift.startsWith("*") ? ' class="compound"' : ""}><span>${text}</span> <span>${sets}</span></li>`;
  })
  .join("\n")}
</ul>
${note ? `<p>${note}</p>` : ""}
</li>`,
  )
  .join("\n")}
</ol>
<p class="wrap small"><i class="plate"></i> marks a compound lift. This is the week PAL makes for someone with a full gym and an hour a day.</p>
</section>`;

const progress = `<section class="next">
<div class="wrap">
<div>
<h2>It says when to add weight, and why</h2>
<p>Log your sets with one hand. PAL works out the next weight and the next reps from what you did.</p>
<ul>
${next
  .map(
    ({ lift, from, to, why }) => `<li>
<p class="lift">${lift}</p>
<p class="change">${from} <svg viewBox="0 0 24 24" role="img" aria-label="to"><path d="M4 12h15M13 6l6 6-6 6"/></svg> <strong>${to}</strong></p>
<p>${why}</p>
</li>`,
  )
  .join("\n")}
</ul>
</div>
<div class="phone"><img src="/img/workout.webp" width="780" height="1688" alt="The app during a workout: lat pulldown, 50 kg, 8 reps, with the reason for the new weight" loading="lazy"></div>
</div>
</section>`;

const year = `<section id="year" class="year">
<div class="wrap">
<div>
<h2>Same spot, same pose, a year later</h2>
<p>An outline on the camera helps you stand in the same place every time. Slide between then and now, or play the whole year.</p>
</div>
<figure>
<div class="slider">
<img src="/img/then.svg" width="600" height="800" alt="Drawing of a person from behind, at the start of the year" loading="lazy">
<img class="now" src="/img/now.svg" width="600" height="800" alt="The same person a year later, broader in the back, shoulders and arms" loading="lazy">
<span>Then</span><span>Now</span>
<input type="range" id="slide" min="0" max="100" value="50" aria-label="Slide between then and now">
<svg class="handle" viewBox="0 0 48 48" aria-hidden="true"><path d="M19 16l-8 8 8 8M29 16l8 8-8 8"/></svg>
</div>
<figcaption>A drawing, not a promise.</figcaption>
</figure>
<div>
<p>Photos never set your weights. After four weeks you can compare them, by yourself or with AI. After eight, PAL can suggest more sets where an area stays behind:</p>
<blockquote>
<h3>Machine Lateral Raise</h3>
<p><strong>3 sets now, 5 from the next workout on</strong></p>
<p>Your shoulders look the same after 8 weeks and get 11.5 sets a week. Two more sets of Machine Lateral Raise on Friday make it 13.5.</p>
</blockquote>
<p>You say yes or no to every change.</p>
</div>
</div>
</section>`;

const privacy = `<section class="private">
<div class="wrap">
<h2>PAL sends nothing unless you ask it to</h2>
<div class="three">
<div><h3>Stays on your phone</h3><p>Your plan, your workouts, your body weight and your progress photos. There is no account.</p></div>
<div><h3>Leaves it when you ask</h3><p>A photo of a machine when you scan it, and progress photos if you want AI to compare them. They go through our server to Anthropic, the company behind that AI. PAL asks for your permission before the first one.</p></div>
<div><h3>Does not happen</h3><p>Ads, tracking, selling data. This website sets no cookies and counts no visitors either.</p></div>
</div>
<p><a href="/privacy">Read the privacy policy</a></p>
</div>
</section>`;

function testers({ email }: Publisher): string {
  const join = mailTo(email, "I want to test Point and Lift", [
    "Hi, I would like to test Point and Lift.",
    "",
    "The Google account on my phone, if it is not the address I write from:",
    "",
    "My phone:",
    "",
  ]);
  const later = mailTo(email, "Tell me when Point and Lift is on iPhone", ["Please write to me when the iPhone version is there."]);
  return `<section id="get" class="get">
<div class="wrap">
<div>
<h2>Try it before it is in the stores</h2>
<p>We are looking for people who lift, have an Android phone and say so when something annoys them. The test costs nothing. You have to be 18 or older.</p>
<p class="acts"><a class="button dark" href="${join}">Write to us</a> <button type="button" class="button clear" id="copy" data-text="${escape(email)}" hidden>Copy the address</button></p>
<p class="address">${escape(email)}</p>
</div>
<ol>
<li><strong>Write from the Google account on your phone.</strong> Google needs that address to let you in.</li>
<li><strong>Get a link.</strong> It installs the test version from Google Play.</li>
<li><strong>Train with it, and stay in the test for at least 14 days.</strong> Tell us what went wrong.</li>
</ol>
<p class="small">We put your address on the list of testers at Google Play, ask you how it went, and delete it when the test is over. On an iPhone? That version comes later. <a href="${later}">Ask us to tell you when</a>.</p>
</div>
</section>`;
}

function download({ play, apple }: Stores): string {
  return `<section id="get" class="get">
<div class="wrap">
<div>
<h2>Make your first plan today</h2>
<p>Say which days you train and what each day is for. You have to be 18 or older.</p>
<p class="acts">${play ? `<a class="button dark" href="${escape(play)}">Get it on Google Play</a>` : ""} ${apple ? `<a class="button dark" href="${escape(apple)}">Download on the App Store</a>` : ""}</p>
</div>
</div>
</section>`;
}

function questions(live: boolean, email: string): string {
  const items: [string, string][] = [
    ...(live
      ? []
      : ([
          ["When will it be in the stores?", "After the test, on Google Play first. iPhone comes later."],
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
    ["Something else?", `Write to <a href="mailto:${escape(email)}">${escape(email)}</a>.`],
  ];
  return `<section id="questions" class="questions">
<div class="wrap">
<h2>Questions</h2>
<div>
${items.map(([question, answer]) => `<details><summary>${question}</summary><p>${answer}</p></details>`).join("\n")}
</div>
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
    menu: '<nav aria-label="On this page"><a href="#how">Machines</a> <a href="#week">Your week</a> <a href="#year">Your year</a> <a href="#questions">Questions</a></nav>',
    body: [
      hero(live),
      how,
      plan,
      progress,
      year,
      privacy,
      live ? download(stores) : testers(publisher),
      questions(live, publisher.email),
    ]
      .join("\n")
      // Like in the app, a weight and its unit stay on one line.
      .replace(/(\d) kg/g, "$1\u00a0kg"),
  });
}
