# VC-12 方法A レイアウト試作

状態: 固定構造と家具画像を合わせたレビュー候補。正規ランタイム素材ではない。

## 出力

`build_previews.py` が5施設分のSVG/PNGプレビューを作る。SVGには固定寸法の外壁・窓・入口・床と家具シートの配置を記録し、PNGはそのSVGを同じ寸法で描画した確認用画像。
再生成にはローカルPythonのPillowとCairoSVGを使う。ゲーム実行時には依存しない。

|施設|出力寸法|床線|入口アンカー|家具出典|
|---|---:|---:|---:|---|
|lobby|512×160|y=144|x=64, y=144|`lobby_furniture_sheet.png`|
|office|768×160|y=144|x=64, y=144|`office_furniture_sheet.png`|
|apartment|640×160|y=144|x=64, y=144|`apartment_furniture_sheet.png`|
|convenience|512×160|y=144|x=64, y=144|`convenience_furniture_sheet.png`|
|cafe|640×160|y=144|x=64, y=144|`cafe_furniture_sheet.png`|

寸法と配置は `method_a_manifest.json` に記録される。家具は原画像の矩形をSVGクリップし、等方縮尺で配置する。生成シートの原画像は加工せず保持する。

## 生成元

- lobby: `C:/Users/yuuna/.codex/generated_images/01a21280-a9a4-72b0-8f91-3a0003aa768a/exec-382aaa4a-de2d-4ea5-8baa-bdd640a5beb5.png`
- apartment: `C:/Users/yuuna/.codex/generated_images/01a21280-a9a4-72b0-8f91-3a0003aa768a/exec-b63d8bde-5769-4a47-a70e-f4e0adf77eb6.png`
- convenience: `C:/Users/yuuna/.codex/generated_images/01a21280-a9a4-72b0-8f91-3a0003aa768a/exec-d1e5950f-1652-4066-9ee4-0e5a2e3d6bc8.png`
- cafe: `C:/Users/yuuna/.codex/generated_images/01a21280-a9a4-72b0-8f91-3a0003aa768a/exec-4c45152c-4ab6-460c-980a-5d564ce5dd68.png`
- office: 既存のワークスペース候補 `office_furniture_sheet.png`。生成履歴の元ファイル名と完全なプロンプトは残っていない。

いずれも ChatGPT の画像生成機能による、施設LoRAなし・透過背景・家具のみの候補として扱う。lobby、apartment、convenience、officeの正確な生成プロンプトは保存されていない。cafeには、既存office家具シートに合わせた正面フラット2D、カウンター・ペストリーケース・小型テーブル・椅子・棚・照明・植物、文字/ロゴ/人物なし、透過背景という指示を用いた。

OpenAIの2026-01-01発効Terms of Useは、法令の許す範囲で利用者がOutputを所有すると定める一方、生成物が固有であるとは限らないと明記する。入力物の権利確認は利用者側の責任。したがって本候補の生成元は記録するが、第三者権利・類似性・プロジェクト配布条件の検査完了とは扱わない。

## 確認済みと未確認

- 5枚のPNGプレビューは施設カタログの寸法と一致する。
- SVGの固定構造で床線をy=144、床厚を16pxに置き、入口アンカーをx=64に置いた。
- 5枚を目視し、家具の大枠・入口周りの空き・各PNGの描画を確認した。
- furniture sheetは元画像のまま保管し、source hash、サイズ、alpha範囲、crop矩形、配置枠を `method_a_manifest.json` に記録する。

次のゲートは画風の承認、全5施設の入口と家具干渉の拡大確認、同種/異種の3×3連続および3階積層、背景/前景/夜間/閉店の分離、EV/階段/人物アンカーとの接続、正式manifestと権利確認。ここでは実施していないため、VC-12とART-03〜12は未完了。

## 構造・接続候補

`build_structure_candidates.py` は固定構造をSVG図形で作り、レビュー用PNGと `structure/structure_manifest.json` を出力する。床モジュール128×16px、階段128×320px、EVモジュール256×160px、かご64×104pxを個別レイヤーとしている。階段の上/下アンカーは(96,144)/(32,304)、EV入口アンカーは(128,144)。

`structure/three_floor_integration_review.png` は既存の管理スタッフ全身画像を足元アンカー位置の参考として置いた3階プレビューである。歩行素材ではなく、既存素材と構造の画風整合性も未承認。階段・EVの動作、3×3接続、縮小時の可読性、昼夜/閉店差分、権利確認は未完了。いずれも候補であり、runtime manifestや `assets/facilities` には登録しない。

