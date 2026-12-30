// Loaded in <head> on every page, so a look picked earlier is there before anything is drawn.
// Every page works without this file; it adds the gliding highlight, the look switch and the phone you can look around.
(function () {
  "use strict";
  const root = document.documentElement;
  root.classList.add("js");

  let look = "system";
  try { look = localStorage.getItem("look") || "system"; } catch (e) { /* storage is off: follow the device */ }
  function wear(name) {
    if (name === "midnight" || name === "classic") root.dataset.theme = name;
    else delete root.dataset.theme;
    document.dispatchEvent(new Event("streamline:worn"));
  }
  wear(look);

  // ---- The highlight: a copy of the row in the picked colours, seen through a pill-shaped window that slides. ----
  function addGlide(row, itemClass) {
    const glide = document.createElement("div");
    glide.className = "glide";
    glide.setAttribute("aria-hidden", "true");
    glide.inert = true;
    for (const item of [...row.children]) {
      const copy = document.createElement("div");
      copy.className = itemClass;
      copy.append(...[...item.cloneNode(true).childNodes].filter((n) => n.nodeName !== "INPUT"));
      glide.append(copy);
    }
    row.append(glide);
    return glide;
  }
  // left and right: how far the pill is from each end of the row.
  function moveGlide(glide, index, left, right) {
    const from = glide.dataset.at === undefined ? index : Number(glide.dataset.at);
    const steps = Math.abs(index - from);
    glide.dataset.at = index;
    glide.style.setProperty("--time", steps ? 380 + 80 * steps + "ms" : "0ms");
    // The edge in front leads and the one behind catches up, like a drop.
    glide.dataset.going = index >= from ? "right" : "left";
    glide.style.setProperty("--left", left + "px");
    glide.style.setProperty("--right", right + "px");
    [...glide.children].forEach((n, i) => n.classList.toggle("is-on", i === index));
  }

  function setUpBar() {
    const bar = document.querySelector(".bar");
    if (!bar) return;
    const items = [...bar.querySelectorAll(".bar__item")];
    const glide = addGlide(bar, "bar__item");

    function show(index) {
      glide.hidden = index < 0;      // on pages that aren't in the bar, nothing is picked
      if (index < 0) return;
      // Only the picked one shows its name, so the others all have one known width.
      const s = getComputedStyle(items[0]);
      const step = parseFloat(s.paddingLeft) + parseFloat(s.paddingRight)
        + items[0].querySelector("svg").getBoundingClientRect().width + parseFloat(getComputedStyle(bar).columnGap);
      const end = parseFloat(getComputedStyle(bar).paddingLeft);
      moveGlide(glide, index, end + index * step, end + (items.length - 1 - index) * step);
    }
    let now = items.findIndex((a) => a.hasAttribute("aria-current"));
    show(now);
    addEventListener("resize", () => show(now));

    // On the home page, the bar follows the part you've scrolled to.
    const parts = items.map((a) => (a.dataset.part ? document.getElementById(a.dataset.part) : null));
    if (!parts.some(Boolean)) return;
    let held = -1, timer = 0, asked = false;
    function pick(index) {
      if (index === now || index < 0) return;
      if (items[now]) items[now].removeAttribute("aria-current");
      now = index;
      items[now].setAttribute("aria-current", "true");
      document.body.dataset.spot = items[now].dataset.part;
      show(now);
    }
    function look() {
      asked = false;
      if (held >= 0) return;
      let at = 0;
      parts.forEach((p, i) => { if (p && p.getBoundingClientRect().top <= innerHeight * 0.45) at = i; });
      if (innerHeight + scrollY >= root.scrollHeight - 4) at = parts.findLastIndex ? parts.findLastIndex(Boolean) : at;
      pick(at);
    }
    addEventListener("scroll", () => { if (!asked) { asked = true; requestAnimationFrame(look); } }, { passive: true });
    // After a tap, go straight there instead of lighting up everything on the way.
    function release() { clearTimeout(timer); held = -1; }
    addEventListener("scrollend", release);
    for (const link of document.querySelectorAll('a[href^="#"]')) {
      link.addEventListener("click", () => {
        const i = parts.findIndex((p) => p && "#" + p.id === link.getAttribute("href"));
        if (i < 0) return;
        held = i; clearTimeout(timer); timer = setTimeout(release, 1500);
        pick(i);
      });
    }
    look();
  }

  function setUpLook() {
    const seg = document.querySelector(".seg");
    if (!seg) return;
    const labels = [...seg.children];
    const inputs = labels.map((l) => l.querySelector("input"));
    const glide = addGlide(seg, "seg__copy");
    function show() {
      const i = inputs.findIndex((n) => n.checked);
      const row = seg.getBoundingClientRect(), box = labels[i].getBoundingClientRect();
      [...glide.children].forEach((n, k) => { n.style.width = labels[k].getBoundingClientRect().width + "px"; n.style.textAlign = "center"; });
      moveGlide(glide, i, box.left - row.left, row.right - box.right);
    }
    for (const input of inputs) {
      input.checked = input.value === look;
      input.addEventListener("change", () => choose(input.value));
    }
    function choose(name) {
      look = name;
      wear(look);
      try { localStorage.setItem("look", look); } catch (e) { /* it lasts until the page is closed */ }
      for (const n of inputs) n.checked = n.value === look;
      show();
    }
    document.addEventListener("streamline:look", (e) => choose(e.detail));      // picked in the phone's own settings (demo.js)
    matchMedia("(prefers-color-scheme: light)").addEventListener("change", () => document.dispatchEvent(new Event("streamline:worn")));
    if (!inputs.some((n) => n.checked)) inputs[0].checked = true;
    show();
    addEventListener("resize", show);
    if (document.fonts) document.fonts.ready.then(show);
  }

  // The tiles: nothing is picked at first. Pressing one says what it is, and pressing it again puts it away.
  function setUpParts() {
    const tiles = document.querySelector(".tiles");
    if (!tiles) return;
    let picked = "";
    function show(name) {
      picked = name;
      for (const n of tiles.querySelectorAll("input")) n.checked = n.value === name;
      for (const n of document.querySelectorAll("[data-show]")) n.classList.toggle("is-on", n.dataset.show === name);
    }
    tiles.addEventListener("click", (e) => {      // the arrow keys come through here too
      if (!e.target.matches("input")) return;
      show(e.target.value === picked ? "" : e.target.value);
      document.dispatchEvent(new CustomEvent("streamline:open", { detail: picked }));      // the phone goes there (demo.js)
    });
    document.addEventListener("streamline:part", (e) => show(e.detail));      // moved about on the phone itself (demo.js)
    show("");
  }

  // Point the big button at the download for this device. Every download is in the list below anyway,
  // so nothing is lost if this guesses wrong.
  function setUpDownload() {
    const button = document.getElementById("get"), note = document.getElementById("get-note");
    if (!button) return;
    const ua = navigator.userAgent || "";
    const platform = (navigator.userAgentData && navigator.userAgentData.platform) || navigator.platform || "";
    const touchMac = /Mac/.test(platform) && navigator.maxTouchPoints > 1;      // iPads say they're Macs
    const os = /Android/i.test(ua) ? "android"
      : (/iPhone|iPad|iPod/.test(ua) || touchMac) ? "ios"
      : /Win/i.test(platform) || /Windows/i.test(ua) ? "windows"
      : /Mac/i.test(platform) || /Mac OS X/.test(ua) ? "mac"
      : /Linux|X11|CrOS/i.test(platform + ua) ? "linux" : "";
    if (os === "ios") {
      note.textContent = "Streamline isn't on iPhone and iPad yet. It's on Android, Windows, Mac and Linux.";
      return;
    }
    const names = { android: "Android", windows: "Windows", mac: "Mac", linux: "Linux" };
    const link = os && document.querySelector('a[data-os="' + os + '"]');
    if (!link) return;
    button.textContent = os === "linux" ? "Download for Arch Linux" : "Download for " + names[os];
    button.href = link.href;
    const row = link.closest(".row");
    row.classList.add("is-yours");
    note.textContent = "Free, with no ads. " + row.querySelector(".row__hint").textContent;
  }

  document.addEventListener("DOMContentLoaded", () => { setUpParts(); setUpDownload(); setUpLook(); setUpBar(); });
})();
