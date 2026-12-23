/* The page works without this. It adds the moving camera frame, the photo
   slider and the copy button. */

const view = document.querySelector(".view");
if (view) {
  const stage = view.querySelector(".stage");
  const spots = [...stage.querySelectorAll(".spot")];
  const answers = document.querySelectorAll(".answer");
  const calm = matchMedia("(prefers-reduced-motion: reduce)");
  // While a tap moves the view, the scrolling must not choose something else.
  let moving = 0;

  const middle = (spot) => spot.offsetLeft + spot.offsetWidth / 2;
  const wide = () => view.scrollWidth > view.clientWidth + 1;

  function choose(spot) {
    if (spot.getAttribute("aria-pressed") === "true") return;
    for (const other of spots) other.setAttribute("aria-pressed", String(other === spot));
    for (const answer of answers) answer.classList.toggle("on", answer.dataset.for === spot.dataset.spot);
    stage.style.cssText = spot.style.cssText;
  }

  function aim(spot, behavior) {
    if (!wide()) return;
    clearTimeout(moving);
    moving = setTimeout(() => (moving = 0), 900);
    view.scrollTo({ left: middle(spot) - view.clientWidth / 2, behavior });
  }

  for (const spot of spots) {
    spot.addEventListener("click", () => {
      choose(spot);
      aim(spot, calm.matches ? "instant" : "smooth");
    });
  }
  view.addEventListener(
    "scroll",
    () => {
      if (moving || !wide()) return;
      const center = view.scrollLeft + view.clientWidth / 2;
      choose(spots.reduce((a, b) => (Math.abs(middle(b) - center) < Math.abs(middle(a) - center) ? b : a)));
    },
    { passive: true },
  );
  const chosen = () => spots.find((spot) => spot.getAttribute("aria-pressed") === "true");
  new ResizeObserver(() => aim(chosen(), "instant")).observe(view);
}

const slide = document.getElementById("slide");
if (slide) {
  const show = () => slide.parentElement.style.setProperty("--at", `${slide.value}%`);
  slide.addEventListener("input", show);
  // A browser may remember where the slider stood.
  show();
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
