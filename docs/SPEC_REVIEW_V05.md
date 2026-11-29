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
PR #26報告では P0〜P4のプロトタイプ、10枚モックアップ登録、選択試験の通過が記載されている。mainには未マージ。25F/1008人のヘッドレス平均4.349ms/ゲーム秒（PR本文には以前の6.482msも記載）で8倍速目標2.083ms未達、描画FPS未測。正式施設manifestなし、3×3目視・UI受入・長期収支未実施と報告。これらは仕様未定義とは別の実装/受入残件。TOKYO6の小春六花公式ガイドラインは個人/同人の非商用二次創作の公開・配布を認めるが、ゲームの配布区分は未確定で、Koharu LoRAの正確な条件も未確認。両者を照合するまで、該当試作は正式素材扱い不可。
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

### UX-01 / VC-11 新規ゲーム開始直後の画面確認（2026-11-27）
Godot 4.7.2の通常ウィンドウでタイトルから新規ゲームを開始し、1280×720の実画面を確認した。開始後に「経営・設備レポート」ウィンドウがビル表示へ重なり、初期状態ではワールド領域の大半を覆っていた。フッターの「建設」はツールを選択する操作で、重なっているレポートを閉じなかった。

コードでは `_launch_new_game()` が `_build_ui()` を呼び、同処理内で `_build_management_window()` がWindowを生成して親へ追加する。生成時に非表示へ初期化する処理は確認できなかった。`SCREEN_FLOW_SPEC` の Title→NewGame→Main と、UX-01の操作完走/1280×720画面確認に対する受入ギャップとして記録する。該当するUI作業はVC-11（依存VC-04/08/09/10）であり、依存Issueが未受入のため、この観察だけを理由に先行修正しない。VC-11/UX-01は未受入のままとする。

### ワールド階高と施設素材比率の決定（2026-11-27）
実ゲーム画面で同じ3階×3室を30px/階と64px/階で並べた比較画像を提示し、リポジトリ所有者が30px/階（素材比率を優先）を選択した。施設素材は128px/セル、160px/階、画面は24px/セルなので、横倍率24/128から階高160×24/128=30px、床帯16×24/128=3pxとなる。

この選択を通常ワールド表示の値として実装する。64px/階・12px床帯は以前の表示を示す比較基準として保持し、`--vc12-art-preview-3x3-64px-baseline` の明示レビュー時だけ使用する。これは座標スケールの決定であり、施設・人物候補アートの採用、3×3経路/工事完了試験、画風/権利の承認を含まない。runtime asset registryやシミュレーションルールは変更しない。

選択階段の中心座標を描画・クリック判定・カメラフォーカスで共通化し、GodotメインUI上で1F〜2Fの階段を建設完了後にクリック選択する検査 `tools/capture_vc12_stair_focus.gd` を追加した。通常表示の床線間隔30px、床帯3px、クリック対象ID一致、選択カメラ中心誤差0pxを確認し、1280×720 captureとmanifestを保存した。captureはコード描画の階段で、施設/人物候補アート、全ズーム・解像度のナビゲーション、VC-12全体受入を示さない。

### 2026-11-27 VC-12 施設アートの画風・生成方式
所有者の明示指示「正面フラット2D」「施設画像はChatGPTの画像生成機能を使い、施設LoRAなし」を、施設アートの画風・生成方式の承認として記録する。`mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/flat_facility_candidates_contact_sheet.png` の5施設候補はこの方針に沿うレビュー案である。

この承認は画風の方向と生成手段に限る。個別画像の完成品質/正式採用、入口・床・前景のレイヤー受入、runtime描画/遮蔽、人物のAnima/Koharu候補と配布権利は別ゲートとして未完了。VC-12全体やART-01/08の完了には数えない。

### 2026-11-27 ART-08 代表5施設の前景遮蔽候補
施設画風方針に沿う5施設候補を使い、ロビーのソファ、オフィスの机、アパートのソファ、コンビニのレジカウンター、カフェカウンターについて、家具の上部を背景側、下部帯を前景側へ分ける静的レビューを追加した。再生成スクリプトは `mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/build_foreground_occlusion_grid_review.py`、比較シートと施設別出力/検査manifestは同階層の `foreground_occlusion_review/` に保存する。

各施設で候補fgがキャラクターalphaと交差し、入口予約帯x=0..95および床y>=144への交差は0px。5施設の出力を生成して目視した。これは水平分割線で作った候補で、意味的な家具マスク、座り姿勢、runtime描画、データ定義を検証/変更していない。候補の家具割当てと切断線は未承認であり、`furnitureZones` の全bg指定との仕様不整合も残るため、ART-08/VC-12受入には数えない。

この候補をGodot 4.7.2の非headless 2Dレンダラーでも、背景→人物→前景の別TextureRectとして描画した（`tools/capture_vc12_foreground_occlusion_godot.gd`）。5施設の寸法をランタイム定義から照合し、1920×1080の左右比較captureとSHA-256 manifestを生成、目視した。headless実行は`frame_post_draw`待ちで完了しなかったため、そのcaptureプロセスを終了して実レンダラーcaptureへ切り替えた。この確認も静的候補の描画順だけであり、Sim人物やruntimeアセットの遮蔽受入ではない。

旧captureでは比較基準側から対象家具の下部が欠落していたため修正した。現capture左側は、全家具を現行指定どおりbgへ描画してから人物を前面に配置する。右側だけが、選択家具の水平分割を仮定した候補である。正規 `furnitureZones` は変更せず、比較は現行契約と候補の可視差を示す。水平分割と5家具の前景割当ては未承認で、ART-08/VC-12受入には数えない。

着席人物の遮蔽検討用に、ComfyUI Anima/Koharu workflowとユーザー指定の制服から単一ポーズ候補を生成した。最初の深いしゃがみ案を不採用とし、骨格ガイドを直したv2を96×96・足元y=88でfitした。歩行v7、v1、v2を候補オフィスへ同じ活動位置/床線で重ねたGodot 4.7.2 captureを作成し、v2の椅子着座が読めることを確認。これは1枚の姿勢候補であり、4フレームsit/rest loop、専用椅子前景mask、ゲーム内Using状態・遮蔽、配布権利を検証しない。character asset rightsの未解決が残るため、ART-03/08/VC-12を完了扱いしない。

