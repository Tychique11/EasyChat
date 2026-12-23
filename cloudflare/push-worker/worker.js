const FIRESTORE_SCOPE = 'https://www.googleapis.com/auth/datastore';
const FCM_SCOPE = 'https://www.googleapis.com/auth/firebase.messaging';
const OAUTH_URL = 'https://oauth2.googleapis.com/token';
const TOKEN_URL = 'https://fcm.googleapis.com/v1';
const FIREBASE_CERTS_URL =
  'https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com';
let cachedFirebaseKeys;
let firebaseKeysExpireAt = 0;

export default {
  async fetch(request, env) {
    if (request.method === 'OPTIONS') {
      return new Response(null, { status: 204, headers: corsHeaders() });
    }
    if (request.method !== 'POST') return json({ error: 'method_not_allowed' }, 405);

    try {
      const uid = await authenticatedUid(request, env);
      if (!uid) return json({ error: 'unauthenticated' }, 401);
      const body = await request.json();
      const accessToken = await serviceAccessToken(env);
      const projectId = env.FIREBASE_PROJECT_ID;
      if (!projectId) return json({ error: 'server_not_configured' }, 500);

      if (body.type === 'message') {
        return await sendMessagePush({ uid, body, env, projectId, accessToken });
      }
      if (body.type === 'call') {
        return await sendCallPush({ uid, body, env, projectId, accessToken });
      }
      return json({ error: 'unsupported_notification_type' }, 400);
    } catch (error) {
      console.error('push worker failure', error?.message ?? error);
      return json({ error: 'notification_failed' }, 500);
    }
  },
};

