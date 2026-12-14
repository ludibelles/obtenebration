// Obtenebration NUI: radial wheel, hotbar, active-power tray, prompts, toasts, bars,
// screen layers, self-test panel and debug overlay. Messages come from client/core/ui.lua.
(function () {
  'use strict';

  const RES = (typeof GetParentResourceName === 'function') ? GetParentResourceName() : 'obtenebration';
  const $ = (id) => document.getElementById(id);
  const esc = (s) => String(s == null ? '' : s).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));

  function post(name, data) {
    return fetch(`https://${RES}/${name}`, {
      method: 'POST', headers: { 'Content-Type': 'application/json; charset=UTF-8' },
      body: JSON.stringify(data || {}),
    }).catch(() => {});
  }

  const S = {
    powers: [], byId: {}, ui: { reducedEffects: false, volume: 0.5, showHotbar: true, showTray: true },
    active: {}, cooldowns: {}, menuOpen: false, hover: null, hints: {}, selftest: [],
  };

  // ------------------------------------------------------------------ helpers
  function dotsText(n) {
    let out = '';
    for (let i = 1; i <= n; i++) { out += '●'; if (i % 5 === 0 && i < n) out += ' '; }
    return out;
  }
  function fmtTime(ms) {
    if (ms == null) return '∞';
    const s = Math.max(0, ms / 1000);
    if (s >= 60) return `${Math.floor(s / 60)}:${String(Math.floor(s % 60)).padStart(2, '0')}`;
    return s < 10 ? s.toFixed(1) + 's' : Math.ceil(s) + 's';
  }
  const TARGET_TEXT = {
    none: 'Self', aim: 'Aim at a point', ground: 'Aim at the ground', ped: 'Look at a target', aimOrPed: 'Point or person',
  };

  // ------------------------------------------------------------------ toasts
  function toast(text, style) {
    const el = document.createElement('div');
    el.className = 'toast ' + (style || 'info');
    el.textContent = text;
    const box = $('toasts');
    box.prepend(el);
    while (box.children.length > 5) box.lastChild.remove();
    setTimeout(() => { el.classList.add('out'); setTimeout(() => el.remove(), 360); }, style === 'error' ? 5200 : 3800);
  }

  // ------------------------------------------------------------------ prompt / reticle / hints
  function keyChips(keys) {
    return (keys || []).map((k) => `<span class="key"><b>${esc(k[0])}</b>${esc(k[1])}</span>`).join('');
  }
  function prompt(p) {
    const el = $('prompt');
    if (!p) { el.classList.add('hidden'); return; }
    el.className = p.tone && p.tone !== 'normal' ? p.tone : '';
    el.querySelector('.p-title').textContent = p.title || '';
    el.querySelector('.p-text').textContent = p.text || '';
    el.querySelector('.p-keys').innerHTML = keyChips(p.keys);
  }
  function renderHints() {
    const lines = [];
    Object.keys(S.hints).forEach((k) => (S.hints[k] || []).forEach((l) => lines.push(l)));
    $('hints').innerHTML = lines.map((l) => {
      const txt = Array.isArray(l) ? `<b>${esc(l[0])}</b> ${esc(l[1])}` : esc(l).replace(/\[([^\]]+)\]/g, '<b>[$1]</b>');
      return `<div class="hint">${txt}</div>`;
    }).join('');
  }

  // ------------------------------------------------------------------ layers
  function vignette(strength, color) {
    const el = $('vignette');
    let v = Math.max(0, Math.min(1, Number(strength) || 0));
    if (S.ui.reducedEffects) v *= 0.7;
    el.style.setProperty('--vig', color || '#000');
    el.style.opacity = v;
  }
  function flash(color, ms) {
    const el = $('flash');
    el.style.background = color || '#000';
    el.style.setProperty('--ms', (S.ui.reducedEffects ? Math.min(ms, 200) : ms) + 'ms');
    el.classList.remove('on'); void el.offsetWidth; el.classList.add('on');
  }
  function bar(id, show, progress, label) {
    const el = $(id);
    el.classList.toggle('hidden', !show);
    if (!show) return;
    el.querySelector('.bar-label').textContent = label || '';
    el.querySelector('.bar-fill').style.width = Math.round(Math.max(0, Math.min(1, progress || 0)) * 100) + '%';
  }
  function blood(cur, max) {
    const el = $('blood');
    el.classList.remove('hidden');
    const pips = [];
    for (let i = 0; i < max; i++) pips.push(`<i class="${i < cur ? 'on' : ''}"></i>`);
    el.querySelector('.b-pips').innerHTML = pips.join('');
    el.title = `${cur}/${max}`;
  }

  // ------------------------------------------------------------------ hotbar + tray
  function renderHotbar() {
    const el = $('hotbar');
    if (!S.ui.showHotbar) { el.innerHTML = ''; return; }
    const slots = [];
    for (let i = 1; i <= 9; i++) {
      const p = S.powers.find((x) => x.slot === i);
      if (!p) { slots.push(`<div class="slot empty"><span class="k">${i}</span></div>`); continue; }
      const cd = S.cooldowns[p.id];
      const pct = cd && cd.total > 0 ? Math.round((cd.left / cd.total) * 100) : 0;
      slots.push(`<div class="slot ${S.active[p.id] ? 'active' : ''}" title="${esc(p.label)}">${iconSvg(p.icon)}
        <span class="k">${i}</span>${cd ? `<div class="cd" style="--p:${pct}%"></div><div class="cdt">${Math.ceil(cd.left / 1000)}</div>` : ''}</div>`);
    }
    el.innerHTML = slots.join('');
  }
  function renderTray() {
    const el = $('tray');
    if (!S.ui.showTray) { el.innerHTML = ''; return; }
    el.innerHTML = Object.values(S.active).map((a) => {
      const pct = a.duration ? Math.max(0, Math.min(100, (a.remaining / a.duration) * 100)) : 100;
      return `<div class="tray-item">${iconSvg(a.icon)}<div><div class="t-name">${esc(a.label)}</div>
        <div class="t-time">${a.duration ? fmtTime(a.remaining) + ' remaining' : (a.toggle ? 'Active – press again to end' : 'Active')}</div>
        <div class="t-bar"><i style="width:${pct}%"></i></div></div></div>`;
    }).join('');
  }

  // ------------------------------------------------------------------ wheel
  const R_OUT = 290, R_IN = 128;
  function polar(r, a) { return [r * Math.cos(a), r * Math.sin(a)]; }
  function wedgePath(a0, a1, r0, r1) {
    const [x0, y0] = polar(r1, a0), [x1, y1] = polar(r1, a1), [x2, y2] = polar(r0, a1), [x3, y3] = polar(r0, a0);
    const large = (a1 - a0) > Math.PI ? 1 : 0;
    return `M${x0},${y0} A${r1},${r1} 0 ${large} 1 ${x1},${y1} L${x2},${y2} A${r0},${r0} 0 ${large} 0 ${x3},${y3} Z`;
  }
  function buildWheel() {
    const svg = $('wheelSvg');
    const n = S.powers.length || 1;
    const gap = 0.012;
    const step = (Math.PI * 2) / n;
    let html = `<circle class="ring-deco spin" r="${R_OUT + 8}"/><circle class="ring-deco" r="${R_IN - 8}"/>`;
    S.powers.forEach((p, i) => {
      const a0 = -Math.PI / 2 + i * step + gap, a1 = a0 + step - gap * 2, am = (a0 + a1) / 2;
      const [ix, iy] = polar((R_IN + R_OUT) / 2 + 8, am);
      const [kx, ky] = polar(R_OUT - 20, am);
      const [dx, dy] = polar(R_IN + 24, am);
      html += `<g class="wedge ${p.combo ? 'combo' : ''}" data-id="${esc(p.id)}">
        <path class="bg" d="${wedgePath(a0, a1, R_IN, R_OUT)}"/>
        <path class="cdArc" d=""/>
        <g class="ico" transform="translate(${ix - 19},${iy - 19})"><svg width="38" height="38" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round">${(window.ICONS[p.icon] || window.ICONS.wisps)}</svg></g>
        ${p.slot ? `<text class="slotk" x="${kx}" y="${ky + 4}">${p.slot}</text>` : (p.combo ? `<text class="combo" x="${kx}" y="${ky + 4}">✦</text>` : '')}
        <text x="${dx}" y="${dy + 4}">${p.dots}</text>
        <text class="cdtxt" x="${ix}" y="${iy + 34}"></text>
      </g>`;
      p._a0 = a0; p._a1 = a1;
    });
    svg.innerHTML = html;
    svg.querySelectorAll('.wedge').forEach((g) => {
      const id = g.dataset.id;
      g.addEventListener('mouseenter', () => { S.hover = id; ObtAudio.play('hover'); renderCenter(); g.classList.add('hover'); });
      g.addEventListener('mouseleave', () => { if (S.hover === id) S.hover = null; renderCenter(); g.classList.remove('hover'); });
      g.addEventListener('click', () => activate(id));
      g.addEventListener('contextmenu', (e) => {
        e.preventDefault();
        if (S.active[id]) { ObtAudio.play('deactivate'); post('stop', { id }); }
      });
    });
    updateWheelState();
  }
  function updateWheelState() {
    if (!S.menuOpen) return;
    $('wheelSvg').querySelectorAll('.wedge').forEach((g) => {
      const p = S.byId[g.dataset.id];
      if (!p) return;
      const cd = S.cooldowns[p.id];
      g.classList.toggle('active', !!S.active[p.id]);
      g.classList.toggle('cool', !!cd);
      const arc = g.querySelector('.cdArc');
      const txt = g.querySelector('.cdtxt');
      if (cd && cd.total > 0) {
        const frac = Math.max(0, Math.min(1, cd.left / cd.total));
        arc.setAttribute('d', wedgePath(p._a0, p._a0 + (p._a1 - p._a0) * frac, R_IN, R_OUT));
        txt.textContent = Math.ceil(cd.left / 1000) + 's';
      } else {
        arc.setAttribute('d', '');
        txt.textContent = S.active[p.id] ? 'ACTIVE' : '';
      }
    });
    renderCenter();
  }
  function renderCenter() {
    const c = $('wheelCenter');
    const p = S.hover && S.byId[S.hover];
    if (!p) {
      c.querySelector('.c-name').textContent = 'Obtenebration';
      c.querySelector('.c-dots').textContent = '';
      c.querySelector('.c-combo').textContent = '';
      c.querySelector('.c-desc').textContent = 'Choose a power. Click to invoke.';
      const n = Object.keys(S.active).length;
      c.querySelector('.c-meta').innerHTML = n ? `<b>${n}</b> active` : '';
      return;
    }
    c.querySelector('.c-name').textContent = p.label;
    c.querySelector('.c-dots').textContent = (p.combo ? 'Obtenebration ' : '') + dotsText(p.dots);
    c.querySelector('.c-combo').textContent = p.combo ? '+ ' + p.combo + '  ·  Combination Discipline' : '';
    c.querySelector('.c-desc').textContent = p.desc;
    const bits = [TARGET_TEXT[p.targeting] || ''];
    if (p.duration > 0 && !p.instant) bits.push(fmtTime(p.duration * 1000));
    if (p.instant) bits.push('Instant');
    if (p.slot) bits.push(`Key <b>${p.slot}</b>`);
    if (S.active[p.id]) bits.push('<b>Active</b> – click to end');
    const cd = S.cooldowns[p.id];
    if (cd) bits.push(`Ready in <b>${Math.ceil(cd.left / 1000)}s</b>`);
    c.querySelector('.c-meta').innerHTML = bits.filter(Boolean).join(' · ');
  }
  function openWheel(open) {
    S.menuOpen = open;
    $('wheel').classList.toggle('hidden', !open);
    document.body.classList.toggle('menu', open);
    if (open) { S.hover = null; buildWheel(); ObtAudio.play('select'); }
  }
  function activate(id) {
    ObtAudio.play('select');
    openWheel(false);
    post('activate', { id });
  }
  function close() {
    if (!S.menuOpen) return;
    openWheel(false);
    post('close');
  }
  document.addEventListener('keydown', (e) => {
    if (!S.menuOpen) return;
    if (e.key === 'Escape' || e.key === 'Backspace' || e.key === 'F6') { e.preventDefault(); close(); return; }
    if (/^[1-9]$/.test(e.key)) {
      const p = S.powers.find((x) => x.slot === Number(e.key));
      if (p) activate(p.id);
    }
  });
  $('wheelBackdrop').addEventListener('click', close);

  // ------------------------------------------------------------------ self-test + debug
  function selftest(m) {
    const el = $('selftest');
    if (m.phase === 'begin') { S.selftest = []; el.classList.remove('hidden'); }
    if (m.phase === 'run') {
      S.selftest[m.index - 1] = { label: m.label, state: 'run', msg: 'running…' };
    } else if (m.phase === 'result') {
      S.selftest[m.index - 1] = { label: m.label, state: m.ok ? 'pass' : 'fail', msg: m.msg };
    }
    const head = m.phase === 'end'
      ? `Self-test: ${m.pass}/${m.total} passed`
      : `Self-test ${m.index || 0}/${m.total || S.selftest.length}`;
    el.querySelector('.st-head').textContent = head;
    el.querySelector('.st-list').innerHTML = S.selftest.map((r) =>
      `<div class="st-row ${r.state}"><span class="r">${r.state === 'run' ? '…' : r.state.toUpperCase()}</span><span class="m"><b>${esc(r.label)}</b> – ${esc(r.msg)}</span></div>`).join('');
    if (m.phase === 'end') setTimeout(() => el.classList.add('hidden'), 30000);
  }

  // ------------------------------------------------------------------ message router
  const H = {
    init(m) {
      S.powers = m.powers || [];
      S.byId = {};
      S.powers.forEach((p) => { S.byId[p.id] = p; });
      Object.assign(S.ui, m.ui || {});
      document.body.classList.toggle('reduced', !!S.ui.reducedEffects);
      if (S.ui.accent) document.documentElement.style.setProperty('--accent', S.ui.accent);
      ObtAudio.setVolume(S.ui.volume);
      if (!m.useBlood) $('blood').classList.add('hidden');
      renderHotbar();
    },
    menu(m) {
      if (m.state) H.state(m.state);
      openWheel(!!m.open);
    },
    state(m) {
      S.active = {};
      (m.active || []).forEach((a) => { S.active[a.id] = a; });
      S.cooldowns = m.cooldowns || {};
      renderTray(); renderHotbar(); updateWheelState();
    },
    toast(m) { toast(m.text, m.style); },
    prompt(m) { prompt(m.prompt); },
    reticle(m) {
      const el = $('reticle');
      el.classList.toggle('hidden', !m.show);
      el.classList.toggle('lock', m.tone === 'lock');
    },
    hints(m) { if (m.lines) S.hints[m.owner] = m.lines; else delete S.hints[m.owner]; renderHints(); },
    vignette(m) { vignette(m.strength, m.color); },
    flash(m) { flash(m.color, m.ms || 400); },
    audio(m) { ObtAudio.play(m.cue, m.opts); },
    struggle(m) { bar('struggle', m.show, m.progress, m.text); },
    channel(m) { bar('channel', m.show, m.progress, m.label); },
    blood(m) { blood(m.cur, m.max); },
    void(m) { $('void').classList.toggle('hidden', !m.show); },
    selftest,
    debug(m) {
      const el = $('debug');
      el.classList.toggle('hidden', !m.show);
      if (m.show) el.textContent = (m.lines || []).join('\n');
    },
    perms() {},
    visible(m) { $('hud').classList.toggle('off', !m.show); },
  };

  window.addEventListener('message', (e) => {
    const m = e.data;
    if (!m || typeof m.type !== 'string') return;
    const fn = H[m.type];
    if (fn) {
      try { fn(m); } catch (err) { console.error('[obtenebration] ' + m.type + ': ' + err); }
    }
  });

  post('ready');
})();