`structure/build_elevator_motion_review.py` は3階分のシャフトにかごを移動させ、到着階だけ扉を開けるGIFと4状態のキーフレーム比較を作る。速度/加速度は `data/transport/elevator_standard.json`、床距離とドア/待機時間は `src/transport/transport_system.gd` から読み、同じ加減速式で92時点を合成する。4,000msの1F間走行を5倍速で表示し、床線y=144/304/464、かご下端、扉位置を検査する。選択Godot test `art_06_runtime_car_interpolation` は実Simの1F→10F移動で出発/到着アンカーと単調な中間位置を2/2 PASS。候補GIFは実Sim traceやゲーム内描画ではないため、扉葉アニメ、乗客遮蔽、runtime登録、論理接続、画風承認は未完了。

`build_grid_review.py` は3室連結を3階分並べた `grid_review/same_mixed_three_floor_3x3.png` を生成する。1階は同一lobbyの3連結、2階はlobby/office/apartment、3階はconvenience/cafe/officeで、部屋はカタログ寸法のまま隣接境界柱を5px重ねる。共有柱816pxと床線をピクセル検査する。追加で、各配置モジュールの仕様入口からwalkLinksを探索し、各階の仮想公開通路へ入口を接続した設計グラフ上で、9配置/31活動位置すべての到達可能性を確認しmanifestへ記録する。この検査は候補の論理グラフに限られ、実画面の歩行経路/衝突、25/50/100%視認、画風承認を含むART-05合格証拠ではない。

`build_facility_scale_review.py` は代表5施設を100/50/25%へbilinear縮小し、実表示サイズをnearestで拡大して細部を比較する。25%では小物の描き分けが弱くなるが、主要な家具シルエットは見分けられる。これはオフラインの候補比較で、Godotの画面captureやART-08の受入ではない。

## 方法A/全室生成の比較

`build_method_comparison.py` は、全室生成候補と方法Aの5施設を横並びにした `method_comparison/method_comparison.png` を作る。1階分の表示高を両方式で揃え、元画像は切り抜き・非等方変形せず仕様幅に基づくパネル内へcontain配置する。入力画像/出力画像の寸法・SHA-256、表示倍率、制約は `method_comparison/method_comparison_manifest.json` に記録する。

### ロビー家具 Flat 2D 候補 v1

`lobby_furniture_flat_candidate_v1.png` はChatGPT ImageGenで施設LoRAなしに生成・編集した1536×1024 RGBA家具シート。カウンター、3人掛け/2人掛けベンチ、観葉植物、ローテーブル、案内板の6グループを含む。`build_lobby_flat_candidate_preview.py` はロビー外壁・窓・入口・床を既存SVGのまま使い、家具cropだけを候補シートへ差し替えた512×160比較PNGを作る。

目視では既存案より輪郭と色面が単純になり、正面フラット2Dの方向へ寄る。家具の表示幅は小さく、元シートには半透明の光彩が残る。要件の見た目を完全に満たすとは扱わず、候補比較のみ。画風/権利承認、正式manifest、runtime登録、他施設への展開は未実施。

目視では全室生成の方が家具・背景の一体感と細部を示す一方、入力の2172×724（3:1）画像は施設ごとの幅比に合わず、個別レイヤー/入口/床線の調整が必要。方法Aは固定構造、入口、床線を設計寸法へ合わせられ、家具の差し替えも可能だが、現候補は余白が目立ち、窓配置が均一で、家具の視覚密度も不足する。これは異なる生成履歴の候補比較であり、同一プロンプト条件の実験ではない。方式の承認、画風/権利、runtime接続の合格とは扱わず、84施設への量産も開始しない。

## 候補レイヤー分割

`build_layered_candidates.py` は5施設の既存方法Aプレビューを `layered_previews/<id>/` の `bg.png`、`fg.png`、`night.png` に分ける。`bg` は元の候補画、`fg` は現状透明、`night` は固定窓セルを交互に暖色へ変える透過マスク。全体の寒色tintとbrightnessはmanifestにパラメータとして記録し、人物の手前へ描く窓マスクと分離する。保存後の `bg + tint + night` 合成を既存夜間候補と照合し、5施設すべて画素差分0を確認する。再合成確認画像 `night_composite.png` も保存する。

空の `fg` は `data/spec/facility_assets_v04.json` の代表家具ゾーンが全て `bg` であることに合わせたもの。椅子/ソファの前景範囲を決定したものではない。夜候補は固定座標の窓マスクを持つが、window layoutと色調は候補SVG/画像に従った初期値であり、ゲーム時刻による実行時切替や色の受入は未確認。候補のレイヤー分割実験であり、正式manifest、runtime登録、画風/権利承認、閉店レイヤーを含まない。

### ロビーソファの前景遮蔽サンプル

`build_foreground_occlusion_candidate.py` は既存のlobby画像とソファ素材を同じSVG crop/倍率で再描画し、ソファ下部の候補マスクを `foreground_review/lobby_sofa_fg_candidate.png` に分離する。Anima/Koharu walk v7をbgとfgの間に置いた比較では、fgがキャラクターの非透明画素311点と重なる。床線y=144はfgから除外した。

