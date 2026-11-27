# モックアップ管理仕様 v0.1

状態: v0.1のコンセプト候補10枚をGitHubに登録済み。正式UI/画風としては未承認。実装仕様は docs/SPEC_INDEX.md を優先し、生成画像中の数値・文字・施設寸法をそのまま実装しない。

## 配置予定
```text
mockups/
  README.md
  v0.1/
    01_title.png
    02_main_day.png
    03_main_night.png
    04_completed_tower.png
    05_elevator_management.png
    06_construction.png
    07_analysis_combined.png
    08_event_hotel_opening.png
    09_construction_alternative.png
    10_overview_sheet.png
```
独立した経営分析画面および施設内装アセット基準画像は追加制作対象。全体シートのアセット欄は企画参考に限定する。

登録した10枚の転送元ZIP・各PNGのSHA-256とバイト数は [v0.1 manifest](v0.1/manifest.json) に記録する。ユーザー提供ZIPとリポジトリ内PNGを照合し、10枚すべて一致を確認済み。

## 採用方針
- 高精細な正面断面、濃紺のゲームUI、明るい施設内装、動く人物、EVシャフト。
- 昼夜で同一のビル配置・カメラ・UIを保持し、背景・照明だけを変える。
- メイン画面では建物を主役にし、操作パネルを折り畳み可能にする。
- 施設の寸法、金額、時刻、人口、停止階、ランク、メニューは正式仕様に従う。生成画像の表記の誤りやUIの配置差を正式仕様としない。
- 実在ブランドのロゴ、生成画像の不要なエンジン表示、文字化け、階数飛びを最終実装へ流用しない。
- キャラクターの氏名・衣装は未決定。

## スクリーンショット比較
各目標画像に対応する実装スクリーンショットを同一解像度、カメラ、ビル構造、時間帯、UIモードで取得し、比較用ディレクトリ screenshots/ に配置する。
比較項目: 画面構成、建物表示面積、施設の床線、人物のスケール、EV位置と停止階、昼夜差分、フォントと可読性、主要操作ボタン、情報の正確性、UI重なり、描画性能。
差異は「仕様に基づく意図的変更」「未実装」「品質不足」「生成画像側の誤り」に分類する。
P0: 仕様逸脱・操作不能・文字切れ・重複、P1: 視認性・主要構図、P2: 装飾・細部。
画像一致だけで機能の合格としない。受入試験は docs/ROADMAP.md および docs/IMPLEMENTATION_CONTRACT.md を参照する。

## アセット制作ゲート
施設素材はモックアップ画像を切り出すのではなく、docs/ASSET_PRODUCTION_SPEC.md に沿って個別生成・加工。人物なしの内装背景、前景、夜差分、足アンカー、入口座標、寸法、ライセンスを検査する。

### VC-12施設候補

画風の確認用として [ChatGPT ImageGen候補 v1](art_candidates/vc12_chatgpt_v1/README.md) を追加した。施設・床・階段・EVにはLoRAを使っていない。候補画像と生成ID・対象寸法・権利確認状態は同ディレクトリに記録する。これは正規施設アセットではなく、寸法加工、入口/床アンカー検査、3×3接続確認、レイヤー分離、配布条件確認が未完了である。

施設画像生成にはChatGPT ImageGenを使う。旧ComfyUI/Qwen Image施設生成経路は中止した。人物は別のComfyUI/AnimaキャラクターLoRA作業として扱い、施設画像へ人物を焼き込まない。

家具表現の追加比較用に `art_candidates/vc12_method_a_v1/flat_facility_candidates/` を追加した。5施設の一括比較は [contact sheet](art_candidates/vc12_method_a_v1/flat_facility_candidates/flat_facility_candidates_contact_sheet.png)、同種連結/異種連結/3階積層の候補は [3×3 review](art_candidates/vc12_method_a_v1/flat_facility_candidates/grid_review/same_mixed_three_floor_3x3.png)、小春六花歩行候補を重ねた表示確認は [character integration review](art_candidates/vc12_method_a_v1/flat_facility_candidates/character_walk_integration_v7/character_3x3_integration_review.png)。再生成は `build_candidate_preview.py`、`build_contact_sheet.py`、`build_candidate_grid_review.py` と `character_walk_candidate_v4/build_integration_review.py` を使う。既存固定SVGシェルへ、ChatGPT ImageGen（施設LoRAなし）で新規生成したオフィス/アパート/コンビニ/カフェ家具候補を合成し、元の家具シートとの比較画像・生成prompt・SHA-256・alpha統計をmanifestへ記録する。候補alphaの静的投影では入口予約帯、ドア枠、床の占有が0pxで、正規施設寸法/入口anchorとも一致する。ロビーFlat 2D候補と合わせて5施設の候補比較を参照できる。いずれも生成候補であり、画風承認、ゲーム画面受入、配布権利確認、runtime登録は未完了。正規施設定義や寸法値の根拠にはしない。

