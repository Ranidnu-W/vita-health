/* Shared helpers for the clinician pages (care-packets.html, profile.html). Load before the page script. */
const $ = s => document.querySelector(s);
const pad = n => String(n).padStart(2, '0');
const esc = s => String(s ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const sleep = ms => new Promise(r => setTimeout(r, ms));
const initials = n => String(n).replace(/^Dr\.?\s+/, '').split(/\s+/).map(w => w[0]).slice(0, 2).join('').toUpperCase();
const fail = (status, msg) => { const e = new Error(msg); e.status = status; throw e; };   // used by the mocks

function toast(msg, err) {
  const t = $('#toast'); t.textContent = msg; t.className = err ? 'err' : ''; t.style.display = 'block';
  clearTimeout(toast.t); toast.t = setTimeout(() => t.style.display = 'none', 3500);
}

/* One fetch wrapper for every page. Cookies carry the session; the server derives doctor_id from it. */
function makeRequest(CONFIG, mock) {
  return async function request(method, path, body) {
    if (CONFIG.useMock) return mock(method, path, body);
    const res = await fetch(CONFIG.baseUrl + path, {
      method, credentials: 'include',
      headers: { 'Content-Type': 'application/json' /*, Authorization: 'Bearer ...' */ },
      body: body ? JSON.stringify(body) : undefined
    });
    if (!res.ok) {
      let msg = res.statusText; try { msg = (await res.json()).error || msg; } catch {}
      const e = new Error(msg); e.status = res.status; throw e;
    }
    return res.status === 204 ? null : res.json();
  };
}

async function logout() {
    try {
        const meResponse = await fetch('/api/me', {
            credentials: 'same-origin'
        });

        if (!meResponse.ok) {
            throw new Error('Could not retrieve session information.');
        }

        const me = await meResponse.json();

        const response = await fetch('/logout', {
            method: 'POST',
            credentials: 'same-origin',
            headers: {
                'X-CSRF-Token': me.csrf_token
            }
        });

        if (!response.ok) {
            throw new Error('Logout failed.');
        }

        window.location.href = '/login';

    } catch (error) {
        toast(error.message, true);
    }
}

/* Links. Opened as plain files (e.g. dashboard.html) the pages link to sibling files (appointments.html);
   when your server serves routes (/dashboard) they use the route paths. Detected automatically. */
const STATIC_PAGES = location.pathname.endsWith('.html');
const pageHref = route => STATIC_PAGES ? route.replace(/^\//, '') + '.html' : route;
const NAV = [['Dashboard', '/dashboard'], ['Appointments', '/appointments'], ['Calendar', '/calendar'], ['Care packets', '/care-packets'], ['Profile', '/profile']];
function renderSidebar(active) {
  $('#side').innerHTML = `<div class="brand">Vita Health</div>` +
    NAV.map(([label, href]) => `<a href="${pageHref(href)}"${label === active ? ' class="on" aria-current="page"' : ''}>${label}</a>`).join('') +
    `<div id="sideExtra"></div><div class="me" id="me"></div>`;
}
function setMe(me) { $('#me').innerHTML = `<b>${esc(me.name)}</b><small>${esc(me.clinic)}</small>`; }