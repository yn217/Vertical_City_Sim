# Vertical City Sim / バーティカルシティ

**一本のビルの中に、ひとつの街をつくる。** 高層ビルを建設し、テナント経営と人の流れを最適化する、2D断面型の経営シミュレーションゲームです（Windows / Godot 4）。

<p align="center">
  <img src="docs/images/readme/gameplay_lunch.gif" width="800" alt="昼休みのビル。オフィス・飲食店・ショップで人が動き、エレベーターが上下する">
</p>

## どんなゲーム？

床を伸ばし、オフィスや飲食店、住宅、ホテルを入れていくと、ビルに人が集まり始めます。通勤ラッシュのエレベーター待ち、昼の飲食店の混雑、電力や給水の不足——起きている問題を見つけて改善し、ビルの評価（ランク）を上げていきます。

- **建設:** 床をドラッグで広げ、31種類の施設（オフィス4等級、飲食5種、店舗8種、住宅、ホテル4種、屋上庭園・太陽光、地下の駐車場・地下鉄接続、設備など）を配置
- **人の流れ:** 住人・会社員・買い物客・宿泊客が一人ひとり行動し、エレベーターと階段で移動。待ち行列や満員も画面で分かる
- **経営:** 賃料・売上・維持費の収支、テナント契約、時間別の交通分析、日次の「ビル便り」
- **時間と天候:** 昼・夕・夜で照明が変わり、雨・雪・台風（災害は新しいゲームでON/OFF可）も起きる
- **管理アシスタント:** 小春六花がビルの状態や次の目標を知らせてくれる。大きな出来事はイベントCGで演出

<p align="center">
  <img src="docs/images/readme/day_to_night.gif" width="800" alt="28階建てのビルの昼から夜への時間経過。夜は窓明かりが灯る">
</p>

## スクリーンショット

<table>
  <tr>
    <td><img src="docs/images/readme/title.jpg" alt="タイトル画面"></td>
    <td><img src="docs/images/readme/tower_6f_day.jpg" alt="6階建てのビル（昼）"></td>
  </tr>
  <tr>
    <td align="center">タイトル画面</td>
    <td align="center">ビルの断面（昼）。店舗には看板、下には地下鉄</td>
  </tr>
  <tr>
    <td><img src="docs/images/readme/tower_6f_night.jpg" alt="6階建てのビル（夜）"></td>
    <td><img src="docs/images/readme/tower_28f_night.jpg" alt="28階建てのビルの夜景"></td>
  </tr>
  <tr>
    <td align="center">夜は営業中の部屋だけ明かりと看板が灯る</td>
    <td align="center">28階建て。フロアの種類を左にラベル表示</td>
  </tr>
  <tr>
    <td><img src="docs/images/readme/offices_close.jpg" alt="オフィスの拡大表示"></td>
    <td><img src="docs/images/readme/street_plaza.jpg" alt="歩道と広場"></td>
  </tr>
  <tr>
    <td align="center">拡大すると一人ひとりの様子が見える</td>
    <td align="center">ビルに出入りする人が歩道を歩く</td>
  </tr>
  <tr>
    <td><img src="docs/images/readme/underground_parking_subway.jpg" alt="地下の駐車場と地下鉄接続"></td>
    <td><img src="docs/images/readme/build_menu.jpg" alt="建設メニュー"></td>
  </tr>
  <tr>
    <td align="center">地下の駐車場（車で来る客）と地下鉄接続</td>
    <td align="center">建設メニュー。カードを選んで置く場所を指定</td>
  </tr>
  <tr>
    <td><img src="docs/images/readme/dashboard.jpg" alt="経営ダッシュボード"></td>
    <td><img src="docs/images/readme/traffic_analysis.jpg" alt="交通分析"></td>
  </tr>
  <tr>
    <td align="center">経営ダッシュボード（KPI・推移グラフ）</td>
    <td align="center">交通分析（時間別の待ち時間・階別の混雑）</td>
  </tr>
  <tr>
    <td><img src="docs/images/readme/daily_report.jpg" alt="本日のビル便り"></td>
    <td><img src="docs/images/readme/event_cg_typhoon.jpg" alt="台風のイベントCG"></td>
  </tr>
  <tr>
    <td align="center">毎日の「ビル便り」</td>
    <td align="center">イベントCG（台風の接近）</td>
  </tr>
</table>

## 遊び方

