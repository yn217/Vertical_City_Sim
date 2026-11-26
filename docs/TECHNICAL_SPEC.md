# 実装アーキテクチャ・セーブ・性能仕様 v0.1
## 1. 技術
Godot 4系、Windows PCを暫定採用。初期はGDScriptでUIとプロトタイプ、性能支配部は測定後にC#またはGDExtensionを検討。バージョン固定はプロジェクト初期化時に記録。シミュレーションは描画ノードから独立し、ヘッドレスでテスト可能にする。
フォルダ: project.godot, src/{core,simulation,building,transport,agents,facilities,economy,utilities,events,rendering,ui,save}, data/{facilities,transport,scenarios,events,technologies}, assets/{buildings,facilities,characters,elevators,backgrounds,events,ui,audio}, tests/, tools/, mockups/, docs/。
## 2. 責務
WorldStateは唯一の正規ゲーム状態。UIは読み取りスナップショットとCommandBus経由のコマンドのみ。BuildingSystem（構造・占有）、FacilitySystem（ライフサイクル）、TransportSystem（経路・EV・待ち行列）、AgentSystem（予定・状態）、EconomySystem（会計・需要・契約）、UtilitySystem（容量）、EventSystem（条件・効果）、SimulationClock（時刻・速度）、SaveSystem（永続化）、RenderSystem（補間・LOD）。
各システムは他システムの内部データを直接変更せず、公開された操作とイベントを使用。Stable IDは種類別単調増加64bit整数、セーブにも次IDを記録。定義IDは文字列で不変。
## 3. コマンド・更新順
Command: id, submittedTick, kind, payload。CommandResult: success, reasonCode, affectedIds, costYen。BuildFloor/PlaceFacility/RemoveFacility/ExtendShaft/SetStops/SetRent/SetSpeed/Pause/ResolveEventChoice/TutorialProgress/RunTrafficChallengeTrial 等。payloadはkind別に検査し、Previewは同じ検査とrevision確認を行う。Validate→Commitの原子的処理。操作ごとに監査ログ。ゲーム停止中も建築コマンド処理可、時刻や人物は進めない。
内部時間整数ms、交通・人物の基準ステップ1ゲーム秒。EV移動・扉・行動完了は予定時刻をイベントキューで処理、同時刻は優先度→stable ID→連番順。初期実装は固定ステップ＋期限イベント。実時間1秒あたり60ステップ（8倍で480）。高速時に処理を省略して結果を変えない。負荷超過時は速度低下をUI表示し、描画頻度を先に落とす。
同時刻更新: コマンド→建設完了→グラフ更新→設備→入退居・需要→EV降車→乗車→人物行動→取引→統計→イベント。日次集計は00:00、直前日の取引を先に確定。設備10分、募集毎日8時、経路推定5分。日次条件判定後に翌日処理。乱数はシード別系列で保持。
## 4. データ
FloorGrid（床/占有ID）、FacilityDefinition/Instance、Person、TransportNode/Edge、ElevatorShaft/Car、QueueEntry、LedgerEntry、UtilityState、EventInstance、ScenarioState。占有配列、人物のSoA等を検討し、全人物を個別Nodeとして生成しない。フロア別・施設別インデックスで全件走査を回避。経路は topologyVersion と需要推定世代でキャッシュ。エージェント状態遷移は期限イベントで効率化。描画はカメラ内のみ、同一素材をバッチ化。遠景LODでも人数・取引・待ち行列は変更しない。
## 5. セーブ
user://saves/<slot>/save.json を初期形式とする（必要時圧縮）。schemaVersion, gameVersion, definitionVersion, seed, clock, speed, nextIds, RNG streams, world, ledger, contracts, construction, agents, routes, queues, elevators, utilities, events, pendingSimulationEvents, scenario, stats。UI設定とカメラは別メタデータ。ロード時は参照整合性検査、経路キャッシュ再構築、停止状態で表示。進行中EV乗客・待ち時間・予定イベントを保持。
一時ファイルへ書き込み→検証→同一ディレクトリで置換、旧版をバックアップ。失敗時は旧版保持。自動保存は実時間5分ごと（設定可）、手動と分離。未知の新バージョンを破壊せず拒否。マイグレーションを明示。ロード/セーブ後の固定シード同一コマンド結果を比較。
## 6. 性能目標
基準環境は実測時にCPU/GPU/RAM/解像度/ビルド版を記録（未確定）。1920×1080でMVP 25F/1,000人/1倍速60FPS、完成版200F/30,000人で60FPSを目標。フレームP95≤16.7msを目指す。8倍速はMVPでゲーム時間480秒/実時間秒を維持目標。建設確定P95≤100ms、MVPロード≤3秒、完成版は負荷計測後調整。平均・P95・メモリ・経路探索回数を記録。テストは描画なしと描画ありの両方で行い、性能値は達成前に保証しない。
## 7. 不変条件
資金=初期資金+台帳総額、施設占有重複なし、参照先ID存在、人物は1状態/1位置、同時に複数車内や待ち行列に存在しない、EV定員超過なし、時刻単調増加、取引/イベント重複適用なし。エラーは再現シード・時刻・コマンドを記録。欠損アセットは明示プレースホルダと警告。ゲーム続行を妨げる不整合はロード拒否。
