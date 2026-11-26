# 実行時データ契約・スキーマ追補 v0.6
## 目的
mainのdata/schemasは5種類のみで、コマンドpayloadの型・セーブの詳細・拡張定義・アセットmanifest・イベント/研究・キャンペーン目標が不足。実装中のPR #26（b2e9806）の内部API/保存フィールドも確認した。競合防止のため、新規スキーマは data/spec/contracts_v06/ に置く設計契約であり runtime へ自動ロードしない。既存PRの正規schema/実行データは置換しない。該当Issueで変換・検証・版移行してから正規化する。
## ファイル
- command-envelope.schema.json: 外部記録/fixture用の操作エンベロープ。kindごとのpayload型。PR内部名OpenFacility/RemoveTransportと仕様名ReopenFacility/RemoveStairs/RemoveElevatorの対応はアダプタで扱う。MVP BuildElevatorのtypeId省略は一般EV。expectedRevisionはエンベロープ正規、内部payloadへ変換可。PauseとSetSpeed、建築等を分ける。トークン確認はv0.5、旧confirmTerminationは内部互換。
- save-envelope.schema.json: v0.5複数枠化後のトップレベル契約、runId/保存連番/時刻/既存PRの状態キー。主要エンティティの最小型と必須キーを定義、追加内部フィールドは許容。完全な永続化形式ではなく #10で実装と照合し全フィールドを固定。
- research-definition.schema.json, event-definition.schema.json, goal.schema.json: 定義型。既存v0.3研究・イベント・マップの設計値から変換する。例をexamples.jsonに同梱。
- facility-manifest.schema.json: 描画アセット寸法/入口/レイヤー/出所・権利。EV専用の別かご等はサブパーツ寸法を別途記録。
- expansion-state.schema.json: ホテル予約、物流ロット、金融、研究、設備状態の保存拡張を機能単位で分ける外枠。内側は最小必須フィールド、該当機能実装時に詳細スキーマとマイグレーション追加。
## 互換性と検査
Draft 2020-12。schemaVersionは定義単位、save schemaVersionは形式全体。新しい必須キーを黙って追加しない。旧版は明示マイグレーション、未知版拒否。時刻ms、金額円整数、階0禁止、IDは正整数、定義ID英小文字。JSON数値は安全整数範囲(±9007199254740991)内で、超過する64bit内部値（特に乱数）は10進文字列。参照整合性、床支持、入口境界、期間重複、在庫数量、台帳・研究DAG等はスキーマ外の意味検査。未実装機能の状態を空オブジェクトで勝手に有効にしない。機能フラグfalseなら対応状態なし、trueなら必須状態あり。保存エンベロープにrunId/保存連番がない旧版は移行時に発行し、旧ファイルは保持。
## 追加試験
DAT-01 kind別payload拒否、02 階0/未知キー、03 旧saveからrunId付与/移行、04 予約・在庫・借入状態の参照/数量、05 manifest寸法・権利・入口照合、06 研究前提循環、07 event効果対象/期間/選択肢、08 goal許可metric・欠測、09 schema例を標準validatorとゲーム側検査で照合。#1/2/10/12/15/16/19/20/21/22/23。今回の登録では設計用スキーマとサンプルの構造のみ確認し、Godotでのruntime検証は未実施。