そのv2を基準に4フレームのsit/rest候補を追加した。96×96、4fps、足元y=88、中心x=47.5〜48pxを各画像で確認し、4コマsheet/GIFと、同じオフィス候補へ同位置で重ねたGodot 4.7.2 captureを目視した。顔・脚には独立生成由来の差が残るため、ループ品質は未受入。これは仕様寸法を満たす候補生成までであり、椅子前景mask/Using状態・runtime・権利を受け入れない。ART-03/08/VC-12は未完了。

独立seed版ではalpha幅が26〜37pxに変動したため、同seed/同promptでpose guideだけを変えるv2を追加した。全4枚でalpha bboxが `[29,30,66,88]` と一致し、同一オフィスに重ねたGodot 4.7.2 captureでも姿勢と床位置が揃うことを確認。動作は小さく、4fpsでのループ品質や正式アニメ採用は未承認。前景椅子mask、Sim連携、権利も未受入であり、ART-03/08/VC-12は未完了。

### 2026-11-27 ART-01 ロビーフラット家具候補v2
ChatGPT ImageGen built-inで透過のロビーカウンター/ソファ/観葉植物シートを新規生成し、既存固定SVGシェルに配置したv2を `mockups/art_candidates/vc12_method_a_v1/lobby_flat_candidate_v2/` に保存した。1983×793 RGBA、完全透明背景画素あり。previewは512×160、入口アンカー(64,144)、床線y=144を維持し、投影家具alphaの入口予約帯と床領域への重なりは0px。現行法A・Flat候補v1・v2を同倍率で比較できる。v2は輪郭と色面が読みやすい一方、カウンター前面の明色パネルを含む家具構成は個別承認されていない。施設LoRAなし。再生成は `python mockups/art_candidates/vc12_method_a_v1/build_lobby_flat_candidate_v2_preview.py`。個別候補品質、他施設との統一、意味的な家具mask、runtime表示、権利確認が未完了であり、ART-01/VC-12を完了扱いしない。

この候補をGodot 4.7.2の2Dレンダラーで現行法A/v1/v2の順に同倍率175%で描画した比較capture `mockups/art_candidates/vc12_method_a_v1/lobby_flat_candidate_v2/lobby_flat_candidates_v1_v2_godot_1920x720.png` を追加。3入力はすべて512×160でruntime施設定義のロビー寸法と一致し、captureは1920×720、manifest記載のcapture hash・入力hashを照合した。これは独立レビューboardでのテクスチャ描画確認であり、メイン画面のズーム/LOD、runtime採用、画風/権利受入の証拠ではない。再生成はGodot 4.7.2非headless rendererで `--path . --script res://tools/capture_vc12_lobby_flat_v2_godot.gd`。

さらにv2ロビーを同種3連結、異種施設3連結、3階積層の候補fixtureへ置き、Godot 4.7.2で100%/50%を描画した。`tools/capture_vc12_flat_grid_review.gd --lobby-flat-v2` がv2ロビーPNGを選択し、既存v1出力は維持する。captureは1920×1080。定義歩行グリッドの配置9件について施設寸法と画像hashを記録し、共有壁816px、床線42pxのpixel検査をPASS。v2の家具絵が異なるためv1のgrid画像との全pixel比較は適用外と記録し、構造線の検査だけを有効にした。これは候補の継ぎ目/積層描画レビューであり、Sim経路・工事完了・衝突、人物遮蔽、画風/権利受入、runtime登録を示さず、ART-05/VC-12は未完了。

実ゲームUIから3階×3室を描くレビューcapture `lobby_flat_candidate_v2/main_view_3x3_1280x720.png` を追加した。`--vc12-art-preview-3x3-lobby-v2` は既存の正規Sim配置コマンドと30/3px表示値を使い、2つのロビーだけ候補v2を表示する。manifestには配置と入力画像のhashを記録。目視時に地面帯がワールドControl幅を越える描画不具合を見つけ、カメラ変換後の可視幅へ制限し再captureでサイドUIとの重なり解消を確認した。候補registryは通常起動で変更されず、captureは静的確認であり経路/衝突/正式アート・権利/VC-12受入の代用ではない。

5施設を個別に検査する `tools/build_vc12_candidate_bundle.py` と `representative_facility_candidate_bundle.json` を追加した。候補選択はロビーFlat v2、他4施設Flat v1。正規施設JSONとの寸法/入口/床アンカー、各source/preview hash、生成手段/no facility LoRA、候補のみ・権利未承認の状態をまとめる。生成した同倍率contact sheetもロビーv2を使うよう更新し、sheet manifestとの5行・hash一致を照合。5施設の幾何/ファイル検査はPASS。Godotメイン画面captureもimage/manifest寸法/hash、9配置の参照画像/各hash、30/3pxを検査。候補寸法と出所を集約する技術証拠であり、ART-01/08、ユーザーの絵柄/内容承認、配布権利、runtime採用を満たさない。VC-12は未完了。

### ART-05 実Sim 3階×3室経路 fixture（2026-11-27）
レビュー用の3×3配置に対応する限定Sim試験を追加した。`tests/run_tests.gd` の `art_05_runtime_3x3_connectivity` は3階床、EV全階停止、1F-2F/2F-3F階段、代表施設9室の配置と工事完了を行い、9室の通常到達性を確認する。さらに階段を一時的に運休扱いにしたEVのみの経路は上階6/6、EV shaftを除外した階段のみの経路も上階6/6で成立した。Godot 4.7.2 headlessで対象テストだけを実行し7 PASS/0 FAIL。これは実Simの床/施設入口/縦動線接続の証拠で、画像の継ぎ目・遮蔽、候補アートの承認/権利、VC-12完了を示さない。ART-05のアート検査および全体テストは未実施。