これは `FACILITY_ASSET_LAYOUT_SPEC.md` の「着席は専用スプライトと椅子前景」という描画順を目視検討するサンプル。歩行中スプライトを代用しているため着席動作を表現せず、下部の水平マスク、座標、椅子の選定も未承認。現在の家具ゾーンJSONを変更せず、runtime登録・ART-08合格として扱わない。

## 会社員歩行サイクル候補

`generate_walk_candidate.py` は既存のComfyUI参照workflow設定（Anima Base、KoharuキャラクターLoRA、Anima style LoRA）を読み、別ディレクトリへ8フレームの96×96 RGBA右向き歩行シートを生成する。`generate_pose_controlled_walk.py` はさらにAnima LLLite pose controlとDWPose形式の手描きガイドを使う。v1〜v4は `character_walk_candidate*/` に比較用として保存し、各マニフェストにseed、prompt、設定、alpha範囲、SHA-256を記録する。全版で足元y=88・横中央アンカーを検査した。

`character_walk_versions_review.png` は上からv1〜v6。目視では、v1はポーズ重複、v2はしゃがみ/大きすぎる踏み出し、v3は向き・腕・歩幅の不連続。姿勢制御を加えたv4は脚の配置が改善した。v5はstyle LoRAを0.45へ下げても質感の細かさが残った。v6はstyle LoRAを0にし、よりフラットで家具候補に近い描画になったが、既存立ち絵の衣装とも不一致（チャコールのパンツスーツ）。全版とも候補で、`assets/characters/` へは登録しない。

`character_walk_candidate_v4/build_integration_review.py --candidate-name character_walk_candidate_v6` は選択版を代表5施設へ重ねた25/50/100%縮尺比較、lobby上の8フレームGIF、人物を各室に1人置いた3階×3室のプレビューを作る。画像寸法・ハッシュを `integration_review_manifest.json` に記録する。v4〜v6で床線y=144と足元は一致。25%縮尺は人物の細部が読みにくい。施設画像に前景レイヤーがないため人物遮蔽順は確認できず、GIF/3×3画像もゲーム内動作・論理歩行接続・受入承認の証拠ではない。すべて候補で、runtime未登録。

### 歩行衣装合わせ v7

参照画像の服装から変更した既存立ち絵（紺色の都市運営 blazer）と歩行v6（チャコール色パンツスーツ）の衣装差を解消するため、pose-controlled歩行生成スクリプトの衣装指示を立ち絵に合わせ、v7を生成した。Anima Base + KoharuキャラクターLoRA 0.8、style LoRA 0、Anima-LLLite pose control 0.9を使用。DWPose形式ガイド8種、96×96フレーム8枚、足元y=88/中心x=48、比較用スプライトシートを保存。候補フォルダのmanifestにprompt/seed/settings/hashを記録する。施設5種の25/50/100%縮尺、8フレームGIF、9人3階×3室レビューも作成。目視では衣装が立ち絵案へ近づいた。25%縮尺では人物が小さく、髪/顔のフレーム間一貫性、ループ品質、画風/権利は未承認。候補はruntime未登録。

権利確認（2026-11-27再点検）: Anima/Anima-LLLiteのモデル重みは非商用ライセンスだが、Animaのモデルカードは生成出力の商用利用を認める。TOKYO6公式ガイドライン（2026-10-20改定）は、小春六花の二次創作を個人/同人が非商用活動で公開・配布する場合、事前申請不要とする。法人利用やその他の商用/営利利用には別途事前許諾を求める。本ゲームの配布区分は未確定で、商用許諾は未取得。使用したKoharuキャラクターLoRAはローカルファイルのSHA-256/名称による公開検索で一致元を特定できなかった。ローカルsafetensorsヘッダーの119,064 byteを再読し、`format=pt`以外の作者/ライセンス情報がないことも確認した。第三者ミラーが示すCivitAI 153564はSD 1.5ベースと記載され、Anima用のローカルファイルと同一とは確認できないため、そのライセンスを転用しない。正確な利用条件は未確認。候補画像のruntime採用・公開配布・商用採用は未承認とし、モデル重みはリポジトリ/ゲームへ含めない。詳細は `assets/characters/koharu_rikka/manifest.json` の `rightsReview.characterLora.sourceVerification` を参照。

## 入口・家具の座標レビュー

`review_entry_clearance.py` は代表5施設について、視覚仕様の寸法/入口が正規 `data/facilities/<id>.json` のassetId・幅/高さ・入口座標と一致すること、仕様歩行グラフから活動位置へ到達できること、家具矩形・合成配置枠・切り抜き元alpha境界を配置倍率へ投影した家具範囲が入口予約帯x=0..95から外れることを記録する。結果は `entry_clearance_review.json` と注記付き比較画像 `entry_clearance_review.png` に保存され、5施設とも静的座標条件を通過。投影alpha境界は最も近い家具でも入口枠右端から30.4px以上離れる。画像はレビュー用の注記合成で、元の施設候補PNGは変更しない。

