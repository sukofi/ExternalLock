import * as admin from "firebase-admin";
import {
  onCall,
  onRequest,
  HttpsError,
} from "firebase-functions/v2/https";
import { onDocumentCreated } from "firebase-functions/v2/firestore";
import { onSchedule } from "firebase-functions/v2/scheduler";

admin.initializeApp();
const db = admin.firestore();
const messaging = admin.messaging();

// ============================================================
// 1. パスコード検証 (HTTPS Callable)
//    クライアントは keys/ コレクションを直接読めないため、
//    この Function 経由でのみ検証する
// ============================================================
export const verifyPasscode = onRequest(
  { region: "asia-northeast1", cors: true },
  async (req, res) => {
    if (req.method !== "POST") {
      res.status(405).json({ error: "POST only" });
      return;
    }

    const { sessionId, passcode } = req.body as {
      sessionId: string;
      passcode: string;
    };

    if (!sessionId || !passcode) {
      res.status(400).json({ error: "sessionId と passcode は必須です" });
      return;
    }

    // セッション確認
    const sessionDoc = await db.collection("sessions").doc(sessionId).get();
    if (!sessionDoc.exists) {
      res.status(404).json({ error: "セッションが見つかりません" });
      return;
    }

    const session = sessionDoc.data()!;

    if (session.status !== "active") {
      res.status(400).json({ error: "セッションがアクティブではありません" });
      return;
    }

    // パスコード検証
    const keyDoc = await db.collection("keys").doc(sessionId).get();
    if (!keyDoc.exists) {
      res.status(404).json({ error: "パスコードが設定されていません" });
      return;
    }

    const storedHash = keyDoc.data()?.passcode as string;
    const { createHash } = await import("crypto");
    const inputHash = createHash("sha256").update(passcode).digest("hex");

    if (storedHash !== inputHash) {
      res.json({ success: false });
      return;
    }

    // 成功 → セッションを完了状態に更新
    await db.collection("sessions").doc(sessionId).update({
      status: "completed",
      completedAt: admin.firestore.FieldValue.serverTimestamp(),
    });

    await db.collection("users").doc(session.userId).update({
      activeSessionId: null,
    });

    res.json({ success: true });
  }
);

// ============================================================
// 2. shareToken からセッション情報を取得 (キーホルダー用)
//    未認証のキーホルダーWebページからセッション情報を取得する
// ============================================================
export const getSessionByToken = onRequest(
  { region: "asia-northeast1", cors: true },
  async (req, res) => {
    const shareToken = req.query.token as string;

    if (!shareToken) {
      res.status(400).json({ error: "token パラメータが必要です" });
      return;
    }

    const query = await db
      .collection("sessions")
      .where("shareToken", "==", shareToken)
      .limit(1)
      .get();

    if (query.empty) {
      res.status(404).json({ error: "セッションが見つかりません" });
      return;
    }

    const doc = query.docs[0];
    const session = doc.data();

    // キーホルダーに必要な情報のみ返す（パスコードなど機密情報は除外）
    res.json({
      sessionId: doc.id,
      status: session.status,
      durationMinutes: session.durationMinutes,
      lockType: session.lockType ?? "duration",
      scheduleLabel: session.scheduleLabel ?? null,
      appLimits: session.appLimits ?? null,
      expiresAt: session.expiresAt?.toDate().toISOString() ?? null,
      hasKey: (await db.collection("keys").doc(doc.id).get()).exists,
    });
  }
);

// ============================================================
// 3. パスコードセット時のトリガー
//    キーホルダーが keys/{sessionId} を作成したとき:
//    - セッションを pending → active に更新
//    - ユーザーのスマホに FCM プッシュ通知を送る
// ============================================================
export const onKeySet = onDocumentCreated(
  {
    document: "keys/{sessionId}",
    region: "asia-northeast1",
  },
  async (event) => {
    const sessionId = event.params.sessionId;
    console.log("[onKeySet] triggered for sessionId:", sessionId);

    const sessionDoc = await db.collection("sessions").doc(sessionId).get();
    if (!sessionDoc.exists) {
      console.log("[onKeySet] session not found:", sessionId);
      return;
    }

    const session = sessionDoc.data()!;
    console.log("[onKeySet] current status:", session.status);

    // セッションを active に更新
    await db.collection("sessions").doc(sessionId).update({
      status: "active",
      activatedAt: admin.firestore.FieldValue.serverTimestamp(),
    });

    // FCM 通知
    const userDoc = await db.collection("users").doc(session.userId).get();
    const fcmToken = userDoc.data()?.fcmToken as string | undefined;

    if (fcmToken) {
      await messaging.send({
        token: fcmToken,
        notification: {
          title: "🔒 ロックが開始されました",
          body: "キーホルダーがパスコードを設定しました。ロック解除はキーホルダーに依頼してください。",
        },
        data: {
          type: "lock_started",
          sessionId,
        },
        apns: {
          payload: {
            aps: { sound: "default" },
          },
        },
        android: {
          priority: "high",
          notification: { sound: "default" },
        },
      });
    }
  }
);

