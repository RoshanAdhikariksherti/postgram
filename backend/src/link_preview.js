import dns from 'node:dns/promises';
import net from 'node:net';

const MAX_BYTES = 512 * 1024;
const MAX_REDIRECTS = 3;
const TIMEOUT_MS = 8000;

function isPrivateAddress(address) {
  if (net.isIPv4(address)) {
    const [a, b] = address.split('.').map(Number);
    return (
      a === 10 ||
      a === 127 ||
      a === 0 ||
      (a === 169 && b === 254) ||
      (a === 172 && b >= 16 && b <= 31) ||
      (a === 192 && b === 168) ||
      (a === 100 && b >= 64 && b <= 127)
    );
  }
  if (net.isIPv6(address)) {
    const lower = address.toLowerCase();
    return (
      lower === '::1' ||
      lower === '::' ||
      lower.startsWith('fc') ||
      lower.startsWith('fd') ||
      lower.startsWith('fe80')
    );
  }
  return true;
}

/** Rejects non-http(s) URLs and any host that resolves to a private address. */
async function assertPublicUrl(url) {
  if (url.protocol !== 'http:' && url.protocol !== 'https:') return false;
  if (url.username || url.password) return false;
  const host = url.hostname;
  if (!host || host === 'localhost' || host.endsWith('.localhost')) return false;
  const addresses = net.isIP(host)
    ? [{ address: host }]
    : await dns.lookup(host, { all: true }).catch(() => []);
  if (addresses.length === 0) return false;
  return addresses.every(entry => !isPrivateAddress(entry.address));
}

async function readLimited(response) {
  const reader = response.body?.getReader();
  if (!reader) return '';
  const chunks = [];
  let total = 0;
  while (total < MAX_BYTES) {
    const { done, value } = await reader.read();
    if (done) break;
    total += value.byteLength;
    chunks.push(value);
  }
  await reader.cancel().catch(() => {});
  return Buffer.concat(chunks.map(c => Buffer.from(c))).toString('utf8');
}

function decodeEntities(text) {
  return text
    .replace(/&amp;/g, '&')
    .replace(/&quot;/g, '"')
    .replace(/&#39;|&apos;/g, "'")
    .replace(/&lt;/g, '<')
    .replace(/&gt;/g, '>')
    .replace(/&#(\d+);/g, (_, n) => String.fromCodePoint(Number(n)))
    .trim();
}

function metaContent(html, key) {
  const tags = html.match(/<meta\b[^>]*>/gi) || [];
  for (const tag of tags) {
    const name = /(?:property|name)\s*=\s*["']([^"']+)["']/i.exec(tag)?.[1];
    if (name?.toLowerCase() !== key) continue;
    const content = /content\s*=\s*["']([^"']*)["']/i.exec(tag)?.[1];
    if (content) return decodeEntities(content);
  }
  return null;
}

function parseHtml(html, pageUrl) {
  const titleTag = /<title[^>]*>([\s\S]*?)<\/title>/i.exec(html)?.[1];
  const title =
    metaContent(html, 'og:title') ||
    metaContent(html, 'twitter:title') ||
    (titleTag ? decodeEntities(titleTag) : null);
  const description =
    metaContent(html, 'og:description') || metaContent(html, 'description');
  let image = metaContent(html, 'og:image') || metaContent(html, 'twitter:image');
  if (image) {
    try {
      image = new URL(image, pageUrl).toString();
    } catch {
      image = null;
    }
  }
  return {
    title: title ? title.slice(0, 300) : null,
    description: description ? description.slice(0, 500) : null,
    imageUrl: image,
  };
}

/**
 * Fetches a public page and returns Open Graph metadata. Returns null for an
 * invalid or private target so the route can answer 400.
 */
export async function fetchLinkPreview(rawUrl) {
  let url;
  try {
    url = new URL(rawUrl);
  } catch {
    return null;
  }

  for (let hop = 0; hop <= MAX_REDIRECTS; hop += 1) {
    if (!(await assertPublicUrl(url))) return null;

    const response = await fetch(url, {
      redirect: 'manual',
      signal: AbortSignal.timeout(TIMEOUT_MS),
      headers: {
        'User-Agent': 'PostgramLinkPreview/1.0',
        Accept: 'text/html,application/xhtml+xml',
      },
    });

    if (response.status >= 300 && response.status < 400) {
      const location = response.headers.get('location');
      if (!location) return null;
      url = new URL(location, url);
      continue;
    }

    const contentType = response.headers.get('content-type') || '';
    const host = url.hostname.replace(/^www\./, '');
    const fallback = { url: rawUrl, title: host, description: null, imageUrl: null, domain: host };

    if (!response.ok || !contentType.includes('text/html')) return fallback;

    const html = await readLimited(response);
    const parsed = parseHtml(html, url.toString());
    return {
      url: rawUrl,
      title: parsed.title || host,
      description: parsed.description,
      imageUrl: parsed.imageUrl,
      domain: host,
    };
  }
  return null;
}
