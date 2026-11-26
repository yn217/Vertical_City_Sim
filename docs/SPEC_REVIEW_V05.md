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

### ART-01 ロビーFlat 2D家具候補（2026-11-27）
ChatGPT ImageGen（施設LoRAなし）でロビー家具6種の透過シートを生成/編集し、既存固定SVGへ家具cropだけ差し替えた512×160候補を作成した。構造、床線、入口は既存案と同じ。比較画像で見ると、既存家具より輪郭と色面が単純で指定された正面フラット2Dに近い一方、家具の表示幅が小さく、原シートには半透明光彩が残る。

`build_lobby_flat_candidate_preview.py` と `lobby_furniture_flat_candidate_v1_manifest.json` にprompt、source hash、alpha、candidate crop/配置を記録。これは一施設のスタイル候補であり、方式A/全室生成の選定、画風承認、正式manifest、配布権利、runtime採用の証拠とはしない。ART-01/VC-12は未完了。

### ART-04 候補入口と正規ランタイム定義の静的照合（2026-11-27）
`review_entry_clearance.py` を拡張し、代表5施設の視覚仕様と家具配置だけでなく、`data/facilities/<id>.json` のassetId、`widthCells×128`/`heightFloors×160`、入口x/floorを照合した。runtime入口の床基準は `floorOffset` から視覚仕様の上端基準 `floorTopIndex` へ変換する。5施設の寸法/入口が一致し、入口予約帯・ドア枠に投影家具alphaは0px、活動位置31点は仕様歩行グラフ上で到達可能。結果は `entry_clearance_review.json` schemaVersion 3、`pass_static_geometry_crosscheck` として再生成した。

Godot 4.7.2の選択テスト `art_04_runtime_entrance` では、この5施設を `PlaceFacility` で配置して工事を完了し、実際の `TransportSystem.is_reachable` と `find_route` が全施設で成功することを確認した（5/5 PASS）。従って代表5施設の入口座標は、カタログ/ランタイムの静的対応に加えて、現行シミュレーション上の到達性も通過した。

テストは施設の実ランタイム到達性を確認するが、候補アート画像をゲームに描画していない。実画面の床線・歩行位置、家具前景による人物遮蔽、画風/権利は未受入であり、ART-04/VC-12全体の完了とは扱わない。

### ART-06 EV位置補間のランタイム照合（2026-11-27）
`art_06_runtime_car_interpolation` は通常EVを含む10FのSimで1F→10F移動を開始し、実際の `TransportSystem.car_position()` を出発・25/50/75%・到着・到着+1msでサンプル。出発/到着床アンカーと、向きに対する単調移動を2/2 PASSした。観測位置は `[0, 1.859375, 4.5, 7.140625, 9, 9]`。

EV構造候補GIFも `data/transport/elevator_standard.json` の速度/加速度と `transport_system.gd` の床距離・ドア/待機定数を読み、同じ加減速式で92時点を合成する。1F間走行4,000ms、door open/close/min dwell各2,000msをmanifestへ記録し、5倍速表示にした。スクリプト生成は成功し、到着時のかご下端と床線、開扉時のかご視認を検査する。

これは位置補間ロジックと候補GIFの入力値を照合する局所確認で、GIF自体はライブSim traceではない。Godot実画面のEV画像、扉葉の遷移、乗客の乗降/遮蔽、ゲーム内演出は未検証のためART-06/VC-12は未受入。

### ART-07/08 候補レイヤー合成確認（2026-11-27）
`build_layered_candidates.py` で、代表5施設の方法A候補を `bg`/`fg`/`night` に分けた。現行の `furnitureZones` に `fg` がないためforegroundは全透明。nightは偶数セルの窓ガラス面だけを暖色へ置換する透過マスクとし、全体の寒色tint/brightnessを別パラメータへ分離した。昼夜差分PNGが全画素で変化しても、保存レイヤーは窓の不透明画素と全体tintに分解される。

出力PNGを読み直した後の `bg + tint + night` 合成は5施設すべて元のv2夜候補と画素差分0。これは座標を保ったファイル分割・再合成の技術確認に限られ、照明/夜間画風の視覚受入、閉店レイヤー、人物/家具遮蔽、runtime manifest、権利確認は未完了。前景家具の配置判断が決まるまで候補のまま保持する。

### ART-08の前景レイヤー入力（2026-11-27）
施設レイヤー仕様は背景家具、歩行レーン、人物、前景家具の描画順を定める。
一方、`data/spec/facility_assets_v04.json` の84施設を照合すると、全 `furnitureZones[].layer` が `bg` で、`fg` の家具ゾーンは0件だった。
代表5施設もすべて同じ状態であり、`build_previews.py` の出力は背景、家具、入口、床を1枚のRGB画像へ合成している。

