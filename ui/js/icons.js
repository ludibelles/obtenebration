// Inline SVG icons for the powers (24x24, stroke = currentColor). Hand-drawn, no external assets.
window.ICONS = {
  wisps:     '<path d="M6 20c-2-3 1-5 0-8s1-6 4-7"/><path d="M12 21c-1.5-3 1.5-5 .5-8.5S14 6 16.5 4"/><path d="M18 20c-1.2-2.4.8-4 0-6.5"/>',
  shroud:    '<circle cx="12" cy="12" r="8"/><path d="M5 10c3 2 11 2 14 0M5.5 15c3 2 10 2 13 0" opacity=".6"/><circle cx="12" cy="12" r="3.2" fill="currentColor" stroke="none"/>',
  tentacles: '<path d="M4 21c0-6 3-8 2-13 2 2 2 5 1 8"/><path d="M10 21c0-7 4-9 2-16 3 3 3 8 1 11"/><path d="M17 21c0-5 3-6 2-11 2 2 2 5 0 8"/><path d="M2 21h20"/>',
  metamorph: '<circle cx="12" cy="6" r="2.6"/><path d="M12 9v7M8 12l4-2 4 2M9.5 21l2.5-5 2.5 5"/><path d="M10 10c-3 0-5-2-7-5M14 10c3 0 5-2 7-5M10 13c-3 1-5 3-6 6M14 13c3 1 5 3 6 6"/>',
  cloud:     '<path d="M6.5 18a4 4 0 1 1 .8-7.9A5.5 5.5 0 0 1 18 11a3.5 3.5 0 0 1-.5 7z"/><path d="M8 21c1-1 2-1 3 0s2 1 3 0" opacity=".6"/>',
  step:      '<ellipse cx="6" cy="19" rx="4" ry="1.4"/><ellipse cx="18" cy="19" rx="4" ry="1.4"/><path d="M6 17c0-6 4-10 12-10M14 4l4 3-4 3"/>',
  armor:     '<path d="M12 2l7 3v6c0 5-3 8.5-7 11-4-2.5-7-6-7-11V5z"/><path d="M8 8c2 1 6 1 8 0M8 12c2 1 6 1 8 0M9 16c1.5.8 4.5.8 6 0" opacity=".6"/>',
  fear:      '<circle cx="12" cy="8" r="3"/><path d="M6 21c0-4 2.7-7 6-7s6 3 6 7"/><path d="M3 20c0-6 1-9-1-13M21 20c0-6-1-9 1-13M5 4c1 2 1 4 0 6M19 4c-1 2-1 4 0 6" opacity=".6"/>',
  absence:   '<circle cx="12" cy="12" r="8" stroke-dasharray="2.5 2.5"/><path d="M8 12c1.3-1.6 2.6-2.4 4-2.4s2.7.8 4 2.4c-1.3 1.6-2.6 2.4-4 2.4S9.3 13.6 8 12z"/><path d="M5 19L19 5"/>',
  mark:      '<circle cx="12" cy="8" r="3"/><path d="M12 11v5"/><ellipse cx="12" cy="19.5" rx="6" ry="1.6"/><path d="M4 5l3 3M20 5l-3 3" opacity=".6"/><path d="M9.5 19.5h5" stroke-width="2.4"/>',
};

window.iconSvg = function (name, extra) {
  const body = window.ICONS[name] || window.ICONS.wisps;
  return '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round" ' +
    (extra || '') + '>' + body + '</svg>';
};