async function authenticatedUid(request, env) {
  const authorization = request.headers.get('Authorization') ?? '';
  const match = /^Bearer\s+(.+)$/i.exec(authorization);
  if (!match || !env.FIREBASE_PROJECT_ID) return null;

  const parts = match[1].split('.');
  if (parts.length !== 3) return null;
  const header = decodeJson(parts[0]);
  const claims = decodeJson(parts[1]);
  if (!header || !claims || header.alg !== 'RS256' || typeof header.kid !== 'string') {
    return null;
  }

  const now = Math.floor(Date.now() / 1000);
  if (
    claims.aud !== env.FIREBASE_PROJECT_ID ||
    claims.iss !== `https://securetoken.google.com/${env.FIREBASE_PROJECT_ID}` ||
    typeof claims.sub !== 'string' ||
    claims.sub.length === 0 ||
    claims.sub.length > 128 ||
    typeof claims.exp !== 'number' ||
    claims.exp <= now ||
    typeof claims.iat !== 'number' ||
    claims.iat > now + 60
  ) {
    return null;
  }

  const keys = await firebasePublicKeys();
  const jwk = keys.find((key) => key.kid === header.kid);
  if (!jwk) return null;
  const publicKey = await crypto.subtle.importKey(
    'jwk',
    jwk,
    { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' },
    false,
    ['verify'],
  );
  const valid = await crypto.subtle.verify(
    'RSASSA-PKCS1-v1_5',
    publicKey,
    decodeBase64Url(parts[2]),
    new TextEncoder().encode(`${parts[0]}.${parts[1]}`),
  );
  return valid ? claims.sub : null;
}

async function firebasePublicKeys() {
  if (cachedFirebaseKeys && Date.now() < firebaseKeysExpireAt) {
    return cachedFirebaseKeys;
  }
  const response = await fetch(FIREBASE_CERTS_URL);
  if (!response.ok) throw new Error(`Firebase public keys ${response.status}`);
  const result = await response.json();
  if (!Array.isArray(result.keys)) throw new Error('Invalid Firebase public keys');
  cachedFirebaseKeys = result.keys;
  const maxAge = /max-age=(\d+)/i.exec(response.headers.get('cache-control') ?? '');
  firebaseKeysExpireAt = Date.now() + (Number(maxAge?.[1] ?? 300) * 1000);
  return cachedFirebaseKeys;
}

function decodeJson(value) {
  try {
    return JSON.parse(new TextDecoder().decode(decodeBase64Url(value)));
  } catch (_) {
    return null;
  }
}

function decodeBase64Url(value) {
  const normalized = value.replace(/-/g, '+').replace(/_/g, '/');
  const padded = normalized + '='.repeat((4 - (normalized.length % 4)) % 4);
  const binary = atob(padded);
  return Uint8Array.from(binary, (character) => character.charCodeAt(0));
}

async function sendMessagePush({ uid, body, env, projectId, accessToken }) {
  const messageId = requiredString(body.messageId);
  const recipientId = requiredString(body.recipientId);
  if (!messageId || !recipientId || uid === recipientId) {
    return json({ error: 'invalid_message_request' }, 400);
  }

  const message = await readDocument(
    projectId,
    `messages/${encodeURIComponent(messageId)}`,
    accessToken,
  );
  if (field(message, 'senderId') !== uid) return json({ error: 'forbidden' }, 403);
  const conversationId = field(message, 'conversationId');
  if (conversationId !== pairId(uid, recipientId)) {
    return json({ error: 'conversation_mismatch' }, 403);
  }

  const senderName = field(message, 'senderName') || 'EasyChat';
  const originalText = field(message, 'originalText') || '';
  const preview = originalText.trim().slice(0, 180) || 'Vous a envoyé un message vocal';
  const tokens = await listTokens(projectId, recipientId, accessToken);
  const data = {
    type: 'message',
    conversationId,
    peerId: uid,
    peerName: senderName,
    preview,
  };
  const results = await sendToTokens(tokens, {
    notification: { title: senderName, body: preview },
    data,
    android: {
      priority: 'HIGH',
      notification: {
        channel_id: 'easychat_messages',
        tag: `conversation-${conversationId}`,
      },
    },
    apns: {
      payload: { aps: { sound: 'default', 'thread-id': conversationId } },
    },
  }, projectId, accessToken);
  return json({ delivered: results.sent, rejected: results.failed });
}

async function sendCallPush({ uid, body, env, projectId, accessToken }) {
  const callId = requiredString(body.callId);
  if (!callId) return json({ error: 'invalid_call_request' }, 400);

  const call = await readDocument(
    projectId,
    `calls/${encodeURIComponent(callId)}`,
    accessToken,
  );
  if (
    field(call, 'callingUserId') !== uid ||
    !field(call, 'receivingUserId') ||
    !field(call, 'offer')
  ) {
    return json({ error: 'forbidden' }, 403);
  }

  const recipientId = field(call, 'receivingUserId');
  const callerName = field(call, 'callingUserName') || 'EasyChat';
  const tokens = await listTokens(projectId, recipientId, accessToken);
  const data = {
    type: 'call',
    callId,
    callerUserId: uid,
    callerName,
    peerId: uid,
    peerName: callerName,
  };
  // Data-only + HIGH priority wakes the Android background handler, which
  // presents flutter_callkit_incoming's full-screen Accepter/Refuser UI.
  const results = await sendToTokens(tokens, {
    data,
    android: { priority: 'HIGH', ttl: '45s' },
  }, projectId, accessToken);
  return json({ delivered: results.sent, rejected: results.failed });
}

async function listTokens(projectId, uid, accessToken) {
  const path = `users/${encodeURIComponent(uid)}/fcmTokens`;
  const response = await fetch(
    `${firestoreBase(projectId)}/${path}?pageSize=100`,
    { headers: { authorization: `Bearer ${accessToken}` } },
  );
  if (!response.ok) throw new Error(`Firestore token query ${response.status}`);
  const result = await response.json();
  return (result.documents ?? [])
    .map((document) => document.fields?.token?.stringValue)
    .filter((token) => typeof token === 'string' && token.length > 0);
}

async function readDocument(projectId, path, accessToken) {
  const response = await fetch(`${firestoreBase(projectId)}/${path}`, {
    headers: { authorization: `Bearer ${accessToken}` },
  });
  if (response.status === 404) return null;
  if (!response.ok) throw new Error(`Firestore read ${response.status}`);
  return response.json();
}

async function sendToTokens(tokens, message, projectId, accessToken) {
  let sent = 0;
  let failed = 0;
  for (const token of tokens) {
    const response = await fetch(
      `${TOKEN_URL}/projects/${encodeURIComponent(projectId)}/messages:send`,
      {
        method: 'POST',
        headers: {
          authorization: `Bearer ${accessToken}`,
          'content-type': 'application/json',
        },
        body: JSON.stringify({ message: { ...message, token } }),
      },
    );
    if (response.ok) {
      sent += 1;
    } else {
      failed += 1;
      console.warn('FCM rejected a device token', response.status);
    }
  }
  return { sent, failed };
}

async function serviceAccessToken(env) {
  const issuedAt = Math.floor(Date.now() / 1000);
  const header = base64Url(JSON.stringify({ alg: 'RS256', typ: 'JWT' }));
  const claims = base64Url(JSON.stringify({
    iss: env.FIREBASE_CLIENT_EMAIL,
    scope: `${FIRESTORE_SCOPE} ${FCM_SCOPE}`,
    aud: OAUTH_URL,
    iat: issuedAt,
    exp: issuedAt + 3600,
  }));
  const signingInput = `${header}.${claims}`;
  const privateKey = await importPrivateKey(env.FIREBASE_PRIVATE_KEY);
  const signature = await crypto.subtle.sign(
    'RSASSA-PKCS1-v1_5',
    privateKey,
    new TextEncoder().encode(signingInput),
  );
  const assertion = `${signingInput}.${base64UrlBytes(new Uint8Array(signature))}`;
  const response = await fetch(OAUTH_URL, {
    method: 'POST',
    headers: { 'content-type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
      assertion,
    }),
  });
  if (!response.ok) throw new Error(`Google OAuth ${response.status}`);
  const result = await response.json();
  if (typeof result.access_token !== 'string') throw new Error('Missing Google access token');
  return result.access_token;
}

