# Vertical City Sim / バーティカルシティ

高層ビルを建設し、テナント経営と人の流れを最適化する、2D断面型の経営シミュレーションゲーム。

## コンセプト
一本のビルの中に一つの都市を作る。建設→集客→混雑・経営課題→改善→成長を繰り返す。エレベーターの輸送能力、施設間の相互作用、人物の生活感を中核とする。

## 描画・操作品質改善 v0.9
- [WORLD_VISUAL_RUNTIME_SPEC.md](docs/WORLD_VISUAL_RUNTIME_SPEC.md)
- [PERSON_VISUAL_BEHAVIOR_SPEC.md](docs/PERSON_VISUAL_BEHAVIOR_SPEC.md)
- [GAMEPLAY_UI_REDESIGN_V09.md](docs/GAMEPLAY_UI_REDESIGN_V09.md)
- [VISUAL_REVIEW_AND_FIX_PLAN_V09.md](docs/VISUAL_REVIEW_AND_FIX_PLAN_V09.md)

## イベントCG制作仕様 v0.8
- [イベントCG制作仕様（追加24枚）](docs/EVENT_CG_PRODUCTION_SPEC.md)
- [個別制作データ](data/spec/event_cg_production_v08.json)
- [画像生成用プロンプト（1行1件）](data/spec/event_cg_prompts_v08.txt)

## ゲーム演出・体験仕様 v0.7
- [ゲーム演出・体験設計](docs/GAME_EXPERIENCE_PRESENTATION_SPEC.md)
- [イベント・シーン・キャラクター演出カタログ](docs/PRESENTATION_EVENT_CATALOG.md)
- [v0.7仕様レビュー](docs/SPEC_REVIEW_V07.md)
- [演出設計データ](data/spec/presentation_cues_v07.json)

## 仕様追補 v0.6
- [SIMULATION_METRICS_AND_PROGRESS_SPEC.md](docs/SIMULATION_METRICS_AND_PROGRESS_SPEC.md)
- [FINANCE_AND_LONG_TERM_ECONOMY_SPEC.md](docs/FINANCE_AND_LONG_TERM_ECONOMY_SPEC.md)
- [SPECIAL_FACILITY_OPERATION_SPEC.md](docs/SPECIAL_FACILITY_OPERATION_SPEC.md)
- [CAMPAIGN_ACCEPTANCE_AND_SCORING_SPEC.md](docs/CAMPAIGN_ACCEPTANCE_AND_SCORING_SPEC.md)
- [DATA_CONTRACT_V06.md](docs/DATA_CONTRACT_V06.md)
- [SPEC_REVIEW_V06.md](docs/SPEC_REVIEW_V06.md)
- [設計スキーマ](data/spec/contracts_v06/README.md)

## 仕様レビュー・不足補完 v0.5
- [SPEC_REVIEW_V05.md](docs/SPEC_REVIEW_V05.md)
- [BUILDING_LIFECYCLE_EDGE_SPEC.md](docs/BUILDING_LIFECYCLE_EDGE_SPEC.md)
- [PLAY_BALANCE_AND_TENANT_SPEC.md](docs/PLAY_BALANCE_AND_TENANT_SPEC.md)
- [SAVE_RECOVERY_SPEC.md](docs/SAVE_RECOVERY_SPEC.md)
- [UX_ACCEPTANCE_SPEC.md](docs/UX_ACCEPTANCE_SPEC.md)
- [ART_ASSEMBLY_SPEC.md](docs/ART_ASSEMBLY_SPEC.md)
- [VERIFICATION_EVIDENCE_SPEC.md](docs/VERIFICATION_EVIDENCE_SPEC.md)

## 制作・実装仕様 v0.4
- [個別施設アセット・座標](docs/FACILITY_ASSET_LAYOUT_SPEC.md)
- [UI統一](docs/UI_DESIGN_SYSTEM.md)
- [人物・アニメーション](docs/CHARACTER_ANIMATION_SPEC.md)
- [マップ・キャンペーン](docs/CAMPAIGN_MAP_SPEC.md)
- [実装データ・スキーマ](docs/RUNTIME_DATA_SPEC.md)
- [実装バックログ](docs/IMPLEMENTATION_BACKLOG.md)