### ART-09 人物遠景LODの局所実装・照合（2026-11-27）
未実装だった遠景の個別人物描画省略を、`src/ui/agent_lod_renderer.gd` の純描画用batch生成として追加。zoom 0.35以下では床/3セル区間/来訪者色区分で表示マーカーをまとめる。Simulationのperson dictionaryには書き込まず、通常倍率は中間batch配列の割当てを避ける。`art_09_renderer_lod` は合成48人について、近景48/遠景8 draw batches、描画対象48人、状態/位置dict一致を3/3 PASS。さらにGame main sceneの実レンダラーで同一seed/actorsのzoom 1.0と0.25を1280×720 captureし、同じ床/区間/種別へ配置したcapture fixtureでは48→2 draw batches、actor snapshot unchangedをmanifestで照合、比較画像を目視した。captureはsynthetic actors/fallback dotsのみで、アニメ品質、正式キャラ画像、30,000人負荷、全解像度・全ズーム受入は未確認。ART-09/VC-12全体は未完了。

2026-11-27追記: 階段通過中の人物は出発階の集約マーカーに止まらないよう、遠景LODの通常batchから除外して補間位置に個別描画する。`art_09_renderer_lod` に階段通過中の人物を追加し、通常49人表示に対し遠景48人を8batchへ集約、階段通過中1人は個別描画対象として保持、状態不変を4/4 PASS。

### ART-06 実ゲームEV/扉描画（2026-11-27）
`src/transport/transport_system.gd` に描画用の着床扉開度を追加。2,000msのOpening/Closing進捗は既存shaftの`arriveMs`/`departMs`で表し、通常rendererでは両扉葉を開度に応じて左右へ動かす。他階は閉、Boardingは全開。`art_06_runtime_car_interpolation` は実Simの1F→10F走行に加え、開度0/0.5/1、他階閉、Boarding全開、Closingの1/0.5/0を確認し5/5 PASS。`tools/capture_vc12_elevator_ui_motion.gd` は同じ実Sim走行の6状態（出発、途中、開き途中、乗降全開、閉じ途中、閉鎖後）を記録し、接触シート `mockups/screenshots/vc12_elevator_ui_motion_6state.png` とmanifestを生成。目視で走行かごと扉の途中位置を確認した。コード描画のEVのみで、候補textureは対象外。階段・乗客の遮蔽、正式画像/権利/画風承認、ART-06/VC-12全体受入は未完了。

2026-11-27追記: 標準階段の直線表示を12段のコード描画へ変更。経路上の階段入口はセル中央`x+0.5`であるため、通常描画・選択判定・選択カメラを同じ位置へ揃えた。通常倍率の人物は実Simの階段`leg.from`/`leg.to`と残時間から床線間を補間して描く。階段通過者は横方向も段形状に沿って描画し、遠景LODの集約対象から除外して補間位置に個別描画する。Simulation状態には書き込まない。`tools/capture_vc12_stairs_runtime.gd`が実Simで1F→2Fと2F→1Fの移動を進め、両方向の8.33%地点を25%/50%/100%ズームでGodot通常renderer撮影。記録上、人物/leg x=30.5と描画入口が一致し、上り補間床線573.31px（1F/2F床線575.81/545.81px）、下り548.31px（2F/1F床線545.81/575.81px）、人物の横位置は方向に合わせて段を追う。`mockups/screenshots/vc12_stairs_runtime_both_directions.png`を目視した。ART-06 EV既存試験とART-09 LOD試験を限定実行し計6/6 PASS。25%表示ではマーカーは数px、画像はコード描画の点マーカーのみ。キャラクター足画像のpx精度、遮蔽、正式画像/権利承認は未確認でART-06/VC-12全体受入は未完了。

2026-11-27追記（ART-06 EV乗客可視性）: `src/ui/elevator_passenger_renderer.gd`を追加し、shaftの`passengers`をかご内人物の正規リストとして通常倍率では個別マーカー、縮小時はvisitor/otherの集約マーカーに配置する。`boarding`は人物stateがBoardingの場合、`alighting`は`on_alight()`前のRiding stateの場合に表示する。降車対象は`shaft.alighting`へ移った後もドア開放中はRiding stateでかご内に残るためである。人物・交通シミュレーション状態は変更しない。`tests/run_tests.gd`のART-06補助試験を追加し、既存EV補間/扉試験と合わせ8/8 PASS。Godot 4.7.2 Compatibility rendererの実ゲームcaptureでは、閉扉の1F→10F移動中にかご矩形`373,259,70,53px`内でvisitor marker 65 pixels、開扉途中/降車待ちでも65pxを検出した。6状態接触シートとmanifestには各sampleのshaft ID一覧と人物stateを記録し、Riding/marker/carRectの整合をcaptureでassertする。候補構造textureによる別capture `vc12_elevator_candidate_motion_6state.png`では、移動中は閉じた扉がかごと人物を隠す一方、開度50%の到着中にvisitor marker 66px、全開のboarding/dwell中はalighting ID 1のmarker 66pxがかご矩形`398,66,21,34px`内に現れる。候補モードでは閉扉パネルを実際の開度に応じてスライド描画する。これは候補画像と点マーカーの確認で、正式キャラクター画像、権利、正式アート採用、ART-06/VC-12全体受入は未完了。

### ART-07 通常ゲーム画面の昼夜切替（2026-11-27）
実ゲームの`main.gd`が `time_ms` から昼光量を引き、背景/床/施設色と窓明かりを描く処理を確認した。代表5施設を実Simに置いた同一fixtureを12:00/22:00で比較するcaptureを追加。初回画面では、現在のowner-selected 30px/階設定に対して窓のyループ条件が旧床高を前提にし、1階施設の窓が0個だったため修正。Godot 4.7.2の通常UI captureでSimulationの床/施設/交通辞書同一、昼夜world画素差471,502、暖色窓3,351pxを自動照合。1,280×720画像および同じ772×618 viewportの左右比較を目視し、施設位置/床線は同一で夜側に暖色窓が表示されることを確認した。入力候補アートはロードせずruntime登録も不変。正式アートnight mask/夜間視認性・権利・画風承認は未確認でありART-07/VC-12全体は未完了。

