const DAEMON_URL = 'http://127.0.0.1:27463';

async function loadStatus() {
  try {
    const res = await fetch(`${DAEMON_URL}/status`, { signal: AbortSignal.timeout(2000) });
    const data = await res.json();

    const pill = document.getElementById('statusPill');
    const timerSection = document.getElementById('timerSection');
    const timerValue = document.getElementById('timerValue');
    const sitesList = document.getElementById('sitesList');
    const daemonStatus = document.getElementById('daemonStatus');

    daemonStatus.textContent = '● Daemon online';
    daemonStatus.className = 'daemon-status online';

    // Session status
    if (data.session_active) {
      pill.textContent = 'Active';
      pill.className = 'status-pill active';
      timerSection.classList.add('visible');

      // Timer
      const endTime = data.session_end_time ? new Date(data.session_end_time).getTime() : null;
      if (endTime) {
        function tick() {
          const rem = Math.max(0, Math.floor((endTime - Date.now()) / 1000));
          const m = Math.floor(rem / 60);
          const s = rem % 60;
          timerValue.textContent = `${String(m).padStart(2,'0')}:${String(s).padStart(2,'0')}`;
          if (rem > 0) setTimeout(tick, 1000);
        }
        tick();
      }
    } else {
      pill.textContent = 'Idle';
      pill.className = 'status-pill idle';
    }

    // Sites list
    const sites = data.blocked_sites || [];
    if (sites.length === 0) {
      sitesList.innerHTML = '<div class="empty-state">No sites in blocked list</div>';
    } else {
      sitesList.innerHTML = sites.map(site => `
        <div class="site-item">
          <div class="dot ${data.session_active ? '' : 'inactive'}"></div>
          <span>${site}</span>
        </div>
      `).join('');
    }
  } catch (e) {
    document.getElementById('daemonStatus').textContent = '● Daemon offline — open DeepFocus app';
    document.getElementById('daemonStatus').className = 'daemon-status offline';
  }
}

document.getElementById('openApp').addEventListener('click', () => {
  // The app registers itself — for now just show a message
  window.close();
});

loadStatus();
