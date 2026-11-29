(() => {
  const chat = document.getElementById("chat");
  const scroll = document.getElementById("scroll");
  const messages = document.getElementById("messages");
  const form = document.getElementById("composer");
  const input = document.getElementById("input");
  const sendBtn = document.getElementById("send");
  const logoSrc = document.getElementById("logo").src;
  let busy = false;

  const CHECK = '<svg viewBox="0 0 24 24"><path d="M5 12.5l4.5 4.5L19 7.5"/></svg>';
  const CLIPBOARD = '<svg viewBox="0 0 24 24"><rect x="5" y="4" width="14" height="17" rx="2"/><path d="M9 4V3h6v1M9 11h6M9 15h4"/></svg>';

  // ---------- helpers ----------

  function esc(s) {
    return String(s ?? "").replace(/[&<>"']/g, (c) => ({
      "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;",
    })[c]);
  }

  // Small markdown subset: paragraphs, **bold**, numbered and bulleted lists.
  function renderText(text) {
    const inline = (s) => esc(s).replace(/\*\*(.+?)\*\*/g, "<strong>$1</strong>");
    const out = [];
    let list = null;
    let para = [];
    const flushPara = () => {
      if (para.length) out.push("<p>" + para.map(inline).join("<br>") + "</p>");
      para = [];
    };
    const flushList = () => {
      if (list) out.push(`<${list.tag}>` + list.items.map((i) => `<li>${inline(i)}</li>`).join("") + `</${list.tag}>`);
      list = null;
    };
    for (const line of String(text).split("\n")) {
      const ol = line.match(/^\s*\d+[.)]\s+(.*)$/);
      const ul = line.match(/^\s*[-*•]\s+(.*)$/);
      if (ol || ul) {
        flushPara();
        const tag = ol ? "ol" : "ul";
        if (!list || list.tag !== tag) { flushList(); list = { tag, items: [] }; }
        list.items.push((ol || ul)[1]);
      } else if (!line.trim()) {
        flushPara(); flushList();
      } else {
        flushList(); para.push(line);
      }
    }
    flushPara(); flushList();
    return out.join("");
  }

  const fmtTime = (t) => {
    const [h, m] = t.split(":").map(Number);
    const ampm = h >= 12 ? "PM" : "AM";
    return `${((h + 11) % 12) + 1}:${String(m).padStart(2, "0")} ${ampm}`;
  };
  const fmtDate = (d, opts = { weekday: "long", month: "short", day: "numeric" }) =>
    new Date(d + "T00:00:00").toLocaleDateString("en-US", opts);
  const drName = (d) => (d ? `Dr. ${d.first_name} ${d.last_name}` : "this doctor");

  function scrollDown() {
    scroll.scrollTop = scroll.scrollHeight;
  }

  // ---------- rendering ----------

  function addUser(text) {
    const el = document.createElement("div");
    el.className = "msg user";
    el.innerHTML = `<div class="bubble">${esc(text)}</div>`;
    messages.appendChild(el);
    chat.classList.add("has-messages");
    input.placeholder = "Reply to Vita...";
    showTitle(text);
  }

  // The first real message (3+ words, so not just "hi") becomes the chat's title
  // in the top bar and under Recents. The server saves the same title.
  function showTitle(text) {
    const topTitle = document.querySelector(".topbar-title");
    if (!topTitle || topTitle.textContent.trim()) return;
    if (text.split(/\s+/).length < 3) return;
    const short = text.length > 40 ? text.slice(0, 37).trimEnd() + "..." : text;
    topTitle.textContent = short;
    if (!document.querySelector(".side a.recent")) {
      const sect = document.createElement("div");
      sect.className = "sect";
      sect.textContent = "Recents";
      const link = document.createElement("a");
      link.className = "recent on";
      link.href = "/chat";
      link.textContent = short;
      const me = document.querySelector(".side .me");
      me.before(sect, link);
    }
  }

  function addAssistant() {
    const el = document.createElement("div");
    el.className = "msg assistant";
    el.innerHTML = `<img src="${logoSrc}" alt=""><div class="msg-body"><div class="typing"><span></span><span></span><span></span></div></div>`;
    messages.appendChild(el);
    return el;
  }

  function fillAssistant(el, reply, events, isError) {
    const body = el.querySelector(".msg-body");
    const activities = events.filter((e) => e.type === "activity");
    const cards = events.filter((e) => e.type !== "activity");
    let html = "";
    if (activities.length) {
      const seen = [...new Set(activities.map((a) => a.label))];
      html += `<div class="activity">${seen.map((l) => `<div>${CHECK}${esc(l)}</div>`).join("")}</div>`;
    }
    html += `<div class="text">${renderText(reply)}</div>`;
    body.innerHTML = html;
    if (isError) el.classList.add("error");
    for (const card of cards) {
      const node = renderCard(card);
      if (node) body.appendChild(node);
    }
  }

  function renderCard(card) {
    if (card.type === "doctors") return doctorCards(card);
    if (card.type === "slots") return slotCard(card);
    if (card.type === "care_packet") return packetCard(card);
    if (card.type === "profile_link") return profileLinkCard(card);
    return null;
  }

  // Button to the Patient Profile page, shown when the patient mentions a new allergy.
  function profileLinkCard(card) {
    const el = document.createElement("div");
    el.className = "profile-link";
    el.innerHTML = `
      <div>
        <div class="profile-link-title">Add ${esc(card.allergy || "your allergy")} to your profile</div>
        <div class="profile-link-sub">Saved allergies are checked before any prescription.</div>
      </div>
      <a class="btn primary" href="${esc(chat.dataset.profileUrl)}">Open Patient Profile</a>`;
    return el;
  }

  function doctorCards(card) {
    const wrap = document.createElement("div");
    wrap.className = "cards";
    for (const d of card.doctors) {
      const el = document.createElement("div");
      el.className = "doctor";
      el.innerHTML = `
        <div class="doctor-head">
          <div class="initials">${esc(d.first_name[0] + d.last_name[0])}</div>
          <div><div class="doctor-name">${esc(drName(d))}</div><div class="doctor-spec">${esc(d.specialty)}</div></div>
        </div>
        <div class="doctor-meta">
          <span>${esc(d.hospital_name)} · ${esc(d.hospital_city)}</span>
          <span class="plan">Accepts ${esc(d.accepted_plan)}</span>
        </div>
        <button type="button">See open times</button>`;
      el.querySelector("button").addEventListener("click", () =>
        send(`I'd like to see ${drName(d)}. What times are open?`));
      wrap.appendChild(el);
    }
    return wrap;
  }

  function slotCard(card) {
    const byDay = new Map();
    for (const s of card.slots) {
      if (!byDay.has(s.slot_date)) byDay.set(s.slot_date, []);
      byDay.get(s.slot_date).push(s);
    }
    const el = document.createElement("div");
    el.className = "slots";
    el.innerHTML = `<div class="slots-title">Open times with ${esc(drName(card.doctor))}</div>`;
    for (const [day, slots] of [...byDay].slice(0, 3)) {
      const row = document.createElement("div");
      row.className = "slot-day";
      row.innerHTML = `<div class="slot-day-name">${esc(fmtDate(day, { weekday: "short", month: "short", day: "numeric" }))}</div><div class="slot-list"></div>`;
      const list = row.querySelector(".slot-list");
      for (const s of slots.slice(0, 8)) {
        const b = document.createElement("button");
        b.type = "button";
        b.className = "slot";
        b.textContent = fmtTime(s.slot_time);
        b.addEventListener("click", () =>
          send(`Please book ${drName(card.doctor)} on ${fmtDate(day)} at ${fmtTime(s.slot_time)}.`));
        list.appendChild(b);
      }
      if (slots.length > 8) {
        const more = document.createElement("span");
        more.className = "slot-more";
        more.textContent = `+${slots.length - 8} more`;
        list.appendChild(more);
      }
      el.appendChild(row);
    }
    return el;
  }

  function packetCard(card) {
    const b = card.booking;
    const allergies = (card.allergies || "").split(";").map((s) => s.trim()).filter(Boolean);
    const allergyChips = allergies.length
      ? allergies.map((a) => {
          const sev = (a.match(/\((\w+)\)/) || [])[1] || "";
          return `<span class="chip ${esc(sev.toLowerCase())}">${esc(a.replace(/\s*\((\w+)\)/, " · $1"))}</span>`;
        }).join("")
      : "None on file";
    const urgency = b.urgency_level === "Priority" ? "Priority · see within a few days" : "Routine";
    const el = document.createElement("div");
    el.className = "packet";
    el.innerHTML = `
      <div class="packet-head">
        ${CLIPBOARD}
        <div><div class="packet-title">Care packet</div><div class="packet-sub">Pre-visit summary · #${esc(b.packet_id)}</div></div>
        <span class="badge">${CHECK}Sent to Dr. ${esc(b.doctor_last_name)}</span>
      </div>
      <div class="packet-row"><span>Appointment</span><span>${esc(fmtDate(b.appointment_date))} · ${esc(fmtTime(b.appointment_time))}<br>${esc(drName({ first_name: b.doctor_first_name, last_name: b.doctor_last_name }))}, ${esc(b.specialty)} · ${esc(b.hospital_name)}</span></div>
      <div class="packet-row"><span>Symptoms</span><span>${esc(card.symptoms)}</span></div>
      <div class="packet-row"><span>Allergies</span><span>${allergyChips}</span></div>
      <div class="packet-row"><span>Summary</span><span>${esc(card.summary)}</span></div>
      <div class="packet-row"><span>Urgency</span><span><span class="chip ${esc(b.urgency_level.toLowerCase())}">${esc(urgency)}</span></span></div>
      <div class="packet-foot">Pre-visit info only, not a diagnosis.</div>`;
    return el;
  }

  // ---------- sending ----------

  function setBusy(value) {
    busy = value;
    sendBtn.disabled = value || !input.value.trim();
  }

  async function send(text) {
    text = text.trim();
    if (!text || busy) return;
    addUser(text);
    input.value = "";
    autosize();
    setBusy(true);
    const pending = addAssistant();
    scrollDown();
    try {
      const res = await fetch("/api/chat", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ message: text }),
      });
      if (res.status === 401) { window.location.href = chat.dataset.loginUrl || "/login"; return; }
      const data = await res.json().catch(() => ({}));
      if (!res.ok) {
        fillAssistant(pending, data.error || "Something went wrong. Please try again.", [], true);
      } else {
        fillAssistant(pending, data.reply, data.events || [], false);
      }
    } catch {
      fillAssistant(pending, "Couldn't reach the server. Check your connection and try again.", [], true);
    } finally {
      setBusy(false);
      scrollDown();
      input.focus();
    }
  }

  async function loadHistory() {
    try {
      const res = await fetch("/api/chat/history");
      if (!res.ok) return;
      const data = await res.json();
      for (const m of data.messages || []) {
        if (m.role === "user") addUser(m.text);
        else fillAssistant(addAssistant(), m.text, m.events || [], false);
      }
      scrollDown();
    } catch { /* start with an empty chat */ }
  }

  function autosize() {
    input.style.height = "auto";
    input.style.height = Math.min(input.scrollHeight, 180) + "px";
    sendBtn.disabled = busy || !input.value.trim();
  }

  form.addEventListener("submit", (e) => { e.preventDefault(); send(input.value); });
  input.addEventListener("input", autosize);
  input.addEventListener("keydown", (e) => {
    if (e.key === "Enter" && !e.shiftKey && !e.isComposing) {
      e.preventDefault();
      send(input.value);
    }
  });
  document.querySelectorAll("#suggestions button").forEach((b) =>
    b.addEventListener("click", () => send(b.dataset.text)));
  autosize();
  loadHistory();
})();
