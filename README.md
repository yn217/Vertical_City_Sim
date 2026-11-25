# Vertical City Sim / バーティカルシティ

高層ビルを建設し、テナント経営と人の流れを最適化する、2D断面型の経営シミュレーションゲーム。

## コンセプト
一本のビルの中に一つの都市を作る。建設→集客→混雑・経営課題→改善→成長を繰り返す。エレベーターの輸送能力、施設間の相互作用、人物の生活感を中核とする。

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
仕様 v0.2。実装・アセット・モックアップ・実測性能は未作成。価格・容量・需要は初期調整値であり、プレイテストで変更する。詳細仕様が明示的に修正した項目は v0.2 を優先する。

## 開発方針
Windows PC / Godot 4系 / 2D。日本語を初期言語とし、UI文言は外部化する。既存作品の画像・音声・名称・画面を流用せず、独自の素材とUIを制作する。
