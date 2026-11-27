# 詳細仕様 v0.9（2026-11-27）
v0.9は実画面描画・操作品質追補。競合する場合は明記された v0.9→v0.8→v0.7→v0.6→v0.5→v0.4→v0.3→v0.2→v0.1 の順に優先する。MVPの範囲は維持する。既存仕様は基本方針として保持。実装・実測は未実施。
## 実装詳細
- [建築・コマンド・接続](BUILDING_IMPLEMENTATION.md)
- [施設カタログとパラメータ](FACILITY_CATALOG.md)
- [交通制御・経路選択](TRANSPORT_IMPLEMENTATION.md)
- [需要・契約・収益の計算](ECONOMY_BALANCE_SPEC.md)
- [画面・操作・情報設計](SCREEN_FLOW_SPEC.md)
- [アセット制作・検査](ASSET_PRODUCTION_SPEC.md)
- [シナリオ・チュートリアル](SCENARIO_DETAIL_SPEC.md)
- [データ・API・テスト契約](IMPLEMENTATION_CONTRACT.md)
## v0.1 の矛盾解消・決定
|論点|v0.2 の決定|
|---|---|
|施設の入口接続必須と建設順序|未接続の施設は建築可能、稼働・入居は不可。既存稼働施設の孤立を伴う変更は禁止。|
|25FのMVPとランク|初期10F、ランク2で25F。MVP施設はランク1または2で全解放。|
|人口|恒常人口（契約定員ではなく実契約の居住・勤務人数、重複除外）と現在館内人数を分離。最大30,000人は同時活動人物の完成目標。|
|EVの複数台|1シャフト1かご、並列シャフトをバンク化。群制御は拡張、MVPも複数の独立EVを利用可能。|
|時間刻み|整数ms、1秒の基準更新と時刻順の期限イベント併用。期限イベントを秒境界へ丸めない。|
|施設定員|契約人数、同時利用定員、従業員数は別フィールド。ロビーの定員は混雑基準であり硬い入場制限ではない。|
|収益|賃貸は日次賃料、直営は利用完了ごとの取引。カタログ日収は目安で強制上限なし。|
|料金|ゲーム内円、実在価格と異なる。調整前の仮値。|
|初期工事|初期16セル床・外部入口は完成済み。ロビー施設建設前でも入口と公開通路は使用可能。|
|画面・アセット|正面断面・平行投影。寸法確定、画風はモックアップ承認待ち。|
|ロードと時間|保存時の速度設定は保持するが、ロード直後は停止。再開で保存速度に戻る。|
## 優先順位
P0～P4でMVPを完成させ、交通の面白さを検証してから施設数を拡張。初期パラメータのバランスはプレイテストで確定。200階/30,000人の性能は目標であって保証ではない。

## v0.3 拡張詳細
- [全70拡張施設のパラメータ](FACILITY_EXPANSION_SPEC.md) / [仕様用JSON](../data/spec/expansion_facilities_v03.json)
- [ホテル経営・清掃](HOTEL_OPERATION_SPEC.md)
- [高層交通・群管理](HIGH_RISE_TRANSPORT_SPEC.md)
- [物流・スタッフ](LOGISTICS_STAFF_SPEC.md)
- [設備・保守・災害](INFRASTRUCTURE_RESILIENCE_SPEC.md)
- [技術開発・難易度](RESEARCH_PROGRESSION_SPEC.md)
- [イベント・音響演出](EVENT_AUDIO_PRESENTATION_SPEC.md)
- [拡張品質・統合試験](EXTENDED_QA_RELEASE_SPEC.md)

追加仕様は初期設計値であり検証済みではない。施設カタログの14種＋70種=84種を維持。物流有効時のみ現金と売上原価を別台帳で管理。設備・研究の段階導入を必須とする。ホテル予約抽選は室×到着日につき一日一回までとし、予約済み期間は抽選対象外。部屋が売れ残った場合は翌日再評価可能。正式アセットの入口位置・画風は未確定。

## v0.4 制作・実装
- [個別施設アセット・座標](FACILITY_ASSET_LAYOUT_SPEC.md)
- [UI統一](UI_DESIGN_SYSTEM.md)
- [人物・アニメーション](CHARACTER_ANIMATION_SPEC.md)
- [マップ・キャンペーン](CAMPAIGN_MAP_SPEC.md)
- [実装データ・スキーマ](RUNTIME_DATA_SPEC.md)
- [実装バックログ](IMPLEMENTATION_BACKLOG.md)

