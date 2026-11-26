# アセット制作・検査詳細 v0.2
## 座標とパース
施設ローカル左上(0,0)、幅128×セル数、高さ160×階数。ローカル最上階から k=0,1,... として床線 y=144+160k、床厚16px。人物の足アンカーはスプライトの最下部の接地点。128px/4m と160px/4m の比率差はゲーム表示の誇張であり物理座標に使わない。カメラ・横移動は論理メートルで計算し画像へ変換。正面平行投影、垂直線/水平線は直線、奥行き表現は家具内に限定。床・外壁と内装の境界を共通化。
## 制作バッチ
|順|対象|必要差分|
|---|---|---|
|A0|床、外壁、柱、地下土、背景都市|昼夜、端部/中間/接続|
|A1|ロビー、オフィス、住宅、コンビニ、カフェ|bg、fg、night、closed（住宅は不要）|
|A2|階段、一般EVシャフト・かご・扉|接続階/通過階、開閉、工事|
|A3|会社員、住民、来客|左右歩行、待機、着席/利用簡略|
|A4|レストラン、一般店舗、トイレ、清掃、警備、電力、水|各bg/fg/night、営業状態|
|A5|UIアイコン、タイトル背景、イベントCG|通常/hover/disabled（UIコード描画可）|
A0〜A2の代表画像を先に作り、3×3接続検査と縮小表示確認後に量産。生成AIを使う場合は人物を施設背景へ焼き込まない。アニメーションは同一人物・衣装・足位置・サイズを固定。文字やブランドロゴは後からUIで描く。
## manifest例（オフィス）
```json
{"id":"office","widthCells":6,"heightFloors":1,"pixelWidth":768,"pixelHeight":160,"floorAnchors":[144],"entrances":[{"x":64,"floorIndex":0}],"layers":{"bg":"office_bg.png","fg":"office_fg.png","night":"office_night.png"},"source":"original","license":"TBD","version":1}
```
実ファイル作成時に source/license を確定。TBDは公開ビルド不可。ゲームの施設定義と assetId を一致。入口xは例であり個別画像と同時に確定する。
## 画像検査
自動: 解像度・RGBA・必須レイヤー・manifest参照・寸法/入口/床アンカー整合・ID重複。目視: 透明境界の白縁、床線連続、壁境界、人物足浮き、出入口が家具で塞がれない、パース・照明・画風統一。確認画像は100%・50%・25%・遠景。基準色は代表アセット完成後に確定。
施設manifestとカタログ定義、画像ファイルの寸法/形式/色モードを照合し、キャラクターmanifestの画像寸法・透明画素・中央/足元アンカーを確認するには `python tools/validate_facility_assets.py` を実行する。Pillowは `python -m pip install -r tools/requirements.txt` で導入する。全施設の画像登録を配布ゲートとして確認する場合は `--require-all-catalog-assets` を付ける。
管理キャラクター生成は `tools/generate_koharu_assets.py` を使用する。参照PNGのComfyUI `prompt` メタデータから抽出した `assets/characters/koharu_rikka/reference_workflow.json` を読み、モデル/LoRA/サンプラー設定を使って服装変更後の画像を生成し、透過出力を同じmanifestの画像として配置する。正負プロンプト、設定、ComfyUI出力名をmanifestへ記録する。

施設・床・階段・EVの新規候補はChatGPT ImageGenで生成し、LoRAを使わない。旧ComfyUI/Qwen Image施設生成経路は中止した。生成画像は `mockups/art_candidates/` に候補として記録し、配布条件・生成寸法・目標寸法をmanifestへ記載する。ChatGPT ImageGenの出力を直接 `assets/facilities/` へ配置せず、縦横比を保った加工、床/入口座標、3×3接続、必要レイヤー、権利条件を検査してから正式採用を判断する。キャラクターは施設画像と別パイプラインのAnimaキャラクターLoRAで制作する。
## 生成プロンプトの共通条件
Flat front-facing 2D architectural cutaway, straight horizontal floor and vertical walls, orthographic view, no perspective convergence, no people, no text, no logos, consistent floor baseline and scale. 個別施設の家具と営業内容のみ変更。生成結果は寸法・アルファ・接続を検査し加工、未加工生成画像の直接採用を避ける。
## 性能
画像はアトラス化候補（最大テクスチャ4096を暫定上限）、巨大施設はタイル分割。描画範囲外の画像を常時描画しない。遠景は簡略テクスチャまたはカテゴリ色に切替、経営状態は変更しない。アセット原本、加工済みゲーム素材、モックアップを別管理。
