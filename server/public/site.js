/* The page works without this. It moves the pin, lets the camera frame follow
   you and adds the copy button. */

const form = document.getElementById("try");
if (form) {
  const answers = JSON.parse(form.dataset.answers);
  const open = document.querySelector(".open");
  const steel = open.querySelector(".steel");
  const pin = steel.querySelector(".pin");
  const plates = [...steel.querySelectorAll("li")];
  const say = document.getElementById("say");
  const calm = matchMedia("(prefers-reduced-motion: reduce)");
  const wide = matchMedia("(min-width: 56.25em)");
  let at = plates.findIndex((plate) => plate.classList.contains("on"));
  let way;
  let rep;

  /** Pulls the pin out, takes it to another plate and pushes it in. */
  async function carry(to) {
    const step = plates[0].offsetHeight;
    const out = -0.75 * step;
    const down = (to - at) * step;
    way = pin.animate(
      [
        { transform: "none", easing: "cubic-bezier(.5,0,.75,0)" },
        { transform: `translateX(${out}px)`, offset: 0.26, easing: "cubic-bezier(.45,0,.25,1)" },
        { transform: `translate(${out}px, ${down}px)`, offset: 0.76, easing: "cubic-bezier(.25,1,.5,1)" },
        { transform: `translateY(${down}px)` },
      ],
      { duration: 820 },
    );
    await way.finished;
  }

  async function move(to) {
    way?.cancel();
    clearTimeout(rep);
    steel.classList.remove("lift");
    try {
      if (to !== at && !calm.matches) await carry(to);
    } catch {
      return; // The next answer came first.
    }
    at = to;
    open.style.setProperty("--at", to);
    plates.forEach((plate, i) => {
      plate.classList.toggle("on", i === to);
      plate.classList.toggle("up", i <= to);
    });
    if (calm.matches) return;
    // One rep with that weight.
    steel.classList.add("lift");
    rep = setTimeout(() => steel.classList.remove("lift"), 980);
  }

  /** Some headlines are longer. They all end where the plate begins. */
  function fit() {
    say.style.fontSize = "";
    if (!wide.matches) return;
    const room = say.closest(".say").getBoundingClientRect().right - say.getBoundingClientRect().left;
    say.style.fontSize = `${Math.min(1, (room - 6) / say.offsetWidth)}em`;
  }

  function answer() {
    const given = new FormData(form);
    const { say: words, kg, why } = answers[`${given.get("reps")} ${given.get("felt")}`];
    say.textContent = words;
    document.getElementById("kg").textContent = `${kg}.`;
    document.getElementById("answer").textContent = `${words} ${kg}\u00a0kg.`;
    document.getElementById("why").textContent = why;
    fit();
    move(plates.findIndex((plate) => Number(plate.textContent) === kg));
  }

  form.addEventListener("change", answer);
  form.addEventListener("submit", (event) => event.preventDefault());
  addEventListener("resize", fit);
  document.fonts.ready.then(fit);
  // A browser remembers the choice of someone who comes back.
  addEventListener("pageshow", () => {
    if ([...form.elements].some((input) => input.checked !== input.defaultChecked)) answer();
  });
}

const row = document.querySelector(".row");
if (row) {
  const floor = row.parentElement;
  const picture = row.querySelector("img");
  const aim = (machine) => row.style.setProperty("--aim", machine);
  row.querySelectorAll("li").forEach((text, i) => text.addEventListener("pointerenter", () => aim(i)));
  picture.addEventListener("pointermove", ({ offsetX }) => aim(Math.min(3, Math.floor((offsetX / picture.clientWidth) * 4))));
  floor.addEventListener("scroll", () => aim(Math.round((floor.scrollLeft / row.clientWidth) * 4)), { passive: true });
}

const copy = document.getElementById("copy");
if (copy && navigator.clipboard) {
  copy.hidden = false;
  copy.addEventListener("click", async () => {
    await navigator.clipboard.writeText(copy.dataset.text);
    copy.textContent = "Copied";
    setTimeout(() => (copy.textContent = "Copy the address"), 2000);
  });
}