2026-11-27更新: 所有者の指示により、施設画風の方向（正面フラット2D）と生成方式（ChatGPT ImageGen、施設LoRAなし）は確定した。候補画像の個別受入は未完了。ART-08の参考として、5施設に家具前景を加えた[遮蔽候補シート](art_candidates/vc12_method_a_v1/flat_facility_candidates/foreground_occlusion_review/five_facility_foreground_occlusion_review.png)と[manifest](art_candidates/vc12_method_a_v1/flat_facility_candidates/foreground_occlusion_review/manifest.json)を追加した。再生成は `build_foreground_occlusion_grid_review.py`。5例ともキャラクターalphaとの重なりを作り、入口予約帯と床線への交差は0px。Godot 4.7.2の[renderer capture](screenshots/vc12_foreground_occlusion_godot_1920x1080.png)では、左側が現行契約（全家具bg・歩行者前面）、右側が水平分割の前景候補となる。再生成は `tools/capture_vc12_foreground_occlusion_godot.gd` を非headlessで実行する。マスクは候補のため、家具割当て/切断線の承認、座り人物、runtime遮蔽、データ契約、配布権利を示さず、VC-12/ART-08も未受入。

Godotの2Dテクスチャ描画で100/50/25%表示を比較する [scale review capture](screenshots/vc12_flat_candidates_godot_1920x1080.png) と [manifest](screenshots/vc12_flat_candidates_godot_1920x1080_manifest.json) を追加した。capture script は `tools/capture_vc12_flat_candidate_review.gd`。これは候補画像だけを使う独立レビュー画面であり、メインゲーム画面でのズーム、人物遮蔽、昼夜/閉店差分、画風承認、配布権利を受け入れた証拠ではない。

着席姿勢レビューとして[ComfyUI候補の比較シート](art_candidates/vc12_method_a_v1/character_sit_candidate_v2/sit_pose_versions_review.png)と、オフィス家具へ重ねた[Godot capture](art_candidates/vc12_method_a_v1/character_sit_candidate_v2/sit_pose_office_godot_1920x1080.png)/[manifest](art_candidates/vc12_method_a_v1/character_sit_candidate_v2/sit_pose_office_godot_manifest.json)を追加した。v1は深いしゃがみに見えるため不採用、v2は単一フレームの姿勢候補。再生成は `art_candidates/vc12_method_a_v1/generate_koharu_seated_candidate.py`、renderer captureは `../tools/capture_vc12_sit_pose_candidate_godot.gd`。sit/rest 4フレーム、椅子前景mask、状態連携、Koharu/LoRA配布権利を確認しておらず、runtimeへ登録していない。

4フレームのsit/rest候補は、独立seedで胴体幅の揺れが残ったv1と、同seed/同promptでpose guideだけを変えたv2を比較できる。v2の[Godotオフィス合成capture](art_candidates/vc12_method_a_v1/character_sit_loop_candidate_v2/sit_loop_office_godot_1920x1080.png)、[GIF](art_candidates/vc12_method_a_v1/character_sit_loop_candidate_v2/sit_right_preview_4f.gif)、[manifest](art_candidates/vc12_method_a_v1/character_sit_loop_candidate_v2/manifest.json)を追加した。96×96、4fpsでalpha bboxは全フレーム一致するが、動作は小さく、同一性/ループ品質、椅子前景mask、Using状態連携、権利は未受入。再生成は `python mockups/art_candidates/vc12_method_a_v1/generate_koharu_sit_loop_candidate.py --output mockups/art_candidates/vc12_method_a_v1/character_sit_loop_candidate_v2 --same-seed`、captureは `../tools/capture_vc12_sit_loop_candidate_godot.gd`。