入口座標は整数占有セルと区別し、小数セルを許容。アセット配置は設計座標、正式画像検査は未実施。MVP実行用データは12施設+2交通。価格やUIトークン等は暫定。設計用データの自動ロードは禁止。

## v0.5 不足補完
- [SPEC_REVIEW_V05.md](SPEC_REVIEW_V05.md)
- [BUILDING_LIFECYCLE_EDGE_SPEC.md](BUILDING_LIFECYCLE_EDGE_SPEC.md)
- [PLAY_BALANCE_AND_TENANT_SPEC.md](PLAY_BALANCE_AND_TENANT_SPEC.md)
- [SAVE_RECOVERY_SPEC.md](SAVE_RECOVERY_SPEC.md)
- [UX_ACCEPTANCE_SPEC.md](UX_ACCEPTANCE_SPEC.md)
- [ART_ASSEMBLY_SPEC.md](ART_ASSEMBLY_SPEC.md)
- [VERIFICATION_EVIDENCE_SPEC.md](VERIFICATION_EVIDENCE_SPEC.md)
MVPの床即時建設、契約・日次按分、複数セーブ、操作境界、固定構造合成、試験証拠を明確化。既存のMVP機能範囲を維持し、PR #26と関連Issueで差分を検証する。

## v0.6 追補
- [SIMULATION_METRICS_AND_PROGRESS_SPEC.md](SIMULATION_METRICS_AND_PROGRESS_SPEC.md)
- [FINANCE_AND_LONG_TERM_ECONOMY_SPEC.md](FINANCE_AND_LONG_TERM_ECONOMY_SPEC.md)
- [SPECIAL_FACILITY_OPERATION_SPEC.md](SPECIAL_FACILITY_OPERATION_SPEC.md)
- [CAMPAIGN_ACCEPTANCE_AND_SCORING_SPEC.md](CAMPAIGN_ACCEPTANCE_AND_SCORING_SPEC.md)
- [DATA_CONTRACT_V06.md](DATA_CONTRACT_V06.md)
- [SPEC_REVIEW_V06.md](SPEC_REVIEW_V06.md)
設計スキーマは data/spec/contracts_v06 に置き、実行時自動読込を禁止。金融はP5、MVP範囲は維持。実装中PRとの整合と正式受入は関連Issueで実施。

## v0.7 ゲーム演出・体験
- [ゲーム演出・体験設計](GAME_EXPERIENCE_PRESENTATION_SPEC.md)
- [イベント・シーン・キャラクター演出カタログ](PRESENTATION_EVENT_CATALOG.md)
- [v0.7仕様レビュー](SPEC_REVIEW_V07.md)
- [設計用演出カタログJSON](../data/spec/presentation_cues_v07.json)
既存シミュレーションの実状態を演出に反映し、MVPにP5機能を無断追加しない。任意の演出は世界状態を変更しない。正式CG・立ち絵・音源は権利・画風・実画面受入待ち。

## v0.8 イベントCG制作
- [追加24枚の個別制作仕様](EVENT_CG_PRODUCTION_SPEC.md)
- [v0.8仕様レビュー](SPEC_REVIEW_V08.md)
- [制作データ](../data/spec/event_cg_production_v08.json)
- [ComfyUI向けプロンプトリスト](../data/spec/event_cg_prompts_v08.txt)
イベント一枚絵はキャラ込み、会話用背景とは別種。既存7候補と追加24枚は制作計画であって正式素材ではない。ゲーム効果・MVP範囲は維持。

## v0.9 実画面品質改善
- [WORLD_VISUAL_RUNTIME_SPEC.md](WORLD_VISUAL_RUNTIME_SPEC.md)
- [PERSON_VISUAL_BEHAVIOR_SPEC.md](PERSON_VISUAL_BEHAVIOR_SPEC.md)
- [GAMEPLAY_UI_REDESIGN_V09.md](GAMEPLAY_UI_REDESIGN_V09.md)
- [VISUAL_REVIEW_AND_FIX_PLAN_V09.md](VISUAL_REVIEW_AND_FIX_PLAN_V09.md)
通常画面は建物・人物アートを保持し、色覚補助や素材欠落で単色矩形/点に戻さない。可変パネルと建設/分析の直接操作を優先。既存PR・候補を再利用し、描画/操作受入までMVPを完成扱いしない。
