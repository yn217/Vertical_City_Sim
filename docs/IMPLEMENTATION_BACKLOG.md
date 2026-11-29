# Codex 実装バックログ v0.4
25件。stable ID は VC-xx。GitHub issue番号は下表に登録済み。依存が未完了なら着手不可、独立アセット作業のみ並行可。P4のMVP受入前にP5を実装しない。仕様の未確定値を勝手に確定せず、変更理由とテストを記録。
|ID|段階|作業|依存|完了条件|
|---|---|---|---|---|
|VC-01|P0|Godot基盤・データ検証|なし|Godot起動、12+2定義ロード、schema/意味検査、ヘッドレス起動|
|VC-02|P0|時計・WorldState・CommandBus|VC-01|整数ms、停止/倍速、固定シード、DET-01|
|VC-03|P1|建築グリッド・工事・撤去|VC-02|BLD-01〜07、資金/支持/重複/孤立の検査|
|VC-04|P1|カメラ・建設操作UI|VC-03|パン/ズーム/配置/取消、UI-01〜03|
|VC-05|P2|交通グラフ・階段・経路|VC-03|地下移動、到達性、経路キャッシュ、TRN-01|
|VC-06|P2|一般EV・独立複数台|VC-05|LOOK、FIFO、加減速、TRN-02〜10|
|VC-07|P2|人物・行動・交通分析|VC-05, VC-06|朝昼夕、人数保存、AGT-01/02、P95表示|
|VC-08|P3|経営・需要・契約・台帳|VC-07|ECO-01〜05、固定シード30日収支|
|VC-09|P3|電力・水・満足度・ランク|VC-08|UTL-01/02、初期ランク2到達|
|VC-10|P4|セーブ・ロード・復元|VC-07, VC-08, VC-09|SAV-01〜03、同一状態ハッシュ|
|VC-11|P4|UI共通部品・全MVP画面|VC-04, VC-08, VC-09, VC-10|タイトル/設定/交通/経営/設備/保存、解像度試験|
|VC-12|P4|代表施設・人物アセット品質ゲート|VC-01|代表5施設+床/EV/人物、3×3検査、画風承認|
|VC-13|P4|MVP全施設・人物描画|VC-12, VC-07, VC-04|14種、足元・床・昼夜・LOD、ART-01/02|
|VC-14|P4|チュートリアル・MVP統合|VC-10, VC-11, VC-13|T01〜09、PLAY-01、25F/1k、7日連続試験|
|VC-15|P5|拡張施設データ・共通テンプレート|VC-14|70定義の段階変換・パラメータ試験|
|VC-16|P5|ホテル経営・清掃|VC-15|HOT-01〜07、7日宿泊経営|
|VC-17|P5|高速/急行EV・乗換・外部交通|VC-15|HRT-01/02/07/08/09/10、60F|
|VC-18|P5|群管理・予約・ダブルデッキ|VC-17|HRT-03〜06、同一需要トレース比較|
|VC-19|P5|物流・スタッフ・在庫会計|VC-15, VC-17|LOG-01〜08、貨物ルートと数量保存|
|VC-20|P5|設備保守・災害・復旧|VC-15, VC-17|INF-01〜09、事故と復旧|
|VC-21|P5|研究・難易度・成長|VC-16, VC-18, VC-19, VC-20|RES-01〜07、解放DAG|
|VC-22|P5|キャンペーン・マップ|VC-21|MAP-01〜07、全章の達成可能性|
|VC-23|P5|イベント・キャラ・音響|VC-16, VC-20, VC-21|EVT/AUD試験、素材権利|
|VC-24|P5|拡張アセット・全画面品質|VC-12, VC-15, VC-16, VC-18, VC-19, VC-20, VC-21, VC-22, VC-23|70拡張素材、全22画面、比較画像|
|VC-25|P6|統合性能・配布品質|VC-24|INT-01〜10、200F/30k、配布起動、未達を明示|