2026-11-27追記: ロビー家具Flat 2D候補v2を[候補PNG](art_candidates/vc12_method_a_v1/lobby_flat_candidate_v2/lobby_flat_candidate_v2.png)、[オフライン比較](art_candidates/vc12_method_a_v1/lobby_flat_candidate_v2/lobby_flat_candidates_v1_v2_comparison.png)、[Godot 2D比較capture](art_candidates/vc12_method_a_v1/lobby_flat_candidate_v2/lobby_flat_candidates_v1_v2_godot_1920x720.png)、[Godot capture manifest](art_candidates/vc12_method_a_v1/lobby_flat_candidate_v2/godot_capture_manifest.json)に追加した。ChatGPT ImageGenで透過シートを新規生成し、既存ロビーシェルへカウンター/ソファ/観葉植物の3グループを再配置。512×160、床線y=144、入口アンカー(64,144)を維持し、投影家具alphaの入口予約帯・床占有は0px。オフライン再配置は `build_lobby_flat_candidate_v2_preview.py`、Godot 4.7.2での同倍率比較は `tools/capture_vc12_lobby_flat_v2_godot.gd`。施設LoRAなしの比較候補であり、個別品質・意味的mask・権利・runtime採用は未承認。

同じv2を既存3階×3室fixtureへ差し替えた[3×3 Godot capture](art_candidates/vc12_method_a_v1/lobby_flat_candidate_v2/grid_3x3_godot_1920x1080.png)と[manifest](art_candidates/vc12_method_a_v1/lobby_flat_candidate_v2/grid_3x3_godot_manifest.json)を追加した。`tools/capture_vc12_flat_grid_review.gd --lobby-flat-v2` はv2ロビーを使い、同種/異種接続・3階積層、100/50%倍率を表示。共有壁816pxと床線42pxは定義色に一致。家具絵がv1と異なるため旧grid全画素一致比較は適用せず、継ぎ目検査だけを行う。ゲーム本編の経路/衝突、人物遮蔽、権利、候補承認ではない。

同種3連結/異種3連結/3階積層を個別施設テクスチャからGodotで再描画した [3×3 Godot capture](screenshots/vc12_flat_candidate_grid_godot_1920x1080.png) と [manifest](screenshots/vc12_flat_candidate_grid_godot_1920x1080_manifest.json) も追加した。`tools/capture_vc12_flat_grid_review.gd` は既存レビューmanifestの配置座標とruntime定義寸法を使い、100%/50%で表示する。100%の共有壁816pxと床線42pxは基準色に一致した。レンダラー出力とPillow合成画像の全体比較では最大1/255の丸め差があり、これは候補のruntime接続や受入を示さない。

昼/夜レイヤーをGodotで並べた [day/night capture](screenshots/vc12_day_night_layers_godot_1920x1080.png) と [manifest](screenshots/vc12_day_night_layers_godot_1920x1080_manifest.json) を追加した。`tools/capture_vc12_day_night_layer_review.gd` は代表5施設の同一 `bg` を昼側と夜側に使い、夜側だけ冷色調シェーダーと既存の暖色窓マスクを重ねる。これは候補レイヤーの描画確認であり、ゲーム時刻に連動するruntime切替、画風承認、配布権利確認、ART-07/VC-12受入を示さない。

候補施設画像をGodotのメイン画面描画へ一時的に差し込む [actual viewport capture](screenshots/vc12_main_view_candidate_art_1280x720.png) と [manifest](screenshots/vc12_main_view_candidate_art_1280x720_manifest.json) を追加した。`tools/capture_vc12_main_view_candidate_art.gd` は5施設を2階へ配置し、`src/ui/main.gd` は起動引数 `--vc12-art-preview` がある場合だけ `mockups/` 内の候補PNGを描画する。通常起動とruntime asset registryは変わらない。現行の枠へ合わせると横縮尺0.1875、縦縮尺0.325で、画像の縦横比が変わる。このcaptureは座標・画風のレビュー用で、最終描画倍率、人物/前景遮蔽、昼夜差分、権利承認、VC-12受入は未確認。