// ============================================================
// 4. 解除リクエスト通知 (HTTPS Callable)
//    ユーザーが緊急解除をキーホルダーに依頼するとき
// ============================================================
export const requestUnlock = onRequest(
  { region: "asia-northeast1", cors: true },
  async (req, res) => {
    if (req.method !== "POST") {
      res.status(405).json({ error: "POST only" });
      return;
    }

    const { sessionId } = req.body as { sessionId: string };
    if (!sessionId) {
      res.status(400).json({ error: "sessionId は必須です" });
      return;
    }

    const sessionDoc = await db.collection("sessions").doc(sessionId).get();
    if (!sessionDoc.exists) {
      res.status(404).json({ error: "セッションが見つかりません" });
      return;
    }

    const session = sessionDoc.data()!;

    await db.collection("unlockRequests").add({
      sessionId,
      userId: session.userId,
      requestedAt: admin.firestore.FieldValue.serverTimestamp(),
    });

    res.json({ success: true });
  }
);

// ============================================================
// 5. セッション自動期限切れ (毎5分スケジュール実行)
//    expiresAt を過ぎた active セッションを completed に更新
// ============================================================
export const autoExpireSessions = onSchedule({
  schedule: "every 5 minutes",
  region: "asia-northeast1",
  timeZone: "Asia/Tokyo",
}, async () => {
  const now = admin.firestore.Timestamp.now();

  const expiredSessions = await db
    .collection("sessions")
    .where("status", "in", ["pending", "active"])
    .where("expiresAt", "<=", now)
    .get();

  if (expiredSessions.empty) return;

  const batch = db.batch();

  for (const doc of expiredSessions.docs) {
    batch.update(doc.ref, {
      status: "completed",
      completedAt: admin.firestore.FieldValue.serverTimestamp(),
    });

    // ユーザーの activeSessionId をクリア
    const userId = doc.data().userId as string;
    if (userId) {
      batch.update(db.collection("users").doc(userId), {
        activeSessionId: null,
      });
    }
  }

  await batch.commit();
  console.log(`${expiredSessions.size} 件のセッションを期限切れ処理しました`);
});

// ============================================================
// 6. キーホルダー用: パスコードをセットする (HTTPS Callable)
//    Web ページから呼び出す。shareToken で認証する。
// ============================================================
export const setPasscodeByToken = onCall(
  { region: "asia-northeast1", invoker: "public" },
  async (request) => {
    const { shareToken, hashedPasscode, message } = request.data as {
      shareToken: string;
      hashedPasscode: string;
      message?: string;
    };

    if (!shareToken || !hashedPasscode) {
      throw new HttpsError("invalid-argument", "shareToken と hashedPasscode は必須です");
    }

    // SHA-256 ハッシュの形式チェック (64文字の hex)
    if (!/^[0-9a-f]{64}$/.test(hashedPasscode)) {
      throw new HttpsError("invalid-argument", "パスコードの形式が正しくありません");
    }

    // shareToken でセッションを検索
    const query = await db
      .collection("sessions")
      .where("shareToken", "==", shareToken)
      .limit(1)
      .get();

    if (query.empty) {
      throw new HttpsError("not-found", "セッションが見つかりません");
    }

    const sessionDoc = query.docs[0];
    const session = sessionDoc.data();

    if (session.status !== "pending") {
      throw new HttpsError(
        "failed-precondition",
        session.status === "active"
          ? "すでにパスコードが設定されています"
          : "このセッションは終了しています"
      );
    }

    // keys コレクションにパスコードを保存（一度のみ）
    const keyRef = db.collection("keys").doc(sessionDoc.id);
    const existingKey = await keyRef.get();
    if (existingKey.exists) {
      throw new HttpsError("already-exists", "パスコードはすでに設定されています");
    }

    await keyRef.set({
      passcode: hashedPasscode,
      sessionId: sessionDoc.id,
      setAt: admin.firestore.FieldValue.serverTimestamp(),
    });

    // メッセージがあればセッションに保存
    if (message) {
      await sessionDoc.ref.update({ keyholderMessage: message });
    }

    return { success: true, sessionId: sessionDoc.id };
  }
);
