# データ・API・テスト契約 v0.2
## 1. ファイル・定義
data/facilities/*.json, data/transport/*.json, data/scenarios/*.json, data/events/*.json, data/localization/<locale>.json。各定義は schemaVersion を持つ。ロケール表は schemaVersion, locale, messages（原文文字列から訳文文字列への対応）を持ち、未訳キーは原文表示とする。施設IDは英小文字snake_case、重複禁止。読み込み順の差でID採番・シミュレーション結果を変えない。価格は円、時間ms（営業時間のみ分単位0..1440）、座標は整数セル、電力kW、水容量単位/日。浮動小数は計算内部に限定、状態ハッシュ用の正規化で丸め規則を固定。
FacilityDefinition: id, category, lifecycleKind, widthCells, heightFloors, entrances[], buildCostYen, buildDurationMs, fixedCostYenPerDay, contractCapacity, visitorCapacity, openingIntervals[], baseRentYenPerDay, ticketPriceYen, serviceDurationMs, variableCostRate, powerKw, waterUnitsPerDay, noiseEmission, noiseTolerance, unlockRank, assetId。該当しない値は0、営業時間終日は[0,1440)。entrances は xOffsetCells（0..widthCells）と floorOffset（下端階基準0..heightFloors-1）。画像manifestとの変換時は上下基準の差を明示する。
## 2. システム境界
WorldState/Clockは正規状態。建築、人物、交通、経営、設備、イベントは決定的更新。Rendererは Snapshot を読み取るだけ。UI→CommandBus.submit(command)→CommandResult。Previewは read-only。施設状態・会計・経路をUIから直接変更しない。
Transport API: findRoute(origin,dest,accessClass), registerCall(personId,shaftId,floor,dest), cancelCall, queryReachability, getTrafficSnapshot。Economy API: commitTransaction, openContract, closeContract, getDailyReport。Facility API: requestVisit, beginVisit, finishVisit, closeFacility。Save API: captureSnapshot, validate, writeAtomic, loadCandidate, swapWorld。
各イベントは時刻、種別、stable ID、発行連番、世代を持つ。UI用通知は世界イベントから生成するが状態変更を行わない。
## 3. セーブ・再現性
schemaVersion=1 を初期採用。保存はゲーム更新境界で一貫したスナップショット取得。保存時の進行中イベント（ms時刻、優先順、ID、世代）、乱数系列、次ID、契約、台帳、行列、EV乗客、建築、統計を保持。読み込み候補を別Worldに構築して検証後に差替。失敗時は現Worldを変更しない。経路キャッシュと描画スナップショットは再構築可能だが、進行中経路・予約需要・推定コスト世代は結果に影響するため保存する。
状態ハッシュはキー順・配列順を規定し、UI/描画/実時間ログを除外。シード同一・ゲーム時刻同一・同コマンド列で一致すること。OS/ランタイムをまたぐビット完全一致は初版保証しない。
## 4. 受入試験の追加
|ID|入力/条件|期待|
|---|---|---|
|BLD-05|未接続2F施設建設|建築成功、BlockedAccess、接続後募集可能|
|BLD-06|古いrevisionで確定|拒否、台帳/占有/ID不変|
|BLD-07|1F→B1階差|1、4m、0Fなし|
|TRN-06|1F→2F一般EV|走行4秒、扉/乗降別|
|TRN-07|24人、定員12|全員輸送、重複/消失なし|
|TRN-08|閉扉直前新規呼び|次便、予約枠超過なし|
|TRN-09|走行中保存/ロード|到着時刻・位置・乗客・イベント一致|
|TRN-10|停止階変更予約中に接続変化|再検証、孤立なら不適用|
|ECO-03|カフェ103客、単価900、原価35%|売上92700、原価32445、固定費60000、利益255円|
|ECO-04|工事→昼12時完成|固定費を当日稼働可能時間で按分|
|ECO-05|賃貸店舗来客取引|参考売上のみ、オーナー台帳二重加算なし|
|UTL-02|給水設備の電力供給50%|水容量50%、計算循環なし|
|UI-03|Space+ドラッグ|パン、時間速度変更なし|
|UI-04|停止階編集後取消|世界状態不変|
|SAV-03|破損ロード中に現ゲーム存在|現ゲーム維持|
|ART-02|施設manifest寸法/入口不一致|検査失敗|
|SCN-01|チュートリアル別解で接続|進行、指定ボタン強制なし|
## 5. 開発ゲート
各Issueに対象仕様・依存・テストID・完了条件を添付。P0はGodot起動とヘッドレス固定シード試験、P1は建築検証、P2は交通トレース比較、P3は30日収支、P4はユーザー操作・画質・性能。仕様書の作成と実装完了を混同しない。未確定: 実際のGodot固定版、機種別ベンチマーク、アセット目標画像、全拡張施設数値、長期ゲームバランス。