| 操作 | 内容 |
|---|---|
| 左クリック | 決定・施設の配置・選択 |
| 右クリック / Esc | 戻る・キャンセル |
| マウスホイール | ズーム |
| ドラッグ / WASD | 画面の移動 |
| Home | ビル全体を表示 |
| F | 選択中の施設へ移動 |
| V | 分析表示（カテゴリ / 利用率 / 電力・給水）の切り替え |

速度は 停止・1×・2×・4×・8× から選べます。とても大きなビルでは、8× のとき画面の滑らかさを優先して実際の進み方が少し遅くなります。

## 起動方法（開発版）

1. [Godot 4.7.2](https://godotengine.org/) を用意します。
2. このリポジトリのフォルダで `godot --path .` を実行するか、Godot エディタでプロジェクトを開いて実行します。
3. 試験: `godot --headless --path . -s tests/run_tests.gd`

## 素材と権利

- 非商用プロジェクトです。商用利用はしません。
- 管理アシスタント「小春六花」は [TOKYO6 のガイドライン](https://tokyo6.tokyo/guidelines/)（非商用の個人・同人利用）の範囲で使用しています。
- 内装・人物・背景・イベントCGなどの画像は、ComfyUI（Anima Base v1.0 + anima-style LoRA）で生成し、所有者が確認したものです。モデル・LoRA の規約は `assets/characters/koharu_rikka/manifest.json` の rightsReview を参照してください。
- 既存作品の画像・音声・名称・画面は流用していません。

---

## 開発者向け: 仕様ドキュメント

### 描画・操作品質改善 v0.9
- [WORLD_VISUAL_RUNTIME_SPEC.md](docs/WORLD_VISUAL_RUNTIME_SPEC.md)
- [PERSON_VISUAL_BEHAVIOR_SPEC.md](docs/PERSON_VISUAL_BEHAVIOR_SPEC.md)
- [GAMEPLAY_UI_REDESIGN_V09.md](docs/GAMEPLAY_UI_REDESIGN_V09.md)
- [VISUAL_REVIEW_AND_FIX_PLAN_V09.md](docs/VISUAL_REVIEW_AND_FIX_PLAN_V09.md)

### イベントCG制作仕様 v0.8
- [イベントCG制作仕様（追加24枚）](docs/EVENT_CG_PRODUCTION_SPEC.md)
- [個別制作データ](data/spec/event_cg_production_v08.json)
- [画像生成用プロンプト（1行1件）](data/spec/event_cg_prompts_v08.txt)

### ゲーム演出・体験仕様 v0.7
- [ゲーム演出・体験設計](docs/GAME_EXPERIENCE_PRESENTATION_SPEC.md)
- [イベント・シーン・キャラクター演出カタログ](docs/PRESENTATION_EVENT_CATALOG.md)
- [v0.7仕様レビュー](docs/SPEC_REVIEW_V07.md)
- [演出設計データ](data/spec/presentation_cues_v07.json)

### 仕様追補 v0.6
- [SIMULATION_METRICS_AND_PROGRESS_SPEC.md](docs/SIMULATION_METRICS_AND_PROGRESS_SPEC.md)
- [FINANCE_AND_LONG_TERM_ECONOMY_SPEC.md](docs/FINANCE_AND_LONG_TERM_ECONOMY_SPEC.md)
- [SPECIAL_FACILITY_OPERATION_SPEC.md](docs/SPECIAL_FACILITY_OPERATION_SPEC.md)
- [CAMPAIGN_ACCEPTANCE_AND_SCORING_SPEC.md](docs/CAMPAIGN_ACCEPTANCE_AND_SCORING_SPEC.md)
- [DATA_CONTRACT_V06.md](docs/DATA_CONTRACT_V06.md)
- [SPEC_REVIEW_V06.md](docs/SPEC_REVIEW_V06.md)
- [設計スキーマ](data/spec/contracts_v06/README.md)

### 仕様レビュー・不足補完 v0.5
- [SPEC_REVIEW_V05.md](docs/SPEC_REVIEW_V05.md)
- [BUILDING_LIFECYCLE_EDGE_SPEC.md](docs/BUILDING_LIFECYCLE_EDGE_SPEC.md)
- [PLAY_BALANCE_AND_TENANT_SPEC.md](docs/PLAY_BALANCE_AND_TENANT_SPEC.md)
- [SAVE_RECOVERY_SPEC.md](docs/SAVE_RECOVERY_SPEC.md)
- [UX_ACCEPTANCE_SPEC.md](docs/UX_ACCEPTANCE_SPEC.md)
- [ART_ASSEMBLY_SPEC.md](docs/ART_ASSEMBLY_SPEC.md)
- [VERIFICATION_EVIDENCE_SPEC.md](docs/VERIFICATION_EVIDENCE_SPEC.md)

### 制作・実装仕様 v0.4
- [個別施設アセット・座標](docs/FACILITY_ASSET_LAYOUT_SPEC.md)
- [UI統一](docs/UI_DESIGN_SYSTEM.md)
- [人物・アニメーション](docs/CHARACTER_ANIMATION_SPEC.md)
- [マップ・キャンペーン](docs/CAMPAIGN_MAP_SPEC.md)
- [実装データ・スキーマ](docs/RUNTIME_DATA_SPEC.md)
- [実装バックログ](docs/IMPLEMENTATION_BACKLOG.md)

### 拡張詳細仕様 v0.3
- [拡張施設70種・パラメータ](docs/FACILITY_EXPANSION_SPEC.md) / [JSON](data/spec/expansion_facilities_v03.json)
- [ホテル経営](docs/HOTEL_OPERATION_SPEC.md)
- [高層交通](docs/HIGH_RISE_TRANSPORT_SPEC.md)
- [物流・スタッフ](docs/LOGISTICS_STAFF_SPEC.md)
- [設備・保守・災害](docs/INFRASTRUCTURE_RESILIENCE_SPEC.md)
- [研究・成長・難易度](docs/RESEARCH_PROGRESSION_SPEC.md)
- [イベント・音響](docs/EVENT_AUDIO_PRESENTATION_SPEC.md)
- [拡張QA・リリース](docs/EXTENDED_QA_RELEASE_SPEC.md)
- [モックアップ管理](mockups/README.md)

### 詳細仕様 v0.2
[詳細仕様インデックス（v0.1との整合ルール）](docs/SPEC_INDEX.md)
- [建築実装](docs/BUILDING_IMPLEMENTATION.md)
- [施設カタログ](docs/FACILITY_CATALOG.md)
- [交通実装](docs/TRANSPORT_IMPLEMENTATION.md)
- [経営バランス](docs/ECONOMY_BALANCE_SPEC.md)
- [画面・操作詳細](docs/SCREEN_FLOW_SPEC.md)
- [アセット制作・検査](docs/ASSET_PRODUCTION_SPEC.md)
- [シナリオ詳細](docs/SCENARIO_DETAIL_SPEC.md)
- [実装・データ・テスト契約](docs/IMPLEMENTATION_CONTRACT.md)

### 基本仕様 v0.1
- [ゲーム基本仕様](docs/GAME_DESIGN.md)
- [建築・施設仕様](docs/BUILDING_FACILITY_SPEC.md)
- [人物・交通・EV仕様](docs/AGENT_TRANSPORT_SPEC.md)
- [経営・設備・成長仕様](docs/ECONOMY_UTILITY_SPEC.md)
- [UI・操作仕様](docs/UI_SPEC.md)
- [グラフィック・アセット仕様](docs/ASSET_SPEC.md)
- [イベント・シナリオ仕様](docs/EVENT_SCENARIO_SPEC.md)
- [実装アーキテクチャ・セーブ・性能](docs/TECHNICAL_SPEC.md)
- [開発ロードマップ・受入テスト](docs/ROADMAP.md)

### 状態
仕様原本はmainのv0.9。作業ブランチ `codex/v04-p4-implementation` にはP0〜P4のGodotプロトタイプとレビュー用アセットを登録し、PR #26でレビュー待ち。P4受入ギャップはPR #27、立ち絵・CG候補はPR #28、タイトル/初回導線はPR #29で提案中。正式施設/人物アセット、MVP全受入、描画性能は未確認。ChatGPT ImageGenの施設画像とAnima/Koharu人物画像は候補扱いで、正規アセットではない。価格・容量・需要は初期調整値であり、プレイテストで変更する。仕様優先順は明記された v0.9→v0.8→v0.7→v0.6→v0.5→v0.4→v0.3→v0.2→v0.1。

### 開発方針
Windows PC / Godot 4系 / 2D。日本語を初期言語とし、UI文言は外部化する。既存作品の画像・音声・名称・画面を流用せず、独自の素材とUIを制作する。