倍率と階高の関係を比べるため、同じ新規ゲームfixtureから縦横比維持版（[capture](screenshots/vc12_main_view_candidate_art_preserve_aspect_1280x720.png)、[manifest](screenshots/vc12_main_view_candidate_art_preserve_aspect_1280x720_manifest.json)）と床間隔整合版（[capture](screenshots/vc12_main_view_candidate_art_match_floor_scale_1280x720.png)、[manifest](screenshots/vc12_main_view_candidate_art_match_floor_scale_1280x720_manifest.json)）を追加した。3方式を並べた[比較画像](screenshots/vc12_scale_mapping_comparison_1920x580.png)と[manifest](screenshots/vc12_scale_mapping_comparison_1920x580_manifest.json)もある。床間隔整合版は、仕様寸法128px/セル・160px/階と画面24px/セルから算出した30px/階・床帯3pxを候補表示時だけ使った。すべて同じメイン画面描画callbackを使い、レビュー用captureでは管理・状況ウィンドウを隠してワールド領域を撮影する。通常起動は当初64px/階・12px床帯だったが、後の比較レビュー後に所有者が30px/階・3px床帯を選択した。旧runtime基準は比較用に保持する。画風・権利・その他のアート受入は別ゲートである。

床・階段・EV・人物を加えた[実ゲーム統合プレビュー](screenshots/vc12_main_view_candidate_art_components_1280x720.png)と[manifest](screenshots/vc12_main_view_candidate_art_components_1280x720_manifest.json)も追加した。`--vc12-art-preview-components` は2階分の床と実Sim commandで配置した階段/EVを、床スラブ・階段・EVシャフト背景・開閉扉・かごの候補画像で描画し、Anima/Koharu歩行候補の1フレームを足アンカー確認用のrender-only見本として置く。素材はすべて `mockups/` から読み込み、通常起動のruntime registryや論理人口を変えない。スクリーンショットで構造レイヤーと床アンカーの重なりを目視できるが、人物はSim上の移動者ではなくrender-only見本であり、歩行再生・乗降・動的遮蔽・画風/権利承認・正式受入は未完了。

歩行候補の8フレームを10fpsで実ゲーム描画callbackから個別に採取した[ゲーム描画シーケンス](screenshots/vc12_character_walk_candidate_v7_game_render_sequence_760x427.png)と[manifest](screenshots/vc12_character_walk_candidate_v7_game_render_sequence_760x427_manifest.json)を追加した。`--vc12-art-preview-walk-sequence` は候補素材をレビュー時だけ読み込み、時刻を100msずつ進めた各画面から人物位置を64×64pxで切り出し、2倍表示の4×2シートにする。出力は760×427px。目視ではフレームごとのポーズ差と床線上の足元を確認した。候補人物はSim entityではなく、移動ロジック、歩行ループ品質、乗降、動的遮蔽、画風/権利承認、runtime登録、VC-12正式受入を示さない。

代表5施設を同じメインゲーム描画へ3階×3室で配置した[3×3候補capture](screenshots/vc12_main_view_candidate_art_3x3_1280x720.png)と[manifest](screenshots/vc12_main_view_candidate_art_3x3_1280x720_manifest.json)を追加した。`--vc12-art-preview-3x3` は正規 `BuildFloor`/`BuildElevator`/`BuildStairs`/`PlaceFacility` commandで床・EV・階段・9配置を構成し、30px/階・床帯3pxの承認済みruntime座標で撮影する。実Simでは同一x位置に上下連続する階段区間が`OCCUPIED`となるため、上段階段は隣セルx=23へずらした。画面は3×3の構造配置と候補画像の接続位置を目視する材料で、連続した階段表現、経路受入、画風/権利承認を示さない。

同じfixtureを以前の64px/階でも撮影する`--vc12-art-preview-3x3-64px-baseline`を加え、承認済み30px runtimeと64px旧表示を同一ワールド領域で並べた[Godot描画比較](screenshots/vc12_main_view_candidate_art_3x3_scale_comparison_1584x674.png)と[manifest](screenshots/vc12_main_view_candidate_art_3x3_scale_comparison_1584x674_manifest.json)を生成した。64px画像は[旧runtime基準capture](screenshots/vc12_main_view_candidate_art_3x3_legacy_64px_floor_scale_1280x720.png)と[manifest](screenshots/vc12_main_view_candidate_art_3x3_legacy_64px_floor_scale_1280x720_manifest.json)として保持する。各元画像は1280×720、比較パネルは同一ワールド領域を無拡大で切り出す。これは承認判断の記録であり、候補アート採用・ゲームプレイ評価・3×3経路受入を示さない。再生成は `build_game_grid_scale_comparison.py`。

