/* dice.js – d10 dice panel animation */

(function () {
  const panel     = document.getElementById('dice-panel');
  const title     = document.getElementById('dice-panel-title');
  const tray      = document.getElementById('dice-tray');
  const resultEl  = document.getElementById('dice-result');

  let hideTimer = null;

  /* Power display names */
  const POWER_NAMES = {
    ShadowPlay:          'Shadow Play',
    ShroudOfNight:       'Shroud of Night',
    ArmsOfAbyss:         'Arms of the Abyss',
    BlackMetamorphosis:  'Black Metamorphosis',
    TenebrousForm:       'Tenebrous Form',
    DarknessWithin:      'The Darkness Within',
    ShadowPerspective:   'Shadow Perspective',
    ShadowSteed:         'Shadow Steed',
    Shadowstep:          'Shadowstep',
    ShadowLair:          'Shadow Lair',
    ShadowTwin:          'Shadow Twin',
    Oubliette:           'Oubliette',
    ShadowWatchtower:    'Shadow Watchtower',
    AhrimansDemesne:     "Ahriman's Demesne",
  };

  function showRoll(powerName, roll) {
    if (hideTimer) { clearTimeout(hideTimer); hideTimer = null; }

    title.textContent = (POWER_NAMES[powerName] || powerName).toUpperCase() +
      ` \u2014 Pool ${roll.pool}, Diff ${roll.difficulty}`;

    tray.innerHTML = '';
    const rolls = roll.rolls || [];
    const diff  = roll.difficulty || 7;

    rolls.forEach((val, i) => {
      const wrapper = document.createElement('div');
      wrapper.className = 'd10 tumble';
      const face = document.createElement('div');
      face.className = 'd10-face';
      face.textContent = val;
      wrapper.appendChild(face);
      tray.appendChild(wrapper);

      /* Stagger the reveal */
      setTimeout(() => {
        wrapper.classList.remove('tumble');
        if (val >= diff) {
          wrapper.classList.add('success');
        } else if (val === 1) {
          wrapper.classList.add(roll.botch ? 'botch-effect' : 'one');
        }
      }, 80 + i * 55);
    });

    /* Result line */
    const delay = 80 + rolls.length * 55 + 120;
    setTimeout(() => {
      if (roll.botch) {
        resultEl.innerHTML = '<span class="botch">&#x2620; BOTCH</span>';
      } else if (roll.successes === 0) {
        resultEl.innerHTML = '<span class="failure">Failure</span>';
      } else {
        resultEl.innerHTML =
          `<span class="successes">${roll.successes} success${roll.successes > 1 ? 'es' : ''}</span>` +
          (roll.ones > 0 ? ` <span style="color:var(--warn)">/ ${roll.ones} one${roll.ones>1?'s':''}</span>` : '');
      }
    }, delay);

    panel.classList.remove('hidden');
    hideTimer = setTimeout(() => {
      panel.classList.add('hidden');
      hideTimer = null;
    }, 6000);
  }

  /* API */
  window.DicePanel = { show: showRoll };
}());