async function importPrivateKey(pemValue) {
  if (typeof pemValue !== 'string' || !pemValue.trim()) {
    throw new Error('FIREBASE_PRIVATE_KEY is missing');
  }
  const pem = pemValue.replace(/\\n/g, '\n');
  const body = pem.replace(/-----BEGIN PRIVATE KEY-----|-----END PRIVATE KEY-----|\s/g, '');
  const binary = atob(body);
  const der = Uint8Array.from(binary, (character) => character.charCodeAt(0));
  return crypto.subtle.importKey(
    'pkcs8',
    der,
    { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' },
    false,
    ['sign'],
  );
}

function field(document, name) {
  const value = document?.fields?.[name];
  if (value?.stringValue !== undefined) return value.stringValue;
  if (value?.mapValue?.fields) return value.mapValue.fields;
  return null;
}

function pairId(first, second) {
  return [first, second].sort().join('_');
}

function requiredString(value) {
  return typeof value === 'string' && value.trim() ? value.trim() : null;
}

function firestoreBase(projectId) {
  return `https://firestore.googleapis.com/v1/projects/${encodeURIComponent(projectId)}/databases/(default)/documents`;
}

function base64Url(value) {
  return base64UrlBytes(new TextEncoder().encode(value));
}

function base64UrlBytes(bytes) {
  let binary = '';
  for (const byte of bytes) binary += String.fromCharCode(byte);
  return btoa(binary).replace(/=/g, '').replace(/\+/g, '-').replace(/\//g, '_');
}

function json(value, status = 200) {
  return new Response(JSON.stringify(value), {
    status,
    headers: { ...corsHeaders(), 'content-type': 'application/json' },
  });
}

function corsHeaders() {
  return {
    'access-control-allow-origin': '*',
    'access-control-allow-methods': 'POST, OPTIONS',
    'access-control-allow-headers': 'Authorization, Content-Type',
    'cache-control': 'no-store',
  };
}
