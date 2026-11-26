# セーブ・ロード・復旧・データ互換 v0.5
## スロット
MVPの正式受入は手動10枠（01〜10、暫定）と各ゲーム系列の自動保存3世代。試作PRの単一手動/自動ディレクトリはプロトタイプとして許容、正式完了とはしない。新規ゲームはrunIdを作り、スロットにrunId、保存連番、UTC保存時刻、ゲーム内時刻、名称、ランク、人数、schemaVersion、definitionVersionを保存。続きからは最後に成功した実保存時刻と連番で選ぶ。異なる新規ゲーム同士をゲーム内日数で順位付けしない。ユーザーが明示した枠のロードはその枠だけ、他の枠へ黙って切り替えない。自動保存は実時間5分、停止中でも変更があれば可、変更なしならスキップ。手動枠を上書きしない。
## ディレクトリとコミット
user://saves/slots/<slotId>/ と autosave/<runId>/、save.json、metadata.json（表示用）、backup、tmp。スロットIDは内部生成、名称をパスにしない。セーブ本体が正規、metadataは再構築可能。新規スナップショット取得→同一ディレクトリtmp書込→flush/close→再読込/形状・参照検証→旧世代をbackupに保持→新ファイル置換→メタデータ更新。途中でクラッシュして本体が欠ける場合はbackup検査で復旧。Windowsファイルロック/容量不足/権限不足を表示し、旧正常データを破壊しない。成功時のみdirty解除。複数同時保存は禁止。
## 保存内容・正規形
現在PRの保存形式を起点とし、構造変更前に実形式のschemaを固定する。必須: schemaVersion, gameVersion, definitionVersion, runId, clock(timeMs,speed), seed, cashYen, initialCashYen, scenario, rank/rankStreak, dimensions, revision/topologyVersion, nextIds, entrance, floors, facilities, stairs, shafts, queues, persons, contracts, ledger, pendingSimulationEvents, rng, stats, flags, reports/dayReport, utility, waitEstimates, notifications, eventHistory。施設工事、EV走行/乗降予約、経路途中、契約の有効区間、日次集計、研究/物流/ホテル等の有効機能状態を含める。64bit乱数状態は10進文字列として精度を失わない。IDの次値は最大既存IDより大。キャッシュ・UIスナップショットは保存不要だが将来結果に影響する推定コストや予約は保存。データ型とキーの形状は実装Issue #10でschema＋正常/破損フィクスチャとして追加、既存PRとの互換を確認。JSON Schemaのみで参照整合性は検証できない。
## ロード
現在worldと別候補を作成→parse→schemaVersion/定義版→参照・人数・資金・キュー・イベント・ID・時刻検査→必要な明示マイグレーション→候補構築→不変条件→差替。未知の新形式は拒否しファイル保持。旧形式の移行はコピーに行い旧ファイル保持。失敗した候補を破棄。手動選択の破損は「バックアップを読み込む」「キャンセル」を選べる。自動回復は同じrunIdの正常世代を選び何を復旧したか明示。ロード後停止、再開で保存速度へ。保存時に停止だった場合もresume speedを記録。
## dirty・終了
シミュレーション状態の変更世代でdirty追跡。毎UIフレーム全Worldをハッシュしない。ゲームが進んだらdirty。カメラ/パネル/音量設定は別保存、経営状態をdirtyにしない。保存中に変更された場合は取得した世代までのみ保存済み。終了/新規/ロードでは未保存確認、保存失敗時は現worldを維持。
## 追加試験
REC-01 2つのrun（新しい実保存のゲーム内時刻が古い）で続き選択、02 手動枠選択、03 自動保存3世代・上書き保護、04 破損本体/バックアップ、05 書込途中異常、06 旧版移行/未知版拒否、07 保存中変更、08 64bit RNG復元、09 進行中契約/EV/工事の同時保存、10 20回ロード/破棄で参照漏れなし。#10/11/14。
