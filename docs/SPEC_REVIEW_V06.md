# v0.6 不足仕様の補完一覧
対象 main 2caa852 と draft PR #26 b2e9806（進捗報告・一部ソース）。MVP範囲を維持、拡張はP5。現在のPR報告では25F/1008人のヘッドレス更新1.505ms/ゲーム秒で8倍速目標達成、描画・全受入・施設アート・長期収支は未確認。仕様追加は実装完了と別。
|不足|追加仕様|
|---|---|
|統計の母集団・ランク・長期保存|SIMULATION_METRICS_AND_PROGRESS_SPEC.md|
|融資・返済・在庫価値|FINANCE_AND_LONG_TERM_ECONOMY_SPEC.md|
|予約・ホテル・駐車・特殊施設|SPECIAL_FACILITY_OPERATION_SPEC.md|
|キャンペーン条件と抜け道防止|CAMPAIGN_ACCEPTANCE_AND_SCORING_SPEC.md|
|型付きデータと保存拡張|DATA_CONTRACT_V06.md|
設計判断: ランク集計母集団、データ保持期間、融資条件、予約・目標判定を暫定規定。ゲームバランス・画風・権利・配布・実装検証は未完。7種の設計スキーマはPRとの競合を避け data/spec/contracts_v06 に格納。6例の簡易構造検査と3つの不正コマンド拒否確認を実施、標準validator/Godotの実行試験は未実施。saveの全エンティティ完全スキーマは実装同期が必要。
