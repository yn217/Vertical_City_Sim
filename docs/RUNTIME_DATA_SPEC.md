# 実装用JSON・検査仕様 v0.4
## 正規ファイル
data/schemas は JSON Schema Draft 2020-12。facility/transport/scenario/command/fixture の5種。data/facilities 12種と data/transport 2種がMVP実行用の初期定義。data/spec の拡張70種、個別画像84種、マップ9種は設計データでありランタイム自動ロード対象外。拡張実装時に専用機能・入口・営業時間を正規化し、対応スキーマ追加後に data/facilities 等へ移す。
FacilityDefinitionはファイル単位のオブジェクト、idで識別。開店時間は開始含む/終了含まず、曜日0=月曜、日跨ぎは分割。時刻・工期ms、円整数、占有は整数セル、入口は小数セル許容（画像座標/128）。床オフセット下端基準、アセット上端基準から変換。輸送定義の stairs.capacity=人/秒、elevator.capacity=人/かご。stairs.speedMpsは階方向の平均、12秒/階を表す。一般EV工期と費用は基本+通過階数加算。階段工期30分・固定費0は初期値。
## 読み込み検査
JSON parse→schema→相互参照→意味検査。未知フィールド・負値・型違い・ID重複を拒否。入口範囲、floorOffset、start<end、営業時間重複、xEnd>xStart、階0禁止、マップ寸法、施設とアセットID対応、研究DAG、交通定員、必須ローカライズは意味検査。command.payloadはkindごとに型/必須項目/余分項目を追加検査（汎用スキーマだけでは不十分）。freeplay_normalはランク制限で初期10F/地下3F、ランク2で25F。マップ上限200F/20Bは将来拡張用。MVPではエンジン制限25F/3Bを追加。
## 価格・テスト
施設価格は既存仕様の仮値。ノイズは今回の設計値。一般店舗のticketPriceは参考売上のみ、賃貸収入との二重加算禁止。営業時間/設備はシミュレーション仕様を参照。4フィクスチャを tests/fixtures に格納、実行ハーネスは実装Issueで作成。追加の全試験IDは ROADMAP/IMPLEMENTATION_CONTRACT/EXTENDED_QA_RELEASE_SPEC 等を参照。保存ファイルの各エンティティ詳細スキーマ、イベント/研究のランタイムスキーマは該当機能実装時に追加し、バージョン移行を検証。
## 固定ルール
データ不正を黙って補正しない。起動時にファイル名・JSONパス・原因表示、開発ビルドは失敗終了。ユーザーデータの破損では現Worldを保持。定義・乱数・更新順・ハッシュは技術仕様に準拠。実装時にはスキーマ検証をローカルコマンドで自動実行し、CI導入を前提にしない。
