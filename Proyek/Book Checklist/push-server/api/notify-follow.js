import admin from 'firebase-admin';

const CHANNEL_ID = 'myshelf_high_importance';

function getAdminApp() {
  if (admin.apps.length > 0) {
    return admin.app();
  }

  const raw = process.env.FIREBASE_SERVICE_ACCOUNT_JSON;
  if (!raw || !raw.trim()) {
    throw new Error('Missing FIREBASE_SERVICE_ACCOUNT_JSON environment variable.');
  }

  const jsonText = raw.trim().startsWith('{')
    ? raw.trim()
    : Buffer.from(raw.trim(), 'base64').toString('utf8');
  const serviceAccount = JSON.parse(jsonText);

  return admin.initializeApp({
    credential: admin.credential.cert(serviceAccount),
  });
}

function setCorsHeaders(res) {
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Methods', 'POST, OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', 'Authorization, Content-Type');
}

export default async function handler(req, res) {
  setCorsHeaders(res);

  if (req.method === 'OPTIONS') {
    return res.status(204).end();
  }

  if (req.method !== 'POST') {
    return res.status(405).json({ error: 'Method not allowed' });
  }

  try {
    const authHeader = req.headers.authorization || '';
    const match = authHeader.match(/^Bearer\s+(.+)$/i);
    if (!match) {
      return res.status(401).json({ error: 'Missing Authorization Bearer token' });
    }

    const app = getAdminApp();
    const decoded = await app.auth().verifyIdToken(match[1]);
    const followerId = decoded.uid;

    const body = typeof req.body === 'string' ? JSON.parse(req.body) : req.body;
    const followeeId = typeof body?.followeeId === 'string' ? body.followeeId.trim() : '';

    if (!followeeId || followeeId === followerId) {
      return res.status(400).json({ error: 'Invalid followeeId' });
    }

    const db = app.firestore();

    // Verify that the follow relationship actually exists in Firestore.
    const followDoc = await db
      .collection('follows')
      .doc(`${followerId}_${followeeId}`)
      .get();

    if (!followDoc.exists) {
      return res.status(403).json({ error: 'Follow relationship not found' });
    }

    const [followerProfileSnap, followeeUserSnap] = await Promise.all([
      db.collection('profiles').doc(followerId).get(),
      db.collection('users').doc(followeeId).get(),
    ]);

    const rawTokens = followeeUserSnap.data()?.fcmTokens;
    const tokens = Array.isArray(rawTokens)
      ? [...new Set(rawTokens.filter((t) => typeof t === 'string' && t.length > 0))]
      : [];

    if (tokens.length === 0) {
      return res.status(200).json({ sent: 0, reason: 'No registered device tokens' });
    }

    const profileData = followerProfileSnap.data() || {};
    const displayName =
      typeof profileData.displayName === 'string' && profileData.displayName.trim()
        ? profileData.displayName.trim()
        : 'Someone';
    const username =
      typeof profileData.username === 'string' && profileData.username.trim()
        ? `@${profileData.username.trim()}`
        : 'A MyShelf user';

    const title = `${displayName} followed you`;
    const messageBody = `${username} is now following your public shelf.`;

    const response = await app.messaging().sendEachForMulticast({
      tokens,
      notification: {
        title,
        body: messageBody,
      },
      data: {
        title,
        body: messageBody,
        route: `/user/${followerId}`,
        notificationId: `follower_${followeeId}_${followerId}`,
        kind: 'follower',
      },
      android: {
        priority: 'high',
        notification: {
          channelId: CHANNEL_ID,
          sound: 'default',
        },
      },
      apns: {
        payload: {
          aps: {
            sound: 'default',
          },
        },
      },
    });

    // Clean up stale/invalid FCM tokens automatically.
    const invalidTokens = [];
    response.responses.forEach((result, index) => {
      if (!result.success) {
        const code = result.error?.code;
        if (
          code === 'messaging/invalid-registration-token' ||
          code === 'messaging/registration-token-not-registered'
        ) {
          invalidTokens.push(tokens[index]);
        }
      }
    });

    if (invalidTokens.length > 0) {
      await db
        .collection('users')
        .doc(followeeId)
        .set(
          { fcmTokens: admin.firestore.FieldValue.arrayRemove(...invalidTokens) },
          { merge: true },
        );
    }

    return res.status(200).json({
      sent: response.successCount,
      failed: response.failureCount,
    });
  } catch (error) {
    console.error('notify-follow error:', error);
    return res.status(500).json({ error: 'Internal server error' });
  }
}