## 依存規則の例外記録
- 2026-11-29 VC-15: オーナー指示「すぐに VC-15 から P5 に着手する」により、VC-03〜VC-14 が未クローズのまま VC-15 に着手。範囲はデータ変換と共通パラメータ試験のみで、data/facilities への追加・MVP の挙動変更・未承認アセットの採用は行わない（[VC15_EXPANSION_CONVERSION.md](VC15_EXPANSION_CONVERSION.md)）。
- 2026-11-30 VC-16: オーナー指示「VC-16 へ進む」により、依存先の VC-15（PR #33）が未マージのまま、そのブランチの上で着手（[VC16_HOTEL_OPERATION.md](VC16_HOTEL_OPERATION.md)）。
## Codex共通ルール
- 先に main の仕様優先順位と依存Issueの完了証拠を確認。作業ブランチ/独立worktreeを使用し、既存変更を破壊しない。
- 1Issue=検証可能な変更範囲。該当仕様と試験IDをPRに記載。実装・ローカル試験・再現手順・結果・未解決事項を報告。UI変更は同条件スクリーンショット。
- 未実行試験をPASSにしない。仕様矛盾は修正案を記録し、画風/キャラ/価格大変更等は承認待ち。仮素材は完成扱いしない。依存不足はblockedとし別の作業可能なIssueを選択。
- GitHub Actionsは自動導入せず、ローカル再現可能なテストを整備。mainへの直接実装やforce push禁止。Issueは検証とレビューが完了してから閉じる。

## GitHub Issue対応
|作業ID|Issue|
|---|---|
|VC-01|[#1](https://github.com/yn217/Vertical_City_Sim/issues/1)|
|VC-02|[#2](https://github.com/yn217/Vertical_City_Sim/issues/2)|
|VC-03|[#3](https://github.com/yn217/Vertical_City_Sim/issues/3)|
|VC-04|[#4](https://github.com/yn217/Vertical_City_Sim/issues/4)|
|VC-05|[#5](https://github.com/yn217/Vertical_City_Sim/issues/5)|
|VC-06|[#6](https://github.com/yn217/Vertical_City_Sim/issues/6)|
|VC-07|[#7](https://github.com/yn217/Vertical_City_Sim/issues/7)|
|VC-08|[#8](https://github.com/yn217/Vertical_City_Sim/issues/8)|
|VC-09|[#9](https://github.com/yn217/Vertical_City_Sim/issues/9)|
|VC-10|[#10](https://github.com/yn217/Vertical_City_Sim/issues/10)|
|VC-11|[#11](https://github.com/yn217/Vertical_City_Sim/issues/11)|
|VC-12|[#12](https://github.com/yn217/Vertical_City_Sim/issues/12)|
|VC-13|[#13](https://github.com/yn217/Vertical_City_Sim/issues/13)|
|VC-14|[#14](https://github.com/yn217/Vertical_City_Sim/issues/14)|
|VC-15|[#15](https://github.com/yn217/Vertical_City_Sim/issues/15)|
|VC-16|[#16](https://github.com/yn217/Vertical_City_Sim/issues/16)|
|VC-17|[#17](https://github.com/yn217/Vertical_City_Sim/issues/17)|
|VC-18|[#18](https://github.com/yn217/Vertical_City_Sim/issues/18)|
|VC-19|[#19](https://github.com/yn217/Vertical_City_Sim/issues/19)|
|VC-20|[#20](https://github.com/yn217/Vertical_City_Sim/issues/20)|
|VC-21|[#21](https://github.com/yn217/Vertical_City_Sim/issues/21)|
|VC-22|[#22](https://github.com/yn217/Vertical_City_Sim/issues/22)|
|VC-23|[#23](https://github.com/yn217/Vertical_City_Sim/issues/23)|
|VC-24|[#24](https://github.com/yn217/Vertical_City_Sim/issues/24)|
|VC-25|[#25](https://github.com/yn217/Vertical_City_Sim/issues/25)|
