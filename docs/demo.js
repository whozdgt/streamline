// The working phone on the home page: a small Streamline you can tap around, made for the website from the app's own
// screens (qml/). Everything in it is made up, stays in this page and is gone when you leave. Nothing is sent anywhere.
(function () {
  "use strict";
  const frame = document.querySelector(".device .screen");
  if (!frame) return;

  const ICONS = {
    home: "M3 11l9-8 9 8M5 10v10h5v-6h4v6h5V10",
    homefill: "M3 10.5 12 3l9 7.5V20a1 1 0 0 1-1 1h-5v-6H9v6H4a1 1 0 0 1-1-1z",
    library: "M5 4v16M10 4v16M14.5 4.5l5 15",
    friends: "M12.5 8a3.5 3.5 0 1 1-7 0 3.5 3.5 0 0 1 7 0zM2.5 20a6.5 6.5 0 0 1 13 0M19.5 9a2.5 2.5 0 1 1-5 0 2.5 2.5 0 0 1 5 0zM16.5 14a5 5 0 0 1 5 5",
    checklist: "M10 6h10M10 12h10M10 18h10M3.5 6l1.5 1.5L7.5 5M3.5 12l1.5 1.5 2.5-2.5M3.5 18l1.5 1.5 2.5-2.5",
    study: "M5.25 3h3a2 2 0 0 1 2 2v5a2 2 0 0 1-2 2h-3a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2zM9.75 20 15.75 4M20.75 17a3.5 3.5 0 1 1-7 0 3.5 3.5 0 0 1 7 0z",
    search: "M18 11a7 7 0 1 1-14 0 7 7 0 0 1 14 0zM20 20l-4-4",
    more: "M10.2 5a1.8 1.8 0 1 0 3.6 0 1.8 1.8 0 0 0-3.6 0zM10.2 12a1.8 1.8 0 1 0 3.6 0 1.8 1.8 0 0 0-3.6 0zM10.2 19a1.8 1.8 0 1 0 3.6 0 1.8 1.8 0 0 0-3.6 0z",
    gear: "M15 12a3 3 0 1 1-6 0 3 3 0 0 1 6 0zM19.4 15a1.65 1.65 0 0 0 .33 1.82l.06.06a2 2 0 1 1-2.83 2.83l-.06-.06a1.65 1.65 0 0 0-1.82-.33 1.65 1.65 0 0 0-1 1.51V21a2 2 0 1 1-4 0v-.09A1.65 1.65 0 0 0 9 19.4a1.65 1.65 0 0 0-1.82.33l-.06.06a2 2 0 1 1-2.83-2.83l.06-.06A1.65 1.65 0 0 0 4.68 15a1.65 1.65 0 0 0-1.51-1H3a2 2 0 1 1 0-4h.09A1.65 1.65 0 0 0 4.6 9a1.65 1.65 0 0 0-.33-1.82l-.06-.06a2 2 0 1 1 2.83-2.83l.06.06A1.65 1.65 0 0 0 9 4.68a1.65 1.65 0 0 0 1-1.51V3a2 2 0 1 1 4 0v.09a1.65 1.65 0 0 0 1 1.51 1.65 1.65 0 0 0 1.82-.33l.06-.06a2 2 0 1 1 2.83 2.83l-.06.06A1.65 1.65 0 0 0 19.4 9a1.65 1.65 0 0 0 1.51 1H21a2 2 0 1 1 0 4h-.09a1.65 1.65 0 0 0-1.51 1z",
    back: "M15 6l-6 6 6 6",
    chevron: "M9 6l6 6-6 6",
    up: "M6 15l6-6 6 6",
    down: "M6 9l6 6 6-6",
    close: "M6 6l12 12M18 6 6 18",
    play: "M6 4l14 8-14 8z",
    pause: "M6 4h4v16H6zM14 4h4v16h-4z",
    next: "M5 4l10 8-10 8zM19 5v14",
    prev: "M19 20 9 12l10-8zM5 5v14",
    ff: "M3 5.5v13l8.5-6.5zM12 5.5v13l8.5-6.5z",
    rw: "M21 5.5v13L12.5 12zM12 5.5v13L3.5 12z",
    lyrics: "M4 5h16v11H10l-4 4v-4H4zM8 9h8M8 12h5",
    sort: "M7 4v16M3 16l4 4 4-4M17 20V4M13 8l4-4 4 4",
    shuffle: "M3 7h3.5c2 0 3.2 1 4.3 2.6l2.4 4.8C14.3 16 15.5 17 17.5 17H21M3 17h3.5c1.4 0 2.4-.5 3.2-1.4M14.3 8.4c.8-.9 1.8-1.4 3.2-1.4H21M18 4l3 3-3 3M18 14l3 3-3 3",
    plus: "M12 5v14M5 12h14",
    wave: "M4 10v4M8 6v12M12 3v18M16 7v10M20 10v4",
    folder: "M3 7a2 2 0 0 1 2-2h4l2 2h8a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z",
    doc: "M6 3h8l4 4v14H6zM14 3v4h4M9 12h6M9 16h6",
    camera: "M4 8h4l2-3h4l2 3h4v11H4zM12 17a3.5 3.5 0 1 0 0-7 3.5 3.5 0 0 0 0 7z",
    cards: "M8 4h10a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2H8a2 2 0 0 1-2-2V6a2 2 0 0 1 2-2zM4 9v9a2 2 0 0 0 2 2h11M10 8h6",
    flame: "M12.4 2.2c.5 3 2.4 4.8 3.9 6.6 1.3 1.6 2.2 3.2 2.2 5.3a6.5 6.5 0 0 1-13 0c0-2.6 1.2-4.6 2.9-6.1.1 1.9.9 3.2 2.2 3.9-.5-3.6.2-6.8 1.8-9.7z",
    steam: "M7.5 21c-1.6-1.6-1.6-3.4 0-5s1.6-3.4 0-5-1.6-3.4 0-5M12 19c-1.6-1.6-1.6-3.4 0-5s1.6-3.4 0-5-1.6-3.4 0-5M16.5 21c-1.6-1.6-1.6-3.4 0-5s1.6-3.4 0-5-1.6-3.4 0-5",
    gas: "M9.5 15.5a3 3 0 1 1-6 0 3 3 0 0 1 6 0zM16.5 8a2.2 2.2 0 1 1-4.4 0 2.2 2.2 0 0 1 4.4 0zM20.5 16.5a1.6 1.6 0 1 1-3.2 0 1.6 1.6 0 0 1 3.2 0zM12 4.2a.9.9 0 1 1-1.8 0 .9.9 0 0 1 1.8 0z",
    song: "M9 18V5l11-2v13M9 18a3 3 0 1 1-6 0 3 3 0 0 1 6 0zM20 16a3 3 0 1 1-6 0 3 3 0 0 1 6 0z",
    artist: "M9 6a3 3 0 0 1 6 0v5a3 3 0 0 1-6 0zM5 11a7 7 0 0 0 14 0M12 18v3",
    album: "M21 12a9 9 0 1 1-18 0 9 9 0 0 1 18 0zM14.5 12a2.5 2.5 0 1 1-5 0 2.5 2.5 0 0 1 5 0z",
    clock: "M21 12a9 9 0 1 1-18 0 9 9 0 0 1 18 0zM12 7v5l3 2",
    phone: "M8.5 2.5h7a2 2 0 0 1 2 2v15a2 2 0 0 1-2 2h-7a2 2 0 0 1-2-2v-15a2 2 0 0 1 2-2zM11 18.5h2",
    eye: "M2 12s4-7 10-7 10 7 10 7-4 7-10 7S2 12 2 12zM12 9a3 3 0 1 0 0 6 3 3 0 0 0 0-6z",
  };
  const FILLED = new Set(["play", "pause", "more", "ff", "rw", "homefill", "flame"]);
  const still = matchMedia("(prefers-reduced-motion: reduce)");
  const wait = (ms) => new Promise((r) => setTimeout(r, still.matches ? 0 : ms));
  const clamp = (v, a, b) => Math.min(b, Math.max(a, v));
  const two = (n) => String(n).padStart(2, "0");
  const clock = (s) => Math.floor(s / 60) + ":" + two(Math.floor(s % 60));
  const plural = (n, w) => n + " " + w + (n === 1 ? "" : "s");

  // h("div.a.b", { onclick, html }, children...): one element. Words always go in as text, never as HTML.
  function h(sel, attrs, ...kids) {
    if (attrs instanceof Node || typeof attrs !== "object" || Array.isArray(attrs)) { kids.unshift(attrs); attrs = null; }
    const [tag, ...cls] = sel.split(".");
    const n = document.createElement(tag || "div");
    if (cls.length) n.className = cls.join(" ");
    if (tag === "button") n.type = "button";
    for (const [k, v] of Object.entries(attrs || {})) {
      if (k.startsWith("on")) n.addEventListener(k.slice(2), v);
      else if (k === "html") n.innerHTML = v;
      else if (v !== false && v !== null && v !== undefined) n.setAttribute(k, v === true ? "" : v);
    }
    n.append(...kids.flat(3).filter((k) => k !== null && k !== undefined && k !== false));
    return n;
  }
  const icon = (name, size, cls) => h("span.i" + (cls ? "." + cls : ""), { "aria-hidden": "true",
    html: '<svg viewBox="0 0 24 24" width="' + (size || 22) + '" height="' + (size || 22) + '"' + (FILLED.has(name) ? ' class="f"' : "") + '><path d="' + ICONS[name] + '"/></svg>' });

  // one number from a to b, a frame at a time
  function tween(a, b, ms, paint, done) {
    let id = 0, t0 = 0;
    if (still.matches || a === b || !ms) { paint(b); if (done) done(); return () => {}; }
    const ease = (t) => 1 - Math.pow(1 - t, 3.4);
    const step = (t) => {
      if (!t0) t0 = t;
      const u = clamp((t - t0) / ms, 0, 1);
      paint(a + (b - a) * ease(u));
      if (u < 1) id = requestAnimationFrame(step); else if (done) done();
    };
    id = requestAnimationFrame(step);
    return () => cancelAnimationFrame(id);
  }
  // change a list and let what's left slide to its new place
  function slide(list, change) {
    const before = new Map([...list.children].map((n) => [n, n.offsetTop]));
    change();
    if (still.matches) return;
    for (const n of list.children) {
      if (!before.has(n)) n.animate([{ opacity: 0, transform: "translateY(14px) scale(.97)" }, { opacity: 1, transform: "none" }], { duration: 320, easing: "cubic-bezier(.2,.8,.2,1)" });
      else if (before.get(n) !== n.offsetTop) n.animate([{ transform: "translateY(" + (before.get(n) - n.offsetTop) + "px)" }, { transform: "none" }], { duration: 380, easing: "cubic-bezier(.2,.8,.2,1)" });
    }
  }
  // grow a picture out of the one that was tapped
  function growFrom(el, from) {
    if (still.matches || !from) return;
    const a = from.getBoundingClientRect(), b = el.getBoundingClientRect();
    if (!a.width || !b.width) return;
    el.animate([{ transform: "translate(" + (a.left + a.width / 2 - b.left - b.width / 2) / scale + "px," + (a.top + a.height / 2 - b.top - b.height / 2) / scale + "px) scale(" + a.width / b.width + ")" }, { transform: getComputedStyle(el).transform }], { duration: 460, easing: "cubic-bezier(.2,.85,.25,1)" });
  }

  // ---- made-up things ----
  const ALBUMS = [
    { name: "Night Drive", artist: "Halcyon Static", c: ["#ffb36b", "#4a0b16"], songs: ["Headlights", "Glass Coastline", "Overpass"], words: ["Windows down, the radio low", "Every light a place to go", "Miles of amber, miles of blue", "Counting bridges back to you", "Nearly home, but take it slow"] },
    { name: "Paper Lanterns", artist: "Tidewell", c: ["#fde047", "#7c2d12"], songs: ["Paper Lanterns", "Lantern Smoke"], words: ["We wrote our wishes, let them fly", "A hundred candles in the sky", "The river caught a few of mine", "And carried them away in time", "I hope that yours are burning still"] },
    { name: "Low Orbit", artist: "Oslo Park", c: ["#e4e4e7", "#18181b"], songs: ["Low Orbit", "Undertow"], words: ["Quiet circles, quiet view", "Half the world is morning blue", "I can hear the static hum", "Of all the places I am from", "Going round and going slow"] },
    { name: "Greenhouse", artist: "Mara Vey", c: ["#4ade80", "#022c22"], songs: ["Greenhouse", "Fern Light"], words: ["Rain on glass and roots below", "Leave a little room to grow", "Something green in every pane", "Waiting on a bit of rain", "Open up and let it in"] },
    { name: "Neon Psalms", artist: "Kite District", c: ["#fbcfe8", "#500724"], songs: ["Neon Psalms", "Static Choir"], words: ["Sing it to the corner shop", "Sing it at the last bus stop", "Pink light humming on the wall", "Loud enough to hold us all", "One more chorus, then we'll go"] },
    { name: "Blue Hour", artist: "Sena Ito", c: ["#7dd3fc", "#0f172a"], songs: ["Blue Hour"], words: ["Five to six and nothing moves", "The sky is trying on its blues", "Kettle on and curtains wide", "A little day is stuck outside", "Let it in, we've time to spare"] },
  ];
  const TRACKS = [];
  for (const al of ALBUMS) for (const t of al.songs) TRACKS.push({ title: t, al, len: 157 + TRACKS.length * 7 });
  const byTitle = (t) => TRACKS.find((x) => x.title === t);
  const COLOURS = ["#ff8fd8", "#4cd07a", "#ffc24a", "#b08cff", "#5fd6c4", "#ff8f86"];
  const lists = [
    ["Late-night revision", ["Glass Coastline", "Low Orbit", "Blue Hour"]], ["Gym", ["Neon Psalms", "Overpass"]], ["Rainy bus", ["Undertow", "Fern Light", "Blue Hour"]],
    ["Focus 25", ["Paper Lanterns", "Low Orbit"]], ["Sunday reset", ["Greenhouse", "Lantern Smoke"]], ["Road trip", ["Headlights", "Static Choir", "Overpass"]],
  ].map(([name, t], i) => ({ name, colour: COLOURS[i], tracks: t.map(byTitle) }));
  const SUBJECT = { History: "#ef6f5f", Maths: "#5a9bff", Spanish: "#58c58d", Chemistry: "#a184f0", Geography: "#45bdb0", "": "#e2a52f" };
  let todos = [
    { t: "Maths homework: quadratics", s: "Maths", d: 0, heat: "steam", p: 0 },
    { t: "Spanish vocab practice", s: "Spanish", d: 0, heat: "flame", p: 0, every: "Every weekday" },
    { t: "History essay: causes of WW1", s: "History", d: 1, heat: "flame", steps: [["Read chapter 4", 1], ["Plan the argument", 1], ["Write the draft", 0], ["Check references", 0]] },
    { t: "Geography coursework", s: "Geography", d: 3, heat: "gas", p: 0.6 },
    { t: "Chemistry lab write-up", s: "Chemistry", d: 5, heat: "gas", p: 0 },
    { t: "Put the bins out", s: "", d: null, p: 0, every: "Every week" },
  ].map((x) => ({ done: false, ...x }));
  const decks = [
    { name: "Geography", cards: [["Who proposed continental drift?", "Alfred Wegener, in 1912"], ["Pangaea", "The supercontinent that split into today's continents"], ["What is a constructive margin?", "Where two plates move apart and new crust forms"], ["Longshore drift", "Sediment moving along a coast in the direction of the waves"]] },
    { name: "Biology", cards: [["Mitochondria", "Where respiration releases energy"], ["Osmosis", "Water moving from a dilute to a concentrated solution through a partially permeable membrane"]] },
    { name: "Spanish verbs", cards: [["to have", "tener"], ["to make or do", "hacer"], ["to be able to", "poder"]] },
  ].map((d) => ({ name: d.name, cards: d.cards.map(([f, b]) => ({ f, b, due: true })) }));
  let notes = [
    { t: "Titration practical", b: "Method from today's lab. Concordant titres within 0.10 cm3.\nMean titre 23.45 cm3, so the HCl was 0.094 mol/dm3.\nAsk about the rough titre.", s: "Chemistry", when: "Today", photo: true },
    { t: "Causes of WW1", b: "MAIN: militarism, alliances, imperialism, nationalism. Then the spark: Sarajevo, June 1914.", s: "History", when: "Yesterday" },
    { t: "Quadratics: completing the square", b: "x^2 + 6x + 5 = (x + 3)^2 - 4. Turning point (-3, -4).", s: "Maths", when: "Saturday" },
  ];
  const TIERS = [["Common", "#a7b0ba", 2, 50], ["Uncommon", "#4cd07a", 4, 25], ["Rare", "#5aa2ff", 6, 15], ["Epic", "#b08cff", 8, 8], ["Legendary", "#ffc24a", 12, 1.99], ["Transcendent", "#ff8fd8", 20, 0.01]];
  const PETS = [
    ["inky", "Inky", 0, "cards", "A drop of ink that escaped a fountain pen. Leaves tiny dots on your notes.", 1], ["pebble", "Pebble", 0, "your streak", "Very calm, very round. Sits on your desk and never panics before exams.", 2],
    ["sprout", "Sprout", 0, "your streak", "Grows one leaf for every week you keep your streak going.", 1], ["crumple", "Crumple", 0, "to-dos", "A page of notes you nearly threw away. Glad you didn't.", 1],
    ["bookworm", "Bookworm", 1, "cards", "Has read every book on your shelf. Twice. Wears the glasses to prove it.", 1], ["pip", "Pip", 1, "to-dos", "A frog who takes very neat notes. Hops a little when you tick something off.", 3],
    ["tab", "Tab", 1, "cards", "A tabby kitten who naps on your keyboard and wakes up when a card is due.", 1], ["hoot", "Hoot", 1, "your streak", "Stays up late so you don't have to. Gently hoots when it's bedtime.", 1],
    ["lumen", "Lumen", 2, "cards", "A moth drawn to desk lamps. Glows brighter the longer you study.", 0], ["bramble", "Bramble", 2, "to-dos", "A hedgehog whose spines are pencils. Never runs out of something to write with.", 1],
    ["margin", "Margin", 2, "cards", "A fox who scribbles little notes in the margins. Mostly encouragement.", 0], ["ember", "Ember", 3, "to-dos", "A tiny dragon whose tail flame burns brighter as your to-dos heat up.", 1],
    ["atlas", "Atlas", 3, "your streak", "A slow, wise turtle who carries the whole world on its back. Loves geography.", 0],
    ["sage", "???", 4], ["quill", "???", 4], ["halcyon", "???", 5], ["bao", "???", 5],      // only their outlines are here: find them in the app
  ].map(([id, name, tier, boosts, blurb, n]) => ({ id, name, tier, boosts, blurb, n: n || 0 }));
  const pet = (id) => PETS.find((p) => p.id === id);
  const level = (n) => (n >= 5 ? 3 : n >= 2 ? 2 : n ? 1 : 0);
  const bonus = (p) => TIERS[p.tier][2] + 2 * (level(p.n) - 1);
  const petPic = (p, mood) => "assets/pets/" + p.id + (mood && (mood === "happy" || p.id === "ember") ? "-" + mood : "") + ".webp";
  const me = { points: 1240, bar: 0.37, level: 8, free: 1, pet: "ember", today: 0 };

  // ---- drawings, from the app's own glyphs ----
  const lin = (id, stops, x2, y2) => '<linearGradient id="' + id + '" x1="0" y1="0" x2="' + x2 + '" y2="' + y2 + '">' + stops.map((s) => '<stop offset="' + s[0] + '" stop-color="' + s[1] + '"' + (s[2] !== undefined ? ' stop-opacity="' + s[2] + '"' : "") + "/>").join("") + "</linearGradient>";
  const SHEEN = [[0, "#fff", 0], [0.26, "#fff", 0.34], [0.4, "#fff", 0.04], [0.62, "#fff", 0], [0.76, "#fff", 0.14], [0.86, "#fff", 0]];
  const DEFS = '<svg width="0" height="0" style="position:absolute" aria-hidden="true"><defs>'
    + lin("dDim", [[0, "#aba9af"], [0.45, "#827d8f"], [0.55, "#98aaa5"], [1, "#6e697e"]], 1, 1) + lin("dLit", [[0, "#c3c2c8"], [0.45, "#948fa3"], [0.55, "#aec2bd"], [1, "#7e7890"]], 1, 1)
    + lin("dSheen", [[0, "#fff", 0], [0.3, "#fff", 0.38], [0.45, "#fff", 0], [0.75, "#fff", 0.16], [0.88, "#fff", 0]], 1, 1) + lin("dGlass", SHEEN, 1, 1) + lin("dArm", [[0, "#fff", 0.42], [0.45, "#fff", 0.06], [1, "#fff", 0]], 0, 1)
    + lin("dVin", [[0, "#3a3546"], [1, "#15131c"]], 0, 1) + lin("dSleeve", [[0, "#ffab8c"], [1, "#a87bd8"]], 0, 1) + lin("dGloss", [[0, "#fff", 0.3], [0.45, "#fff", 0]], 1, 1)
    + lin("dHead", [[0, "#f1edf9"], [1, "#a9a1c4"]], 0, 1) + lin("dHand", [[0, "#3a3742"], [0.5, "#1a1920"], [1, "#0c0b10"]], 0, 1)
    + '<linearGradient id="dNote" gradientUnits="userSpaceOnUse" x1="0" y1="16" x2="0" y2="98"><stop offset="0" style="stop-color:var(--a-note-1)"/><stop offset="1" style="stop-color:var(--a-note-2)"/></linearGradient>'
    + "</defs></svg>";
  const disc = (c, dim) => '<svg viewBox="0 0 100 100"><g class="turn"><circle cx="50" cy="50" r="46" fill="url(#' + (dim ? "dDim" : "dLit") + ')"/><path d="M50 4A46 46 0 0 1 96 50L72 50A22 22 0 0 0 50 28Z" fill="' + c + '"/><circle cx="50" cy="50" r="12" fill="#0f0e15"/><circle cx="50" cy="50" r="6" fill="#2a2638"/></g>'
    + (dim ? "" : '<circle cx="50" cy="50" r="46" fill="url(#dSheen)"/><circle cx="50" cy="50" r="45.2" fill="none" stroke="#fff" stroke-opacity=".3" stroke-width="1.4"/><circle cx="50" cy="50" r="12" fill="#0f0e15"/><circle cx="50" cy="50" r="6" fill="#2a2638"/>') + "</svg>";
  const LID = '<svg viewBox="0 0 100 100"><path d="M6.21 35.9A46 46 0 1 1 6.21 64.1L35.26 64.1A20.4 20.4 0 1 0 35.26 35.9Z" fill="#a9cbe0" fill-opacity=".26"/><path d="M6.21 35.9A46 46 0 1 1 6.21 64.1L35.26 64.1A20.4 20.4 0 1 0 35.26 35.9Z" fill="url(#dGlass)"/><path d="M7.27 35.9A45 45 0 1 1 7.27 64.1" fill="none" stroke="var(--rc)" stroke-width="1.6"/></svg>';
  function glyph(k) {
    const g = (s) => '<svg viewBox="0 0 120 120">' + s + "</svg>";
    const shade = (cx, cy, rx, ry) => '<ellipse cx="' + cx + '" cy="' + cy + '" rx="' + rx + '" ry="' + ry + '" opacity=".18"/>';
    if (k === "songs") {
      const hs = [25.79, 29.28, 32.51, 35.31, 37.55, 39.1, 39.9, 39.9, 39.1, 37.55, 35.31, 32.51, 29.28];
      return g(shade(60, 108, 40, 4) + hs.map((v, i) => '<rect class="g-eq" style="animation-delay:' + (i * 0.1 - 1.4).toFixed(1) + 's" x="' + (18 + i * 6.92).toFixed(2) + '" y="' + (55 - v / 2) + '" width="4" height="' + v + '" rx="2" fill="#4cd07a" opacity=".9"/>').join("")
        + '<g fill="url(#dNote)"><path d="M42.13 29.6Q42.13 28 43.73 27.66L88.03 18.34Q89.63 18 89.63 19.6L89.63 74.14L84.13 74.14L84.13 28.66L47.63 36.34L47.63 84.14L42.13 84.14Z"/><path d="M47.2 81.88A11 8 -22 1 0 26.8 90.12A11 8 -22 1 0 47.2 81.88Z"/><path d="M89.2 71.88A11 8 -22 1 0 68.8 80.12A11 8 -22 1 0 89.2 71.88Z"/></g>');
    }
    if (k === "albums") {
      const rec = (cx, c, cls) => '<g class="g-rec ' + cls + '"><g class="g-spin"><circle cx="' + cx + '" cy="64" r="30" fill="url(#dVin)"/>' + [25.5, 21.6, 18, 15].map((r) => '<circle cx="' + cx + '" cy="64" r="' + r + '" fill="none" stroke="#fff" stroke-opacity=".08" stroke-width=".8"/>').join("")
        + '<path d="M' + (cx - 22.5) + " 50.5A26.4 26.4 0 0 1 " + (cx - 3) + ' 38.2" stroke="#fff" stroke-opacity=".28" stroke-width="3" fill="none" stroke-linecap="round"/><circle cx="' + cx + '" cy="64" r="9" fill="' + c + '"/><circle cx="' + cx + '" cy="64" r="1.8" fill="#1a1724"/></g></g>';
      return g('<g transform="translate(9 0)">' + shade(58, 107, 46, 4.5) + rec(63, "#4cd07a", "") + rec(57, "#ff8fd8", "two") + '<rect x="10" y="30" width="62" height="70" rx="4" fill="url(#dSleeve)"/><circle cx="41" cy="58" r="14" fill="#ffe2aa"/><path d="M10 74L20 66L28 72L38 62L48 72L58 64L72 74L72 96A4 4 0 0 1 68 100H14A4 4 0 0 1 10 96Z" fill="#504389"/><path d="M10 80L22 74L34 80L46 72L60 80L72 76L72 96A4 4 0 0 1 68 100H14A4 4 0 0 1 10 96Z" fill="#3c3370"/><rect x="10" y="30" width="62" height="70" rx="4" fill="url(#dGloss)"/><path d="M72 34V96" stroke="#000" stroke-opacity=".2" stroke-width="1.5"/></g>');
    }
    if (k === "artists") {
      const star = (x, y, r, c, d) => { const q = r * 0.2; return '<path class="g-tw" style="animation-delay:-' + d + 'ms" d="M' + (x + r) + " " + y + "Q" + (x + q) + " " + (y - q) + " " + x + " " + (y - r) + "Q" + (x - q) + " " + (y - q) + " " + (x - r) + " " + y + "Q" + (x - q) + " " + (y + q) + " " + x + " " + (y + r) + "Q" + (x + q) + " " + (y + q) + " " + (x + r) + " " + y + 'Z" fill="' + c + '"/>'; };
      return g(shade(60, 110, 30, 4) + '<g class="g-bob"><g transform="rotate(-16 60 64)"><path d="M52 62L68 62L65 104A5 5 0 0 1 55 104Z" fill="url(#dHand)"/><path d="M53.6 65L54.3 100" stroke="#fff" stroke-opacity=".22" stroke-width="1.4" stroke-linecap="round"/><rect x="56.5" y="74" width="7" height="10" rx="2.5" fill="#ef3b3b"/><rect x="57.6" y="75.2" width="2.2" height="4" rx="1.1" fill="#fff" opacity=".45"/><rect x="49" y="56" width="22" height="8" rx="3" fill="#8b84a3"/><rect x="40" y="14" width="40" height="46" rx="20" fill="url(#dHead)"/><path d="M44 26H76M42 33H78M42 40H78M42 47H78M44 54H76" stroke="#8b84a3" stroke-opacity=".55" stroke-width="1.6" stroke-linecap="round"/><path d="M60 16V58M50 18V56M70 18V56" stroke="#8b84a3" stroke-opacity=".35" stroke-width="1.2"/><path d="M46 22Q52 16 60 16" stroke="#fff" stroke-opacity=".8" stroke-width="3" fill="none" stroke-linecap="round"/></g></g>'
        + star(96, 22, 11, "#ffd76a", 0) + star(84, 10, 5, "#ff8fd8", 450) + star(22, 96, 11, "#b08cff", 900) + star(34, 108, 5, "#7fe3a6", 1350));
    }
    const cd = (y, c) => '<circle cx="72" cy="' + y + '" r="15.7" fill="#282438" fill-opacity=".05" stroke="#282438" stroke-opacity=".22" stroke-width="1.2"/><circle cx="72" cy="' + y + '" r="14" fill="url(#dLit)"/><path d="M72 ' + (y - 14) + "A14 14 0 0 1 86 " + y + "L78.72 " + y + "A6.72 6.72 0 0 0 72 " + (y - 6.72) + 'Z" fill="' + c + '"/><circle cx="72" cy="' + y + '" r="3.64" fill="#2c2a33"/>';
    let ribs = ""; for (let y = 14; y < 104; y += 5) ribs += "M31.6 " + y + "H35.4";
    return g(shade(60, 114, 34, 4) + '<rect x="22" y="4" width="76" height="108" rx="12" fill="#dedce3" stroke="#c6c3cd"/><rect x="30" y="10" width="7" height="96" rx="3.5" fill="#a9cbe0" fill-opacity=".38"/><rect class="g-tint" x="30" y="10" width="7" height="96" rx="3.5"/><rect x="30" y="10" width="7" height="96" rx="3.5" fill="none" stroke="#fff" stroke-opacity=".7" stroke-width=".8"/><path d="' + ribs + '" stroke="#fff" stroke-opacity=".35" stroke-width="1.3"/>'
      + cd(30, "#ff8fd8") + cd(60, "#4cd07a") + cd(90, "#ffc24a")
      + '<g class="g-reader"><g transform="translate(0 30)"><g class="g-arm"><path d="M37 -3.85H67.8V3.85H37Z" fill="#a9cbe0" fill-opacity=".5"/><path class="g-tint" d="M37 -3.85H67.8V3.85H37Z"/></g><g class="g-ring"><circle cx="72" cy="0" r="5.74" fill="#a9cbe0" fill-opacity=".5" stroke="#fff" stroke-opacity=".6" stroke-width=".8"/><circle class="g-tint" cx="72" cy="0" r="5.74"/></g></g></g>');
  }
  const PERSON = '<svg viewBox="0 0 100 100" aria-hidden="true"><circle cx="50" cy="34" r="20" fill="#fff" fill-opacity=".72"/><path d="M12 96a38 38 0 0 1 76 0Z" fill="#fff" fill-opacity=".72"/></svg>';
  const TICK = '<svg viewBox="0 0 24 24" aria-hidden="true"><circle cx="12" cy="12" r="10"/><path d="m7.5 12.4 3 3 6-6.4"/></svg>';

  // ---- the shell ----
  const app = h("div.app", { role: "group", "aria-label": "A working preview of Streamline" });
  let scale = 1, height = 852, sheet = "", tab = "";
  const glow = h("div.a-glow"), status = h("div.a-status", { "aria-hidden": "true" }, h("span"), h("b"));
  const TABS = [["home", "Home", "home", "homefill"], ["library", "Library", "library"], ["friends", "Friends", "friends"], ["todos", "To-dos", "checklist"], ["study", "Study", "study"], ["search", "Search", "search"]];
  const pages = {};
  for (const [k, name] of TABS) pages[k] = h("section.a-page" + (k === "library" ? ".a-lib" : ""), { "aria-label": name, "data-page": k });
  const toastBox = h("div.a-toast", { role: "status" });
  function toast(...parts) {
    toastBox.replaceChildren(...parts.map((p) => (Array.isArray(p) ? h("b", p[0]) : p)));
    toastBox.classList.add("on");
    clearTimeout(toast.t);
    toast.t = setTimeout(() => toastBox.classList.remove("on"), 2300);
  }
  const more = () => h("button.a-round", { "aria-label": "Settings", onclick: () => openSheet("look") }, icon("more", 22, "a-dots3"), icon("gear", 24, "a-gear"));
  const head = (title, ...right) => h("div.a-head", h("h2.a-h1", title), h("div.a-row", { style: "gap:6px" }, right, more()));
  const btn = (label, fn, cls) => h("button.a-btn" + (cls ? "." + cls : ""), { onclick: fn }, label);
  const cover = (al, size) => h("span.a-cover", { style: "--c0:" + al.c[0] + ";--c1:" + al.c[1] + ";width:" + size + "px;height:" + size + "px" });

  function menu(from, items, now, pick) {
    const a = from.getBoundingClientRect(), b = app.getBoundingClientRect();
    const close = () => { shade.remove(); box.remove(); };
    const shade = h("div.a-shade", { onclick: close });
    const box = h("div.a-menu", { style: "top:" + ((a.bottom - b.top) / scale + 6) + "px;right:" + Math.max(12, (b.right - a.right) / scale) + "px" },
      items.map((t) => h("button" + (t === now ? ".on" : ""), { onclick: () => { close(); pick(t); } }, t)));
    app.append(shade, box);
    box.querySelector("button").focus({ preventScroll: true });
    box.addEventListener("keydown", (e) => { if (e.key === "Escape") { e.stopPropagation(); close(); from.focus({ preventScroll: true }); } });
  }
  function ask(title, hint, button, done) {
    const field = h("input.a-in", { placeholder: hint, maxlength: "40", "aria-label": title });
    const close = () => shade.remove();
    const ok = () => { const v = field.value.trim(); if (v) { close(); done(v); } else field.focus(); };
    const shade = h("div.a-shade.dark", { onclick: (e) => { if (e.target === shade) close(); } },
      h("div.a-ask", h("h3.a-h2", title), field, h("div.a-row", { style: "justify-content:flex-end" }, btn("Cancel", close, "alt"), btn(button, ok))));
    field.addEventListener("keydown", (e) => { if (e.key === "Enter") ok(); if (e.key === "Escape") { e.stopPropagation(); close(); } });
    app.append(shade);
    field.focus({ preventScroll: true });
  }

  // which part of the app is showing, for the tiles beside the phone
  function tell(part) {
    const radio = document.querySelector('.tiles input[value="' + part + '"]');
    if (radio && !radio.checked) { radio.checked = true; document.dispatchEvent(new Event("streamline:part")); }
  }
  let studyTab = "cards";
  const partOf = { home: () => "home", library: () => "music", todos: () => "todos", study: () => studyTab, friends: () => "home", search: () => "home" };

  function go(k, quiet) {
    closeDetail();
    if (k === tab) { pages[k].scrollTo({ top: 0, behavior: "smooth" }); if (k === "library" && wheel.open && !quiet) setOpen(false); return; }
    const order = TABS.findIndex((t) => t[0] === k), was = TABS.findIndex((t) => t[0] === tab);
    for (const [n, p] of Object.entries(pages)) { p.classList.toggle("on", n === k); p.classList.remove("come"); p.inert = n !== k; }
    const p = pages[k];
    if (was >= 0) { p.style.setProperty("--dir", order > was ? 1 : -1); void p.offsetWidth; p.classList.add("come"); }
    tab = k;
    dock.style.setProperty("--at", order);
    dockTabs.forEach((b, i) => { b.classList.toggle("on", i === order); if (i === order) b.setAttribute("aria-current", "page"); else b.removeAttribute("aria-current"); });
    if (k === "home") drawHome();
    if (k === "search") drawSearch();
    if (k === "library") sizeLibrary();
    if (!quiet) tell(partOf[k]());
  }

  const sheets = {};
  function openSheet(k, quiet) {
    if (sheet && sheet !== k) closeSheet(true);
    sheet = k;
    const s = sheets[k];
    if (s.draw) s.draw();
    s.inert = false; s.scrollTop = 0; s.classList.add("on");
    if (!quiet && (k === "focus" || k === "pets")) tell(k);
  }
  function closeSheet(quiet) {
    if (!sheet) return;
    const s = sheets[sheet];
    s.classList.remove("on"); s.inert = true; sheet = "";
    if (tab === "home") drawHome();
    if (!quiet) tell(partOf[tab]());
  }
  app.addEventListener("keydown", (e) => {
    if (e.key !== "Escape") return;
    if (sheet || detail) { e.preventDefault(); e.stopPropagation(); }
    if (sheet) closeSheet(); else closeDetail();
  });

  // ---- music ----
  const song = { queue: [], i: -1, on: false, at: 0 };
  const now = () => song.queue[song.i];
  const miniCover = h("span.a-cover", { style: "width:44px;height:44px" }), miniTitle = h("b.a-one", { style: "display:block;font-weight:600" }), miniArtist = h("span.a-one.a-soft.a-small", { style: "display:block" });
  const miniLine = h("i.a-mini__line");
  const playBtn = (size) => h("button.a-play", { "aria-label": "Play or pause", onclick: (e) => { e.stopPropagation(); toggle(); } }, icon("play", size, "play"), icon("pause", size, "pause"));
  const mini = h("div.a-mini", { onclick: () => openSheet("player") }, miniCover, h("div.a-grow", miniTitle, miniArtist), h("div.a-row", { style: "gap:4px" }, playBtn(18),
    h("button.a-round", { style: "background:none;box-shadow:none", "aria-label": "Next song", onclick: (e) => { e.stopPropagation(); skip(1); } }, icon("next", 21))), miniLine);
  const dockTabs = TABS.map(([k, name, thin, full]) => h("button.a-tab", { "aria-label": name, onclick: () => { closeSheet(true); go(k); } }, full && icon(full, 26, "solid"), icon(thin, 26, "thin")));
  const dock = h("div.a-dock", mini, h("div.a-tabbar", h("i.a-spot"), dockTabs));

  function play(queue, i) { song.queue = queue; song.i = i; song.at = 0; song.on = true; showSong(); }
  function toggle() { if (now()) { song.on = !song.on; app.classList.toggle("playing", song.on); } }
  function skip(d) {
    if (!now()) return;
    if (d < 0 && song.at > 3) song.at = 0;
    else { song.i = (song.i + d + song.queue.length) % song.queue.length; song.at = 0; }
    song.on = true; showSong();
  }
  function showSong() {
    const t = now(); if (!t) return;
    const had = app.classList.contains("has-song");
    app.classList.add("has-song"); app.classList.toggle("playing", song.on);
    for (const g of [glow, np.glow]) { g.style.setProperty("--ga", t.al.c[0]); g.style.setProperty("--gb", t.al.c[1] === "#022c22" ? "#0f766e" : t.al.c[1]); }
    for (const c of [miniCover, np.cov]) { c.style.setProperty("--c0", t.al.c[0]); c.style.setProperty("--c1", t.al.c[1]); }
    miniTitle.textContent = np.title.textContent = t.title;
    miniArtist.textContent = np.artist.textContent = t.al.artist;
    np.end.textContent = clock(t.len);
    np.words.replaceChildren(...t.al.words.map((w) => h("p", w)));
    for (const n of app.querySelectorAll(".a-song")) n.classList.toggle("on", n.dataset.t === t.title);
    showTime();
    if (!had) sizeLibrary();
    if (sheet === "focus") drawFocusMusic();
  }
  function showTime() {
    const t = now(); if (!t) return;
    const u = song.at / t.len;
    miniLine.style.transform = "scaleX(" + u + ")";
    np.seek.style.setProperty("--v", u); if (!np.held) np.seek.value = u * 1000;
    np.start.textContent = clock(song.at);
    const n = np.words.children.length, at = Math.min(n - 1, Math.floor((song.at % 40) / 40 * n));
    [...np.words.children].forEach((p, i) => p.classList.toggle("now", i === at));
  }
  const songRow = (t, queue, i) => h("button.a-song" + (now() === t ? ".on" : ""), { "data-t": t.title, onclick: () => (now() === t ? openSheet("player") : play(queue, i)) },
    h("span.a-grow", h("b.a-one", t.title), h("span.a-one.a-soft.a-small", { style: "display:block" }, t.al.artist)), h("span.a-soft.a-time", { style: "font-size:13px" }, clock(t.len)), h("span.a-bars", { "aria-hidden": "true" }, h("i"), h("i"), h("i")));

  const np = {};      // what's on the player: its cover, words and slider
  const player = sheets.player = h("section.a-sheet.a-player", { "aria-label": "Now playing" });
  np.cov = h("div.cov"); np.title = h("h3.a-h2", { style: "font-size:23px" }); np.artist = h("p.a-soft", { style: "font-size:15px;margin-top:2px" });
  np.start = h("span", "0:00"); np.end = h("span", "0:00"); np.words = h("div.a-lyrics");
  np.seek = h("input", { type: "range", min: "0", max: "1000", value: "0", "aria-label": "Place in the song", oninput: () => { np.held = true; song.at = np.seek.value / 1000 * now().len; showTime(); }, onchange: () => { np.held = false; } });
  const lyricsBtn = h("button.a-btn.alt", { style: "margin-top:auto", "aria-pressed": "false", onclick: () => { const on = player.classList.toggle("words"); lyricsBtn.setAttribute("aria-pressed", on); } }, icon("lyrics", 18), "Lyrics");
  np.glow = h("div.a-glow");
  player.append(np.glow, h("div.a-row", { style: "width:100%;justify-content:space-between" }, h("button.a-round", { "aria-label": "Close the player", onclick: () => closeSheet() }, icon("down", 22)), more()),
    np.cov, np.words, np.title, np.artist, h("span.a-small", { style: "margin-top:10px;padding:5px 13px;border-radius:calc(14px*var(--r));background:var(--a-chip)" }, "FLAC · 16-bit / 44.1 kHz"),
    h("div.a-seek", np.start, np.seek, np.end),
    h("div.a-row", { style: "gap:30px" }, h("button.a-round", { style: "background:none;box-shadow:none", "aria-label": "Back", onclick: () => skip(-1) }, icon("rw", 32)), playBtn(30), h("button.a-round", { style: "background:none;box-shadow:none", "aria-label": "Next song", onclick: () => skip(1) }, icon("ff", 32))), lyricsBtn);
  mini.addEventListener("click", () => growFrom(np.cov, miniCover));
  drag(player, { axis: "y", skip: "input,button", move: (dx, dy) => { player.style.transition = "none"; player.style.transform = "translateY(" + Math.max(0, dy) + "px)"; },
    end: (dx, dy, v) => { player.style.transition = ""; player.style.transform = ""; if (dy > 120 || v.y > 0.6) closeSheet(); } });

  setInterval(() => {
    if (app.classList.contains("asleep")) return;
    if (song.on && now()) { song.at += 0.25; if (song.at >= now().len) skip(1); else if (!np.held) showTime(); }
  }, 250);

  // follow a finger or the mouse. The page keeps the direction it scrolls in; the phone gets the other one.
  function drag(el, o) {
    let id = null, x0 = 0, y0 = 0, on = false, last = null, v = { x: 0, y: 0 };
    el.addEventListener("pointerdown", (e) => { if (e.button || (o.skip && e.target.closest(o.skip))) return; id = e.pointerId; x0 = e.clientX; y0 = e.clientY; on = false; last = e; v = { x: 0, y: 0 }; if (o.start) o.start(e); });
    el.addEventListener("pointermove", (e) => {
      if (e.pointerId !== id) return;
      const dx = (e.clientX - x0) / scale, dy = (e.clientY - y0) / scale;
      if (!on && Math.hypot(dx, dy) > 7) { on = true; el.setPointerCapture(id); }
      if (!on) return;
      const dt = Math.max(1, e.timeStamp - last.timeStamp);
      v = { x: 0.6 * v.x + 0.4 * (e.clientX - last.clientX) / scale / dt, y: 0.6 * v.y + 0.4 * (e.clientY - last.clientY) / scale / dt }; last = e;
      o.move(dx, dy);
    });
    const up = (e) => {
      if (e.pointerId !== id) return;
      id = null;
      const p = e.type === "pointercancel" ? last : e;      // the page took over to scroll: finish where the finger was
      if (on) o.end((p.clientX - x0) / scale, (p.clientY - y0) / scale, e.type === "pointercancel" ? { x: 0, y: 0 } : v);
      else if (o.tap && e.type === "pointerup") o.tap(e);
      else if (e.type === "pointercancel" && o.cancel) o.cancel();
      on = false;
    };
    el.addEventListener("pointerup", up); el.addEventListener("pointercancel", up);
  }

  // ---- Library ----
  const SECTIONS = [["songs", "Songs"], ["albums", "Albums"], ["artists", "Artists"], ["playlists", "Playlists"]];
  const wheel = { spin: 3, target: 3, open: false, stop: () => {} };
  const wheelBox = h("div.a-wheel"), stageBox = h("div.a-stage"), libBody = h("div.a-libbody");
  const glyphs = SECTIONS.map(([k]) => h("div.a-glyph", { "data-k": k, html: glyph(k), "aria-hidden": "true" }));
  stageBox.append(...glyphs);
  const secName = h("b"), secCount = h("span.a-soft.a-small"), dots = SECTIONS.map(() => h("i"));
  const sourceBtn = h("button.a-source", { "aria-label": "Where your music comes from", onclick: () => menu(sourceBtn, ["Everything", "This phone"], sourceBtn.dataset.v, (v) => { sourceBtn.dataset.v = v; sourceBtn.children[1].textContent = v; }) }, icon("wave", 16), h("span", "Everything"), icon("down", 14));
  sourceBtn.dataset.v = "Everything";
  const wheelWrap = h("div", { style: "display:contents" });
  pages.library.append(head("Library", sourceBtn), wheelBox,
    h("div.a-under", h("button.a-round.line", { "aria-label": "Previous section", onclick: () => turn(-1) }, icon("back", 20)), h("button.names", { "aria-label": "Open or close this section", onclick: () => setOpen(!wheel.open) }, secName, secCount), h("button.a-round.line", { "aria-label": "Next section", onclick: () => turn(1) }, icon("chevron", 20))),
    h("div.a-dots", { "aria-hidden": "true" }, dots), h("p.a-hint", "Tap a category to open it"), libBody);

  function paintWheel(spin) {
    wheel.spin = spin;
    glyphs.forEach((g, i) => {
      let o = (((i - spin) % 4) + 4) % 4; if (o >= 2) o -= 4;
      const a = Math.abs(o), side = o < 0 ? -1 : 1;
      const k = a <= 1 ? 1 - 0.38 * a : 0.62 - 0.32 * (a - 1), turnBy = a <= 1 ? -o * 28 : -side * 28 * (2 - a), x = a <= 1 ? o * 210 : side * 210 * (2 - a);
      g.style.transform = "translateX(" + x.toFixed(1) + "px) perspective(900px) rotateY(" + turnBy.toFixed(1) + "deg) scale(" + k.toFixed(3) + ")";
      g.style.opacity = (a <= 1 ? 1 - 0.4 * a : 0.6 * (2 - a)).toFixed(2);
      g.style.zIndex = 10 - Math.round(a * 4);
      g.classList.toggle("on", a < 0.5);
    });
  }
  const secKey = () => SECTIONS[wheel.target][0];
  function nameSection() {
    const k = secKey(), n = { songs: TRACKS.length, albums: ALBUMS.length, artists: ALBUMS.length, playlists: lists.length }[k];
    secName.textContent = SECTIONS[wheel.target][1]; secCount.textContent = plural(n, k.slice(0, -1));
    dots.forEach((d, i) => d.classList.toggle("on", i === wheel.target));
  }
  function turn(step, ms) {
    wheel.target = (((wheel.target + step) % 4) + 4) % 4;
    wheel.stop();
    let to = wheel.target; while (to - wheel.spin > 2) to -= 4; while (to - wheel.spin < -2) to += 4;
    if (step > 0 && to < wheel.spin) to += 4; if (step < 0 && to > wheel.spin) to -= 4;
    wheel.stop = tween(wheel.spin, to, ms || 600, paintWheel);
    nameSection(); sizeLibrary();
    if (wheel.open) fillLibrary(step > 0 ? 1 : -1);
  }
  function setOpen(on) { wheel.open = on; sizeLibrary(); if (on) fillLibrary(1); else { libBody.replaceChildren(); pages.library.scrollTo({ top: 0, behavior: "smooth" }); } }
  function openSection(k) {
    const i = SECTIONS.findIndex((s) => s[0] === k);
    if (i !== wheel.target) { wheel.target = i; wheel.stop(); paintWheel(i); nameSection(); }
    setOpen(true);
  }
  function sizeLibrary() {
    const rack = wheel.open && secKey() === "playlists", dockH = now() ? 158 : 90, top = app.closest(".full") ? 66 : 92;
    const room = height - top - 76 - 268 - dockH, tight = room < 170, rackH = clamp(room + (tight ? 44 : 0), 128, 300);
    wheelBox.style.height = (!wheel.open ? 344 : rack ? rackH + 8 : 194) + "px";
    wheelBox.style.setProperty("--gs", (0.55 * (0.4 + 0.6 * rackH / 300)).toFixed(3));
    wheelBox.style.setProperty("--rs", ((rackH - 10) / 440).toFixed(4));
    wheelBox.classList.toggle("open", wheel.open); wheelBox.classList.toggle("rack", rack);
    pages.library.querySelector(".a-hint").style.display = wheel.open ? "none" : "";
    lcd.classList.toggle("tight", tight);
  }
  let spin0 = 0;
  drag(wheelBox, { axis: "x", skip: ".a-rack", start: () => { wheel.stop(); spin0 = wheel.spin; }, move: (dx) => paintWheel(spin0 - dx / (wheel.open ? 130 : 210)),
    end: (dx, dy, v) => {
      const flung = wheel.spin - v.x * (wheel.open ? 1.4 : 0.9); let step = clamp(Math.round(flung) - Math.round(spin0), -3, 3);
      if (!step && Math.abs(dx) > 30) step = dx < 0 ? 1 : -1;
      if (step) turn(step, 520); else wheel.stop = tween(wheel.spin, Math.round(spin0), 360, paintWheel);
    },
    cancel: () => paintWheel(Math.round(spin0)),
    tap: (e) => {
      const r = wheelBox.getBoundingClientRect(), x = (e.clientX - r.left - r.width / 2) / scale;
      if (Math.abs(x) < (wheel.open ? 80 : 131)) setOpen(!wheel.open); else { turn(x < 0 ? -1 : 1); if (!wheel.open) setOpen(true); }
    } });

  // a row of covers that glides and settles (Cover Flow), going round and round
  function flow(items, face, pick, start) {
    let at = start || 0, stop = () => {}, from = 0;
    const n = items.length, box = h("div.a-flow", { tabindex: "0", role: "listbox", "aria-label": "Covers. Use the left and right arrows" }), name = h("div.a-flowname", h("b"), h("span.a-soft.a-small"));
    const els = items.map((it) => { const e = h("div", { style: "--c0:" + it.c[0] + ";--c1:" + it.c[1], html: face ? PERSON : "" }); return e; });
    if (face) box.classList.add("people");
    box.append(...els);
    const mid = () => ((Math.round(at) % n) + n) % n;
    const paint = (v) => {
      at = v;
      els.forEach((e, i) => {
        let o = (((i - v) % n) + n) % n; if (o > n / 2) o -= n;
        const f = Math.min(1, Math.abs(o) / 3.5);
        e.style.transform = "translateX(" + (o * 56).toFixed(1) + "px) perspective(700px) rotateY(" + (-Math.sign(o) * 65 * f).toFixed(1) + "deg) scale(" + (1 - 0.3 * f).toFixed(3) + ")";
        e.style.zIndex = 20 - Math.round(Math.abs(o) * 4); e.style.opacity = Math.abs(o) > 2.8 ? 0 : 1; e.style.filter = "brightness(" + (1 - 0.32 * Math.min(1, Math.abs(o))).toFixed(2) + ")";
      });
      const it = items[mid()]; name.firstChild.textContent = it.name; name.lastChild.textContent = it.sub;
    };
    const to = (t, ms) => { stop(); stop = tween(at, t, ms || 420, paint); };
    drag(box, { start: () => { stop(); from = at; }, move: (dx) => paint(from - dx / 90), end: (dx, dy, v) => to(Math.round(at - v.x * 2.6), 700), cancel: () => to(Math.round(at)),
      tap: (e) => { const r = box.getBoundingClientRect(), x = (e.clientX - r.left - r.width / 2) / scale; if (Math.abs(x) < 92) pick(items[mid()], els[mid()]); else to(Math.round(at) + (x < 0 ? -1 : 1)); } });
    box.addEventListener("keydown", (e) => { if (e.key === "ArrowLeft" || e.key === "ArrowRight") { e.preventDefault(); to(Math.round(at) + (e.key === "ArrowLeft" ? -1 : 1)); } else if (e.key === "Enter") pick(items[mid()], els[mid()]); });
    paint(at);
    return [box, name];
  }

  let sortUp = true; const grid = { albums: false, artists: false };
  function fillLibrary(dir) {
    const k = secKey(); let body;
    if (k === "songs") {
      const all = [...TRACKS].sort((a, b) => a.title.localeCompare(b.title) * (sortUp ? 1 : -1));
      const list = h("div", all.map((t, i) => songRow(t, all, i)));
      body = [h("button.a-link.a-small", { style: "margin:6px 0 4px", onclick: () => { sortUp = !sortUp; fillLibrary(sortUp ? -1 : 1); } }, icon("sort", 17), sortUp ? "A-Z" : "Z-A"), list];
    } else if (k === "playlists") body = [deck];
    else {
      const people = k === "artists", items = people ? ALBUMS.map((al) => ({ name: al.artist, sub: plural(al.songs.length, "track"), c: al.c, al })).sort((a, b) => a.name.localeCompare(b.name)) : ALBUMS.map((al) => ({ name: al.name, sub: al.artist, c: al.c, al })).sort((a, b) => a.name.localeCompare(b.name));
      const open = (it, el) => openDetail({ title: it.name, sub: it.sub, c: it.c, tracks: TRACKS.filter((t) => t.al === it.al), person: people }, el);
      body = [h("button.a-link.a-small", { style: "margin:6px 0 4px", onclick: () => { grid[k] = !grid[k]; fillLibrary(1); } }, grid[k] ? "Show as covers" : "Show as grid"),
        grid[k] ? h("div.a-grid" + (people ? ".people" : ""), items.map((it) => h("button", { onclick: (e) => open(it, e.currentTarget.firstChild) }, h("span.a-cover", { style: "--c0:" + it.c[0] + ";--c1:" + it.c[1] }), h("b.a-one", { style: "display:block;font-weight:600" }, it.name), h("span.a-one.a-soft.a-small", { style: "display:block" }, it.sub)))) : flow(items, people, open)];
    }
    const wrap = h("div.a-swap", body); wrap.style.setProperty("--dir", dir);
    libBody.replaceChildren(wrap);
    if (k === "playlists") { rack.build(); paintDeck(deckAt.at); nameCd(); }
  }

  let detail = null;
  function openDetail(d, from) {
    closeDetail();
    detail = h("section.a-detail" + (d.person ? ".person" : ""), { "aria-label": d.title }, h("div.a-row", { style: "justify-content:space-between" }, h("button.a-round", { "aria-label": "Back", onclick: closeDetail }, icon("back", 22)), more()),
      h("div.a-cover", { style: "--c0:" + d.c[0] + ";--c1:" + d.c[1] }), h("div", { style: "text-align:center" }, h("h3.a-h2", d.title), h("p.a-soft", { style: "margin-top:3px" }, d.sub),
        h("div.a-row", { style: "justify-content:center;margin:16px 0 20px" }, h("button.a-round", { "aria-label": "Shuffle", style: "width:50px;height:50px;border-radius:calc(25px*var(--r))", onclick: () => { const q = [...d.tracks].sort(() => Math.random() - 0.5); play(q, 0); } }, icon("shuffle", 21)),
          h("button.a-btn", { style: "min-height:50px;width:168px;border-radius:calc(25px*var(--r))", onclick: () => play(d.tracks, 0) }, icon("play", 16), "Play"))), h("div", d.tracks.map((t, i) => songRow(t, d.tracks, i))));
    detail.style.setProperty("--dir", 1);
    app.insertBefore(detail, fade);
    growFrom(detail.querySelector(".a-cover"), from);
  }
  function closeDetail() {
    if (!detail) return;
    const d = detail; detail = null; d.inert = true;
    if (still.matches) d.remove(); else d.animate([{ opacity: 1 }, { opacity: 0, transform: "translateX(40px)" }], { duration: 200, easing: "ease-in", fill: "forwards" }).onfinish = () => d.remove();
  }

  // ---- the CD rack: the reader lets go of one disc, travels, takes hold of the next and lights up in its colour ----
  const railBox = h("div.r-rail"), reader = h("div.r-reader", h("div.r-arm", { html: '<svg width="55" height="36" viewBox="0 0 55 36"><path d="M0 6H54.58A18 18 0 0 0 54.58 30H0Z" fill="#a9cbe0" fill-opacity=".45"/><path class="r-tint" d="M0 6H54.58A18 18 0 0 0 54.58 30H0Z" fill="var(--rc)"/><path d="M0 6H54.58A18 18 0 0 0 54.58 30H0Z" fill="url(#dArm)"/><path d="M0 6H54.58M0 30H54.58" stroke="#fff" stroke-opacity=".5" stroke-width="1.3" stroke-linecap="round"/></svg>' }),
    h("div.r-ring", { html: '<svg width="36" height="36" viewBox="0 0 36 36"><circle cx="18" cy="18" r="17.4" fill="#a9cbe0" fill-opacity=".45"/><circle class="r-tint" cx="18" cy="18" r="17.4" fill="var(--rc)"/><circle cx="18" cy="18" r="17.4" fill="url(#dGlass)"/><path d="M4.58 6A18 18 0 1 1 4.58 30" fill="none" stroke="#fff" stroke-opacity=".5" stroke-width="1.3" stroke-linecap="round"/></svg>' }));
  const rackBox = h("div.a-rack.lit.arm.ringon", { "aria-hidden": "true" }, h("div.r-halo"), h("div.r-bar", h("i.r-tint")), railBox, reader);
  wheelBox.append(stageBox, rackBox);
  const rack = {
    sel: 2, scroll: 0, run: 0, fresh: -1,
    y: (i) => 98 + i * 92,
    build() {
      railBox.replaceChildren(...lists.map((l, i) => h("div.r-disc" + (i === rack.sel ? ".here.covered" : "") + (i === rack.fresh ? ".fresh" : ""), { style: "top:" + (rack.y(i) - 38) + "px" }, h("i.halo"), h("div.cd", { html: disc(l.colour, true) }), h("div.glass-lid", { html: LID }))));
      rack.fresh = -1; rack.place();
    },
    place() {
      const y = rack.y(rack.sel); if (y + rack.scroll > 340) rack.scroll = 340 - y; if (y + rack.scroll < 100) rack.scroll = 100 - y;
      railBox.style.transform = "translateY(" + rack.scroll + "px)"; rackBox.style.setProperty("--ry", y + rack.scroll + "px"); rackBox.style.setProperty("--rc", lists[rack.sel].colour);
    },
    async go(i, then) {
      const run = ++rack.run, c = rackBox.classList, d = () => [...railBox.children];
      const step = async (ms) => { await wait(ms); return run === rack.run; };
      rack.sel = i;
      d().forEach((n) => n.classList.remove("covered")); c.remove("lit");
      if (!(await step(200))) return; c.remove("ringon");
      if (!(await step(300))) return; c.remove("arm");
      if (!(await step(260))) return; d().forEach((n, j) => n.classList.toggle("here", j === i)); rack.place();
      if (!(await step(460))) return; c.add("arm");
      if (!(await step(260))) return; c.add("ringon");
      if (!(await step(300))) return; if (d()[i]) d()[i].classList.add("covered");
      if (!(await step(250))) return; c.add("lit"); then();
    },
  };
  drag(rackBox, { move: () => {}, end: (dx, dy) => { if (Math.abs(dy) > 24) insert(clamp(rack.sel + (dy < 0 ? 1 : -1) * clamp(Math.round(Math.abs(dy) / 70), 1, 4), 0, lists.length - 1), true); }, tap: () => {} });

  // ---- the row of CDs under it ----
  const deckAt = { at: 2, stop: () => {}, busy: false };
  const lcdNo = h("b"), lcdOf = h("span"), lcd = h("div.a-lcd", { role: "status" }, h("span", "PLAYLIST"), lcdNo, lcdOf);
  const nudge = h("span.a-nudge", { "aria-hidden": "true" }, icon("up", 16)), cds = h("div.a-cds", { tabindex: "0", role: "listbox", "aria-label": "Playlists. Left and right to browse, up or Enter to play" }, nudge);
  const cdName = h("b.a-one"), cdSub = h("span.a-small.a-soft");
  const deck = h("div.a-deck", { style: "padding:0" }, lcd, cds, h("button.name", { style: "display:block;width:100%", onclick: () => { const l = lists[browse()]; openDetail({ title: l.name, sub: plural(l.tracks.length, "song"), c: [l.colour, "#17131f"], tracks: l.tracks }); } }, cdName, cdSub),
    h("button.a-new", { onclick: () => ask("New playlist", "Name it", "Create", (name) => {
      lists.push({ name, colour: COLOURS[lists.length % COLOURS.length], tracks: [TRACKS[lists.length % TRACKS.length], TRACKS[(lists.length * 5) % TRACKS.length]] });
      rack.fresh = lists.length - 1; rack.build(); buildCds(); nameSection(); lcdOf.textContent = "OF " + two(lists.length); slideTo(lists.length - 1); toast([name], " is on the rack");
    }) }, "+ New playlist"));
  let cdEls = [], playing = 2;
  const browse = () => clamp(Math.round(deckAt.at), 0, lists.length - 1);
  function buildCds() { for (const c of cdEls) c.remove(); cdEls = lists.map((l) => h("div.cd", { html: disc(l.colour, false) })); cds.append(...cdEls); }
  function paintDeck(v) {
    deckAt.at = v;
    cdEls.forEach((c, i) => {
      const o = i - v, a = Math.abs(o), k = Math.min(1, a);
      c.style.transform = "translate(" + (o * 70).toFixed(1) + "px," + (-2 + 8 * k).toFixed(1) + "px) scale(" + (1 - 0.38 * k).toFixed(3) + ")";
      c.style.opacity = a <= 1 ? 1 - 0.45 * a : a <= 2 ? 0.55 - 0.25 * (a - 1) : Math.max(0, 0.3 - 0.3 * (a - 2)); c.style.zIndex = 10 - Math.round(a);
    });
  }
  function nameCd() {
    const i = browse(), l = lists[i], on = i === playing; cdName.textContent = l.name; cdSub.classList.toggle("in", on);
    cdSub.textContent = on ? "In the player · tap the name to open it" : plural(l.tracks.length, "song") + " · swipe up to play";
    if (lcdNo.textContent !== two(playing + 1)) { lcdNo.textContent = two(playing + 1); lcdNo.classList.remove("tick"); void lcdNo.offsetWidth; lcdNo.classList.add("tick"); }
    lcdOf.textContent = "OF " + two(lists.length);
  }
  function slideTo(i, ms) { deckAt.stop(); deckAt.stop = tween(deckAt.at, clamp(i, 0, lists.length - 1), ms || 450, (v) => { paintDeck(v); nameCd(); }); }
  function insert(i, bySwipe) {
    playing = i; if (bySwipe) slideTo(i); nameCd();
    rack.go(i, () => play(lists[i].tracks, 0));
  }
  async function fly(from) {
    if (deckAt.busy) return; deckAt.busy = true;
    const i = browse(), c = cdEls[i].firstChild; nudge.style.opacity = 0;
    if (!still.matches) await c.animate([{ transform: "translateY(" + (from || 0) + "px)", opacity: 1 }, { transform: "translateY(-130px) scale(.4)", opacity: 0 }], { duration: 460, easing: "cubic-bezier(.5,0,.8,.4)" }).finished;
    c.style.transform = ""; insert(i);
    if (!still.matches) c.animate([{ transform: "translateY(16px) scale(.6)", opacity: 0 }, { transform: "none", opacity: 1 }], { duration: 450, easing: "cubic-bezier(.3,1.5,.5,1)" });
    nudge.style.opacity = ""; deckAt.busy = false;
  }
  let at0 = 0, way = "";
  drag(cds, { start: () => { deckAt.stop(); at0 = deckAt.at; way = ""; },
    move: (dx, dy) => {
      if (!way) way = Math.abs(dx) > Math.abs(dy) ? "x" : "y";
      if (way === "x") { let v = at0 - dx / 70; const m = lists.length - 1; if (v < 0) v *= 0.35; if (v > m) v = m + (v - m) * 0.35; paintDeck(v); nameCd(); }
      else if (!deckAt.busy) { const u = Math.min(0, dy); cdEls[browse()].firstChild.style.transform = "translateY(" + u + "px) scale(" + (1 + u / 420) + ")"; }
    },
    end: (dx, dy, v) => {
      if (way === "x") { slideTo(Math.round(deckAt.at - v.x * 2.2), 520); return; }
      if (dy < -28) fly(dy); else { const c = cdEls[browse()].firstChild; c.style.transition = "transform 260ms"; c.style.transform = ""; setTimeout(() => { c.style.transition = ""; }, 280); }
    },
    cancel: () => slideTo(Math.round(deckAt.at)),
    tap: (e) => { const r = cds.getBoundingClientRect(), o = Math.round((e.clientX - r.left - r.width / 2) / scale / 70); if (o) slideTo(browse() + o); else fly(); } });
  cds.addEventListener("keydown", (e) => { const d = { ArrowLeft: -1, ArrowRight: 1 }[e.key]; if (d) { e.preventDefault(); slideTo(browse() + d); } else if (e.key === "Enter" || e.key === "ArrowUp") { e.preventDefault(); fly(); } });

  // ---- points ----
  const strips = [];
  function pointsStrip() {
    const v = h("i"), n = h("b"), l = h("span.a-small.a-soft");
    const s = h("div.a-points.a-box", icon("flame", 17), h("span", "5 days"), h("div.a-grow", l, h("div.a-meter", v)), h("span", n, h("b", " pts")));
    s.show = (p) => { n.textContent = Math.round(p); v.style.setProperty("--v", me.bar); l.textContent = "Level " + me.level; }; s.show(me.points); strips.push(s); return s;
  }
  let stopPoints = () => {};
  function award(n, why) {
    const from = me.points; me.points = Math.max(0, me.points + n); me.today += n;
    if (n > 0 && why) me.bar += n / 800;
    const up = me.bar >= 1; if (up) { me.bar -= 1; me.level++; me.free++; }
    stopPoints(); stopPoints = tween(from, me.points, 700, (p) => { for (const s of strips) s.show(p); });
    if (why) toast([(n < 0 ? "" : "+") + n + " points"], up ? " · Level " + me.level + "! A free crate is waiting" : " · " + why);
  }
  const boost = (n, kind) => { const p = pet(me.pet); return Math.round(n * (100 + (p.boosts === kind || kind === "focus" ? bonus(p) : 0)) / 100); };

  // ---- Home ----
  function petLine() {
    const due = todos.find((t) => !t.done && t.d !== null && t.d <= 1);
    if (due) return { mood: "worried", text: "“" + due.t + "” is due " + (due.d ? "tomorrow." : "today.") };
    if (me.today > 0) return { mood: "happy", text: "Nice work! That's " + me.today + " points today." };
    return { mood: "", text: "All caught up. Fancy a focus session?" };
  }
  const sec = (title, fn) => h("div.a-sec", h("h3.a-h2", title), fn && h("button.a-link", { style: "font-size:13px", onclick: fn }, "See all ›"));
  function drawHome() {
    const hour = new Date().getHours(), l = petLine(), p = pet(me.pet), due = todos.filter((t) => !t.done && t.d !== null).sort((a, b) => a.d - b.d).slice(0, 3), keep = pages.home.scrollTop, five = TRACKS.slice(-5).reverse();
    pages.home.replaceChildren(
      h("div.a-me", h("div.a-face", { html: '<svg viewBox="0 0 84 84"><circle cx="42" cy="32" r="14" fill="#9a9aa0"/><path d="M14 84a28 30 0 0 1 56 0Z" fill="#9a9aa0"/></svg>' }), h("div.a-grow", h("p.a-soft", { style: "font-size:13px;margin-top:3px" }, "Good " + (hour < 12 ? "morning" : hour < 18 ? "afternoon" : "evening")), h("h2", { style: "font-size:27px;line-height:1.25;font-weight:600" }, "Guest"),
        h("button.a-btn.alt", { style: "margin-top:8px", onclick: () => toast("Accounts are made in the app. This is only a preview") }, "Sign up / in")), more()),
      h("div.a-pet.a-box", { onclick: () => openSheet("pets") }, h("img.a-bob", { src: petPic(p, l.mood), width: "70", height: "70", alt: p.name }), h("div.a-grow", h("b", { style: "font-size:13px;line-height:1.35;display:block" }, l.text), h("span.a-soft", { style: "font-size:11.5px" }, p.name + " · " + me.points + " pts" + (me.free ? " · " + me.free + " free" : ""))),
        h("div", h("button.a-btn", { onclick: (e) => { e.stopPropagation(); openSheet("focus"); } }, "Focus"), h("button.a-btn.alt", { onclick: (e) => { e.stopPropagation(); openSheet("pets"); } }, "Pets"))),
      sec("Albums", () => { go("library"); openSection("albums"); }),
      h("div.a-strip", [5, 3, 0, 4, 1, 2].map((i) => ALBUMS[i]).map((al) => h("button.a-poster", { style: "--c0:" + al.c[0] + ";--c1:" + al.c[1], onclick: (e) => openDetail({ title: al.name, sub: al.artist, c: al.c, tracks: TRACKS.filter((t) => t.al === al) }, e.currentTarget) }, h("span", h("b", al.name), al.artist)))),
      sec("Songs", () => { go("library"); openSection("songs"); }), h("div", five.map((t, i) => songRow(t, five, i))),
      due.length ? sec("Due soon", () => go("todos")) : "", due.map((t) => h("button.a-song", { onclick: () => go("todos") }, h("i", { style: "width:4px;height:34px;border-radius:calc(2px*var(--r));background:" + SUBJECT[t.s] }), h("span.a-grow", h("b.a-one", t.t), h("span.a-soft.a-small", when(t.d))))));
    pages.home.scrollTop = keep;
  }

  // ---- To-dos ----
  const when = (d) => (d === null ? "" : d === 0 ? "Due today" : d === 1 ? "Due tomorrow" : "Due in " + d + " days");
  const HEAT = { flame: "#ff5a1f", steam: "#f0a33a", gas: "#8a93a6" };
  const filter = { Show: "To do", Subject: "All", Sort: "Due date" };
  const todoList = h("div"), todoSub = h("p.a-soft", { style: "font-size:14px;margin:-2px 0 12px" });
  const newTodo = h("input.a-in", { placeholder: "Add a to-do and press Enter", maxlength: "80", "aria-label": "New to-do" });
  const progress = (t) => (t.done ? 1 : t.steps ? t.steps.filter((s) => s[1]).length / t.steps.length : t.p);
  const cards = new Map();
  function todoCard(t) {
    const pct = h("span.a-soft", { style: "font-size:12px;width:34px;text-align:right" }), meta = h("p.a-soft", { style: "font-size:12.5px;margin-top:3px" });
    const range = h("input", { type: "range", min: "0", max: "100", "aria-label": "Progress on " + t.t, disabled: !!t.steps, oninput: () => { t.p = range.value / 100; show(); }, onchange: () => { if (t.p >= 1 && !t.done) tick(t); } });
    const box = h("div.a-todo.a-box", { style: "--tc:" + SUBJECT[t.s] },
      h("div.a-row", { style: "align-items:flex-start;gap:6px" }, h("div.a-grow", h("span", { style: "display:flex;gap:9px" }, t.heat && h("span", { style: "color:" + HEAT[t.heat] + ";padding-top:1px" }, icon(t.heat, 17)), h("span.title", t.t)), meta),
        t.steps && h("button.a-round", { style: "background:none;box-shadow:none;width:34px", "aria-label": "Show the steps", "aria-expanded": "false", onclick: (e) => e.currentTarget.setAttribute("aria-expanded", box.classList.toggle("more")) }, icon("down", 18, "chev")),
        h("button.a-check", { "aria-label": "Done: " + t.t, onclick: () => tick(t), html: TICK })),
      h("div.a-row", { style: "gap:12px;margin-top:4px" }, range, pct),
      t.steps && h("div.a-steps", h("div", { style: "padding-top:0" }, t.steps.map((s) => { const b = h("button.a-step" + (s[1] ? ".done" : ""), { onclick: () => { s[1] = s[1] ? 0 : 1; b.classList.toggle("done", !!s[1]); show(); if (progress(t) === 1 && !t.done) tick(t); }, html: TICK }, h("span", s[0])); return b; }))));
    function show() {
      const v = progress(t); range.value = v * 100; range.style.setProperty("--v", v); pct.textContent = Math.round(v * 100) + "%"; box.classList.toggle("done", t.done);
      meta.textContent = [t.s, when(t.d), t.steps && t.steps.filter((s) => s[1]).length + "/" + t.steps.length + " steps", v > 0 && v < 1 && "In progress", t.every].filter(Boolean).join("  ·  ");
    }
    box.show = show; show(); return box;
  }
  function tick(t) {
    t.done = !t.done; const c = cards.get(t); if (c) c.show();
    if (t.done) { t.got = boost(t.d === null ? 5 : t.d === 0 ? 10 : 10 + 5 * Math.min(t.d, 7), "to-dos"); award(t.got, t.d ? "Finished " + (t.d === 1 ? "a day" : t.d + " days") + " early" : "Nice one"); }
    else { award(-t.got, "Unticked"); }
    countTodos();
    if (filter.Show !== "All") setTimeout(() => slide(todoList, drawTodos), still.matches ? 0 : 850);
  }
  function countTodos() { const o = todos.filter((t) => !t.done); todoSub.textContent = plural(o.length, "to-do") + " open · " + o.filter((t) => t.d === 0).length + " due today"; }
  function drawTodos() {
    let l = todos.filter((t) => (filter.Show === "All" || (filter.Show === "Done") === t.done) && (filter.Subject === "All" || (t.s || "None") === filter.Subject));
    const far = (t) => (t.d === null ? 99 : t.d);
    l = filter.Sort === "Name" ? l.sort((a, b) => a.t.localeCompare(b.t)) : l.sort((a, b) => far(a) - far(b));
    const want = l.map((t) => { if (!cards.has(t)) cards.set(t, todoCard(t)); return cards.get(t); });
    todoList.replaceChildren(...want, ...(want.length ? [] : [h("p.a-soft", { style: "text-align:center;padding:30px 0" }, filter.Show === "Done" ? "Nothing ticked off yet." : "All done. Lovely.")]));
    countTodos();
  }
  function drop(k, items) {
    const v = h("span", filter[k]), b = h("button.a-drop.a-box", { onclick: () => menu(b, typeof items === "function" ? items() : items, filter[k], (x) => { filter[k] = x; v.textContent = x; slide(todoList, drawTodos); }) }, h("span.a-soft", k), h("span", v, icon("down", 15)));
    return b;
  }
  function addTodo() {
    const v = newTodo.value.trim(); if (!v) { newTodo.focus({ preventScroll: true }); return; }
    const d = /\btomorrow\b/i.test(v) ? 1 : /\btoday\b/i.test(v) ? 0 : null, s = Object.keys(SUBJECT).find((x) => x && v.toLowerCase().includes(x.toLowerCase())) || "";
    todos.unshift({ t: v, s, d, p: 0, done: false }); newTodo.value = ""; filter.Show = filter.Show === "Done" ? "To do" : filter.Show; slide(todoList, drawTodos);
  }
  newTodo.addEventListener("keydown", (e) => { if (e.key === "Enter") addTodo(); });
  pages.todos.append(head("To-dos"), todoSub, pointsStrip(), h("div.a-row", newTodo, btn("Add", addTodo)),
    h("div", { style: "display:grid;grid-template-columns:1fr 1fr;gap:10px;margin:12px 0 16px" }, drop("Show", ["To do", "Done", "All"]), drop("Subject", () => ["All", ...new Set(todos.map((t) => t.s || "None"))]), drop("Sort", ["Due date", "Name"])), todoList);

  // ---- Study: flashcards, pods and notes ----
  const studyTitle = h("h2.a-h1"), studyBody = h("div"), STUDY = [["cards", "Flashcards"], ["pods", "Pods"], ["notes", "Notes"]];
  const studyTabs = STUDY.map(([k, t]) => h("button.a-chip", { onclick: () => openStudy(k) }, t));
  pages.study.append(h("div.a-head", studyTitle, more()), h("div.a-tabs", studyTabs), studyBody);
  function swapStudy(dir, ...kids) { const w = h("div.a-swap", kids); w.style.setProperty("--dir", dir); studyBody.replaceChildren(w); pages.study.scrollTop = 0; return w; }
  function openStudy(k, quiet) {
    const was = STUDY.findIndex((s) => s[0] === studyTab), i = STUDY.findIndex((s) => s[0] === k); studyTab = k; studyTitle.textContent = STUDY[i][1];
    studyTabs.forEach((b, j) => b.classList.toggle("on", j === i));
    ({ cards: drawDecks, pods: drawPods, notes: drawNotes })[k](i >= was ? 1 : -1); if (!quiet) tell(k);
  }
  const dueIn = (d) => d.cards.filter((c) => c.due);
  function drawDecks(dir) {
    const n = decks.reduce((s, d) => s + dueIn(d).length, 0), name = h("input.a-in", { placeholder: "New deck name, e.g. Organic Chemistry", maxlength: "40", "aria-label": "New deck name" });
    const add = () => { const v = name.value.trim(); if (!v) { name.focus({ preventScroll: true }); return; } const d = { name: v, cards: [] }; decks.push(d); drawDeck(d, 1); };
    name.addEventListener("keydown", (e) => { if (e.key === "Enter") add(); });
    swapStudy(dir || -1, pointsStrip(), h("p.a-soft", { style: "margin-bottom:16px" }, n ? plural(n, "card") + " to study today." : "Nothing left to study today. Go you."),
      decks.map((d) => h("div.a-item.a-box", h("button.a-grow", { onclick: () => drawDeck(d, 1) }, h("b.a-one", d.name), h("span.a-soft.a-small", plural(d.cards.length, "card") + " · " + dueIn(d).length + " to study")), dueIn(d).length ? btn("Study", () => study(d)) : btn("Open", () => drawDeck(d, 1), "alt"))),
      h("div", { style: "display:grid;gap:12px;justify-items:start;margin-top:22px" }, name, btn("Create deck", add)));
  }
  function drawDeck(d, dir) {
    const f = h("input.a-in", { placeholder: "Front: the question", maxlength: "120", "aria-label": "Front" }), b = h("input.a-in", { placeholder: "Back: the answer", maxlength: "160", "aria-label": "Back" });
    const add = () => { if (!f.value.trim() || !b.value.trim()) { (f.value.trim() ? b : f).focus({ preventScroll: true }); return; } d.cards.push({ f: f.value.trim(), b: b.value.trim(), due: true }); drawDeck(d, 0); };
    b.addEventListener("keydown", (e) => { if (e.key === "Enter") add(); });
    swapStudy(dir, h("button.a-link", { onclick: () => drawDecks(-1) }, icon("back", 16), "All decks"), h("h3.a-h2", { style: "margin:6px 0 2px" }, d.name), h("p.a-soft.a-small", plural(d.cards.length, "card") + " · " + dueIn(d).length + " due"),
      h("div.a-row", { style: "margin:14px 0 20px" }, d.cards.length ? btn(dueIn(d).length ? "Study " + dueIn(d).length + " due" : "Practise all", () => study(d)) : ""),
      h("div.a-box", { style: "padding:14px;display:grid;gap:10px;justify-items:start;margin-bottom:18px" }, h("span.a-label", "Add a card"), f, b, btn("Add card", add)),
      d.cards.map((c) => h("div.a-item.a-box", { style: "min-height:0" }, h("div.a-grow", h("b", c.f), h("span.a-soft.a-small", c.b)))));
  }
  function study(d) {
    const due = dueIn(d), queue = due.length ? due : [...d.cards], total = queue.length; let doneN = 0, again = 0;
    const count = h("span.a-soft.a-small"), bar = h("i"), flip = h("div.a-flip"), foot = h("div");
    swapStudy(1, h("button.a-link", { onclick: () => drawDecks(-1) }, icon("back", 16), d.name), h("div.a-row", { style: "justify-content:space-between;margin:4px 0 8px" }, h("span.a-label", "Review"), count), h("div.a-meter", bar), flip, foot);
    const tally = () => { count.textContent = doneN + " of " + total + " done · " + queue.length + " left"; bar.style.setProperty("--v", doneN / total); };
    function next() {
      tally(); const c = queue[0];
      if (!c) {
        award(boost(10, "cards"), "Finished a study session");
        const p = pet(me.pet); flip.replaceChildren(h("div", { style: "text-align:center;padding:26px 0" }, h("img.a-pop", { src: petPic(p, "happy"), width: "150", height: "150", alt: p.name }), h("h3.a-h2", { style: "margin-top:12px" }, "All done!"), h("p.a-soft", { style: "margin-top:4px" }, plural(total, "card") + " reviewed · " + again + " repeated")));
        foot.replaceChildren(btn("Back to decks", () => drawDecks(-1), "big")); return;
      }
      const card = h("button", { "aria-label": "Turn the card over", onclick: turnOver }, h("span.a-side", { "data-t": "QUESTION" }, h("big", c.f)), h("span.a-side.back", { "data-t": "ANSWER" }, h("span.a-soft", { style: "font-size:13px" }, c.f), h("big", c.b)));
      flip.classList.remove("shown"); flip.replaceChildren(card); foot.replaceChildren(btn("Show answer", turnOver));
      if (!still.matches) flip.animate([{ opacity: 0, transform: "translateX(60px)" }, { opacity: 1, transform: "none" }], { duration: 320, easing: "cubic-bezier(.2,.8,.2,1)" });
      function turnOver() {
        if (flip.classList.toggle("shown")) foot.replaceChildren(h("div.a-rates.a-swap", [["Again", "again today"], ["Hard", "1 day"], ["Good", "1 day"], ["Easy", "4 days"]].map(([t, w]) => h("div", btn(t, () => rate(t), t === "Good" ? "" : "alt"), w))), h("p.a-soft.a-small", { style: "margin-top:14px" }, "How well did you know it? The time under each button is when the card comes back."));
        else foot.replaceChildren(btn("Show answer", turnOver));
      }
      async function rate(t) {
        foot.inert = true; queue.shift(); if (t === "Again") { queue.push(c); again++; } else { c.due = false; doneN++; }
        if (!still.matches) await flip.animate([{ transform: "none", opacity: 1 }, { transform: t === "Again" ? "translateX(-300px) rotate(-10deg)" : "translateX(300px) rotate(10deg)", opacity: 0 }], { duration: 240, easing: "ease-in" }).finished;
        foot.inert = false; next();
      }
    }
    next();
  }
  const POD = [["4.1", "Cell biology", ["Cells and microscopes.pdf", "Osmosis potato practical.docx"]], ["4.2", "Organisation", ["Heart and blood vessels.pdf"]], ["4.4", "Bioenergetics", ["Photosynthesis.pdf"]]];
  function drawPods(dir) {
    const find = h("input.a-in", { placeholder: "Search this pod", "aria-label": "Search this pod", oninput: () => fill(find.value.trim().toLowerCase()) }), fold = h("div.a-fold.a-box"), info = h("span");
    const card = h("div.a-box", { style: "padding:13px 15px;margin:12px 0 18px;background:var(--a-card);font-size:13px" }, h("b", { style: "display:block;font-size:14px;font-weight:600" }, "Following GCSE Biology"), info);
    const SORTED = "4 documents, sorted by the AI on your device and matched to your course"; info.textContent = SORTED;
    function fill(q) {
      const show = POD.map(([n, t, docs]) => [n, t, docs.filter((x) => !q || (n + t + x).toLowerCase().includes(q))]).filter((x) => x[2].length);
      fold.replaceChildren(...(show.length ? show : []).map(([n, t, docs]) => {
        const w = h("div" + (q ? ".more" : ""), h("button.a-folder", { "aria-expanded": q ? "true" : "false", onclick: (e) => e.currentTarget.setAttribute("aria-expanded", w.classList.toggle("more")) }, icon("folder", 23), h("span.a-grow", h("span", { style: "display:block" }, h("b", n + " "), t), h("span.a-soft.a-small", plural(docs.length, "document"))), icon("chevron", 18, "chev")), h("div.a-docs", h("div", docs.map((x) => h("p", icon("doc", 17), x))))); return w;
      })); fold.style.display = show.length ? "" : "none";
    }
    const sort = btn("Sort", async () => {
      if (card.classList.contains("sorting")) return; card.classList.add("sorting"); info.textContent = "Reading your documents…"; fold.style.opacity = 0.3; fold.style.transition = "opacity 260ms";
      await wait(900); info.textContent = "Matching them to the specification…"; await wait(1100); card.classList.remove("sorting"); info.textContent = SORTED; fold.style.opacity = 1; find.value = "";
      fill(""); [...fold.children].forEach((n, i) => { if (!still.matches) n.animate([{ opacity: 0, transform: "translateY(18px)" }, { opacity: 1, transform: "none" }], { duration: 380, delay: i * 90, fill: "backwards", easing: "cubic-bezier(.2,.8,.2,1)" }); });
    });
    fill(""); swapStudy(dir || 1, h("p", { style: "margin:2px 0 12px" }, h("span.a-soft", "Pods / "), h("b", "Biology notes")), h("div.a-row", find, sort), card, fold, h("p.a-soft.a-small", { style: "margin-top:16px" }, "Your files stay where they are until you choose to move them."));
  }
  function drawNotes(dir) {
    const find = h("input.a-in", { placeholder: "Search notes", "aria-label": "Search notes", oninput: () => fill() }), list = h("div", { style: "margin-top:14px" });
    const fill = () => { const q = find.value.trim().toLowerCase(), l = notes.filter((n) => !q || (n.t + n.b + n.s).toLowerCase().includes(q));
      list.replaceChildren(...l.map((n) => h("button.a-item.a-box", { onclick: () => drawNote(n) }, h("span.a-grow", h("b.a-one", { style: "font-weight:600" }, n.t || "Untitled"), h("span.a-soft", { style: "display:-webkit-box;-webkit-line-clamp:2;-webkit-box-orient:vertical;overflow:hidden;font-size:13px;margin:4px 0" }, n.b), h("span.a-soft", { style: "font-size:12px" }, [n.s, n.when, n.photo && "1 photo"].filter(Boolean).join(" · "))), n.photo && h("img.a-thumb", { src: "assets/note-photo.webp", alt: "A photo of handwritten notes" }))), ...(l.length ? [] : [h("p.a-soft", { style: "padding:20px 0;text-align:center" }, "No notes here.")])); };
    fill(); swapStudy(dir || -1, h("div.a-row", find, btn("New note", () => { const n = { t: "", b: "", s: "", when: "Just now" }; notes.unshift(n); drawNote(n); })), list);
  }
  function drawNote(n) {
    const saved = h("span.a-soft.a-small", n.when === "Just now" ? "New" : "Saved"), keep = () => { n.when = "Just now"; saved.textContent = "Saving…"; clearTimeout(keep.t); keep.t = setTimeout(() => { saved.textContent = "Saved"; }, 600); };
    const title = h("input.a-in.plain", { placeholder: "Title", "aria-label": "Title", maxlength: "60", style: "font-size:21px;font-weight:var(--a-heavy);height:40px", oninput: () => { n.t = title.value; keep(); } }), body = h("textarea.a-in.plain", { placeholder: "Start typing", "aria-label": "Note", style: "height:210px;font-size:15px;line-height:1.5", oninput: () => { n.b = body.value; keep(); } });
    title.value = n.t; body.value = n.b;
    const photo = n.photo && h("img.a-pop", { src: "assets/note-photo.webp", alt: "A photo of handwritten notes", style: "width:112px;height:112px;object-fit:cover;margin-bottom:14px;cursor:zoom-in", onclick: () => { const s = h("div.a-shade.dark", { onclick: () => s.remove() }, h("img.a-pop", { src: "assets/note-photo.webp", alt: "", style: "width:330px" })); app.append(s); } });
    swapStudy(1, h("div.a-row", { style: "justify-content:space-between" }, h("button.a-link", { onclick: () => { if (!n.t && !n.b) notes = notes.filter((x) => x !== n); drawNotes(-1); } }, icon("back", 16), "Notes"), saved), title, body, photo, h("div.a-row", btn("Camera", () => toast("In the app this opens your camera")), btn("Delete note", () => { notes = notes.filter((x) => x !== n); drawNotes(-1); toast("Note deleted"); }, "alt")));
    if (!n.t) title.focus({ preventScroll: true });
  }

  // ---- Friends and Search ----
  pages.friends.append(head("Friends"), h("p", { style: "margin:6px 0 16px;font-size:15px;line-height:1.75" }, "Sign in to find people, follow friends and share playlists. Friends only ever see song names, never your files."), btn("Sign in or create an account", () => toast("Accounts are made in the app. This is only a preview")));
  const query = h("input.a-in", { placeholder: "Songs, artists, to-dos, flashcards", "aria-label": "Search", style: "height:50px;padding-left:46px;border-radius:calc(25px*var(--r));background:none;box-shadow:inset 0 0 0 1px var(--a-ink)", oninput: drawSearch }), found = h("div", { style: "margin-top:16px" });
  pages.search.append(head("Search"), h("div", { style: "position:relative" }, h("span", { style: "position:absolute;left:17px;top:15px" }, icon("search", 19)), query), found);
  function drawSearch() {
    const q = query.value.trim().toLowerCase(), has = (...s) => s.some((x) => x.toLowerCase().includes(q)), out = [];
    if (!q) { found.replaceChildren(h("p.a-soft", { style: "margin-bottom:12px" }, "Try one of these"), h("div", { style: "display:flex;flex-wrap:wrap;gap:8px" }, ["blue", "history", "drift", "Mara Vey"].map((w) => h("button.a-chip", { onclick: () => { query.value = w; drawSearch(); } }, w)))); return; }
    const group = (t, rows) => { if (rows.length) out.push(h("p.a-label", { style: "margin:16px 0 4px" }, t), ...rows); };
    const line = (a, b, fn) => h("button.a-song", { onclick: fn }, h("span.a-grow", h("b.a-one", a), h("span.a-one.a-soft.a-small", { style: "display:block" }, b)), icon("chevron", 17));
    const s = TRACKS.filter((t) => has(t.title, t.al.artist, t.al.name));
    group("Songs", s.map((t, i) => songRow(t, s, i))); group("To-dos", todos.filter((t) => has(t.t, t.s)).map((t) => line(t.t, when(t.d) || "No date", () => go("todos"))));
    group("Decks", decks.filter((d) => has(d.name)).map((d) => line(d.name, plural(d.cards.length, "card"), () => { openStudy("cards", true); drawDeck(d, 1); go("study"); })));
    group("Flashcards", decks.flatMap((d) => d.cards.filter((c) => has(c.f, c.b)).map((c) => line(c.f, d.name, () => { openStudy("cards", true); drawDeck(d, 1); go("study"); }))));
    group("Notes", notes.filter((n) => has(n.t, n.b)).map((n) => line(n.t || "Untitled", n.s, () => { openStudy("notes", true); drawNote(n); go("study"); })));
    found.replaceChildren(...(out.length ? out : [h("p.a-soft", { style: "text-align:center;padding:30px 0" }, "Nothing matches “" + query.value.trim() + "”.")]));
  }

  // ---- Focus ----
  const focus = { min: 25, left: 0, state: "setup", timer: 0 }, focusBox = sheets.focus = h("section.a-sheet", { "aria-label": "Focus" }), musicBox = h("div.a-box", { style: "padding:8px 16px;margin-bottom:16px" });
  const pill = h("button.a-pill", { onclick: () => openSheet("focus") }, icon("back", 16), h("span"));
  const earns = (m) => boost(m, "focus") + (m >= 15 ? 10 : 0), CIRC = 2 * Math.PI * 104;
  function drawFocusMusic() {
    const t = now(), some = [byTitle("Low Orbit"), byTitle("Blue Hour"), byTitle("Fern Light")];
    musicBox.replaceChildren(t ? h("div.a-row", { style: "padding:6px 0" }, cover(t.al, 40), h("div.a-grow", h("b.a-one", { style: "display:block;font-weight:600" }, t.title), h("span.a-soft.a-small", t.al.artist)), playBtn(17)) : h("div", { style: "padding:6px 0 2px" }, h("b", { style: "font-weight:600" }, "No music playing"), h("p.a-soft.a-small", "Pick something below to…")), ...some.map((x, i) => songRow(x, some, i)));
  }
  focusBox.draw = () => {
    const p = pet(me.pet), pic = (mood, size) => h("img.a-bob", { src: petPic(p, mood), width: size, height: size, alt: p.name });
    if (focus.state === "run") {
      const ring = h("div.a-ring", { html: '<svg viewBox="0 0 224 224"><circle cx="112" cy="112" r="104"/><circle cx="112" cy="112" r="104" stroke-dasharray="' + CIRC + '"/></svg>' }, pic("", 128)), time = h("div.a-clock", { role: "timer" });
      focus.show = () => { time.textContent = two(Math.floor(focus.left / 60)) + ":" + two(focus.left % 60); ring.querySelector("circle + circle").style.strokeDashoffset = CIRC * (1 - focus.left / (focus.min * 60)); pill.lastChild.textContent = "Back to focus · " + time.textContent; };
      const tool = (ic, t, fn) => h("div", h("button.a-round", { "aria-label": t, onclick: fn }, icon(ic, 22)), t), away = (k, st) => () => { closeSheet(true); if (st) openStudy(st, true); go(k); app.classList.add("focusing"); };
      drawFocusMusic();
      focusBox.replaceChildren(ring, time, h("div.a-tools", tool("doc", "Notes", away("study", "notes")), tool("camera", "Camera", () => toast("In the app this opens your camera")), tool("cards", "Cards", away("study", "cards")), tool("checklist", "To-dos", away("todos"))), musicBox,
        h("div", { style: "display:grid;grid-template-columns:1fr 1fr;gap:10px" }, btn("End early", () => finish(true), "alt"), btn("Skip to the end", () => finish(false), "alt")), h("p.a-soft.a-small", { style: "text-align:center;margin-top:10px" }, "Skipping only works in this preview!"));
      focus.show();
    } else if (focus.state === "done") {
      focusBox.replaceChildren(h("div.a-ring", { style: "margin-top:18px", html: '<svg viewBox="0 0 224 224"><circle cx="112" cy="112" r="104"/><circle cx="112" cy="112" r="104" stroke-dasharray="' + CIRC + '"/></svg>' }, pic("happy", 128)), h("p.a-clock.a-pop", { style: "font-size:46px;margin-top:18px" }, "+" + focus.got + " points"), h("p.a-soft", { style: "text-align:center;margin:8px 0 60px" }, focus.early ? "Every minute counts. Come back when you're ready." : "You focused for " + focus.min + " minutes with " + p.name + ". Lovely work."), btn("Done", () => { focus.state = "setup"; closeSheet(); }, "big"));
    } else {
      const n = h("b", { style: "font-size:56px;line-height:1;font-weight:800;min-width:92px;text-align:center" }), will = h("p", { style: "text-align:center;font-weight:700;font-size:13px;margin:14px 0 22px" });
      const set = (d) => { focus.min = clamp(focus.min + d, 5, 120); n.textContent = focus.min; will.textContent = "Earns about " + earns(focus.min) + " points (" + p.name + " adds " + bonus(p) + "%)"; }; set(0);
      focusBox.replaceChildren(h("button.a-link", { onclick: () => closeSheet() }, icon("back", 18), "Back"), h("h2.a-bigh", "Focus"), h("p.a-soft", "Your phone stays on Streamline with " + p.name + " until the time's up. Other apps won't open and notifications stay quiet."), h("div", { style: "display:grid;place-items:center;margin:26px 0 14px" }, pic("", 150)),
        h("div.a-row", { style: "justify-content:center;gap:22px" }, h("button.a-round", { style: "width:52px;height:52px;border-radius:calc(26px*var(--r))", "aria-label": "5 minutes less", onclick: () => set(-5) }, h("b", { style: "font-size:22px" }, "-")), n, h("button.a-round", { style: "width:52px;height:52px;border-radius:calc(26px*var(--r))", "aria-label": "5 minutes more", onclick: () => set(5) }, h("b", { style: "font-size:22px" }, "+"))), h("p.a-soft", { style: "text-align:center;margin-top:6px" }, "minutes"), will,
        btn("Start focusing", () => { focus.state = "run"; focus.left = focus.min * 60; focusBox.draw(); if (!still.matches) focusBox.animate([{ opacity: 0 }, { opacity: 1 }], 320); }, "big"));
    }
  };
  function finish(early) {
    const mins = early ? Math.floor((focus.min * 60 - focus.left) / 60) : focus.min;
    focus.early = early; focus.got = mins ? (early ? boost(mins, "focus") : earns(mins)) : 0; focus.state = "done"; app.classList.remove("focusing");
    if (sheet !== "focus") openSheet("focus"); else focusBox.draw(); if (focus.got) { award(focus.got, "A focus session"); toastBox.classList.remove("on"); }
  }
  setInterval(() => { if (focus.state === "run") { focus.left--; if (focus.left <= 0) finish(false); else if (focus.show) focus.show(); } }, 1000);

  // ---- Pets and crates ----
  const petsBox = sheets.pets = h("section.a-sheet", { "aria-label": "Your pets" }); let picked = "ember";
  petsBox.draw = () => {
    const got = PETS.filter((p) => p.n).length, crate = h("div.a-crate", h("img", { src: "assets/pets/crate.webp", width: "136", height: "136", alt: "A study crate" })), strip = h("b", { style: "font-size:25px;font-weight:800;display:block;line-height:1.2" }, String(me.points)), info = h("div.a-box", { style: "margin-top:14px;padding:16px;display:flex;gap:14px;align-items:center" });
    const open = async (free) => { if (crate.classList.contains("shake")) return; if (free) me.free--; else award(-100); crate.classList.add("shake"); await wait(650); crate.classList.remove("shake"); reveal(); petsBox.draw(); };
    const grid = h("div.a-pets", PETS.map((p) => h("button.a-petcard" + (p.id === picked ? ".on" : ""), { style: "--tc:" + TIERS[p.tier][1], onclick: (e) => { picked = p.id; for (const c of grid.children) c.classList.toggle("on", c === e.currentTarget); about(true); } },
      p.n ? h("img", { src: petPic(p), width: "62", height: "62", alt: "", loading: "lazy" }) : h("i", { style: "--m:url(" + new URL("assets/pets/" + p.id + (p.tier > 3 ? "-shape" : "") + ".webp", location.href).href + ")" }), h("span.a-one", { style: "display:block" }, p.n ? p.name : "???"), h("small.a-one", p.n ? "● Lv " + level(p.n) : TIERS[p.tier][0]))));
    function about(anim) {
      const p = pet(picked), T = TIERS[p.tier]; info.style.setProperty("--tc", T[1]);
      info.replaceChildren(...(p.n ? [h("img.a-bob", { src: petPic(p), width: "76", height: "76", alt: "" }), h("div.a-grow", h("b", { style: "font-size:17px" }, p.name), h("p", { style: "font-size:12.5px;color:" + T[1] }, T[0] + " · level " + level(p.n)), h("p.a-soft", { style: "font-size:13px;margin:6px 0 8px" }, p.blurb), p.id === me.pet ? h("b", { style: "font-size:12.5px" }, "Boosts " + p.boosts + " +" + bonus(p) + "%, and focus too.") : btn("Make " + p.name + " your pet", () => { me.pet = p.id; about(true); toast([p.name], " is with you now"); }))]
        : [h("div", h("b", { style: "font-size:17px" }, "???"), h("p", { style: "font-size:12.5px;color:" + T[1] }, T[0]), h("p.a-soft", { style: "font-size:13px;margin-top:6px" }, p.tier > 3 ? "Very, very rare. You'll have to find this one in the app." : "Keep opening crates to find it."))]));
      if (anim && !still.matches) info.animate([{ opacity: 0, transform: "translateY(10px)" }, { opacity: 1, transform: "none" }], { duration: 260, easing: "ease-out" });
    }
    about();
    petsBox.replaceChildren(h("button.a-link", { onclick: () => closeSheet() }, icon("back", 18), "Back"), h("h2.a-bigh", "Your pets"), h("div.a-row", { style: "justify-content:space-between;font-size:13px" }, h("b", got + " of 17 found"), h("span.a-soft", Math.round(got / 17 * 100) + "%")), h("div.a-meter", { style: "height:7px;margin:6px 0 18px" }, h("i", { style: "--v:" + got / 17 })),
      h("div.a-box", { style: "padding:16px" }, h("div.a-row", { style: "justify-content:space-between;align-items:flex-start" }, h("div", strip, h("span.a-soft.a-small", "points to spend")), h("div", { style: "text-align:right" }, h("b", { style: "display:block" }, "Level " + me.level), h("span.a-soft.a-small", "5 day streak"))), crate,
        h("div", { style: "display:grid;gap:10px" }, me.points >= 100 ? btn("Open a crate · 100", () => open(false), "big") : "", me.free ? btn("Open free crate · " + me.free + " waiting", () => open(true), "big.alt") : "")),
      h("p.a-label", { style: "margin:24px 0 10px" }, "Collection · tap one"), grid, info);
  };
  function reveal() {      // the app's own odds, except that this preview stops at Epic
    let r = Math.random() * 98, tier = 0; while (tier < 3 && (r -= TIERS[tier][3]) >= 0) tier++;
    const all = PETS.filter((p) => p.tier === tier), p = all[Math.floor(Math.random() * all.length)], before = level(p.n), first = !p.n; p.n++; const up = level(p.n) > before && !first; picked = p.id;
    const T = TIERS[tier], box = h("div.a-found", { style: "--tc:" + T[1], role: "dialog", "aria-label": "You found " + p.name }, h("span.tier", T[0].toUpperCase()), h("b.a-soft", { style: "font-size:13.5px" }, first ? "New pet!" : up ? p.name + " levelled up!" : "Another " + p.name + "!"), h("div.who", h("img.a-bob", { src: petPic(p, "happy"), width: "230", height: "230", alt: p.name })), h("h3", { style: "font-size:31px;font-weight:800;line-height:1.2" }, p.name),
      h("p.a-soft", { style: "font-size:13.5px;min-height:38px" }, first ? p.blurb : up ? "Level " + before + " → level " + level(p.n) + "." : p.n < 5 ? (p.n < 2 ? 2 - p.n : 5 - p.n) + " more for level " + (level(p.n) + 1) + "." : "That's the top level."), h("span", { style: "padding:7px 13px;border-radius:calc(10px*var(--r));background:var(--a-box);color:" + T[1] + ";font-weight:700;font-size:12.5px" }, "Boosts " + p.boosts + " +" + bonus(p) + "%"),
      h("div.end", btn(p.id === me.pet ? "Nice!" : "Make " + p.name + " your pet", () => { me.pet = p.id; box.remove(); petsBox.draw(); }, "big"), me.points >= 100 || me.free ? btn("Open another · " + (me.free ? "free" : "100"), () => { box.remove(); if (me.free) me.free--; else award(-100); reveal(); petsBox.draw(); }, "big.alt") : "", me.points >= 100 || me.free ? "" : btn("Close", () => box.remove(), "big.alt")));
    if (!still.matches) for (let i = 0; i < 16; i++) { const a = i / 16 * 6.283, d = 130 + Math.random() * 90, s = h("i.a-spark"); s.style.setProperty("--x", Math.cos(a) * d + "px"); s.style.setProperty("--y", Math.sin(a) * d + "px"); box.append(s); }
    app.append(box); box.querySelector(".end button").focus({ preventScroll: true });
  }

  // ---- Settings: the look ----
  const lookBox = sheets.look = h("section.a-sheet", { "aria-label": "Look" });
  const ACCENTS = [["#16a34a", "Green"], ["#3b82f6", "Blue"], ["#a855f7", "Purple"], ["#ec4899", "Pink"], ["#f97316", "Orange"], ["#eab308", "Yellow"]]; let accent = "#16a34a";
  const isClassic = () => getComputedStyle(app).getPropertyValue("--r").trim() === "0";
  function wearAccent() {      // as the app does: on Midnight the words take your colour, lifted until they read on black
    const set = (k, v) => (accent === "#16a34a" ? app.style.removeProperty(k) : app.style.setProperty(k, v)), n = parseInt(accent.slice(1), 16), c = [n >> 16, (n >> 8) & 255, n & 255], dark = !isClassic();
    let q = [...c]; for (let i = 0; i < 8 && (Math.max(...q) + Math.min(...q)) / 510 < 0.5; i++) q = q.map((x) => Math.min(255, x * 1.2)); const rgb = (x) => "rgb(" + x.map(Math.round).join(",") + ")";
    set("--a-accent", accent); set("--a-digits", accent); set("--a-chip", "rgba(" + c + ",.16)");
    for (const [k, v] of [["--a-ink", rgb(q)], ["--a-soft", rgb(q.map((x) => x * 0.68 + 41))], ["--a-card", "rgba(" + c + ",.12)"]]) if (dark) set(k, v); else app.style.removeProperty(k);
  }
  lookBox.draw = () => {
    const c = isClassic(), look = (k, name, cls) => h("button." + cls + ((k === "classic") === c ? ".on" : ""), { "aria-pressed": String((k === "classic") === c), onclick: () => { document.dispatchEvent(new CustomEvent("streamline:look", { detail: k })); wearAccent(); lookBox.draw(); } }, name, h("i", { style: "width:70%" }), h("i", { style: "width:45%;opacity:.5" }), h("i", { style: "width:100%;height:16px;border-radius:" + (cls === "m" ? 8 : 0) + "px;opacity:.16" }));
    lookBox.replaceChildren(h("div.a-row", { style: "justify-content:space-between;min-height:44px" }, h("h2.a-h2", { style: "font-weight:500" }, "Look"), h("button.a-round", { style: "background:none;box-shadow:none", "aria-label": "Close", onclick: () => closeSheet() }, icon("close", 21))), h("p.a-label", { style: "margin:18px 0 8px" }, "Theme"), h("div.a-looks", look("midnight", "Midnight", "m"), look("classic", "Classic", "c")),
      h("p.a-label", { style: "margin:26px 0 8px" }, "Theme colour"), h("div.a-box.a-swatches", ACCENTS.map(([v, name]) => h("button" + (v === accent ? ".on" : ""), { style: "--sw:" + v, "aria-label": name, "aria-pressed": String(v === accent), onclick: (e) => { accent = v; wearAccent(); for (const b of e.currentTarget.parentNode.children) b.classList.toggle("on", b === e.currentTarget); } }))), h("p.a-soft.a-small", { style: "margin-top:20px" }, "The app has much more here: fonts, text size, frosted glass and album colours."));
  };
  document.addEventListener("streamline:worn", () => { wearAccent(); if (sheet === "look") lookBox.draw(); });

  // ---- put it together ----
  const fade = h("div.a-fade");
  for (const s of Object.values(sheets)) s.inert = true;
  app.append(h("div", { html: DEFS }), glow, ...Object.values(pages), fade, dock, pill, ...Object.values(sheets), status, toastBox);
  const time = () => { const d = new Date(); status.firstChild.textContent = two(d.getHours()) + ":" + two(d.getMinutes()); }; time(); setInterval(time, 20000);
  buildCds(); paintDeck(2); nameCd(); rack.build(); paintWheel(3); nameSection(); drawTodos(); openStudy("cards", true);
  frame.replaceChildren(app); app.style.position = "absolute";
  function fit() {
    const w = app.parentNode.clientWidth, t = app.parentNode.clientHeight; if (!w) return;
    scale = app.closest(".full") ? Math.min(w / 393, 1.25) : w / 393; height = Math.round(t / scale);
    app.style.setProperty("--s", scale); app.style.setProperty("--h", height + "px"); sizeLibrary();
  }
  fit(); new ResizeObserver(fit).observe(frame); addEventListener("resize", fit);
  go("home", true);
  document.querySelector(".device").classList.add("works");
  new IntersectionObserver((e) => app.classList.toggle("asleep", !e[0].isIntersecting && !app.closest(".full"))).observe(frame);

  // a tile beside the phone opens that part on it
  function openPart(k) {
    if (sheet && sheet !== k) closeSheet(true);
    if (k === "home") go("home", true);
    else if (k === "music") { go("library", true); if (!(wheel.open && secKey() === "playlists")) openSection("playlists"); }
    else if (k === "todos") go("todos", true);
    else if (k === "focus" || k === "pets") openSheet(k, true);
    else { openStudy(k, true); go("study", true); }
  }
  const tiles = document.querySelector(".tiles");
  if (tiles) tiles.addEventListener("click", (e) => {      // click, not change: the tile you're on takes you back there too
    if (!e.target.matches("input")) return;
    openPart(e.target.value);
    const r = frame.getBoundingClientRect();      // on a phone it's further down the page: bring it up if most of it is out of sight
    if (r.bottom - innerHeight > r.height * 0.4) scrollTo({ top: scrollY + r.top - Math.max(16, (innerHeight - r.height) / 2), behavior: still.matches ? "auto" : "smooth" });
  });

  // the site's own bar steps aside when it would sit on the phone's
  const bar = document.querySelector(".bar"); let due = false;
  const dodge = () => { due = false; const a = dock.getBoundingClientRect(), y = innerHeight - 90, x = innerWidth / 2; document.body.classList.toggle("bar-away", a.bottom > y && a.top < innerHeight && a.left < x + 170 && a.right > x - 170); };
  if (bar) { addEventListener("scroll", () => { if (!due) { due = true; requestAnimationFrame(dodge); } }, { passive: true }); addEventListener("resize", dodge); dodge(); }

  // full screen, for phones
  const ask2 = document.getElementById("full-ask");
  if (ask2 && window.HTMLDialogElement) {
    const inner = h("div.full__screen"), dlg = h("dialog.full", { "aria-label": "Streamline preview" }, h("div.full__bar", h("span", "Streamline preview"), h("button", { onclick: () => dlg.close() }, "Close")), inner);
    document.body.append(dlg);
    const move = (to) => { const keep = [...app.querySelectorAll(".a-page,.a-sheet,.a-detail")].map((n) => [n, n.scrollTop]); to.append(app); for (const [n, y] of keep) n.scrollTop = y; fit(); };
    ask2.addEventListener("click", () => { dlg.showModal(); move(inner); app.classList.remove("asleep"); });
    dlg.addEventListener("close", () => { move(frame); ask2.focus({ preventScroll: true }); });
    ask2.hidden = false;
  }
})();
