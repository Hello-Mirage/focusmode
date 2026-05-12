// DeepFocus Chrome Extension — Background Service Worker
// Polls the Rust daemon for session state and dynamically blocks sites

const DAEMON_URL = 'http://127.0.0.1:27463';
const POLL_INTERVAL_MS = 3000; // Poll every 3 seconds
const BLOCKED_PAGE_URL = chrome.runtime.getURL('blocked.html');

let currentBlockedDomains = [];
let sessionActive = false;

// ─── Main polling loop ───────────────────────────────────────────────────────

async function pollDaemon() {
  try {
    const response = await fetch(`${DAEMON_URL}/status`, {
      method: 'GET',
      headers: { 'Accept': 'application/json' },
      signal: AbortSignal.timeout(2000),
    });

    if (!response.ok) return;

    const data = await response.json();

    const newActive = data.session_active === true;
    const newDomains = data.blocked_sites || [];

    // Detect changes
    const domainsChanged = JSON.stringify(newDomains.sort()) !== JSON.stringify(currentBlockedDomains.sort());
    const activeChanged = newActive !== sessionActive;

    sessionActive = newActive;
    currentBlockedDomains = newDomains;

    if (activeChanged || domainsChanged) {
      await updateRules();
      // Store for popup
      await chrome.storage.local.set({
        sessionActive,
        blockedDomains: currentBlockedDomains,
        secondsRemaining: data.seconds_remaining || 0,
        sessionEndTime: data.session_end_time || null,
      });
    }
  } catch (e) {
    // Daemon not running — clear all rules
    if (sessionActive) {
      sessionActive = false;
      currentBlockedDomains = [];
      await updateRules();
    }
  }
}

// ─── declarativeNetRequest rule management ──────────────────────────────────

async function updateRules() {
  // Get existing dynamic rules to remove them
  const existingRules = await chrome.declarativeNetRequest.getDynamicRules();
  const existingIds = existingRules.map(r => r.id);

  if (!sessionActive || currentBlockedDomains.length === 0) {
    // Remove all rules
    if (existingIds.length > 0) {
      await chrome.declarativeNetRequest.updateDynamicRules({
        removeRuleIds: existingIds,
        addRules: [],
      });
    }
    return;
  }

  // Build new rules — one rule per domain, redirecting to blocked page
  const newRules = [];
  let ruleId = 1;

  for (const domain of currentBlockedDomains) {
    const bare = stripWWW(domain);

    // Rule for bare domain
    newRules.push({
      id: ruleId++,
      priority: 1,
      action: {
        type: 'redirect',
        redirect: {
          url: `${BLOCKED_PAGE_URL}?site=${encodeURIComponent(bare)}`,
        },
      },
      condition: {
        urlFilter: `||${bare}^`,
        resourceTypes: ['main_frame'],
      },
    });

    // Rule for www. variant
    newRules.push({
      id: ruleId++,
      priority: 1,
      action: {
        type: 'redirect',
        redirect: {
          url: `${BLOCKED_PAGE_URL}?site=${encodeURIComponent(bare)}`,
        },
      },
      condition: {
        urlFilter: `||www.${bare}^`,
        resourceTypes: ['main_frame'],
      },
    });
  }

  await chrome.declarativeNetRequest.updateDynamicRules({
    removeRuleIds: existingIds,
    addRules: newRules,
  });

  console.log(`[DeepFocus] Updated ${newRules.length} block rules for ${currentBlockedDomains.length} domains`);
}

// ─── Helpers ─────────────────────────────────────────────────────────────────

function stripWWW(domain) {
  return domain
    .replace(/^https?:\/\//, '')
    .replace(/^www\./, '')
    .replace(/\/$/, '')
    .toLowerCase();
}

// Initial poll
pollDaemon();

// Start high-frequency polling
let pollInterval = setInterval(pollDaemon, POLL_INTERVAL_MS);

// Set up periodic alarm for polling (acts as a backup to wake up the service worker if suspended)
chrome.alarms.create('deepfocus-poll', { periodInMinutes: 1.0 });

chrome.alarms.onAlarm.addListener((alarm) => {
  if (alarm.name === 'deepfocus-poll') {
    pollDaemon();
    // Re-verify interval is running
    clearInterval(pollInterval);
    pollInterval = setInterval(pollDaemon, POLL_INTERVAL_MS);
  }
});
