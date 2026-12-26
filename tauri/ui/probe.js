const element = (name) => document.getElementById(name);
const invoke = window.__TAURI__?.core.invoke;
const accents = ["#6657c8", "#217f83", "#b75f62"];
let cover = 0;
const list = element("list");
const rows = element("rows");

function renderList() {
  const first = Math.max(0, Math.floor(list.scrollTop / 39) - 3);
  const last = Math.min(10000, first + Math.ceil(list.clientHeight / 39) + 7);
  rows.style.transform = `translateY(${first * 39}px)`;
  rows.replaceChildren();
  for (let index = first; index < last; index += 1) {
    const track = document.createElement("div");
    track.className = "track";
    const number = document.createElement("small");
    number.textContent = String(index + 1).padStart(3, "0");
    const title = document.createElement("span");
    title.textContent = index === 0 ? "Local audio fixture" : `Reference track ${index + 1}`;
    const type = document.createElement("small");
    type.textContent = index === 0 ? "WAV" : "Demo";
    track.append(number, title, type);
    rows.append(track);
  }
}

async function send(command) {
  if (!invoke) return;
  try {
    await invoke(command);
  } catch (error) {
    element("status").textContent = String(error);
  }
}

element("cover").onclick = () => {
  cover = (cover + 1) % accents.length;
  document.body.style.setProperty("--accent", accents[cover]);
};
element("theme").onclick = () => document.body.classList.toggle("light");
element("queue-toggle").onclick = () => { element("queue").hidden = !element("queue").hidden; };
element("glass").onclick = () => {
  const glow = element("glow");
  glow.hidden = !glow.hidden;
  element("glass").textContent = glow.hidden ? "Glass off" : "Glass on";
};
element("play").onclick = () => send("toggle");
element("seek").onclick = () => send("seek");
list.addEventListener("scroll", renderList, { passive: true });
new ResizeObserver(renderList).observe(list);
window.addEventListener("keydown", (event) => {
  const control = { F2: "cover", F3: "theme", F4: "queue-toggle", " ": "play", ArrowRight: "seek" }[event.key];
  if (control) {
    event.preventDefault();
    element(control).click();
  }
  if (event.key === "F6") list.scrollBy({ top: 1950, behavior: "smooth" });
});
window.setInterval(async () => {
  if (!invoke) return;
  try {
    const status = await invoke("status");
    if (status !== "Ready for test playback" || element("status").textContent.startsWith("Ready")) {
      element("status").textContent = status;
    }
  } catch (error) {
    element("status").textContent = String(error);
  }
}, 300);
renderList();