実Simの1F→10F運行中、目的階で降車dwellの`Riding`人物へidle候補を表示した[4フレーム接触シート](screenshots/vc12_character_riding_idle_actual_sim_sequence_344x344.png)と[manifest](screenshots/vc12_character_riding_idle_actual_sim_sequence_344x344_manifest.json)を追加した。`tools/capture_vc12_elevator_ui_motion.gd -- --vc12-art-preview-rider-integration` がゲームのmain rendererから250ms刻みで採取し、同じSim時刻で人物を非表示にしたcropとの差47 pixels、4フレームの異なるSHA-256を記録する。seed 314159の実Simでの降車dwell確認に限り、キャラクター素材は候補のまま。乗車開始、最終前景mask、LOD/画風/権利受入、runtime登録を示さない。

seed 314159の実Simが生成したfloor1の`Walking` visitorへ、候補walk sheetを表示する[4フレーム接触シート](screenshots/vc12_character_walk_actual_sim_sequence_344x344.png)と[manifest](screenshots/vc12_character_walk_actual_sim_sequence_344x344_manifest.json)を追加。再生成コマンドは `Godot --path . --rendering-method gl_compatibility --rendering-driver opengl3 --script res://tools/capture_vc12_elevator_ui_motion.gd -- --vc12-art-preview-walk-integration`。0/100/200/300msのgame-time補間を10fpsシート再生へ接続し、人物描画あり/なしの画像差から人物bboxを検出する。出力/入力シートSHAと4 crop hashをmanifestで照合。通常表示の歩行座標補間コードも同じ`WALK_CELLS_PER_SEC`関数を使う。候補アニメのゲーム連携技術確認であり、全アニメ品質/足アンカー、画風/権利受入やruntime素材登録ではない。

ロビーFlat 2D v2を正規Sim配置の3階×3室へ差し込み、GodotメインUIで撮影した[候補capture](art_candidates/vc12_method_a_v1/lobby_flat_candidate_v2/main_view_3x3_1280x720.png)と[manifest](art_candidates/vc12_method_a_v1/lobby_flat_candidate_v2/main_view_3x3_1280x720_manifest.json)を追加した。再生成は `Godot --path . --script res://tools/capture_vc12_main_view_candidate_art.gd -- --vc12-art-preview-3x3-lobby-v2`。manifestに入力画像hash、配置、30px/階・3px床帯を記録する。これはレビュー専用でruntime登録しない。実画面capture中に地面帯がUI外へはみ出す問題を修正し、再captureでワールド表示領域内に収まることを確認した。再生成先が汎用のfloor-scale captureへ上書きされる不整合も修正し、説明どおりの専用パスへ出力する。

同じ3×3レビューcaptureで施設9配置すべての論理入口からビル入口までの到達性を実Sim交通グラフで確認するよう拡張した。完成待ちのcapture専用Sim内で階段/EV connectorだけを一時的にOperating扱いにし、9/9入口が到達可能であることとroute costをmanifestへ記録する。このoverrideは保存や通常ゲームへ反映しない。これは接続グラフの限定確認であり、工事完了時刻、稼働状態、人物移動、画風/権利承認を示さない。

代表5施設の[現行方式A/Flat候補contact sheet](art_candidates/vc12_method_a_v1/flat_facility_candidates/flat_facility_candidates_contact_sheet.png)を更新し、ロビーFlat v2、office/apartment/convenience/cafe v1を並べた。再生成は `python mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/build_contact_sheet.py`。施設定義に基づく寸法、入口/床アンカー、原画像・previewのSHA-256と、Godotメイン画面3×3 captureを [candidate bundle](art_candidates/vc12_method_a_v1/representative_facility_candidate_bundle.json) に集約し、`python tools/build_vc12_candidate_bundle.py` で照合できる。captureは9配置すべての画像パス/hash、30px/階・床帯3px、各論理入口の実Sim到達性を照合する。さらに `entry_clearance_review.json` と結び、5施設の18活動位置が静的なfacility-spec歩行グラフで到達可能なこと、入口予約帯に家具alphaが0pxであることを記録する。5施設/9配置のファイル・幾何検査、9/9入口のruntime graph到達、18/18活動位置の静的graph到達はPASS。活動位置はruntime pathfindingで検証しておらず、入口接続確認もcapture専用Simで交通設備を一時稼働扱いにした限定確認である。工事進行、内部歩行、稼働運営の受入ではない。各画像の所有者承認、LoRAを使わない生成履歴以外の権利判断、意味的なfg mask、runtime採用は未完了で、レビュー専用候補のまま。

