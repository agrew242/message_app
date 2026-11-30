// GIF and meme search, from KLIPY (klipy.com).
//
// KLIPY's integration requirements shape this file:
// - Requests come from this browser, never through a server of ours.
// - Media is shown from the URLs KLIPY returns, never copied, re-hosted or
//   rewritten. So a GIF message carries KLIPY's URL, and every app in the
//   chat loads the GIF from KLIPY.
// - The search box says "Search KLIPY" (that's in the app).
//
// Only KLIPY's media hosts are ever accepted, here and in the encryption core
// (GIF_HOSTS there), so a message can't make anyone's app load an address of
// the sender's choosing.

import { namedError } from './store.js';

export const GIF_HOSTS = ['static.klipy.com', 'static1.klipy.com', 'static2.klipy.com'];

/** The same test the core applies before sending or showing a GIF. */
export function isKlipyMediaUrl(url) {
  if (typeof url !== 'string' || url.length > 1024) return false;
  if (!/^[\x21-\x7e]+$/.test(url) || /[\\"<>`{}|^]/.test(url)) return false;
  const m = /^https:\/\/([^/]+)\//.exec(url);
  return m !== null && GIF_HOSTS.includes(m[1]);
}

/** KLIPY's name for each kind of content. */
const PATHS = { gifs: 'gifs', memes: 'static-memes' };

/**
 * A random id for this browser, not tied to the account: KLIPY's API asks
 * for one per user.
 */
function customerId() {
  const key = 'messenger.klipy.customer';
  let id = null;
  try {
    id = localStorage.getItem(key);
  } catch {
    // Storage blocked: a fresh id each time is fine.
  }
  if (!id) {
    id = crypto.randomUUID();
    try {
      localStorage.setItem(key, id);
    } catch {
      // As above.
    }
  }
  return id;
}

/** The first usable rendition, as {url, width, height}, or null. */
function pick(file, sizes, formats) {
  for (const size of sizes) {
    for (const format of formats) {
      const r = file?.[size]?.[format];
      const width = Math.round(Number(r?.width));
      const height = Math.round(Number(r?.height));
      if (r && isKlipyMediaUrl(r.url) && width > 0 && width <= 4096 && height > 0 && height <= 4096) {
        return { url: r.url, width, height };
      }
    }
  }
  return null;
}

/**
 * Trending (empty `query`) or matching GIFs or memes, page by page.
 * Resolves to {items: [{id, title, preview, send}], next: page number or
 * null}, where `preview` (small, for the grid) and `send` (for the message)
 * are {url, width, height}.
 */
export async function searchGifs(config, kind, query, page) {
  const key = config?.klipy;
  if (!key) throw namedError('Unsupported', 'GIF search is not set up on this server');
  const path = PATHS[kind];
  if (!path) throw namedError('Invalid', `unknown kind of GIF: ${kind}`);
  const base = String(config.klipyApi || 'https://api.klipy.com').replace(/\/+$/, '');
  const q = String(query ?? '').trim();
  const params = new URLSearchParams({
    page: String(page),
    per_page: '24',
    customer_id: customerId(),
    content_filter: config.klipyFilter || 'medium',
  });
  if (q) params.set('q', q);
  const url = `${base}/api/v1/${encodeURIComponent(key)}/${path}/${q ? 'search' : 'trending'}?${params}`;

  let res;
  try {
    res = await fetch(url, { credentials: 'omit', referrerPolicy: 'no-referrer' });
  } catch {
    throw namedError('Offline', "Couldn't reach KLIPY");
  }
  if (res.status === 429) throw namedError('Busy', 'Too many GIF searches for now. Try again in a little while.');
  if (res.status === 401 || res.status === 403) throw namedError('Denied', 'KLIPY refused the API key');
  if (!res.ok) throw namedError('Relay', `KLIPY answered ${res.status}`);
  let body;
  try {
    body = await res.json();
  } catch {
    throw namedError('Relay', 'KLIPY sent something unexpected');
  }

  const data = body?.data ?? {};
  const still = kind === 'memes';
  const formats = still ? ['webp', 'png', 'jpg', 'gif'] : ['webp', 'gif'];
  const items = [];
  for (const item of Array.isArray(data.data) ? data.data : []) {
    // Anything without media (such as an ad slot) has nothing to show.
    if (!item || typeof item !== 'object' || !item.file) continue;
    const send = pick(item.file, ['md', 'hd', 'sm'], formats);
    const preview = pick(item.file, ['sm', 'xs', 'md'], formats);
    if (!send || !preview) continue;
    items.push({
      id: String(item.slug ?? item.id ?? ''),
      title: typeof item.title === 'string' ? item.title.slice(0, 200) : '',
      preview,
      send,
    });
  }
  return { items, next: data.has_next ? page + 1 : null };
}
