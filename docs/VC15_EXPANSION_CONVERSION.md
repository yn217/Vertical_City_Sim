# VC-15 拡張施設データ・共通テンプレート（段階変換）

## 前提
- 依存規則の例外: P4（VC-03〜VC-14）が未クローズのまま、オーナー指示で着手（[IMPLEMENTATION_BACKLOG](IMPLEMENTATION_BACKLOG.md#依存規則の例外記録)）。
- 範囲: [FACILITY_EXPANSION_SPEC](FACILITY_EXPANSION_SPEC.md) の 70 定義を実行時形式へ変換し、共通パラメータ試験を行う。
- 範囲外: `data/facilities` への追加、ゲーム内の建設メニューへの表示、アセット制作。変換結果は `data/spec` に置く設計データで、ゲームは読み込まない。

## 変換
- 生成器: `tools/convert_expansion_facilities.py`。入力は `data/spec/expansion_facilities_v03.json`、出力は `data/spec/expansion_runtime_candidates_v15.json`。
- 規則:
  - 分類: オフィス→office、商業→retail、飲食→food、住宅→residential、ホテル→hotel、娯楽→entertainment、交通→transport、設備→utility、公共→public。
  - 時間: 分を ms に変換する（建設、サービス）。
  - 営業時間: profile 表の時間を分単位で持つ。office は平日のみ、hotel 客室は営業区間なし（既存の hotel_room と同じ）。
  - 価格: lease は `baseRentYenPerDay`、それ以外は `ticketPriceYen` に入れる。
  - lifecycle: parking と交通系の部屋（地下鉄接続、歩行者デッキ）は public。既存の parking 定義に合わせた。
  - `assetId` は id と同じ。
  - 入口: `xOffsetCells` 0.5 の仮値。仕様どおり、アセット検証後に確定する（`entranceProvisional`）。
  - 配置フラグ: 既存実装の roofOnly、undergroundOnly、lotEdge、arrivalPoint だけを使う。
- 値は v0.3 仕様のまま変えていない（実測前の暫定値）。

## 段階
|段階|件数|意味|
|---|---:|---|
|runtime|16|既に `data/facilities` にある。仕様との差は parking と subway_gate の category/profile だけで、既決（SPEC_REVIEW_V05）|
|candidate|46|実行時の schema と意味検査を通り、共通試験（解放・配置・工事・稼働・撤去）に合格|
|blocked|2|observatory（上位20%階の規則が未実装）、pedestrian_deck（2F〜5F の外部境界と専用出口グラフ、VC-17）|
|not_facility|6|高速/急行/ダブルデッキ/貨物/VIP EV とエスカレーター。`data/transport` 側で扱う（VC-17）|

専用の挙動が後続 Issue にある施設は、stage 表の `behaviour` に記録した。
- ホテル系: VC-16
- スカイロビー・駐車場・地下鉄: VC-17
- 物流・在庫: VC-19
- 設備保守: VC-20
- 研究: VC-21
- event/show の予約バッチ: 後続。現状は通常来店として稼働する。

## 試験（ローカル、2026-11-29 実施）
- `python -I tests/test_expansion_conversion.py`: コミット済み出力が再変換と一致すること、単位変換、価格の振り分け、runtime の 16 種との差分を確認する。
- `run_tests.gd -- vc15_expansion_candidates`:
  - VC15-LOAD: 70 件の段階表と、candidate/blocked の schema・意味検査（`Simulation.load_definition_candidates`）。
  - VC15-UNLOCK: 46 種すべてが unlockRank 未満で RANK_LOCKED、同ランクで配置可能、費用が buildCostYen と一致。
  - VC15-PLACE: 46 種を 1 棟（B2〜13F、EV 1 基、電力 13 基、水 6 基）に配置する。
  - VC15-OPERATE: 最長 1440 分の工事後、全施設が Operating（賃貸は Vacant/Operating）になり、不変条件が成立する。
  - VC15-REMOVE: 全撤去後に残りがなく、不変条件が成立する。
  - VC15-BLOCKED: blocked の 2 種は稼働試験から除外されている。

## 未実施・未解決
- 来客数、売上、営業時間外の受付停止など、施設ごとの稼働の質は検証していない。共通の状態遷移までを確認した。
- candidate を `data/facilities` に移すには、各アセット（寸法、足位置、入口、権利）の承認が必要。アセット未完成の施設は実装済みに数えない。
- 必要設備（通信、空調、防災、物流）の要求規則と、上位20%階・2F〜5F 境界の配置規則は未実装。