2026-11-27追記（ART-03候補歩行アニメの状態選択）: `src/ui/character_state_renderer.gd`を追加し、候補歩行サイクルを`Walking`/`Stairs`状態に限定する。`Waiting`、`AtWork`、`Home`、`Using`、`ShopQueue`、`Riding`、`Boarding`、`Arrived`は従来の静止マーカー表示とする。これは表示上の選択だけで、Simulationの状態・遷移を変更しない。`art_03_candidate_animation_state`は移動/静止8状態を2/2 PASS。通常Godot rendererの1280×720候補capture `mockups/screenshots/vc12_character_state_candidate_1280x720.png` とmanifestで、合成Walking/AtWork/Using各actorの表示を目視確認。人物の着座・立位など状態別ポーズの素材、配置点、前景遮蔽、権利/画風承認は未確定なので候補歩行素材の範囲を増やさず、ART-03とVC-12は未完了。

2026-11-27追記（ART-03 Waiting用idle候補）: Character Animation仕様の`Waiting→idle`に対応する4フレーム候補を、既存ComfyUI参照workflow（Anima Base + KoharuキャラクターLoRA + Anima LLLite pose control）から作成した。4fps、96×96 RGBA、アンカー(48,88)。異seed版v1と、seed/promptを固定しpose guideだけを変えるv2を比較し、v2は4枚のalpha boundsがすべて`[40,16,56,88]`で一致する。v1/v2とも非runtime候補。候補UIモードだけ`Waiting`へv2 idleフレームを表示し、`Walking`/`Stairs`はwalk、他状態はfallback markerとする状態選択を追加。限定test `art_03_candidate_animation_state` 2/2 PASS。通常Godot rendererの1280×720 captureではWalking/Waitingの候補アニメ素材、AtWork/Usingのfallbackを目視確認し、manifest hashを照合。Waiting以外の作業/食事/着座 action、runtime sprite登録、ポーズ品質、足位置の動的安定、権利・画風受入は未完了。画面上のidle候補は実キャラの描画に使えるかの候補レビューに限り、正式ART-03/VC-12受入ではない。

2026-11-27追記（ART-03 明示sit actionの候補表示）: v0.4仕様は`Using`の姿勢を`activitySlots.action`へ対応させるが、正規runtime facility dataにはまだaction slotがない。そのため`Using`だけから着席を推測しない。candidate preview rendererはreview fixtureに明示された`candidateReviewAction`が`sit`/`rest`のときに限り、`character_sit_loop_candidate_v2`の4フレームを表示する。captureには同じ`Using`状態のaction不明fallbackと、明示`Using + sit`を並べた。限定テストはwalk/idle既存条件を含め3/3 PASS。Godot 4.7.2 Compatibility rendererの1280×720画像 `mockups/screenshots/vc12_character_state_candidate_v2_1280x720.png` とmanifestにfixture/action、歩行/idle/sit sheet hashを記録し、画像hash一致を確認した。これは固定レビューfixtureのアクション選択で、Sim `Using`のaction連携、配置座標、椅子前景mask、ループ/画風/権利受入ではない。候補のみでART-03/VC-12は未完了。
2026-11-27追記（ART-03 sit loopの実描画フレーム切替）: `--vc12-art-preview-sit-sequence` captureは、レビュー用`Using + sit` fixtureについてゲームのmain drawing callbackからSimulation時刻を250ms刻みで進めた4枚を取得する。camera zoom 2、1F、30px床間隔/3px帯、人物x=30.5。manifestの時刻43,200,000〜43,200,750msに対し候補シートindex 0〜3、main-renderer crop SHA-256も4種すべて異なることを確認した。Godot 4.7.2 Compatibility rendererの接触シート `mockups/screenshots/vc12_character_sit_candidate_v2_game_render_sequence_759x427.png` を目視。これは候補アニメがメイン描画経路で進むことの限定証拠で、SimのUsing/action slot連携、座標/椅子遮蔽、アニメ品質/画風/権利の受入ではない。`art_03_candidate_animation_state` 3/3 PASS。ART-03/VC-12は未完了。
再確認: sit sequenceのmain-renderer crop hashは4/4相異なり、simulation time 250ms刻みでsheet frame 0→1→2→3へ進む。撮影カメラ倍率は2、実保存画像寸法は759×427。manifestでcaptureと入力sheetのSHA-256を照合済み。

2026-11-27追記（ART-03候補歩行方向）: 右向きだけのwalk candidateをreview preview中に限って水平反転し、`Walking`は現在位置からレッグ目標x、`Stairs`は階段レッグのfrom/to階から向きを選ぶ。右/左歩行・上り/下り段・静止状態の選択関数は`art_03_candidate_animation_state` 4/4 PASS。メインUIの同一capture `mockups/screenshots/vc12_character_state_candidate_v2_1280x720.png` は1280×720、30px/階・3px床帯で、左右移動と上り/下り階段（各25%進行）のrender-only actor fixture、入力walk sheet/capture SHA-256をmanifestへ記録した。人物辞書はcapture用の合成状態で、Simの経路/移動動作を証明しない。これは候補シートを反転する技術確認であり専用左向き素材、低倍率の可読性、階段姿勢、画風/権利承認、runtime採用を証明しない。VC-12/ART-03未完了。

2026-11-27追記（ART-03 Riding→idle候補）: VC-12 candidate previewはEVのpassenger/alighting roster内で`Riding`となっている人物へidle sheetの4fps frameを割り当て、`ElevatorPassengerRenderer.marker_layout`の個別座標を使い、候補かごの窓領域へ描画する。扉レイヤーは人物より後に描かれ、開度に応じた重なりを維持する。`art_03_candidate_animation_state`は`Riding→idle`を含む4/4、`art_06_elevator_passenger_layout`はroster/配置/非変更を3/3 PASS（限定合計7/7）。Godot main-renderer contact sheet `mockups/screenshots/vc12_character_riding_idle_candidate_v1_game_render_sequence_344x344.png` とmanifestは、zoom2、30px床間隔/3px帯、open door、合成rider ID 9001–9003、sheet frame 0–3、4つの異なるrender crop hashを記録する。これは合成rosterによる描画/フレーム選択の確認であり、実Sim boarding/alighting、車内foreground mask、正式なキャラクター/EV素材、低倍率LOD、画風/権利受入を示さない。runtime素材には登録せず、ART-03/06/VC-12は未完了。