### ART-09 人物LODレビュー（2026-11-27）
メインゲームUIで人物を遠景集約する表示専用LODを追加した。0.35倍以下は3セル区間ごとの密度マーカー、通常倍率は従来の個別描画。実ゲームcaptureの[近景1.0](screenshots/vc12_lod_individual_1280x720.png) / [遠景0.25](screenshots/vc12_lod_aggregated_1280x720.png) と[manifest](screenshots/vc12_lod_review_manifest.json)を参照。48 synthetic actorsを使った限定テストは表示集約48→8、同一床・同一区間へ配置したゲームcaptureは48→2、いずれも人数・状態・位置を維持。限定テストは3/3 PASS。正式キャラクター素材や30,000人性能、全ズーム受入は確認しておらず、runtimeの正式画像も変更していない。

### ART-06 EV運行・着床扉の画面確認（2026-11-27）
標準ゲーム画面のEVに各階扉を追加し、`Opening`/`Boarding`中の着床階だけ開く簡易表示にした。実Simで客1名を1Fから10Fへ運び、出発・途中・着床開扉・閉扉を描いた[Godot画面キャプチャ](screenshots/vc12_elevator_ui_motion_4state.png)と[状態/位置manifest](screenshots/vc12_elevator_ui_motion_4state_manifest.json)を追加。car indexは0→4.84→9、対応する扉状態を目視確認。`art_06_runtime_car_interpolation` は2/2 PASS。正式EV素材、階段動作、配布品質は未受入。

### ART-07 通常ゲーム画面の昼夜比較（2026-11-27）
通常ゲーム画面で同じ代表5施設配置を昼12:00/夜22:00に描画した[昼画像](screenshots/vc12_runtime_day_1280x720.png)と[夜画像](screenshots/vc12_runtime_night_1280x720.png)、[world比較](screenshots/vc12_runtime_day_night_world_compare.png)、[manifest](screenshots/vc12_runtime_day_night_manifest.json)を追加。初回captureが明らかにした30px/階の窓配置不具合を直し、同じSimulation構造/床線で暖色窓3,351pxが現れることを検査。プレースホルダーの時刻連動表示のみを確認し、候補/正式アート、night mask、画風/権利、夜間視認性は未受入。

### ART-03/09 低倍率LOD歩行補間
同一seed・同一actor状態・同一zoom0.25でSim step先頭/500ms経過時を撮影した[遠景step先頭](screenshots/vc12_lod_aggregated_1280x720.png)、[遠景半step](screenshots/vc12_lod_aggregated_half_step_1280x720.png)、[5倍拡大比較](screenshots/vc12_lod_walk_interpolation_detail_640x200.png)、[capture manifest](screenshots/vc12_lod_review_manifest.json)を追加。別binのvisitor markerは33.0から33.175セルへ進み、人物cropで隣接2画素の移動を確認した。これはrender-only walk legによるLOD表示検査で、正式アニメ品質/権利、全倍率、30,000人性能を示さない。

### ART-08 前景遮蔽候補のゲーム画面確認（2026-11-27）
main UI限定モード `--vc12-art-preview-foreground-occlusion` は通常家具描画のbaselineと、背景分割→render-only actor→前景候補の重ね描画を同じSim状態で出力する。5施設・5 actorの比較は[baseline](screenshots/vc12_main_view_foreground_occlusion_baseline_1280x720.png)、[前景候補](screenshots/vc12_main_view_foreground_occlusion_1280x720.png)、[拡大比較](screenshots/vc12_main_view_foreground_occlusion_detail_1532x432.png)、[manifest](screenshots/vc12_main_view_foreground_occlusion_1280x720_manifest.json)。限定実行: `Godot --path . --rendering-method gl_compatibility --rendering-driver opengl3 --script res://tools/capture_vc12_main_view_candidate_art.gd -- --vc12-art-preview-foreground-occlusion`。素材は `art_candidates/vc12_method_a_v1/flat_facility_candidates/foreground_occlusion_review/` 内の審査候補で、PNG寸法/hashをmanifestに記録する。前景は水平家具分割で意味的mask未承認、actorはSim route actorでない。権利/画風/正式配置/runtime registry/ART-08受入を示さず、通常ゲーム起動では読み込まない。
v0.9の表示/カメラ検討用に[6階メイン画面capture](screenshots/vc12_main_view_candidate_art_six_floor_1280x720.png)と[manifest](screenshots/vc12_main_view_candidate_art_six_floor_1280x720_manifest.json)を追加した。再生成は `Godot --path . --rendering-method gl_compatibility --rendering-driver opengl3 --script res://tools/capture_vc12_main_view_candidate_art.gd -- --vc12-art-preview-six-floor`。6階床、6停止EV、5区間階段、ChatGPT ImageGen/no-LoRAの6種7配置、Anima/Koharu歩行候補のrender-only表示を含み、通常runtime registryには登録しない。power候補のv2再生成は `python mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/power_candidate_v1/build_power_candidate_v1.py --v2`。既存5候補を絵柄参照、power v1を設備内容参照とし、正規 `data/facilities/power.json` から512×160px、入口アンカー(64,144)、床線y=144を照合する。[v1/v2同寸法比較](art_candidates/vc12_method_a_v1/flat_facility_candidates/power_candidate_v1/power_flat_candidate_v1_v2_comparison.png)と[manifest](art_candidates/vc12_method_a_v1/flat_facility_candidates/power_candidate_v1/manifest_comparison.json)を再生成するコマンドは `python mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/power_candidate_v1/build_power_candidate_comparison.py`。v2はより単純な色面になったが、個別画像・画風統一・権利・承認は未完了。world viewport 1280×618pxに対して6階表示は360px（58.3%）で、v0.9の60–85%目標に届かない。候補承認、権利、実運行/人口、LOD、VC-12受入を示すcaptureではない。

