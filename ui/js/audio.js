// Synthesized UI sounds (WebAudio) – no audio files, nothing downloaded.
// Cues: hover, select, activate, deactivate, deny, teleport, impact, channel, drone_on, drone_off, heartbeat.
(function () {
  let ctx = null, master = null, drone = null;
  let volume = 0.5;

  function ac() {
    if (!ctx) {
      const C = window.AudioContext || window.webkitAudioContext;
      if (!C) return null;
      ctx = new C();
      master = ctx.createGain();
      master.gain.value = volume;
      master.connect(ctx.destination);
    }
    if (ctx.state === 'suspended') ctx.resume();
    return ctx;
  }

  function noiseBuffer(c, seconds) {
    const len = Math.floor(c.sampleRate * seconds);
    const buf = c.createBuffer(1, len, c.sampleRate);
    const d = buf.getChannelData(0);
    for (let i = 0; i < len; i++) d[i] = Math.random() * 2 - 1;
    return buf;
  }

  function env(g, t, a, peak, r) {
    g.gain.setValueAtTime(0.0001, t);
    g.gain.exponentialRampToValueAtTime(peak, t + a);
    g.gain.exponentialRampToValueAtTime(0.0001, t + a + r);
  }

  function tone(type, f0, f1, dur, peak, delay) {
    const c = ac(); if (!c) return;
    const t = c.currentTime + (delay || 0);
    const o = c.createOscillator(), g = c.createGain();
    o.type = type;
    o.frequency.setValueAtTime(f0, t);
    if (f1) o.frequency.exponentialRampToValueAtTime(f1, t + dur);
    env(g, t, 0.01, peak, dur);
    o.connect(g).connect(master);
    o.start(t); o.stop(t + dur + 0.05);
  }

  function noise(dur, filterType, fStart, fEnd, peak, q, delay) {
    const c = ac(); if (!c) return;
    const t = c.currentTime + (delay || 0);
    const src = c.createBufferSource();
    src.buffer = noiseBuffer(c, dur + 0.1);
    const f = c.createBiquadFilter();
    f.type = filterType; f.Q.value = q || 1;
    f.frequency.setValueAtTime(fStart, t);
    f.frequency.exponentialRampToValueAtTime(fEnd, t + dur);
    const g = c.createGain();
    env(g, t, Math.min(0.08, dur * 0.3), peak, dur);
    src.connect(f).connect(g).connect(master);
    src.start(t); src.stop(t + dur + 0.1);
  }

  const CUES = {
    hover()      { tone('sine', 920, 0, 0.05, 0.05); },
    select()     { tone('triangle', 520, 0, 0.08, 0.10); tone('triangle', 780, 0, 0.10, 0.08, 0.06); },
    activate()   { noise(0.7, 'lowpass', 1800, 120, 0.45, 2); tone('sine', 140, 42, 0.7, 0.35); },
    deactivate() { noise(0.45, 'bandpass', 300, 1400, 0.18, 3); tone('sine', 60, 110, 0.35, 0.12); },
    deny()       { tone('square', 170, 0, 0.09, 0.07); tone('square', 150, 0, 0.12, 0.07, 0.11); },
    teleport()   { noise(0.45, 'bandpass', 2600, 160, 0.35, 4); tone('sine', 300, 60, 0.4, 0.2); },
    impact()     { tone('sine', 85, 32, 0.6, 0.6); noise(0.35, 'lowpass', 900, 80, 0.5, 1); },
    heartbeat()  { tone('sine', 58, 40, 0.16, 0.5); tone('sine', 52, 38, 0.2, 0.4, 0.22); },
    channel(o) {
      const c = ac(); if (!c) return;
      const s = Math.max(0.5, (o && o.seconds) || 3);
      const t = c.currentTime;
      const osc = c.createOscillator(), f = c.createBiquadFilter(), g = c.createGain();
      osc.type = 'sawtooth';
      osc.frequency.setValueAtTime(45, t);
      osc.frequency.exponentialRampToValueAtTime(110, t + s);
      f.type = 'lowpass'; f.Q.value = 6;
      f.frequency.setValueAtTime(150, t);
      f.frequency.exponentialRampToValueAtTime(2200, t + s);
      g.gain.setValueAtTime(0.0001, t);
      g.gain.exponentialRampToValueAtTime(0.22, t + s * 0.9);
      g.gain.exponentialRampToValueAtTime(0.0001, t + s + 0.15);
      osc.connect(f).connect(g).connect(master);
      osc.start(t); osc.stop(t + s + 0.2);
    },
    drone_on() {
      const c = ac(); if (!c || drone) return;
      const o1 = c.createOscillator(), o2 = c.createOscillator(), f = c.createBiquadFilter(), g = c.createGain();
      o1.type = 'sawtooth'; o1.frequency.value = 48;
      o2.type = 'sawtooth'; o2.frequency.value = 48.7;
      f.type = 'lowpass'; f.frequency.value = 260;
      g.gain.setValueAtTime(0.0001, c.currentTime);
      g.gain.exponentialRampToValueAtTime(0.12, c.currentTime + 0.8);
      o1.connect(f); o2.connect(f); f.connect(g).connect(master);
      o1.start(); o2.start();
      drone = { o1, o2, g };
    },
    drone_off() {
      if (!drone || !ctx) return;
      const d = drone; drone = null;
      const t = ctx.currentTime;
      d.g.gain.cancelScheduledValues(t);
      d.g.gain.setValueAtTime(Math.max(0.0001, d.g.gain.value), t);
      d.g.gain.exponentialRampToValueAtTime(0.0001, t + 0.6);
      d.o1.stop(t + 0.7); d.o2.stop(t + 0.7);
    },
  };

  window.ObtAudio = {
    setVolume(v) { volume = Math.max(0, Math.min(1, Number(v) || 0)); if (master) master.gain.value = volume; },
    play(cue, opts) {
      if (volume <= 0) return;
      const fn = CUES[cue];
      if (!fn) return;
      try { fn(opts); } catch (e) { /* audio must never break the UI */ }
    },
  };
})();