2026-11-27追試（ART-03 実Sim EV乗客）: capture toolを拡張し、seed 314159の実Simでvisitor 1が1F→10Fへ移動し、目的階の`Boarding`/降車dwell（`alighting=[1]`、person state `Riding`）中にidle候補を描画する4フレームcaptureを追加。main rendererの同一車内cropは4/4 distinct hash、候補人物を描画対象外にした同時刻の比較で47 changed pixels。`mockups/screenshots/vc12_character_riding_idle_actual_sim_sequence_344x344.png` を目視、manifestとoutput SHAを照合した。限定テストは`art_03_candidate_animation_state art_06_runtime_car_interpolation art_06_elevator_passenger_layout` 12/12 PASS。実SimのEV降車dwellと候補rendererの結合証拠だが、歩行者が実際に乗車する全過程、最終車内前景mask/画風/権利、低倍率LOD、runtime asset採用を証明しない。VC-12は未完了。

2026-11-27追記（ART-03 歩行サブstep補間）: 固定1秒Sim tick中、`Game.interpolation_ms()`で`Walking`表示位置を`WALK_CELLS_PER_SEC`に従って描画時のみ前進させる。`art_03_walk_position_interpolation`は右/左向き、目標到達時のclamp、非Walkingを確認し、候補state/方向試験と合わせ5/5 PASS。seed 314159の実Sim visitorがfloor1のwalk leg x=25→31中に0/100/200/300msを描画。人物を隠した同時刻captureとの差で176画素の領域を検出し、10fps walkシートindex0..3、4 crop hashとsource/output SHAを記録したcontact sheet `mockups/screenshots/vc12_character_walk_actual_sim_sequence_344x344.png` を目視。Simulation状態とruntime asset registryは変更しない。テストは純粋補間関数と表示候補選択の限定範囲であり、通常実プレイのFPS/入力測定、全アニメ足アンカー、画風・権利・LOD受入は未実施。ART-03/VC-12は未完了。

2026-11-27補足（ART-03 低倍率LOD歩行補間）: `AgentLodRenderer.build_batches`へstep内補間msと正規歩行速度を渡し、集約前の歩行中xを補間。`test_art_09_renderer_lod`に半step移動の集約座標チェックを追加した。Godot実行ファイルを再発見できず、この追加後のテストとLOD実画面確認は未実施。Simulationとruntime asset registryは変更しない。ART-03/VC-12は未完了。

2026-11-27追試: 公式Godot 4.7.2 stable portableをzip SHA-256 `731980f9608d61333e5baf54a2ef17210acc7a538446c0cb9969f002aca1e953` で照合後、`art_03_candidate_animation_state art_03_walk_position_interpolation art_09_renderer_lod` を限定実行し10/10 PASS。`tools/capture_vc12_lod_review.gd`はmain UIを同じfixture・cameraでzoom0.25、0ms/500ms captureし、集約visitorの位置33.0→33.175セルと、元capture内の2画素移動を検査する。比較detailは `mockups/screenshots/vc12_lod_walk_interpolation_detail_640x200.png`（64×40 cropを5倍nearest）。1280×720 full captureおよびmanifest、actor状態不変を照合した。視覚比較と限定数値検査に限り、実キャラ画像、全倍率受入、性能、ART-03/09/VC-12の正式受入は示さない。runtime assets/Simulation rulesは変更しない。

2026-11-27追記（ART-08 前景遮蔽レビュー）: `--vc12-art-preview-foreground-occlusion` は候補背景画像、render-only歩行者、前景候補の順にmain UIへ描画する。施設5種のレイヤー寸法/hash、5 actorのanchor、通常描画baselineとcandidateの同一Sim状態、PNG hashをmanifestに記録。`mockups/screenshots/vc12_main_view_foreground_occlusion_detail_1532x432.png`で比較可能。Godot 4.7.2 Compatibility rendererのcaptureとdefault候補非読込を確認し、ART-03/09関連の限定試験は10/10 PASS。maskは水平の家具分割であり意味的前景として未承認。actorもSimulation route agentでなく、権利、画風、runtime採用も未受入。VC-12/ART-08のチェックリストは閉じない。

### 2026-11-27 ComfyUI施設内装画像の所有者承認
所有者の明示指示「内装画像は承認」により、`assets/world/stopgap_interiors/` の12施設内装画像（`tools/generate_stopgap_interiors.py`、ComfyUI Anima Base + anima-style LoRA）をゲーム内の施設内装として使うことを承認済みとして記録する。manifestの`status`/`approval`も更新した。

承認は現在の12枚の画像に限る。ChatGPT施設アート方式（上節）とは別手段であり、床線・入口・家具ゾーンのFACILITY_ASSET_LAYOUT_SPEC検査、前景遮蔽、配布権利レビューは未実施。再生成した画像は改めて承認が必要。VC-12/ART-01の受入完了には数えない。

同時に所有者から「地下、別棟は追加していい」との指示を受けた。既存Simの地下階（minFloor -3）と幅広の低層階を使う表示改善として扱い、駐車場・駅連絡口など新しい施設種別や経済値の追加は行っていない（追加する場合は仕様レビューに戻す）。

### 2026-11-27 所有者依頼による施設・ランク・ホテル拡張（要仕様レビュー）
所有者の明示依頼（「ホテル、飲食店、他、店舗の種類を増やして」「オフィス、グレード付けたい」「ホテル、グレードつけたい」「ビルの階数は現実とは思えないくらい高い階数まで」→200階を選択、「キャラクター入れて」→ビル内の固有キャラを選択、「イベントの画像増やして」→先行5枚を選択）に基づき、ブランチ `claude/ui-onboarding` でMVP範囲を拡大した。数値は以下の出典の設計初期値または暫定値であり、正規バランスとしては未検証。

