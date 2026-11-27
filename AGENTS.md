# Vertical City Sim — Codex instructions
最初に README.md、docs/SPEC_INDEX.md、docs/IMPLEMENTATION_BACKLOG.md を読む。仕様は明示された v0.9→v0.8→v0.7→v0.6→v0.5→v0.4→v0.3→v0.2→v0.1。P0-P4を優先し、依存未完了のIssueを実装しない。アセットの仮値や生成モックアップの誤数値を正規値にしない。正規実行データは data/facilities, data/transport, data/scenarios。data/spec は設計候補。変更前にgit status、独立ブランチ、ローカルテスト、PR、Issue更新。既存成果を破壊せず、勝手にmainへマージしない。試験未実施は明記。UIはスクショ比較、アセットは寸法/足位置/入口/権利検査。GitHub Actionsを無断導入しない。未確定事項は仕様レビューに戻す。
追加: docs/SPEC_REVIEW_V05.md を読み、既存実装に対する仕様差分と追加受入をIssue単位で検証。未完了の受入を完了扱いしない。

追加: docs/SPEC_REVIEW_V06.md / DATA_CONTRACT_V06.md。data/spec/contracts_v06は設計候補、runtimeと同期するIssueでのみ採用。拡張機能のためにMVPを無断拡大しない。

追加: GAME_EXPERIENCE_PRESENTATION_SPEC / PRESENTATION_EVENT_CATALOG。演出は確定済み世界イベントから生成し、演出スキップ/設定で世界結果を変えない。P4の体験改善を優先し、P5拡張や大量CGでMVPを止めない。

追加: EVENT_CG_PRODUCTION_SPEC。既存7候補を保持、追加24枚の制作は先行5枚の画風/比較ペア承認後に進める。イベントCGのキャラ焼き込みは独立一枚絵として扱い、会話用立ち絵を重ねない。未承認素材を配布しない。

追加: VISUAL_REVIEW_AND_FIX_PLAN_V09、WORLD_VISUAL_RUNTIME_SPEC、PERSON_VISUAL_BEHAVIOR_SPEC、GAMEPLAY_UI_REDESIGN_V09。実ランタイムの画質・初見操作を優先。既存PRとアセットを再利用し、通常/色覚/候補経路の一致を確認。未承認素材の大量生成やP5先行は不可。