v0.9 S2構成を反映した[6階capture](screenshots/vc12_main_view_candidate_art_s2_1280x720.png)と[manifest](screenshots/vc12_main_view_candidate_art_s2_1280x720_manifest.json)も追加した。再生成は同じGodot capture toolに `--vc12-art-preview-six-floor-s2` を渡す。1Fロビー入口、2Fオフィス/電力、3Fオフィス、4Fカフェ、5Fオフィス、6F住宅、6停止EV、5区間階段を表示する。これはcandidate artの静的レイアウトfixtureであり、シナリオ/セーブ、工事完了、人口/入居/運行の受入ではない。Koharu人物はrender-only、候補アート・権利承認は未完了。viewport占有率は58.3%でv0.9目標60–85%に届かない。

### 電源室候補v2/v3の同一ゲーム画面比較（2026-11-28）
候補v3を6階レビューfixtureのゲーム描画callbackに一時差し込み、[v3 capture](screenshots/vc12_main_view_candidate_art_power_v3_six_floor_1280x720.png)と[manifest](screenshots/vc12_main_view_candidate_art_power_v3_six_floor_1280x720_manifest.json)を追加した。再生成はGodot captureに `--vc12-art-preview-six-floor --vc12-art-preview-power-v3` を渡す。v3差替えはこのcapture内の候補テクスチャだけに行い、通常runtime registryは変更しない。

[v2/v3ゲーム画面比較](art_candidates/vc12_method_a_v1/flat_facility_candidates/power_candidate_v1/power_candidate_v2_v3_game_view_comparison.png)と[manifest](art_candidates/vc12_method_a_v1/flat_facility_candidates/power_candidate_v1/manifest_game_view_comparison.json)は `python mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/power_candidate_v1/build_power_candidate_game_view_comparison.py` で再生成する。同じseed/time、建物配置、カメラ、30px/階・床帯3px・zoom2で比較し、差分6,741画素は電源室の範囲(596,429)-(749,479)内に収まることを照合した。これは画像候補のゲーム画面レビューで、画風・配布権利・runtime採用・VC-12受入を承認するものではない。

### 電源室候補v4/v5の画風再試行（2026-11-28）
v3に陰影が残ったため、ChatGPT ImageGenでv4を設備画像から再編集し、v5では既存施設候補の画風参照も加えた。再生成は `python mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/power_candidate_v1/build_power_candidate_v1.py --v4` または `--v5`。5版同寸法比較は `build_power_candidate_v1_v2_v3_v4_v5_comparison.py`、正規データ由来の512×160px・入口アンカー(64,144)・床線y=144を記録する。v5の6階ゲームcaptureは `Godot --path . --rendering-method gl_compatibility --rendering-driver opengl3 --script res://tools/capture_vc12_main_view_candidate_art.gd -- --vc12-art-preview-six-floor --vc12-art-preview-power-v5`。再現可能な[v3/v5同一ゲーム画面比較](art_candidates/vc12_method_a_v1/flat_facility_candidates/power_candidate_v1/power_candidate_v3_v5_game_view_comparison.png)は `build_power_candidate_v3_v4_game_view_comparison.py --candidate-version=v5` で作成する。両候補とも主な機器構図と寸法検査を保ち、v5との差分6,077画素は電源室領域内に限定された。一方、native比較では陰影/色調差がまだ見え、既存家具候補と同じ完全なフラット塗りとは確認できない。v4/v5、権利、画風、runtime採用は候補レビューのみで、VC-12の画風受入を示さない。