- **飲食・物販8種**（ramen, izakaya, bakery, sweets_shop, bookstore, apparel, drugstore, florist）: `data/spec/expansion_facilities_v03.json`（design_defaults_unvalidated）の費用・定員・価格・電力・騒音を採用。営業時間は仕様に無いため業種の一般的な時間で暫定設定。direct運営、ランク2。
- **オフィスグレード**（office_b 上級B / office_a 高級A / office_s 本社S、ランク2/3/4）: 一般オフィス（C）と expansion の office_large/headquarters の比率から暫定値を設定。入居には `economy_system.GRADE_MIN_ATTRACTION`（B50/A58/S66、attraction 0..100）以上が必要。既定賃料・満足度70ではSに優れた交通（アクセス約50秒以内）または高評価・値下げが要る。
- **ホテル**（hotel_lobby, hotel_room ビジネス, hotel_twin シティ, hotel_suite 高級、ランク3/3/3/5）: HOTEL_OPERATION_SPEC の料金・定員・原価率18%・予約確率式を採用した**簡略版**。毎日14:00、営業中ホテルロビーがあれば到達可能な空室ごとに p=clamp(0.10+0.007×attraction,0,0.85)（休日×1.15上限0.95）で予約、1〜3泊（60/30/10%）、15〜22時到着、7〜11時チェックアウト時に「料金×泊数」を売上計上。宿泊客は恒常人口に含めない。乱数はセーブ形式を変えないため既存`contracts`系列を共用。**未実装**: HotelGroup関連付け、チェックイン列、清掃/リネン、7日予約カレンダー、NoShow、ADR/RevPAR、客室価格設定。
- **ランク3〜6と階数上限**: RESEARCH_PROGRESSION_SPEC / SIMULATION_METRICS_AND_PROGRESS_SPEC の人口50/300/1500/5000/12000、階数10/25/50/100/150/200、収益カテゴリ（ランク2〜3は2以上、4以上は3以上）を実装。シナリオ上限は200まで（従来25でクランプ）。一般EVの階差25以内（HIGH_RISE_TRANSPORT_SPEC）は未強制。200F描画はデバッグビルドで約18ms/フレーム（負荷試験は未実施）。
- **固有キャラ**: 表示専用。人物IDのハッシュで約1/20に名前・特徴・固定衣装を付与（`src/ui/named_people.gd`）。Sim/セーブには保存しない。
- **イベントCG**: EVENT_CG_PRODUCTION_SPEC 先行5枚のうち未生成だった traffic_recovered / seasonal_market を生成。表示用ポップアップ `src/ui/event_cg_popup.gd` を追加（確定済み通知からのみ表示、ロード時は再生しない、閉じても世界結果は不変）。全CGは画風・キャラ承認待ちの候補（CG-08: 配布不可）。
- 新規の内装画像15枚・カード画像15枚（ComfyUI）は**所有者未承認**（manifestに `pending_owner_review`）。
- Sim変更（Codex担当領域）: `simulation.gd`（ID一覧・名称・ランク表・上限・ホテル予約フック・lifecycle "hotel"）、`economy_system.gd`（グレード入居条件・ホテル予約/精算・ランク評価一般化・収益カテゴリ）、`agent_system.gd`（宿泊客）。`tests/run_tests.gd` のVC01件数/IDを更新。

### 2026-11-28 所有者による新規画像の承認

- 所有者回答「2: 全部承認」（2026-11-28）により、以下をゲーム内使用で承認済みとした。
  - 施設内装 15点（`assets/world/stopgap_interiors`）: ramen, izakaya, bakery, sweets_shop, bookstore, apparel, drugstore, florist, office_b, office_a, office_s, hotel_lobby, hotel_room, hotel_twin, hotel_suite。manifest の `approval` は `owner_approved_2026_11_28`。
  - 建設カード 15点（`assets/ui/cards`）: 同じ15施設。各エントリに `approval: owner_approved_2026_11_28`。
  - イベントCG 2点（`assets/events/cg`）: traffic_recovered, seasonal_market。
- 承認は画像の画風・品質についてのもの。キャラクター権利（小春六花：TOKYO6 ガイドラインの非商用試作利用）は未解決のままであり、CG-08 の配布・商用リリース制限は継続する。
- VC-12 / ART-01 の正式アート受入とは別扱い（暫定内装の扱いは従来どおり）。

### 2026-11-28 天候（台風・雨・雪）の実装前に決める事項（要仕様レビュー）

- 所有者はシミュレーション変更を了承（2026-11-28）。ただし天候は次の未確定事項があるため実装を保留した。
  - 暦が無い: EVENT_AUDIO_PRESENTATION_SPEC の typhoon は「6〜10月・日次p=0.01・6〜12h」だが、ランタイムは Day 番号のみで月・季節を持たない。暦（1日=何日目→月）の定義が必要。
  - 抽選方式: 既存の daily_weighted は候補から1件を選ぶ方式のため、台風を候補に加えると既存イベントの発生頻度が変わる。独立抽選にするか、既存抽選に含めるかを決める。
  - 効果: INFRASTRUCTURE_RESILIENCE_SPEC の「外部流入50%・太陽光20%・屋上施設閉鎖」のうち、太陽光・屋上施設はランタイムに未実装。流入50%のみ先行するか。
  - 雨・雪（災害ではない通常天候）の仕様は未定義。
- 演出（雨粒・風・背景の暗転）は確定した世界イベントから描画する方針（GAME_EXPERIENCE_PRESENTATION_SPEC）。上記が決まり次第、イベント→描画を実装する。
- 追記（2026-11-28）: タイトル画面の昼背景 `assets/ui/title/background_day.png`（seed 75428）も所有者が承認（「承認する」）。キャラクターを含まない背景のみの承認。

### 2026-11-28 暦の案と台風イベント（所有者「進めよう」、要仕様レビュー）

