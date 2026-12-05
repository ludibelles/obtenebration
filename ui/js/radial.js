/* radial.js – Rose-window radial power wheel */

(function () {
  const canvas  = document.getElementById('radial-canvas');
  const ctx     = canvas.getContext('2d');
  const W = canvas.width, H = canvas.height;
  const CX = W / 2, CY = H / 2;
  const OUTER_R = 240, INNER_R = 86, RING_R = 252;

  let powers   = [];
  let hovered  = -1;
  let selected = -1;

  const lens      = document.getElementById('hover-lens');
  const lensName  = document.getElementById('hover-name');
  const lensCost  = document.getElementById('hover-cost');
  const lensDiff  = document.getElementById('hover-diff');
  const lensSigil = document.getElementById('hover-sigil');

  /* Sigil emoji for each power (cosmetic only) */
  const SIGILS = {
    ShadowPlay:         '\uD83C\uDF11',  // 🌑
    ShroudOfNight:      '\u2639',        // ☹ (shroud)
    ArmsOfAbyss:        '\uD83D\uDC19',  // 🐙
    BlackMetamorphosis: '\uD83E\uDDA0',  // 🦠
    TenebrousForm:      '\uD83D\uDC64',  // 👤
    DarknessWithin:     '\u2639\uFE0F',  // 
    ShadowPerspective:  '\uD83D\uDC41',  // 👁
    ShadowSteed:        '\uD83D\uDC0E',  // 🐎
    Shadowstep:         '\u2728',        // ✨
    ShadowLair:         '\uD83C\uDFDA',  // 🏚
    ShadowTwin:         '\uD83D\uDC65',  // 👥
    Oubliette:          '\uD83D\uDDF3',  // 🗳
    ShadowWatchtower:   '\uD83D\uDDF3',  // 
    AhrimansDemesne:    '\uD83C\uDF00',  // 🌀
  };
  const POWER_NAMES = {
    ShadowPlay:         'Shadow Play',
    ShroudOfNight:      'Shroud of Night',
    ArmsOfAbyss:        'Arms of the Abyss',
    BlackMetamorphosis: 'Black Metamorphosis',
    TenebrousForm:      'Tenebrous Form',
    DarknessWithin:     'The Darkness Within',
    ShadowPerspective:  'Shadow Perspective',
    ShadowSteed:        'Shadow Steed',
    Shadowstep:         'Shadowstep',
    ShadowLair:         'Shadow Lair',
    ShadowTwin:         'Shadow Twin',
    Oubliette:          'Oubliette',
    ShadowWatchtower:   'Shadow Watchtower',
    AhrimansDemesne:    "Ahriman's Demesne",
  };

  function dotString(n) {
    const filled = '\u2022'.repeat(n);
    return n <= 5 ? filled : ('\u2022'.repeat(5) + ' ' + '\u2022'.repeat(n - 5));
  }

  /* ── Draw ────────────────────────────────────────────── */
  function drawSegment(i, hover) {
    const n     = powers.length;
    const slice = (Math.PI * 2) / n;
    const start = -Math.PI / 2 + i * slice;
    const end   = start + slice;
    const mid   = (start + end) / 2;
    const p     = powers[i];

    const rOuter = hover ? OUTER_R + 10 : OUTER_R;
    const rInner = INNER_R;

    /* Segment fill */
    const grad = ctx.createRadialGradient(CX, CY, rInner, CX, CY, rOuter);
    if (hover) {
      grad.addColorStop(0, 'rgba(42,21,53,0.55)');
      grad.addColorStop(1, 'rgba(14,14,20,0.80)');
    } else {
      grad.addColorStop(0, 'rgba(14,14,20,0.70)');
      grad.addColorStop(1, 'rgba(10,10,16,0.80)');
    }

    ctx.beginPath();
    ctx.moveTo(CX + rInner * Math.cos(start), CY + rInner * Math.sin(start));
    ctx.arc(CX, CY, rInner, start, end);
    ctx.arc(CX, CY, rOuter, end, start, true);
    ctx.closePath();
    ctx.fillStyle = grad;
    ctx.fill();

    /* Border lines */
    ctx.strokeStyle = hover
      ? 'rgba(200,208,224,0.28)'
      : 'rgba(200,208,224,0.10)';
    ctx.lineWidth = hover ? 1.2 : 0.8;
    ctx.stroke();

    /* Accent arc on hover */
    if (hover) {
      ctx.beginPath();
      ctx.arc(CX, CY, rOuter - 2, start + 0.04, end - 0.04);
      ctx.strokeStyle = 'rgba(122,14,26,0.7)';
      ctx.lineWidth = 1.5;
      ctx.stroke();
    }

    /* Icon + label */
    const labelR = (rInner + rOuter) / 2;
    const lx = CX + labelR * Math.cos(mid);
    const ly = CY + labelR * Math.sin(mid);

    ctx.save();
    ctx.translate(lx, ly);
    /* Sigil */
    ctx.font = hover ? '20px serif' : '16px serif';
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.fillStyle = hover ? 'rgba(200,208,224,0.95)' : 'rgba(200,208,224,0.55)';
    ctx.fillText(SIGILS[p.id] || '\u2219', 0, -8);

    /* Dot pips */
    const pipSize = 3, pipGap = 5;
    const totalPips = p.dots;
    const pipW = totalPips * pipGap;
    for (let d = 0; d < totalPips; d++) {
      const px = -pipW / 2 + d * pipGap + pipGap / 2;
      ctx.beginPath();
      ctx.arc(px, 10, pipSize / 2, 0, Math.PI * 2);
      ctx.fillStyle = hover ? 'rgba(200,208,224,0.8)' : 'rgba(200,208,224,0.3)';
      ctx.fill();
    }
    ctx.restore();
  }

  function drawOrnamentRing() {
    /* Outer decorative ring */
    ctx.beginPath();
    ctx.arc(CX, CY, RING_R, 0, Math.PI * 2);
    ctx.strokeStyle = 'rgba(122,14,26,0.35)';
    ctx.lineWidth = 1;
    ctx.stroke();

    ctx.beginPath();
    ctx.arc(CX, CY, RING_R + 4, 0, Math.PI * 2);
    ctx.strokeStyle = 'rgba(200,208,224,0.06)';
    ctx.lineWidth = 1;
    ctx.stroke();

    /* Arch ornaments at each power boundary */
    if (!powers.length) return;
    const n = powers.length;
    for (let i = 0; i < n; i++) {
      const angle = -Math.PI / 2 + i * (Math.PI * 2 / n);
      const ax = CX + RING_R * Math.cos(angle);
      const ay = CY + RING_R * Math.sin(angle);
      ctx.beginPath();
      ctx.arc(ax, ay, 3, 0, Math.PI * 2);
      ctx.fillStyle = 'rgba(122,14,26,0.6)';
      ctx.fill();
    }

    /* Inner ring */
    ctx.beginPath();
    ctx.arc(CX, CY, INNER_R, 0, Math.PI * 2);
    ctx.strokeStyle = 'rgba(200,208,224,0.15)';
    ctx.lineWidth = 1;
    ctx.stroke();
  }

  function draw() {
    ctx.clearRect(0, 0, W, H);
    if (!powers.length) return;
    for (let i = 0; i < powers.length; i++) {
      drawSegment(i, i === hovered);
    }
    drawOrnamentRing();
  }

  /* ── Hit Test ────────────────────────────────────────── */
  function segmentAt(x, y) {
    if (!powers.length) return -1;
    const dx = x - CX, dy = y - CY;
    const dist = Math.sqrt(dx * dx + dy * dy);
    if (dist < INNER_R || dist > OUTER_R + 12) return -1;
    let angle = Math.atan2(dy, dx) + Math.PI / 2;
    if (angle < 0) angle += Math.PI * 2;
    const slice = (Math.PI * 2) / powers.length;
    return Math.floor(angle / slice);
  }

  /* ── Event Handlers ──────────────────────────────────── */
  canvas.addEventListener('mousemove', (e) => {
    const rect = canvas.getBoundingClientRect();
    const idx  = segmentAt(e.clientX - rect.left, e.clientY - rect.top);
    if (idx !== hovered) {
      hovered = idx;
      draw();
      if (idx >= 0 && powers[idx]) {
        const p = powers[idx];
        lens.classList.remove('hidden');
        lensSigil.textContent = SIGILS[p.id] || '\u25CF';
        lensName.textContent  = POWER_NAMES[p.id] || p.id;
        const costParts = [];
        if (p.bloodCost > 0)  costParts.push(p.bloodCost + ' blood');
        if (p.wpCost    > 0)  costParts.push(p.wpCost   + ' WP');
        lensCost.textContent  = costParts.length ? '\u2764 ' + costParts.join(' + ') : 'No cost';
        lensDiff.textContent  = p.rollDiff ? '\u25B2 Diff ' + p.rollDiff : 'No roll';
      } else {
        lens.classList.add('hidden');
      }
    }
  });

  canvas.addEventListener('mouseleave', () => {
    hovered = -1;
    lens.classList.add('hidden');
    draw();
  });

  canvas.addEventListener('click', (e) => {
    const rect = canvas.getBoundingClientRect();
    const idx  = segmentAt(e.clientX - rect.left, e.clientY - rect.top);
    if (idx >= 0 && powers[idx]) {
      selected = idx;
      /* Bubble up to app.js */
      window.ObtRadial.onSelect(powers[idx]);
    }
  });

  /* ── API ─────────────────────────────────────────────── */
  window.ObtRadial = {
    setPowers(list) {
      powers   = list;
      hovered  = -1;
      selected = -1;
      draw();
    },
    onSelect: function (power) {}, // assigned by app.js
  };
}());
