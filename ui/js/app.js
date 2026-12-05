/* app.js – Obtenebration NUI main controller */

(function () {
  /* ── State ─────────────────────────────────────────── */
  const state = {
    menuOpen:    false,
    reducedFx:   false,
    activePowers: {},   // id -> { duration, startTime }
    trayTimers:  {},    // id -> requestAnimationFrame handle
    character:   { blood: 0, maxBlood: 0, wp: 0, maxWp: 0, rating: 0 },
  };

  /* ── NUI Message Listener ──────────────────────────── */
  window.addEventListener('message', (e) => {
    const msg = e.data;
    if (!msg || !msg.type) return;

    switch (msg.type) {

      case 'menu':
        if (msg.open) {
          openMenu(msg.powers || [], msg.character || {});
        } else {
          closeMenu();
        }
        break;

      case 'power_state':
        setPowerState(msg.power, msg.active, msg.duration);
        break;

      case 'dice_roll':
        DicePanel.show(msg.power, msg.roll);
        break;

      case 'toast':
        showToast(msg.message, msg.style);
        break;

      case 'resources':
        updateResources(msg.blood, msg.maxBlood, msg.wp, msg.maxWp);
        break;

      case 'tray_update':
        (msg.activePowers || []).forEach(p =>
          setPowerState(p.id, true, p.duration));
        break;

      case 'ui_effect':
        applyUiEffect(msg.effect, msg.data || {});
        break;
    }
  });

  /* ── Menu Open / Close ─────────────────────────────── */
  const menuContainer = document.getElementById('menu-container');

  function openMenu(powers, character) {
    state.menuOpen = true;
    state.character = character;
    menuContainer.classList.remove('hidden', 'closing');
    ObtRadial.setPowers(powers);
    updateResources(
      character.blood, character.maxBlood,
      character.wp,    character.maxWp
    );
  }

  function closeMenu() {
    if (!state.menuOpen) return;
    state.menuOpen = false;
    menuContainer.classList.add('closing');
    setTimeout(() => {
      menuContainer.classList.add('hidden');
      menuContainer.classList.remove('closing');
    }, 300);
  }

  /* Radial wheel selection → send to Lua */
  ObtRadial.onSelect = function (power) {
    fetchNUI('activate', { power: power.id, args: {} });
  };

  /* Close button */
  document.getElementById('close-btn').addEventListener('click', () => {
    closeMenu();
    fetchNUI('close', {});
  });

  /* ESC key */
  document.addEventListener('keydown', (e) => {
    if (e.key === 'Escape' && state.menuOpen) {
      closeMenu();
      fetchNUI('close', {});
    }
  });

  /* ── Resources ─────────────────────────────────────── */
  function updateResources(blood, maxBlood, wp, maxWp) {
    if (blood    == null) return;
    const bloodFill  = document.getElementById('blood-fill');
    const bloodWave  = document.getElementById('blood-wave');
    const bloodText  = document.getElementById('blood-text');
    const wpFill     = document.getElementById('wp-bar-fill');
    const wpText     = document.getElementById('wp-text');

    const bPct = maxBlood > 0 ? blood / maxBlood : 0;
    /* Fill the vial: 70px usable height (5→75), bottom-aligned */
    const fillH   = bPct * 70;
    const fillY   = 5 + (70 - fillH);
    bloodFill.setAttribute('y',      fillY);
    bloodFill.setAttribute('height', fillH);
    /* Wave sits at the fill surface */
    const waveY = fillY;
    bloodWave.setAttribute('d',
      `M5,${waveY} Q9,${waveY-3} 12,${waveY} Q15,${waveY+3} 19,${waveY} L19,75 Q19,75 5,75 Z`);
    bloodText.textContent = `${blood}/${maxBlood}`;

    if (wp != null) {
      const wPct = maxWp > 0 ? wp / maxWp : 0;
      wpFill.style.width = `${wPct * 100}%`;
      wpText.textContent = `${wp}/${maxWp}`;
    }
  }

  /* ── Active Tray ───────────────────────────────────── */
  const tray = document.getElementById('active-tray');

  const SIGIL_MAP = {
    ShadowPlay:'\uD83C\uDF11', ShroudOfNight:'\u2639',
    ArmsOfAbyss:'\uD83D\uDC19', BlackMetamorphosis:'\uD83E\uDDA0',
    TenebrousForm:'\uD83D\uDC64', DarknessWithin:'\u2639\uFE0F',
    ShadowPerspective:'\uD83D\uDC41', ShadowSteed:'\uD83D\uDC0E',
    Shadowstep:'\u2728', ShadowLair:'\uD83C\uDFDA',
    ShadowTwin:'\uD83D\uDC65', Oubliette:'\uD83D\uDDF3',
    ShadowWatchtower:'\uD83D\uDDF3', AhrimansDemesne:'\uD83C\uDF00',
  };
  const ABBREV = {
    ShadowPlay:'SP', ShroudOfNight:'SN', ArmsOfAbyss:'AA',
    BlackMetamorphosis:'BM', TenebrousForm:'TF', DarknessWithin:'DW',
    ShadowPerspective:'SPv', ShadowSteed:'SS', Shadowstep:'Stp',
    ShadowLair:'SL', ShadowTwin:'ST', Oubliette:'Ou',
    ShadowWatchtower:'SW', AhrimansDemesne:'AD',
  };

  function setPowerState(id, active, duration) {
    if (!id) return;
    if (active) {
      /* Add to tray if not already there */
      if (!document.getElementById('tray-' + id)) {
        const item = document.createElement('div');
        item.className = 'tray-item';
        item.id = 'tray-' + id;
        item.innerHTML = `
          <svg class="tray-ring" viewBox="0 0 46 46" width="46" height="46">
            <circle class="bg" cx="23" cy="23" r="21"/>
            <circle class="fg" cx="23" cy="23" r="21" id="tray-ring-${id}"/>
          </svg>
          <span class="tray-icon">${SIGIL_MAP[id] || '\u25CF'}</span>
          <span class="tray-label">${ABBREV[id] || id}</span>`;
        tray.appendChild(item);
      }
      /* Animate duration ring */
      if (duration && duration > 0) {
        const ring = document.getElementById('tray-ring-' + id);
        if (ring) {
          const circ   = 2 * Math.PI * 21;
          const start  = Date.now();
          const end    = start + duration * 1000;
          state.activePowers[id] = { start, end, duration };
          if (state.trayTimers[id]) cancelAnimationFrame(state.trayTimers[id]);
          const tick = () => {
            const now  = Date.now();
            const rem  = Math.max(0, (end - now) / 1000);
            const frac = rem / duration;
            ring.style.strokeDasharray = circ;
            ring.style.strokeDashoffset = circ * (1 - frac);
            if (rem > 0) {
              state.trayTimers[id] = requestAnimationFrame(tick);
            } else {
              ring.style.strokeDashoffset = circ;
            }
          };
          tick();
        }
      }
    } else {
      const item = document.getElementById('tray-' + id);
      if (item) {
        item.style.opacity = '0';
        setTimeout(() => item.remove(), 300);
      }
      if (state.trayTimers[id]) {
        cancelAnimationFrame(state.trayTimers[id]);
        delete state.trayTimers[id];
      }
      delete state.activePowers[id];
    }
  }

  /* ── Toast ─────────────────────────────────────────── */
  const toastContainer = document.getElementById('toast-container');

  function showToast(message, style) {
    const el = document.createElement('div');
    el.className = `toast ${style || 'info'}`;
    el.textContent = message;
    toastContainer.appendChild(el);
    setTimeout(() => {
      el.classList.add('leaving');
      setTimeout(() => el.remove(), 350);
    }, 4500);
  }

  /* ── UI Effects ────────────────────────────────────── */
  function applyUiEffect(effect, data) {
    switch (effect) {
      case 'tendrils':
        if (data.active) {
          menuContainer.classList.add('tendrils-active');
        } else {
          menuContainer.classList.remove('tendrils-active');
        }
        break;
      case 'bloodVialFlicker': {
        const vial = document.getElementById('blood-vial');
        if (vial) {
          vial.classList.remove('flicker');
          void vial.offsetWidth; /* reflow */
          vial.classList.add('flicker');
        }
        break;
      }
      case 'reducedEffects':
        state.reducedFx = data.active;
        if (window.FxEffects) FxEffects.setReduced(data.active);
        break;
    }
  }

  /* ── NUI Fetch helper ──────────────────────────────── */
  function fetchNUI(endpoint, data) {
    fetch(`https://${GetParentResourceName()}/${endpoint}`, {
      method:  'POST',
      headers: { 'Content-Type': 'application/json' },
      body:    JSON.stringify(data || {}),
    }).catch(() => {}); /* ignore network errors */
  }

  /* GetParentResourceName polyfill (FiveM provides this natively) */
  if (typeof GetParentResourceName === 'undefined') {
    window.GetParentResourceName = () => 'obtenebration';
  }

  /* Expose for inline channel callbacks */
  window.ObtApp = { showToast, setPowerState, updateResources, closeMenu };
}());