- 暦（案）: `Simulation.calendar(day)`。日数から計算するのみで保存しない。1か月=7日（1週間）、12か月=1年（84日）、Day 1 = 1年目 4月（春）。季節は 3〜5月 春 / 6〜8月 夏 / 9〜11月 秋 / 12〜2月 冬。HUD の日時に「N年目 M月」を表示。
- 台風: `data/events/definitions.json` の `typhoon`。
  - 発生: 新しいトリガー `daily_independent`。既存の `daily_weighted`（候補から1件）とは別に毎日判定するため、既存イベントの頻度は変わらない。乱数ストリームを使わず「ワールドシード・日・イベントID」のハッシュで判定するので、既存の乱数状態とセーブ形式も変わらない。
  - 条件: 6〜10月、日次確率 0.01、サンドボックスでは発生しない（`noSandbox`）、クールダウン7日。
  - 効果: 来館者 50%（既存の `demand_multiplier`、全カテゴリ）。期間は仕様の 6〜12時間に対し 9時間固定（範囲抽選は未実装）。太陽光20%・屋上施設閉鎖は該当設備がランタイムに無いため未実装。
  - 演出: イベントが有効な間だけ、空の暗転・雨・街路樹の揺れを描画する（世界イベント由来の演出）。台風イベントCG（`typhoon.png`）は未生成。
- 未決: 1か月の日数、難易度の「災害ON/OFF」設定（現状はサンドボックスのみ無効）、雨・雪など通常天候。
- 追記（2026-11-28）: 台風イベントCG `assets/events/cg/typhoon.png`（既存候補 seed 75313）も所有者が承認（「承認する」）。キャラクター権利の制限（CG-08）は継続。

### 2026-11-28 暦・災害設定・通常天候の決定（所有者回答）

- 1か月の日数: 7日のまま（所有者「そのまま」）。
- 災害ON/OFF: 新しいゲームの設定「災害イベントを有効にする（台風など）」を追加（既定ON）。OFFのときだけセーブの `flags.disastersEnabled = false` を保存し、`category: "disaster"` のイベント（現状は台風）を抽選しない。既定ワールドと既存セーブは変化しない。
- 通常天候（案、所有者が案作成と実装を了承）: `data/events/definitions.json` の `rain` / `snow`。
  - 雨: 3〜11月、日次確率 0.12、6時間、クールダウン2日。
  - 雪: 12〜2月、日次確率 0.10、8時間、クールダウン2日。
  - どちらも効果なし（`effect: none`）・お知らせなし（`quiet: true`）の見た目だけのイベント。災害ではないため災害OFFでも発生し、サンドボックスでも発生する。
  - 演出: 雨は細い雨脚と薄い曇り、雪はゆっくり舞う雪と淡い色調。台風が同時に有効なら台風を優先。

### 2026-11-28 屋上施設・太陽光の追加（所有者依頼、要仕様レビュー）

- 追加施設（値は `data/spec/expansion_facilities_v03.json` / FACILITY_EXPANSION_SPEC から）:
  - 太陽光設備 `solar`: 8×1、rank4、建設費1,600万円、維持費3万円/日、工期300分、騒音5/85。
  - 屋上庭園 `roof_garden`: 12×1、rank3、公共、建設費1,000万円、維持費4万円/日、工期240分、定員80、滞在30分、電力5kW・水8。営業時間は仕様に無いため仮に 08:00〜20:00。
- 屋上専用: 施設データに任意項目 `roofOnly`（スキーマ・検証に追加、既定 false）。地上階かつ上に床の無い場所にのみ置け、置いた後はその真上に床を建てられない（`ROOF_ONLY` / `ROOF_FACILITY_BELOW`）。
- 太陽光の発電（INFRASTRUCTURE_RESILIENCE_SPEC）: 06〜18時に 150kW × sin(π×(時刻−6)/12) × 天候係数。晴1、雨0.2、台風0.2（仕様「太陽光20%」）、雪は仕様外のため曇扱い0.5。10分ごとの電力評価で供給に加算。蓄電池は未実装。
- 台風: 屋上施設（`roofOnly`）は営業しない（仕様「屋上施設閉鎖」）。
- 画像: 屋外デッキ用のプロンプトで内装2点・カード2点を生成（承認待ち）。描画では屋上デッキに屋根板・室内照明を重ねない。
- 品質確認シーン（6F / 28F）に屋上庭園と太陽光の屋上デッキを追加。
- 追記（2026-11-28）: 屋上施設の画像4点（内装 solar / roof_garden、建設カード solar / roof_garden）を所有者が承認（「承認」）。

### 2026-11-28 キャラクター権利の扱い（所有者決定）

- 所有者決定「商用しない」。本プロジェクトは非商用とし、小春六花は TOKYO6 ガイドラインの非商用（個人・同人）利用の範囲で使う。商用ライセンスは取得しない。
- これにより CG-08 の「商用リリース不可」は前提として確定。非商用での公開時も TOKYO6 ガイドライン（クレジット表記、法人・商用利用の禁止）とモデル／LoRA の規約に従う。将来商用化する場合はこの判断を見直す。記録: `assets/characters/koharu_rikka/manifest.json` の `rightsReview.ownerDecision`。

### 2026-11-28 モックアップとの残差（要仕様レビュー・所有者判断）

描画側で対応できる差分は対応済み（`docs/QUALITY_CHECK_V10.md`）。次の3点は仕様・データの変更か大きな設計変更を伴うため、未確定事項としてここに戻す。

1. **1F前の人の賑わい**（追記: 確認不要の指示に基づき案Aで実装済み。PRESENTATION_EVENT_CATALOG への正式追記は未実施）: 現在の人物はすべてシミュレーション上の人物で、飾りの人は置いていない（人口・館内人数表示と画面が食い違わないため）。
   - 案A: 到着・退館の確定イベントから、入口の手前を数秒歩く通行人を描く演出（世界結果は不変、PRESENTATION_EVENT_CATALOG に追記が必要）。
   - 案B: 人口に数えない「通行人」を背景演出として明示的に許可する。
