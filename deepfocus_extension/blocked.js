// Read site from URL params
const params = new URLSearchParams(location.search);
const site = params.get('site');
if (site) {
  document.getElementById('siteName').textContent = site;
} else {
  document.getElementById('blockMessage').textContent = 'This site is blocked';
}

// Try to load timer from storage
chrome.storage.local.get(['secondsRemaining', 'sessionEndTime'], (data) => {
  if (data.secondsRemaining && data.secondsRemaining > 0) {
    const timerBox = document.getElementById('timerBox');
    const timerDisplay = document.getElementById('timerDisplay');
    timerBox.classList.add('visible');

    let endTime = data.sessionEndTime ? new Date(data.sessionEndTime).getTime() : null;

    function tick() {
      const remaining = endTime
        ? Math.max(0, Math.floor((endTime - Date.now()) / 1000))
        : 0;

      const h = Math.floor(remaining / 3600);
      const m = Math.floor((remaining % 3600) / 60);
      const s = remaining % 60;

      timerDisplay.textContent = h > 0
        ? `${h}:${String(m).padStart(2,'0')}:${String(s).padStart(2,'0')}`
        : `${String(m).padStart(2,'0')}:${String(s).padStart(2,'0')}`;

      if (remaining > 0) setTimeout(tick, 1000);
    }

    tick();
  }
});

// Programmatic click handlers for compliance with Manifest V3 CSP
document.getElementById('backBtn').addEventListener('click', () => {
  history.back();
});

document.getElementById('closeBtn').addEventListener('click', () => {
  window.close();
});
