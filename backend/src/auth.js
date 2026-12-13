import { httpError } from './http_utils.js';

/**
 * Verifies a Firebase ID token through the Identity Toolkit REST API using the
 * project's Web API key (public identifier, not a secret). This needs no
 * service-account file, so the backend runs locally and in simple deployments.
 */
export async function verifyIdToken(idToken) {
  const apiKey = process.env.FIREBASE_WEB_API_KEY?.trim();
  if (!apiKey) throw httpError(503, 'FIREBASE_WEB_API_KEY is not configured');

  const response = await fetch(
    `https://identitytoolkit.googleapis.com/v1/accounts:lookup?key=${encodeURIComponent(apiKey)}`,
    {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ idToken }),
      signal: AbortSignal.timeout(8000),
    },
  );
  const data = await response.json().catch(() => null);
  const uid = data?.users?.[0]?.localId;
  if (!response.ok || typeof uid !== 'string' || uid.length === 0) {
    throw httpError(401, 'Invalid authentication token');
  }
  return { uid };
}