2. **地下の駐車場・駅連絡口**: 施設データ（`data/facilities`）に存在しない。モックアップの「B2 駐車場」「B1 駅連絡口」は設計候補 `data/spec` にも正規値が無い。追加するなら施設仕様（寸法・費用・効果・需要への影響）の決定が必要。
3. **重いタワーの8倍速**: 1フレームの計算上限（8ms）でフレームは約30〜38fpsに保ち、実効速度は約3〜5倍。経路探索などの高速化（状態ハッシュ一致）は実施済み。8倍を出し切るにはシミュレーションの別スレッド化が必要だが、描画が同じ状態を読むため、状態のスナップショット化（描画用の読み取り専用コピー）を含む設計変更になる。
   - 案: 描画に必要な最小限の状態（人物位置・かご位置・施設状態）を毎フレーム複製し、計算はワーカースレッドで進める。セーブ・コマンドはフレーム境界でのみ実行。
   - 試行結果（2026-11-28、未採用）: スナップショットなしで「描画送信中（frame_pre_draw〜次フレーム開始）だけワーカーで計算し、入力・処理前に必ず合流」する方式を実装して製品版で計測。8倍速の実効速度・フレーム時間とも同期方式と差がなかった（デモ全体 5.0〜5.9倍／26〜28ms、同期8ms上限は5.6倍／24.6ms）。フレーム時間の大半はシミュレーションを読む描画コールバック（_draw）で、並行できるGPU送信部分が短いため。効果を出すには上記のスナップショット化で _draw と計算を並行させる必要がある。変更は取り消し済み。

### 2026-11-28 駐車場・地下鉄接続の実装用草案（所有者依頼「草案を作る」、承認待ち）

- 既存の設計候補に正規値がある: `data/spec/expansion_facilities_v03.json` の `parking`（12×1、rank2、建設1,200万円、維持5万円/日、工期240分、20台、1台1,200円、電力10kW・水2）と `subway_gate`（12×1、rank4、建設5,000万円、維持20万円/日、工期720分、電力40kW・水5）。挙動は HIGH_RISE_TRANSPORT_SPEC（駐車: 1台1〜3人・30〜180分・退出時課金・満車なら外部経路へ再選択／駅: 外部流入重みを変更・同じ人物を二重発生させない）と FACILITY_EXPANSION_SPEC（地下鉄接続は B1〜B5 の外部境界、駐車場は地下）。
- 実行データ形式の草案: `data/spec/parking_subway_runtime_draft_v10.json`（runtime は読まない）。仕様に数値が無く、新たに決める必要がある項目（`proposal*`）:
  1. 来客のうち車で来る割合: 案 20%（駐車場に空きがある場合のみ）。
  2. 地下鉄接続の到着重み: 案 1F入口 1.0 : 駅 0.6（開通後、新しく発生する来客・通勤者の約37.5%が駅側から入る）。
  3. 地下鉄接続の営業時間: 案 05:00〜24:00。
  4. 外部境界の判定: 案「区画の左端または右端のセルを含む」。
  5. 新しい lifecycleKind: `parking` / `gateway`（スキーマ・検証・経済・エージェントの追加実装が必要）。
- 実装範囲（承認後の Issue 案）: 施設データ2件＋スキーマ、建設条件（地下のみ／端接し）、エージェントの到着点選択と駐車滞在、経済（駐車料金）、画像（内装・カード各2、ComfyUI で生成→所有者承認）、描画（駐車場の車、駅改札と既存の地下鉄トンネルの接続）、試験（二重発生しないこと、満車時の再選択、状態ハッシュの決定性）。

- 追記（2026-11-29）: 所有者「進めてよい」により、上記5項目の案の値で実装（`data/facilities/parking.json` / `subway_gate.json`）。lifecycleKind は新設せず `public`（カテゴリ public）とし、任意項目 `arrivalPoint` / `undergroundOnly` / `lotEdge` で挙動を指定。試験 ARR-01（建設条件・到着点・駐車料金・再現性）。施設の無い既存ワールドは状態ハッシュ完全一致。相乗り（1台1〜3人・1区画・1台分課金）も実装済み（2026-11-29）。画像4点（内装・カード）は所有者が承認（2026-11-29「承認」）。

### 2026-11-29 重いタワーの8倍速（構成変更が必要、所有者判断待ち）

- 現状（製品版）: 28Fタワーで1ステップ約2.3ms（エディタ計測、歩行0.57・イベント0.46・混雑解消判定0.42・EV待ち0.37ms ほか分散）。8倍速を出し切るには約1.0ms/ステップ（約2.3倍の高速化）が必要。状態ハッシュを変えない小さな最適化は1件あたり10〜20%程度で、これだけでは届かない見込み。
- 選択肢: (1) シミュレーションの重い部分を C# または GDExtension（C++）へ移植（ビルド環境の追加を伴う）、(2) 描画用スナップショット方式（複製コストのため効果不確実）、(3) 現状維持（実効約3〜5.6倍・30〜40fps）。
- 決定（2026-11-29、所有者「現状維持」）: 構成変更（C#/C++移植・スナップショット方式）は行わない。重いタワーの8倍速は実効約3〜5.6倍・30〜40fpsを仕様上の挙動とする。以後は状態ハッシュを変えない小さな高速化のみ（choose_facility の候補キャッシュで200F 3日目 1714→1562µs/ステップ）。

### VC-16 ホテル運営の暫定解釈（2026-11-30、要オーナー確認）
- リネン供給: 仕様は、リネン室も物流もない段階のリネンの出所を定めていない。暫定で、各清掃施設が 00:00 に「1日の清掃上限」と同数の洗濯済みセットを供給する（清掃室 12、リネン室 40）。開始時に消費し、汚れたセットは 00:00 に破棄する。物流（VC-19）導入時に搬送へ置き換える。
- HotelGroup: 手動関連付けの UI は未実装。暫定で、建物内の全客室・全ホテルロビー・全清掃施設を 1 グループとして扱う。
- 泊料金の計上時刻: 00:00 の日締め（close_day）の後に計上する。前泊分は新しい日の台帳に入る。
- 予約確率の魅力: 仕様の加重式（客室評価・価格・交通・観光）ではなく、既存の `economy.attraction` を使う。観光魅力は未実装。
- 宿泊客の朝食・観光・夕食の外出は未実装。チェックインからチェックアウトまで客室に滞在する。
