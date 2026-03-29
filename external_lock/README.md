# ExternalLock

デジタルデトックスアプリ。ユーザーがスマートフォンのロックを信頼できる第三者（キーホルダー）に委託できます。

## 概念

1. ユーザーがアプリでロック時間を設定
2. キーホルダー（家族・友人）に専用URLを送る
3. キーホルダーがURLでパスコードを設定 → ロック開始
4. ユーザーはパスコードを知らないため自力で解除不可
5. キーホルダーにパスコードを聞いてロック解除

---

## セットアップ

### 1. Firebaseプロジェクト作成

1. [Firebase Console](https://console.firebase.google.com) にアクセス
2. 「プロジェクトを追加」をクリック
3. プロジェクト名: `external-lock`（任意）
4. Google Analyticsは任意で有効化

### 2. Firebaseサービスの有効化

**Authentication**
- Authentication > ログイン方法 > Google と メール/パスワード を有効化

**Firestore Database**
- Firestore Database を作成
- リージョン: `asia-northeast1`（東京）推奨
- `firestore.rules` の内容をセキュリティルールに設定

**Cloud Messaging (FCM)**
- 自動で有効化されています

### 3. アプリの登録

**iOS**
1. Firebase Console > プロジェクト設定 > アプリを追加 > iOS
2. Bundle ID: `com.externallock.app`
3. `GoogleService-Info.plist` をダウンロード
4. Xcodeで `ios/Runner/` にドラッグ&ドロップ
5. APNs証明書を設定（FCMプッシュ通知用）

**Android**
1. Firebase Console > プロジェクト設定 > アプリを追加 > Android
2. パッケージ名: `com.externallock.app`
3. `google-services.json` をダウンロード
4. `android/app/` に配置

### 4. flutter_fire の設定

```bash
# FlutterFire CLIをインストール
dart pub global activate flutterfire_cli

# firebase_options.dart を自動生成
flutterfire configure
```

または手動で `lib/firebase_options.dart` の `YOUR_*` プレースホルダーを実際の値に置き換えてください。

### 5. 依存関係のインストール

```bash
cd external_lock
flutter pub get
```

### 6. iOSのEntitlements設定

Family Controls APIを使用するために、Apple Developer Portalでの申請が必要です。

1. [Apple Developer Portal](https://developer.apple.com) にアクセス
2. Identifiers > App ID > Capabilities で **Family Controls** を有効化
3. Xcodeプロジェクトを開く
4. Signing & Capabilities > **+** Capability > **Family Controls** を追加
5. `ios/Runner/Runner.entitlements` に以下を追加:

```xml
<key>com.apple.developer.family-controls</key>
<true/>
```

> **注意**: Family Controls APIはiOS 15.0以降が必要です。また、実機でのテストが必要で、シミュレーターでは動作しません。

### 7. Androidのアクセシビリティサービス設定

アプリをインストール後、初回起動時に設定を求めます:

1. **オーバーレイ権限**: 設定 > アプリ > 特別なアプリアクセス > 他のアプリの上に重ねて表示
2. **アクセシビリティサービス**: 設定 > ユーザー補助 > ExternalLock を有効化

### 8. キーホルダーWebページのデプロイ

`web_keyholder/index.html` をFirebase Hostingまたは任意のWebサーバーにデプロイします。

**Firebase Hostingの場合:**

```bash
# Firebase CLIをインストール
npm install -g firebase-tools
firebase login

# Hostingを初期化
firebase init hosting

# index.htmlをpublicディレクトリにコピー
cp web_keyholder/index.html public/

# デプロイ
firebase deploy --only hosting
```

デプロイ後、`lib/screens/share_link_screen.dart` と `lib/screens/waiting_screen.dart` の `_baseKeyholderUrl` を実際のURLに変更:

```dart
static const String _baseKeyholderUrl =
    'https://your-project-id.web.app/keyholder';
```

また `web_keyholder/index.html` 内の `firebaseConfig` を実際の設定値に変更してください。

---

## プロジェクト構造

```
external_lock/
├── lib/
│   ├── main.dart                    # エントリポイント
│   ├── firebase_options.dart        # Firebase設定（要変更）
│   ├── models/
│   │   ├── session.dart             # セッションモデル
│   │   └── user_profile.dart        # ユーザープロフィールモデル
│   ├── services/
│   │   ├── auth_service.dart        # Firebase Auth
│   │   ├── session_service.dart     # セッション管理
│   │   ├── lock_service.dart        # プラットフォームロック
│   │   └── notification_service.dart # FCM通知
│   ├── screens/
│   │   ├── splash_screen.dart       # スプラッシュ
│   │   ├── login_screen.dart        # ログイン
│   │   ├── home_screen.dart         # ホーム
│   │   ├── setup_lock_screen.dart   # ロック設定
│   │   ├── share_link_screen.dart   # リンク共有
│   │   ├── waiting_screen.dart      # キーホルダー待機
│   │   ├── locked_screen.dart       # ロック中画面
│   │   └── unlock_screen.dart       # パスコード入力
│   └── widgets/
│       └── app_router.dart          # go_routerルーティング
├── android/
│   └── app/src/main/
│       ├── AndroidManifest.xml
│       ├── kotlin/com/externallock/
│       │   ├── MainActivity.kt             # FlutterActivity + MethodChannel
│       │   ├── LockAccessibilityService.kt # アクセシビリティサービス
│       │   ├── OverlayLockActivity.kt      # オーバーレイロック画面
│       │   └── BootReceiver.kt             # 起動時自動復元
│       └── res/
│           ├── xml/accessibility_service_config.xml
│           └── values/strings.xml
├── ios/
│   └── Runner/
│       ├── Info.plist               # iOS設定
│       └── LockManager.swift        # Screen Time APIスタブ
├── web_keyholder/
│   └── index.html                   # キーホルダーWebページ
├── firestore.rules                  # Firestoreセキュリティルール
└── pubspec.yaml                     # Flutter依存関係
```

---

## Firestoreデータ構造

```
users/{userId}
  email: string
  displayName: string?
  photoUrl: string?
  createdAt: timestamp
  activeSessionId: string?
  fcmToken: string?

sessions/{sessionId}
  userId: string
  status: "pending" | "active" | "completed" | "cancelled"
  durationMinutes: int
  createdAt: timestamp
  expiresAt: timestamp
  message: string?
  shareToken: string (ユニークトークン)
  keyholderMessage: string? (キーホルダーからのメッセージ)
  activatedAt: timestamp?

keys/{sessionId}  ← ユーザーは読み取り不可
  passcode: string (SHA-256ハッシュ)
  keyholderMessage: string?
  setAt: timestamp
  sessionId: string
```

---

## セキュリティについて

- `keys/` コレクションはFirestoreセキュリティルールでユーザーの読み取りを禁止
- パスコードはクライアント側でSHA-256ハッシュ化してから保存
- パスコード検証はCloud Functions経由で行うことを推奨（平文を送信しない）
- shareTokenはUUIDベースのランダム文字列

### 本番環境向け推奨事項

1. **Cloud Functionsでパスコード検証**を実装し、クライアントが直接`keys/`を読まないようにする
2. **レートリミット**を実装（brute force攻撃対策）
3. **APNs/FCM**でロック開始・解除の通知を実装
4. **Android**: より強力なロックのためにDevicePolicyManagerの使用を検討

---

## 開発・ビルド

```bash
# iOS
flutter build ios --release

# Android
flutter build apk --release
# または
flutter build appbundle --release
```

---

## ライセンス

MIT