このデータからは前景に置く家具の種類、座標、マスクを特定できないため、ART-08の人物遮蔽を受け入れできない。

ただしv0.4の `FACILITY_ASSET_LAYOUT_SPEC.md` は着席を専用スプライトと椅子前景の重ね順で表現すると定める。データ候補の全家具bg指定との間に不整合があるため、data/specの割当てを推測で一括変更せず、ロビーソファの候補マスクだけを別レビュー用に作成した。`build_foreground_occlusion_candidate.py` は既存SVGと同じcrop/倍率でソファ素材を描画し、下部候補帯を `fg` として歩行キャラクターの前に重ねる。候補fgは非透明2,121画素、キャラクターalphaとの交差は311画素、床線y=144は含まない。プレビューで下半身がソファ前面に隠れることを確認した。

このプレビューは歩行スプライトを座り姿勢として誤用した視覚デモであり、マスクの切断線・座標・採用家具は未承認。仕様文の必要性と現在の家具データの不整合を可視化する範囲に限り、ART-08/VC-12受入証拠には数えない。
空の透明な `fg` レイヤーを許すのか、代表施設に前景家具ゾーンと矩形を追加するのか、アセット仕様で決める必要がある。
決定までは既存家具を前景へ推測で移さず、候補素材とVC-12を未完了に保つ。

検査ツール `tools/validate_facility_assets.py` は、`fg` PNG/WebPがRGBAであることに加え、少なくとも一画素の透明度を要求するよう強化した。全透明の `fg` は許容する。これにより全面不透明な疑似overlayを拒否できるが、代表施設で実際に前景へ置く椅子/ソファの位置・マスクは未定義のままなのでART-08は未受入。
追加回帰 `python tools/test_validate_facility_assets.py` は、不透明fgの拒否、部分透明fgの許可、全透明fgの許可、およびmanifest経由の不透明拒否/透明許可を5/5確認した。

### ART-01 Flat 2D家具候補の代表施設比較（2026-11-27）
既存ロビー候補に加え、オフィス/アパート/コンビニ/カフェの家具シートをChatGPT ImageGen（施設LoRAなし）で新規作成した。候補専用cropで既存SVGシェルへ合成し、4施設それぞれの元候補/Flat 2D候補比較を保存。床線y=144、入口x=64、施設ごとの正規定義寸法に対応するpreview出力寸法は維持される。

生成物は各1536×1024 RGBAで、alpha値範囲0〜254、完全不透明画素0。prompt、入力画像SHA-256、alpha統計、crop座標、出力hashは `mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/` 以下の施設別manifestに記録し、`build_candidate_preview.py` で再生成できる。目視では縮小後も大きな家具群を識別できる一方、細部の単純化、余白、半透明エッジ、施設間の線密度は受入前の確認が必要。

この比較は画風候補の提示であり、正式画風の承認・権利受入・ART-01/08・VC-12の完了を示さない。runtime画像や正規寸法値としては使用していない。ゲーム画面描画、前景遮蔽、夜/閉店差分、3×3接続、権利確認は未完了。

候補cropへsource alphaを投影し、入口予約帯x=0〜95、ドア枠 `(45,108,38,36)`、床y>=144の占有を施設別manifestへ記録する静的検査を追加。4候補で各交差0px。正規施設JSONから計算した寸法と入口anchor `(64,144)` も4/4一致した。これは配置ガイド上の静的ピクセル確認に限り、実ランタイム描画/遮蔽のART-04/08受入には数えない。

5施設を各runtime定義寸法のまま左右比較するcontact sheetとmanifestを生成した。`build_contact_sheet.py` が5施設のcurrent/candidate寸法をruntime JSONと照合し、各行を実表示pxで配置する。画風の人手承認は未実施。

`build_candidate_grid_review.py` は新しい5施設previewを既存3×3配置で合成し、同種ロビー3連結、異種施設3連結、3階積層を検査した。1910×480、共有柱816px/床線pixel check PASS、9配置31活動位置の仕様walk graph到達性PASS。画像を目視し、共通シェルの列境界・床線は揃うことを確認した。これはoffline candidate/設計グラフの証拠で、runtime描画・衝突・画風承認・権利を確認していないためART-05/VC-12の完了には数えない。

Anima/Koharu歩行v7の1フレームを5施設候補の100/50/25%と3×3候補へ合成し、人物alpha足端を床線へ揃える投影検査を15/15+9/9で確認。縮小時Lanczos alpha bboxの下方広がりを検出して配置補正し、3×3の9入口床アンカーも一致した。25%で人物が小さく、動的歩行・ループ品質・遮蔽・Godot描画は未確認。権利と画風も未承認の候補検査で、ART-03/05/VC-12完了を示さない。
