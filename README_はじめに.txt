# GPS増え鬼 オンライン版スターター

## 重要：これは「オンライン接続できるコード一式」で、まだ公開済みURLではありません
Supabaseプロジェクトを作り、キーとSQLを設定し、Vercel等にデプロイすると友達と同じ部屋を使えるようになります。こちらからあなたのSupabase/Vercelアカウントを作成したり、公開URLを発行したりはできません。

## 1. Supabaseを用意
1. https://supabase.com/ でアカウントを作成し、New projectを作成。
2. Project Settings > APIからProject URLと anon / publishable keyをコピー。
3. SQL Editorで `supabase_schema.sql` の内容を全部実行。
4. Authentication > Sign In / ProvidersでAnonymous sign-insを有効化。
5. Database > Replication（またはRealtime設定）で `game_rooms` `game_players` `game_messages` の変更配信を有効化。

## 2. アプリに接続情報を設定
`index.html` をテキストエディタで開き、冒頭付近の次の2行を置き換える。
- `YOUR_SUPABASE_PROJECT_URL` → Project URL
- `YOUR_SUPABASE_ANON_KEY` → anon / publishable key

**service_role / secret keyは絶対にHTMLへ貼らないこと。** anon keyは公開前提だが、RLSが有効であることを確認する。

## 3. 公開
1. https://vercel.com/ にログイン。
2. このフォルダをGitHubリポジトリにアップロードするか、Vercelの案内に従ってプロジェクトをインポート。
3. Framework PresetはOther、Build Commandは空欄、Output Directoryは `.` にしてDeploy。
4. 発行された `https://...vercel.app` を友達に共有。

HTTPSのURLで開けばスマホの位置情報許可を使える。4Gでも利用できるが、電波やGPS精度に左右される。

## 現在のオンライン機能
- 匿名ログイン
- 部屋作成・コード参加
- 参加者一覧の同期
- 捕獲申告（自分を鬼に変更）
- 参加者間のチャット
- 明示的に許可した位置の共有（5分ごと）
- ゲーム状態とエリア縮小の表示

## 試作版の制限・次の改善
- 現在のコードは学習用スターター。公開前に、部屋コードの試行制限、チャットの荒らし対策、プレイヤー退出処理、ホスト移譲、位置情報の有効期限、ゲーム終了時の自動停止などを追加してテストする。
- 現在のゾーン中心は開始時にホストが共有している位置を基準にする。位置共有を開始してからホストがゲームを開始する。
- 5分ごとの位置共有。位置共有を開始していない人の位置は取得・表示しない。
- このサンプルはチーム別チャットではなく同じ部屋の参加者チャット。チーム別にする場合はDBポリシーと画面を追加する。
- ゲームの勝敗判定は現時点で簡易。現場での捕獲判定は自己申告。
- Leaflet地図タイルとSupabaseへの通信にはインターネット接続が必要。

## 安全・プライバシー
遊ぶ場所は保護者や施設管理者の許可がある安全な区域に限定する。公道で走らない、道路横断中に画面を見ない、私有地や立入禁止区域に入らない。位置共有は参加者本人が開始し、いつでも停止できる。部屋コードを不特定多数に公開しない。子どもの正確な位置情報をインターネット上で共有するリスクを理解し、信頼できる友達だけで利用する。