### 電力室候補v6/v7の構図訂正（2026-11-28）
v6は既存施設候補を画風参照に新規生成したが、右側キャビネットが指示より1区画多かった。v7では右側だけを編集して3区画に揃えた。再生成は `build_power_candidate_v1.py --v6` / `--v7`。7版同寸法の[native比較](art_candidates/vc12_method_a_v1/flat_facility_candidates/power_candidate_v1/power_flat_candidate_v1_to_v7_comparison.png)は `build_power_candidate_v1_to_v7_comparison.py`。v7の実ゲーム画面は `Godot --path . --rendering-method gl_compatibility --rendering-driver opengl3 --script res://tools/capture_vc12_main_view_candidate_art.gd -- --vc12-art-preview-six-floor --vc12-art-preview-power-v7`、[v3/v7の同一ゲーム画面比較](art_candidates/vc12_method_a_v1/flat_facility_candidates/power_candidate_v1/power_candidate_v3_v7_game_view_comparison.png)は `build_power_candidate_v3_v4_game_view_comparison.py --candidate-version=v7` で再現する。v7差分6,161画素は電源室領域(596,429)-(749,479)に限定。512×160px、入口アンカー(64,144)、床線y=144を再照合した。v6は区画数差あり、v7も微細描画と既存候補との線幅/陰影の一致は未承認。どちらも候補でありruntime未登録、権利/画風/品質/owner acceptanceは未完了。

### 電力室フラット簡略候補v8（2026-11-28）
v7の内部線と立体的な陰影を減らす目的で、ChatGPT ImageGen（施設LoRAなし）から設備レイヤーを新規生成し、固定の壁・入口・床へ合成した。出力は512×160px、入口アンカー(64,144)、床線y=144。設備は左右3区画、中央変圧器、上部バスバーと3本の碍子を目視確認。native比較は[v7/v8](art_candidates/vc12_method_a_v1/flat_facility_candidates/power_candidate_v1/power_flat_candidate_v7_v8_comparison.png)、再生成は `build_power_candidate_v1.py --version=v8` と `build_power_candidate_v7_v8_comparison.py`。v8は内部描写を簡略化する一方、設備cropの表示高はv7の124pxから106pxへ小さくなり、陰影と輪郭の太さも残る。画風一致・表示倍率・権利は未受入。candidate-onlyでruntime登録していない。

### 電力室比率調整候補v9（2026-11-28）
v8の設備表示高が106pxと小さかったため、設備内容とoffice Flat 2Dの画風を別々に参照し、縦横比を約3.3:1に指定して新規生成した。固定シェル合成後は512×160px、入口アンカー(64,144)、床線y=144。設備cropは408×122pxで、v7の408×124pxに近づいた。3区画×左右、中央変圧器、3碍子を維持。native比較は[v7/v8/v9](art_candidates/vc12_method_a_v1/flat_facility_candidates/power_candidate_v1/power_flat_candidate_v7_v9_comparison.png)、再生成は `build_power_candidate_v1.py --version=v9` と `build_power_candidate_v7_v9_comparison.py`。

Godot 4.7.2 Compatibilityの通常main UIへv9をreview-only差替えした[6階capture](screenshots/vc12_main_view_candidate_art_power_v9_six_floor_1280x720.png)と[manifest](screenshots/vc12_main_view_candidate_art_power_v9_six_floor_1280x720_manifest.json)を追加。30px/階・3px床帯、ズーム2、seed 314159、runtime registry不変を記録した。[v3/v9同条件ゲーム画面比較](art_candidates/vc12_method_a_v1/flat_facility_candidates/power_candidate_v1/power_candidate_v3_v9_game_view_comparison.png)は6,893画素が変化し、そのbbox (596,429)-(749,479) は電力室範囲内に限定される。再生成前に `Godot --headless --editor --path . --import --quit` で初回画像importを実施し、その後のcaptureログに読み込みエラーがないことを確認した。実ゲーム描画での縮小表示位置を確認したが、画風一致・縮小可読性・権利の受入を意味しない。候補のみでruntime登録していない。