## 拡張詳細仕様 v0.3
- [拡張施設70種・パラメータ](docs/FACILITY_EXPANSION_SPEC.md) / [JSON](data/spec/expansion_facilities_v03.json)
- [ホテル経営](docs/HOTEL_OPERATION_SPEC.md)
- [高層交通](docs/HIGH_RISE_TRANSPORT_SPEC.md)
- [物流・スタッフ](docs/LOGISTICS_STAFF_SPEC.md)
- [設備・保守・災害](docs/INFRASTRUCTURE_RESILIENCE_SPEC.md)
- [研究・成長・難易度](docs/RESEARCH_PROGRESSION_SPEC.md)
- [イベント・音響](docs/EVENT_AUDIO_PRESENTATION_SPEC.md)
- [拡張QA・リリース](docs/EXTENDED_QA_RELEASE_SPEC.md)
- [モックアップ管理](mockups/README.md)

## 詳細仕様 v0.2
[詳細仕様インデックス（v0.1との整合ルール）](docs/SPEC_INDEX.md)
- [建築実装](docs/BUILDING_IMPLEMENTATION.md)
- [施設カタログ](docs/FACILITY_CATALOG.md)
- [交通実装](docs/TRANSPORT_IMPLEMENTATION.md)
- [経営バランス](docs/ECONOMY_BALANCE_SPEC.md)
- [画面・操作詳細](docs/SCREEN_FLOW_SPEC.md)
- [アセット制作・検査](docs/ASSET_PRODUCTION_SPEC.md)
- [シナリオ詳細](docs/SCENARIO_DETAIL_SPEC.md)
- [実装・データ・テスト契約](docs/IMPLEMENTATION_CONTRACT.md)

## 基本仕様 v0.1
- [ゲーム基本仕様](docs/GAME_DESIGN.md)
- [建築・施設仕様](docs/BUILDING_FACILITY_SPEC.md)
- [人物・交通・EV仕様](docs/AGENT_TRANSPORT_SPEC.md)
- [経営・設備・成長仕様](docs/ECONOMY_UTILITY_SPEC.md)
- [UI・操作仕様](docs/UI_SPEC.md)
- [グラフィック・アセット仕様](docs/ASSET_SPEC.md)
- [イベント・シナリオ仕様](docs/EVENT_SCENARIO_SPEC.md)
- [実装アーキテクチャ・セーブ・性能](docs/TECHNICAL_SPEC.md)
- [開発ロードマップ・受入テスト](docs/ROADMAP.md)

## 状態
仕様原本はmainのv0.9。PR #26はmainへ統合済み（merge commit `b5da3b1`）、VC-02は受入記録を更新してIssueを閉じた。VC-03は独立ブランチ `codex/vc03-building-grid` のPR #30で提案中。対象Godot試験は21/21 PASS、フルテストは未実施で、Issue #3はレビュー・統合待ち。次のVC-04はVC-03完了後に着手する。床間隔は所有者選択により30px/階・床帯3px。P4受入ギャップはPR #27、立ち絵・CG候補はPR #28、タイトル/初回導線はPR #29で提案中。VC-12候補と生成・検査記録はDraft PR #31にあり、正規runtimeアセットではない。小春六花とKoharu LoRAの商用利用条件、施設/人物候補の個別承認、MVP全受入、描画性能は未確認。価格・容量・需要は初期調整値であり、プレイテストで変更する。仕様優先順は明記された v0.9→v0.8→v0.7→v0.6→v0.5→v0.4→v0.3→v0.2→v0.1。

## 開発方針
Windows PC / Godot 4系 / 2D。日本語を初期言語とし、UI文言は外部化する。既存作品の画像・音声・名称・画面を流用せず、独自の素材とUIを制作する。
