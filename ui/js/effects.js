/* effects.js – Canvas ink-smoke wisps + film-grain animation + parallax tilt */

(function () {
  const canvas = document.getElementById('bg-canvas');
  const ctx    = canvas.getContext('2d');
  let W, H;

  function resize() {
    W = canvas.width  = window.innerWidth;
    H = canvas.height = window.innerHeight;
  }
  resize();
  window.addEventListener('resize', resize);

  /* ── Ink Wisp Particle ─────────────────────────────── */
  class Wisp {
    constructor() { this.reset(true); }
    reset(initial) {
      this.x     = Math.random() * W;
      this.y     = initial ? Math.random() * H : H + 20;
      this.vy    = -(0.15 + Math.random() * 0.25);
      this.vx    = (Math.random() - 0.5) * 0.18;
      this.r     = 18 + Math.random() * 40;
      this.alpha = 0;
      this.maxA  = 0.04 + Math.random() * 0.06;
      this.phase = Math.random() * Math.PI * 2;
      this.wobble = 0.003 + Math.random() * 0.006;
      this.life  = 0;
      this.maxLife = 180 + Math.random() * 240;
    }
    update() {
      this.life++;
      this.phase += this.wobble;
      this.x  += this.vx + Math.sin(this.phase) * 0.3;
      this.y  += this.vy;
      const progress = this.life / this.maxLife;
      this.alpha = this.maxA * Math.sin(progress * Math.PI);
      if (this.life >= this.maxLife) this.reset(false);
    }
    draw() {
      const grad = ctx.createRadialGradient(this.x, this.y, 0, this.x, this.y, this.r);
      grad.addColorStop(0, `rgba(20,10,30,${this.alpha})`);
      grad.addColorStop(1, `rgba(5,5,8,0)`);
      ctx.beginPath();
      ctx.arc(this.x, this.y, this.r, 0, Math.PI * 2);
      ctx.fillStyle = grad;
      ctx.fill();
    }
  }

  const wisps = Array.from({ length: 28 }, () => new Wisp());

  /* ── Main Loop ─────────────────────────────────────── */
  let running = true;
  let reduced = false;

  function loop() {
    if (!running) return;
    ctx.clearRect(0, 0, W, H);
    if (!reduced) {
      wisps.forEach(w => { w.update(); w.draw(); });
    }
    requestAnimationFrame(loop);
  }
  loop();

  /* ── Parallax Tilt ─────────────────────────────────── */
  const menuContainer = document.getElementById('menu-container');
  document.addEventListener('mousemove', (e) => {
    if (reduced) return;
    const nx = (e.clientX / window.innerWidth  - 0.5) * 2;
    const ny = (e.clientY / window.innerHeight - 0.5) * 2;
    if (menuContainer && !menuContainer.classList.contains('hidden')) {
      menuContainer.style.transform =
        `perspective(1200px) rotateY(${nx * 2}deg) rotateX(${-ny * 1.5}deg)`;
      /* Specular sheen: shift the radial highlight on the glass panel */
      document.querySelectorAll('.glass-panel').forEach(el => {
        el.style.backgroundPositionX = `${50 + nx * 8}%`;
      });
    }
  });

  /* ── API ───────────────────────────────────────────── */
  window.FxEffects = {
    setReduced(val) {
      reduced = val;
      if (val) ctx.clearRect(0, 0, W, H);
    },
    stop() { running = false; },
  };
}());