`pass_static_geometry_crosscheck` はカタログ/ランタイム定義/配置ガイドの静的照合結果。追加のGodot選択テスト `art_04_runtime_entrance` は5施設を実際に配置し、正規入口への交通グラフ到達性と経路を5/5確認する。ただし候補PNGをゲーム画面に描画せず、画像内の足位置、前後奥行きによる遮蔽、実画面での入口歩行レーンは検証していない。画風/権利も未承認のため、いずれの確認もART-04/VC-12全体の完了判定ではない。

## 昼夜色調レビュー

`build_day_night_review.py` は昼候補を再生成せず、冷色ネイビーを重ねて明度を下げるv1 (`day_night_review.png`) と、窓セルを交互に暖色点灯するv2 (`day_night_review_v2_lit.png`) を作る。v2は窓枠と桟を保ち、固定座標のガラス面だけを差し替える。スクリプトは各出力PNGを再読込し、生成時の画像と画素単位で比較する。今回、v1/v2の各5施設で寸法が昼候補と一致し、保存後の画素差分はすべて0だった。manifestには施設ごとの寸法、差分画素数、変換方法、SHA-256を記録する。

この検査は生成画像と保存ファイルの一致、およびクロップ・リサイズ・ワープを行わない変換手順を確認するもので、ゲーム内時刻による切替、照明表現の質、昼夜の視認性、画風・権利承認は確認しない。すべて非runtime候補。

## 会社員の立ち待機ループ候補

`generate_koharu_idle_loop_candidate.py` はComfyUI参照workflowのAnima BaseとKoharuキャラクターLoRAを使い、Anima LLLite pose guideで立ち待機4フレームを生成する。異seed/phase prompt版は `character_idle_loop_candidate_v1/`、同seed/同promptでpose guideだけを変える版は `character_idle_loop_candidate_v2/` に保存する。同seed版の再生成は `python -I mockups/art_candidates/vc12_method_a_v1/generate_koharu_idle_loop_candidate.py --same-seed --output mockups/art_candidates/vc12_method_a_v1/character_idle_loop_candidate_v2`。各フレームは96×96 RGBA、alpha bboxで中央x=48・足元y=88を照合し、4fps GIFと384×96シートを生成する。公式人物assetやruntime登録ではなくレビュー候補。

Candidate UI preview `--vc12-art-preview-character-state` ではWaitingに同seed idle loop、Walking/Stairsにwalk候補を表示する。AtWork/Home/Using等は既知のaction/poseをruntime状態から決められないためマーカーのまま。通常renderer captureは `mockups/screenshots/vc12_character_state_candidate_1280x720.png` と同名manifest。Anima Baseを画像生成baseとして使い、Qwen Image生成checkpointは使わない。参照workflowにQwen3 text encoder loader設定が残る。Koharu LoRA exact licenseとTOKYO6の配布許可、キャラ候補の画風/ループ品質は未受入で、ゲームへの配布・正式採用はできない。

2026-11-27追記: `Using`状態だけでは活動姿勢を決めず、review fixtureに明示した`candidateReviewAction: sit`/`rest`のときだけ、4fpsのsit loop v2をcandidate UIで表示する。action不明の`Using`は従来どおりfallback marker。5状態のGodot main renderer captureは `mockups/screenshots/vc12_character_state_candidate_v2_1280x720.png` と同名manifest。manifestにはwalk/idle/sitシートのhashと5 actor fixture/actionを記録し、Godot限定testは3/3 PASS。runtime登録、runtime activity action、着席配置/椅子前景mask、画風/権利承認ではない。

### 着席ループのメインゲーム描画確認
`tools/capture_vc12_main_view_candidate_art.gd -- --vc12-art-preview-sit-sequence` はレビューfixtureの`Using + sit`をmain UI描画callbackから250ms刻みで4枚撮る。camera zoom 2、floor step 30px/floor band 3px。4枚の時刻とsheet index (0..3)、描画crop SHA-256が4種異なることをmanifestで確認する。比較画像 `mockups/screenshots/vc12_character_sit_candidate_v2_game_render_sequence_759x427.png` はレビュー候補のみ。Sim action-slot連携、着席位置、椅子mask、画風/権利、loop品質の受入証拠ではない。
再確認: sit sequenceのmain-renderer crop hashは4/4相異なり、simulation time 250ms刻みでsheet frame 0→1→2→3へ進む。撮影カメラ倍率は2、実保存画像寸法は759×427。manifestでcaptureと入力sheetのSHA-256を照合済み。