# 実装前・実装中仕様レビュー v0.5 (2026-11-26)
## レビュー範囲
main v0.4 (88eebd8) の仕様・データおよび draft PR #26 (173b7888) の IMPLEMENTATION_STATUS と建築・会計・保存等の一部コードを確認。全コードの監査・実行試験ではない。既存Issue #1〜25の範囲を補完し、別機能の無断追加・PRのマージはしない。
## 規範と分類
v0.5 の明記された決定は v0.4 以下に優先。既存実装と差がある場合は関連Issueで検証・修正する。暫定調整値は計測して変更可、承認待ちのアートは採用しない。
|不足・矛盾|判断|参照|
|---|---|---|
|床工期が未定義、PRは即時設置|床のみ即時、施設・階段・EVは工期維持|BUILDING_LIFECYCLE_EDGE_SPEC|
|撤去/復旧/予約停止階変更の境界|現利用者を保護、依存検査と状態遷移を明記|BUILDING_LIFECYCLE_EDGE_SPEC|
|電力不足時の待機者・経路|乗車済みと待機中を分け、新規受付を停止|BUILDING_LIFECYCLE_EDGE_SPEC|
|契約の7日、日次賃料・更新確率|契約開始から7×24h、時間按分、更新/予告を明文化|PLAY_BALANCE_AND_TENANT_SPEC|
|店舗需要、資金枯渇、成長テンポ|比較用経営戦略・早期ゲーム目標・資金救済を定義|PLAY_BALANCE_AND_TENANT_SPEC|
|複数セーブ・自動保存・復旧|slot ID、実保存順、破損の扱い、dirty判定|SAVE_RECOVERY_SPEC|
|UIの実ゲーム状態と操作の境界|入力所有、時刻・確認、操作完走と同条件画像|UX_ACCEPTANCE_SPEC|
|生成内装の形状不成立・視覚座標|固定構造+独立家具の合成を優先、基準作成手順|ART_ASSEMBLY_SPEC|
|負荷・テストの合否と提出証拠|試験別判定、実測/未測を分離、段階最適化|VERIFICATION_EVIDENCE_SPEC|
|コマンド型/セーブ詳細スキーマ、拡張データ|実装と同時に形式固定・互換性試験。既存PRに一方的なschema置換をしない|SAVE_RECOVERY_SPEC / VERIFICATION_EVIDENCE_SPEC|
## 実装中PRとの関係
PR #26報告では P0〜P4のプロトタイプ、10枚モックアップ登録、選択試験の通過が記載されている。mainには未マージ。25F/1008人のヘッドレス平均4.349ms/ゲーム秒（PR本文には以前の6.482msも記載）で8倍速目標2.083ms未達、描画FPS未測。正式施設manifestなし、3×3目視・UI受入・長期収支未実施と報告。これらは仕様未定義とは別の実装/受入残件。権利未確認の小春六花LoRA試作は正式素材扱い不可。
## 残る判断
正式な画風・キャラクター・配布権利、価格/需要/進行テンポの実測調整、拡張全機能の詳細実行時スキーマ、実装版との完全整合は未完。今回の補足でそれらの合格を宣言しない。MVP実装中に優先して仕様を確認し、結果の差分を記録。

### ART-01 代表施設の制作方式比較（2026-11-27）
全室生成候補5点と、ChatGPT ImageGen家具+固定SVG構造の方法A候補5点を、1階分の表示高240pxで並べた比較シートを追加した。原画像を切らず、施設ごとの仕様幅に合わせたパネルへ縦横比を保って配置し、入力/出力寸法とSHA-256をmanifestへ記録。再生成スクリプトは `mockups/art_candidates/vc12_method_a_v1/build_method_comparison.py`。

目視では全室生成候補は背景/家具の一体感と細部に優れ、方法Aは固定構造、入口、床線、寸法、家具差し替えの管理に優れる。一方、全室候補は原寸2172×724（3:1）で施設ごとの仕様比率に合わず、方法A候補は余白と家具密度に改善余地がある。生成履歴が異なるため統制実験とはみなさず、方式を承認/選定しない。画風承認、ゲーム内レイヤー・入口・倍率受入、権利確認は未完了で、VC-12/ART-01を完了扱いしない。

証拠: `mockups/art_candidates/vc12_method_a_v1/method_comparison/method_comparison.png` / `method_comparison_manifest.json`。Issue #12、PR #26に記録済み。

### ART-04 候補入口と正規ランタイム定義の静的照合（2026-11-27）
`review_entry_clearance.py` を拡張し、代表5施設の視覚仕様と家具配置だけでなく、`data/facilities/<id>.json` のassetId、`widthCells×128`/`heightFloors×160`、入口x/floorを照合した。runtime入口の床基準は `floorOffset` から視覚仕様の上端基準 `floorTopIndex` へ変換する。5施設の寸法/入口が一致し、入口予約帯・ドア枠に投影家具alphaは0px、活動位置31点は仕様歩行グラフ上で到達可能。結果は `entry_clearance_review.json` schemaVersion 3、`pass_static_geometry_crosscheck` として再生成した。

Godot 4.7.2の選択テスト `art_04_runtime_entrance` では、この5施設を `PlaceFacility` で配置して工事を完了し、実際の `TransportSystem.is_reachable` と `find_route` が全施設で成功することを確認した（5/5 PASS）。従って代表5施設の入口座標は、カタログ/ランタイムの静的対応に加えて、現行シミュレーション上の到達性も通過した。

テストは施設の実ランタイム到達性を確認するが、候補アート画像をゲームに描画していない。実画面の床線・歩行位置、家具前景による人物遮蔽、画風/権利は未受入であり、ART-04/VC-12全体の完了とは扱わない。

### ART-08の前景レイヤー入力（2026-11-27）
施設レイヤー仕様は背景家具、歩行レーン、人物、前景家具の描画順を定める。
一方、`data/spec/facility_assets_v04.json` の84施設を照合すると、全 `furnitureZones[].layer` が `bg` で、`fg` の家具ゾーンは0件だった。
代表5施設もすべて同じ状態であり、`build_previews.py` の出力は背景、家具、入口、床を1枚のRGB画像へ合成している。

このデータからは前景に置く家具の種類、座標、マスクを特定できないため、ART-08の人物遮蔽を受け入れできない。
空の透明な `fg` レイヤーを許すのか、代表施設に前景家具ゾーンと矩形を追加するのか、アセット仕様で決める必要がある。
決定までは既存家具を前景へ推測で移さず、候補素材とVC-12を未完了に保つ。

検査ツール `tools/validate_facility_assets.py` は、`fg` PNG/WebPがRGBAであることに加え、少なくとも一画素の透明度を要求するよう強化した。全透明の `fg` は許容する。これにより全面不透明な疑似overlayを拒否できるが、代表施設で実際に前景へ置く椅子/ソファの位置・マスクは未定義のままなのでART-08は未受入。
追加回帰 `python tools/test_validate_facility_assets.py` は、不透明fgの拒否、部分透明fgの許可、全透明fgの許可、およびmanifest経由の不透明拒否/透明許可を5/5確認した。
