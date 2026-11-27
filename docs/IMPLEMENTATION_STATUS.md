# 実装状況

更新日: 2026-11-27

仕様原本はmainのv0.9。Godot 4.7を想定した縦断面型シミュレーションのP0～P4プロトタイプを作業ブランチで実装中。PR #26はmainへ統合済み、VC-02 Issue #2は受入後にCLOSED。現在は独立ブランチ`codex/vc03-building-grid`でVC-03を実装中。機能実装と受入は別判定とし、MVP受入完了とは扱わない。実機能の全回帰、性能・長期バランス、画面品質の受入は未確認。

## 実装済みの基礎

- v0.4正規ランタイム定義 `data/facilities/*.json` と `data/transport/*.json` を個別に読み込み、必須/未知フィールド、型、基本範囲、曜日重複、入口範囲、ID形式を検査する。施設・交通・シナリオ定義はschemaVersionを持ち、全シナリオにシナリオスキーマ検査を適用する。Draft 2020-12のプロジェクト内スキーマで使う型・必須・列挙・数値範囲・配列・追加項目等の部分検証を実装。整数占有幅と小数入口位置を分離し、曜日配列・ライフサイクル名を内部形式へ変換する。建設系コマンドのpayloadは種別ごとに必須/任意/未知フィールドと値型を検査する。登録済み施設manifestは定義ID・寸法・床アンカー・入口・必須レイヤーファイルを照合し、前景 `fg` レイヤーは透明ピクセルを必須とする（全透明の空レイヤーは許容）。manifest未登録は一括通知を出して矩形プレースホルダーで継続し、正式画像品質の合格とは扱わない。`data/spec` はロードしない。Godot 4.7.2のヘッドレス起動と、12施設+2交通定義を含むデータ読込は選択試験で確認済み。施設画像manifestの受入は未完了。
- `freeplay_normal.json` の初期階スパン、入口、初期設備、時刻をシミュレーション初期状態へ変換。入口支持と階スパン重複を意味検査する。MVPでは地下3階/地上25階に制限し、通常ランクは1で10階、2で25階。`unlimitedCash` と `allUnlocked` を別々に扱う。階段・一般EVの費用、工期、容量、速度、電力、停止階上限を正規交通定義から参照し、階段は工事完了後に経路へ加わる。
- UIからのゲーム操作を `Game.submit_command` に集約。施設・建築・イベント選択・チュートリアル進行・チャレンジトレース開始commandのpayload未知キー/必須キー/型を検査し、速度設定と一時停止も同じ入口で処理する。Previewにも同じpayload/revision検査を適用。Command ID、時刻、revision、payload、結果をゲーム実行中の監査履歴に最大5,000件保持（セーブへの履歴保存は未実装）。
- `Game` が `Simulation` を所有し、固定1秒刻み、停止/1/2/4/8倍速、保存時seed付き乱数系列、時刻・優先度・ID・連番順のイベントヒープを管理。
- scenario/definition JSONの読込と基本検証。初期Day1 06:00、1億円、幅64、1F中央16セル、ランク1。
- `BuildingSystem` の範囲検証と副作用のない preview API、床・施設・階段・一般EVの配置/撤去・既設EVシャフトの上下延長、施設の閉鎖/再開、工期・費用・台帳、支持・重複・到達性の検証、賃料設定。
- `TransportSystem` の連続床区間グラフ、徒歩/階段/EV経路探索、到着時刻・人物ID順に登録時とロード後再構築時に整列する方向別FIFO待ち列、定員12人、扉・乗降イベント、LOOK方向制御、完了待ちと打ち切り待ちの別統計、再計画をまたぐ連続待ち時間、移動中の定員加重乗車率、乗降階・方向別輸送人数、接続変更時の孤立検査。
- 5分ごとの施設アクセス費用は、共通の入口から一度のグラフ探索でまとめて計算する。通常経路探索には垂直距離の許容下界を使うA*を用い、ノード属性・探索距離・経路復元情報をPacked型に置く。EV停止階の走行時間は事前展開した床インデックスから計算し、各発着床で上り/下り待ち予測を各1回にまとめる。経路結果はトポロジー、待ち推定世代、かご位置、電力制限、EV予約、待ち列サイズが一致する間だけ再利用し、条件変化時またはロード後に破棄する。同一床区間内の移動は徒歩が最短となるため、探索せず直接経路を返す。
- `AgentSystem` の勤務者・住民・来訪者、日次予定、徒歩移動、階段FIFO待ち列と毎秒6人の入場制限、EV乗降、施設利用、待ち行列、180秒後の代替経路再評価、訪問者の10分待ちでの退出切替、必須移動者への長時間待ち警告、退去時の退出処理。移動ごとに待ち・階段・定員比混雑・近隣稼働施設騒音を反映し、供給率100%未満の施設ではストレス回復を止める。
- `EconomySystem` の賃貸契約、賃料・直営売上・変動費・固定費・工事費・解約費台帳、稼働可能時間に基づく日次固定費按分、3日連続赤字時の支出・賃料・施設閉鎖の助言と解決追跡、日次レポート、施設評価、シード付き厳密Poisson来客抽選、λと抽選人数の200上限超過統計、電力/水の優先・比例配分、施設別供給率による稼働制限、ランク評価。電力不足時は新規経路から不足中のEVを外し、既存待ち列と乗客の輸送後に運休、回復時に再開する。
- schemaVersion付きセーブ、時刻順イベント・乱数状態・人物・契約・待ち列・台帳の保存、別Simulation候補の構築と不変条件検証後の差替。ロード前に保存データの辞書/配列/イベント/床幅を検査し、破損形状を候補ワールド構築前に拒否する。待ち列ではキーのシャフト/階/方向、人物のWaiting状態・queueKey・現行EVレッグ・登録時刻の相互参照と、キュー外のWaiting人物を不変条件として検査する。ワールド差替と候補失敗時に旧Simulation/System間の参照循環を切り、破棄する。
- MVP通知コードに対応するイベント定義と、発生時刻・終了時刻・対象・回数・概要を持つイベント履歴を実装。設備不足・EV電力制限は発生中から回復まで状態を保持する。イベント履歴はセーブ/ロード対象で、イベント専用タブから対象へ移動できる。通知をGameへ即時伝播し、設定が有効なら重大通知の発生境界で一時停止する。混雑警告の5分回復確認はSimulation更新内で追跡し、UI一覧は読み取り専用にした。日次重み付き抽選・発火確率・期間終了、定義済み選択肢、選択コストの台帳記録を実装。開始トーストから選択待ちイベント欄を開ける。季節商業キャンペーンでは2日間、無料広告の飲食/小売需要15%増か、50万円の大型広告による25%増を選ぶ。他の汎用効果種別は未実装。
- メイン画面から建設/撤去、速度、保存/読込を操作可能。建設パネルにカテゴリ絞り込み・検索・寸法/費用/維持費/ランク条件の施設カードを追加。交通設備セレクターから階段/一般EVを選び、指定階から隣接階への配置をプレビュー・確定できる。ワールド上で階段/一般EVを選択して詳細を確認し、利用者・到達性検証を通して撤去できる。床の範囲ドラッグと施設/交通設備の配置候補に、費用・工期・警告・拒否理由を表示するプレビューを追加。ゲーム内時刻に応じて背景を昼夜変化させ、夜間は施設に窓明かりを描画。ヘッダーに締め済みの日次営業利益を対象日付きで表示。EV管理画面で停止階の仮編集・孤立検証・乗客降車後の予約適用、待ち列・平均/P95を表示。経営画面に当日売上/賃料、前日営業利益、施設別台帳集計、施設検索・カテゴリ絞り込み・収入/利益/満足度/稼働率順の並べ替え、日次履歴を表示。設備画面に電力・水の需給と供給不足施設を表示。交通分析に全体/EV別、5分/30分/24時間の階・方向別待ち人数、待ち時間、乗降階/方向別輸送人数、移動要求・完了・未完了・失敗、移動中の定員加重乗車率、未乗車打切り・訪問者断念、実降車数を表示。移動・降車・乗車記録はセーブ状態に含める。通知履歴は重大度・発生時刻・原因・対象・現況を表示し、施設・EV・階へ移動可能。通知履歴はセーブ後も保持し、状態ハッシュには含めない。画面トーストを設定重要度で絞って表示し、同じ集約通知を一度だけ表示する。任意設定により重大通知を受信した時点でゲームを一時停止する。人口・館内人数、選択施設の契約/満足度、EVかご・人物の簡易表示、ズーム/パンを実装。
- 左右のメインパネルをヘッダーから折りたためる。状況パネルは縦スクロールに対応し、折りたたみ時にビル表示の幅を広げる。
- 通常ズームは0.05～2.0倍。F/HomeのFitで選択施設・階段・EV・床セル/階を表示範囲へ合わせ、建物全体が収まらない場合はFitに限り0.05倍未満へ縮小する。
- 撤去確認に現在の日次賃料または当日直営売上、契約人数・在館人数・利用中・待ち人数、床の支持階・占有設備、撤去後に退出経路を失う施設/人物数を表示。経路影響レポートは施設IDと人物IDを個別に返す。
- v0.1モックアップ10枚を `mockups/v0.1/` に登録。画像の表記を仕様根拠にしない注意と比較時の差分を [mockups/README.md](../mockups/README.md) に記載。
- koharu_rikka LoRAを使った管理スタッフ画像をComfyUIで生成。表情差分と全身画像、PNGメタデータから抽出した参照ワークフロー、正負プロンプト、生成設定・参照画像・出力情報をmanifestに記録。再生成ツールは参照設定を読み、透過画像を所定のassetフォルダへ保存する。表情差分は1024×1024の透過画像で、余白を含むよう透過領域を切り出して中央へ配置。全身画像は1024×1536に正規化し、透過バウンディングボックス上端に154pxの余白を設け、足元を下端中央へ揃える。7枚すべての寸法・透過・中央/足アンカー検査は成功。反応画像をタイトル、チュートリアル案内、重大通知トーストに使用。Animaの公式モデルカードではモデル本体と生成出力の条件が分けられている。TOKYO6の公式ガイドライン（2026-10-20改定）は個人/同人の非商用二次創作の公開・配布を事前申請なしで許諾し、法人/その他の商用利用には別途事前許諾を求める。このゲームの配布区分は未確定で、商用許諾は未取得。Koharu LoRAの正確なライセンスも未特定のため、画像セットは権利条件未確定の試作素材であり、runtime採用・公開配布・商用採用の合格とは扱わない。
- 日本語/英語のJSONロケール表をロードし、設定画面で言語を選択・保存できる。英語表にGDScript内の日本語文字列リテラル全件と、施設/交通/シナリオ/イベントのランタイム定義JSONにある日本語文言全件を登録。静的網羅走査で訳漏れはない。全画面での翻訳表示確認は未完了。
- 施設manifestとカタログ寸法・入口・PNG/WebP RGBAレイヤーを照合し、キャラクターmanifestの画像寸法・透明画素・中央/足元アンカーを確認する検査ツールを追加。現在、施設アート用manifestは未登録。配布前の全施設登録検査は `--require-all-catalog-assets` で行う。
- VC-12施設素材の生成方式をChatGPT ImageGenへ変更し、正面フラット2D・施設LoRAなしの候補8点（代表5施設、床、階段、EV）を `mockups/art_candidates/vc12_chatgpt_v1/` に登録。候補画像はRGBの原寸出力で、正規寸法への加工、入口x=64/床線y=144、床/EVの分割、3×3接続と縮小表示、権利条件確認は未完了。正式アセットとしては未採用。旧ComfyUI/Qwen Imageの施設生成経路は中止。キャラクター画像は別途AnimaキャラクターLoRA系のComfyUI成果物として管理し、権利確認待ち。
- VC-12方法Aの試作を `mockups/art_candidates/vc12_method_a_v1/` に追加。ChatGPT ImageGenの家具シートを、SVGで描いた固定外壁/窓/入口/床と等方縮尺で合成する。lobby/office/apartment/convenience/cafe の5プレビューは各カタログ寸法（512×160、768×160、640×160、512×160、640×160px）で生成し、床線y=144、床厚16px、入口アンカーx=64を固定。プレビュー5枚を目視し、画像寸法と床線参照ピクセルの局所検査は通過。画像生成元、原画像SHA-256、source crop、配置枠を同フォルダのmanifestに記録した。これは家具の重ね方を比較する候補であり、公式runtime manifestへ未登録。素材スタイルの承認、全施設の入口干渉拡大確認、3×3接合/3階積層、EV/階段/人物接続、昼夜/閉店レイヤー、配布権利レビューは未実施。VC-12およびART-03〜12は未完了。
- VC-12の固定構造・接続候補を同じ候補フォルダの `structure/` に追加。128×16床、128×320階段、256×160 EV枠と開閉扉、64×104かごをSVGから生成し、3階の配置レビューPNGを作成。EV GIFを更新し、正規ランタイムのspeed/acceleration、floor distance、door open/close/min dwell時間から5倍速表示の92時点を生成。到着階のみ開扉し、1階あたり走行時間4,000ms、床線y=144/304/464、到着時かご視認を確認。選択テスト `art_06_runtime_car_interpolation` は実Simの1F→10F移動で、開始/到着床アンカーと加減速曲線の単調な中間位置を2/2 PASS。これは描画候補とシミュレーション補間の局所確認で、Godot実画面、ドア葉のアニメ、乗客遮蔽、輸送論理全体を受け入れない。会社員の歩行素材はComfyUIのAnima/キャラクターLoRA設定で生成。テキストのみのv1〜v3はポーズ重複/誇張/向きの不連続で不合格となり、Anima LLLite pose制御とDWPoseガイドを使うv4を作成した。さらにstyle LoRA強度0.45のv5と0のv6を生成し、v6はよりフラットに見える候補。全48フレーム（v1〜v6）について寸法・透過・足元y=88・中央アンカー・hashを確認し、6版比較シートを作成。v4〜v6の5施設縮尺プレビュー、8フレームGIF、人物9人の3階×3室合成も作成した。床線y=144との一致は確認したが、25%では人物細部が小さい。施設前景レイヤーがないため遮蔽順未検証、ゲーム内描画/再生、論理歩行接続、画風承認も未完了。候補はすべて `assets/characters/` に未登録。Anima/LLLiteモデル重みは非商用ライセンスだが、Animaモデルカードは生成画像の商用利用を許可。TOKYO6の小春六花公式ガイドラインでは商用利用に別途許諾が必要。使用LoRAはローカルSHA/nameと一致する公開出典が見つからず、第三者ミラーのSD 1.5リスティングをAnima用ローカルファイルに結び付けられないためライセンス未確認。商用採用可とは判定していない。ゲーム内アート接続、昼夜/閉店差分も未完了。VC-12/ART-03〜12を完了扱いしない。
- ART-01方式比較のため、全室生成候補5点と固定構造+家具合成候補5点を、1階分の表示高を揃えて施設ごとの仕様比率で横並びにするレビューシート `mockups/art_candidates/vc12_method_a_v1/method_comparison/method_comparison.png` と再生成スクリプト/manifestを追加。原画像を切り抜かず、各入力/出力のSHA-256を記録した。目視では全室生成候補は一体感/細部に優れ、方法Aは構造・入口・床線を正確に固定できる一方、方法Aは余白と家具密度に改善余地がある。入力は異なる生成履歴であり統制実験ではないため方式は未選定。画風/権利・レイヤー・runtime受入は未完了。VC-12を完了扱いしない。
- flat2D方向のロビー家具候補 `lobby_furniture_flat_candidate_v1.png` をChatGPT ImageGen（施設LoRAなし）で生成。6家具グループを含む1536×1024透過シートを既存ロビーSVGへ候補cropで合成し、512×160の比較画像とprompt/hash/alpha/配置manifestを追加。目視では面と輪郭が単純化した一方、家具表示幅が小さく半透明の光彩も残る。ART-01の方式/画風選定、権利承認、runtime登録、他4施設への展開は未完了。
- VC-12のレイヤー分割実験 `mockups/art_candidates/vc12_method_a_v1/build_layered_candidates.py` を更新。代表5施設の既存方法A画像から `bg`、家具配置未決の空透明 `fg`、交互点灯する透過窓マスク `night` を生成し、全体の寒色tint/brightnessをパラメータ化。保存レイヤーを `bg + tint + night` で再構成し、既存夜候補と全施設0px差分。昼夜候補画像自体は全画素で色が違うが、候補レイヤーでは意味的な窓マスクと全体色調へ分離できた。runtime登録、ゲーム内時刻切替、閉店状態、画風/権利承認ではないためVC-12未完了。
- v0.4の着席描画規則（専用スプライト+椅子前景）とdata/spec候補（家具全てbg）の不整合を受け、ロビーソファの前景遮蔽プレビュー `foreground_review/lobby_seating_occlusion_review.png` を作成。既存ソファsourceの透明度とSVG配置を保った下部候補マスクを歩行v7の手前へ重ね、alpha交差311px、床線除外をmanifestで確認。歩行姿勢のため着席動作を示さず、座標/切断線/家具選択未承認。仕様差分を可視化した候補のみでART-08/VC-12未完了。
- 3×3構造レビュー用に、同一lobby 3連結・異種3連結・3階積層を同じ画像へ配置する `build_grid_review.py` と候補プレビューを追加。寸法を変えず隣接境界柱を5px重ね、共有柱816pxと床線を局所ピクセル検査した。今回、各配置モジュールの入口から歩行グラフを探索し、3フロア9配置の活動位置31点すべてへ到達可能なことをmanifestへ記録した。入口は各階の仮想公開通路に接続する設計グラフモデルで、ゲーム内経路/衝突、実画面25/50/100%視認、画風承認・権利確認は未検証。VC-12/ART-03〜12は未完了。

## 未完了・制約

- タイトル、新規ゲーム、続きから、設定、終了確認、フリープレイガイド、T04/T06専用シナリオ、シード/難易度/マップ/サンドボックス、手動/自動保存、ロード確認、速度/解像度/UI倍率/音量/色覚補助/通知設定はコードに実装済み。受入操作は未実施。英語ロケールの文字列キーは静的走査で登録を確認したが、実画面の表示とレイアウトは未確認。音源とBGM/効果音再生は未導入（Master音量設定のみ実装）。
- P2/P3のチャレンジ需要トレース、往復の参加者単位集計、区間時間加重乗車率、時間別交通統計はコードに実装済み。固定需要トレース、日次利益、設備不足、長期人数/キュー推移の受入確認と経済バランス調整は未実施。
- 施設の正式背景/前景アセットおよび歩行アニメーションは未作成。管理キャラクターはリアクション素材と全身立ち絵であり、歩行スプライトではない。施設アートmanifestは未登録。VC-12候補の3×3プレビューは局所的な位置合わせの目視用に限り、接続/画風/レイヤー品質の合格証拠ではない。
- 拡張ロードマップP5/P6のホテル、急行/高速EV、スカイロビー、研究、拡張マップ、200F/30,000人対応、商用品質の演出・最適化は未実装。
- 仕様で定める11状態の目標画像は未完備（登録済みモックアップはv0.1の10枚）。タイトル画面の実装スクリーンショット/比較は追加したが、全画面を対象にした比較は未完了。候補アートの3×3配置画像は目視済みだが、入口の論理歩行接続を含む施設接続受入は未完了。
- タイトル画面はGodot実描画を1280×720で取得し、v0.1モックアップとの比較画像とhash manifestを `mockups/screenshots/` に追加。UI_DESIGN_SYSTEMの全画面ビル背景/左縦メニューに対し、現実装は無地背景・立ち絵・右メニューで、Load/Guide/Creditsも不足。Continueを有効セーブがない場合に無効化する点は仕様に合う。これはタイトル画面1枚の差分証拠であり、操作・他画面・解像度受入ではない。VC-11とその依存Issueは未完了。
- PERF-01をGodot 4.7.2 stable、Windows portable、Intel Core i9-10900F（20論理プロセッサ）、ヘッドレスで測定。25F/1,008人をDay 2 07:30から2ゲーム時間進めた平均更新時間は1.651ms/ゲーム秒（約606ゲーム秒/実時間秒）で、MVP 8倍速目標の2.083ms/秒を達成。全員在館と不変条件は合格、EV待ちP95は18秒、静的メモリは36.1MiB。期限イベントと歩行開始時刻の追跡を追加した後の選択再測定値。描画なしのためFPSは未計測。描画あり60FPS、フレームP95、他環境での再測定は未実施。
- UI-02の1280×720/1920×1080表示と各倍率での文字切れ・主要ボタン可視性は受入未確認。
- 技術仕様が求めるフレーム負荷時の遅延表示をVC-02内で追加。600 step上限後に `Game.slowed` が立つと、状況パネルへ未処理のゲーム秒数を表示し、英語ロケールも登録。seed 314159の同じ一時停止ワールドで通常/24秒backlogの1280×720実描画比較を取得した（`mockups/screenshots/main_lag_state_1280x720.png` とmanifest）。`vc02_clock det_01` は12/12 PASS。これは状態表示の局所証拠で、描画FPS/全UI受入は未確認。比較画像には管理レポート窓が両方に表示されている。初期表示の受入はVC-11範囲として未確認。
- Godot 4.7.2 stable公式portable版でエディター読込とメインシーンのヘッドレス起動を確認。選択した `BLD-01`、`TRN-01/02/04/05/07/09`、`SAV-01/02/03`、`AGT-01`、`ECO-01`、`UTL-02`、`DET-01`、`GAME-SIM-DISPOSE` の15確認は通過。`SAV-02`には待ち列と人物のqueueKeyが不一致な破損セーブの拒否確認を追加。PERF-01では一括探索費用の一致、負荷状態、不変条件、8倍速性能値が通過した。テスト対象が0件の起動はエラー終了することも確認。
- JSON 33件の構文検査とキャラクターmanifestの寸法/透明/アンカー検査は通過。施設アセット検査は12施設分のmanifest不足で失敗する。11状態の目標画像、同一条件スクリーンショット、3×3施設接続目視、描画あり性能計測、UI解像度の受入操作は未実施。

## v0.5/v0.6 仕様照合

- mainのv0.5/v0.6仕様レビュー、受入証拠、データ契約、アート合成、保存復旧、操作受入文書をこの実装ブランチへ反映した。v0.6の設計スキーマは `data/spec/contracts_v06/` に保持し、ランタイム読込対象にしていない。
- `data/schemas/command.schema.json` はv0.5のkind別 `oneOf`、payload必須/任意/型/未知キー契約へ更新。局所検査ではDraft 2020-12スキーマ妥当性、12施設+2交通+4シナリオ定義、17コマンド種別の有効例と4不正例を確認した。これはGodot実行時検査ではない。
- VC-01に `vc01_runtime_data` 選択テストを追加。Godot 4.7.2 stable公式portable版（SHA-256 `731980f9608d61333e5baf54a2ef17210acc7a538446c0cb9969f002aca1e953`）でメインシーンのヘッドレス起動と当テストを確認し、12施設+2交通のID/件数、施設schemaの有効/未知キー拒否、意味検査の有効/不正幅拒否を6/6 PASS。選択テスト実行コマンドは `& "$env:TEMP\vertical-city-godot-4.7.2\unpacked\Godot_v4.7.2-stable_win64_console.exe" --headless --path . -s res://tests/run_tests.gd -- vc01_runtime_data`。v0.5追加のEDGE/BAL/REC/UX/ART受入、v0.6統計・進行受入、および全画面比較は未完了。P5/P6仕様をMVPへ自動追加しない。広範な受入試験は今回実行していない。
- VC-02は `vc02_clock` 選択テストで固定seed、整数秒stepと補間、pause/resume、速度検証、監査エンベロープ、イベント優先度/ID/連番、フレーム上限後の追いつきとpause中の未処理時間保持を確認。負荷時に蓄積時間を切り捨てる欠陥を修正し、ワールド差替時だけ蓄積値を初期化。期限イベントは固定1秒step内でも予定時刻にdispatchし、人物がstep途中に歩行を始めた場合は残り時間だけ移動する。500ms後の人物行動イベントと18.5秒走行の11F EV到着/降車を予定msで記録する回帰を追加した。Godot 4.7.2 stable portable版で `vc02_clock` は15/15 PASS。DET-01は同一seed・コマンド列を1秒刻みと480秒チャンクで進め、24人が存在し状態hash一致。今回の限定回帰 `vc02_clock det_01 trn_02_07 trn_10` は19/19 PASS。追加で `sav_02 agt_01 perf_01` は6/6 PASSし、8倍速平均更新1.651ms/秒（目標2.083ms/秒）、全員在館、不変条件を確認。描画あり性能は未測定。コマンド `& "$env:TEMP\vertical-city-godot-4.7.2\unpacked\Godot_v4.7.2-stable_win64_console.exe" --headless --path . -s res://tests/run_tests.gd -- vc02_clock det_01 trn_02_07 trn_10` および `& "$env:TEMP\vertical-city-godot-4.7.2\unpacked\Godot_v4.7.2-stable_win64_console.exe" --headless --path . -s res://tests/run_tests.gd -- sav_02 agt_01 perf_01`。これは局所確認であり、VC-02のPRレビューと受入Issue状態の確定は未完了。
- 2026-11-27、PR head `e35314c` で `vc02_clock det_01` を再実行し16/16 PASS（内訳: `vc02_clock` 15項目、DET-01 1項目）。Godot 4.7.2 stable portable、コマンド `& "$env:TEMP\vertical-city-godot-4.7.2\unpacked\Godot_v4.7.2-stable_win64_console.exe" --headless --path . -s res://tests/run_tests.gd -- vc02_clock det_01`。実行ログは [`artifacts/verification/vc02_clock_det_01_e35314c.log`](../artifacts/verification/vc02_clock_det_01_e35314c.log)。これはVC-02/DET-01の限定再確認で、VC-02のPRレビュー・所有者受入とVC-03の開始許可を意味しない。

## v0.7/v0.8 仕様同期

- 最新mainの演出体験仕様v0.7とイベントCG制作仕様v0.8を作業ブランチへ同期した。演出は既存の確定状態と通知に結び付け、ゲーム状態を変えない方針。v0.7のFUN-01〜15に対するコード/画面の全差分監査は未実施。
- v0.8の追加24枚は画像制作計画で、ゲームルールを追加しない。`docs/SPEC_REVIEW_V08.md` で計画IDと候補の対応を整理した。作業ブランチに計画画像はなく、PR #28の候補15枚のうち8枚は追加24 IDと重複するが、PRはOPENで未マージ。初回5枚のうち候補が確認できるのは3枚で、比較ペアの完成、画風/人物/権利承認、ゲーム内接続と画面受入は未完了。未承認画像を配布しない。

### v0.7 演出仕様レビュー
`docs/SPEC_REVIEW_V07.md` にFUN-01〜15のコード根拠、未受入項目、担当Issueを対応付けた。イベント/通知/日次実績/解像度/UI倍率/マスター音量など既存部品はあるが、cue IDを処理するPresentationSystemとFUN受入証拠は未確認。v0.7はruntime運営ルールを増やさず、依存Issue順を維持する。VC-02はPRレビュー待ちのためVC-03は未着手。

### VC-03 既存コードの受入前監査（履歴）
VC-02 #2 がOPENだった監査時点では実装変更を開始せず、BLD-01〜07の試験関数と`RemoveFloor`の未検査経路を確認した。VC-02は後日受入・統合済み。床撤去の直接試験追加などVC-03の対応状況は以下の更新を参照。

### VC-02統合後のVC-03仕様差分実装（2026-11-27）
PR #26はユーザー承認でmainへ統合済み（`b5da3b1`）。VC-02 Issue #2は受入証拠を残してCLOSED。VC-03は独立ブランチ`codex/vc03-building-grid`で対応中。

v0.5 `BUILDING_LIFECYCLE_EDGE_SPEC` に合わせて床範囲を`[xStart,xEnd)`へ統一し、空/逆順範囲を拒否する。UIドラッグは始終セルを正規化して終端を加算し、プレビューと確定のrevisionを一致させる。`RemoveFloor`の成功、支持/占有/入口/孤立による拒否と原子性を対象試験へ追加した。

契約中施設の撤去確認は、previewが解約費と対象・金額・revisionに結び付くtokenを返し、確定時に再検証する方式へ変更した。Godot 4.7.2で`bld_01 bld_02 bld_03 bld_floor_range bld_remove_floor bld_remove_confirmation bld_04 bld_05 bld_06 bld_07 ui_floor_range`を実行し21/21 PASS。`git diff --check`と`data/schemas/command.schema.json`のJSON構文検査も通過。フルテストは実施していない。描画/レイアウトコードは変更していないが、床範囲操作/撤去操作のUI入力契約と動作を変更した。同じseed/2Fセル範囲の本番UIをmain基準`b5da3b1`と候補`955d2f1`で1280×720撮影し、SHA-256一致・画素差0を確認。さらに本番UI callbackへ順/逆ドラッグイベントを送り、4セルずつ正しく確定・各40万円・revision増分1を両版で確認した。比較画像とmanifestは[`vc03_floor_preview_1280x720.png`](../mockups/screenshots/vc03_floor_preview_1280x720.png)と同名manifestに保存。視覚比較は1解像度で、全体テストは未実施。PR #30とIssue #3へ検証結果を記録した。

### VC-06 交通イベント期限の監査
静的監査で見つかった「秒境界以外の期限イベントがstep終端まで遅れる」差分は、VC-02時計基盤で修正した。`Simulation.step_second()` は次の1秒境界より前に到来するイベントの時刻へ内部時計を進めてdispatchし、step終端時刻で通常の固定更新を行う。人物が期限イベントで歩行を始めた場合も、step開始/歩行開始時刻から残時間を算出して移動量を制限する。

`vc02_clock` には500ms後の行動完了が売上台帳へ500msで記録され、残り500ms分だけ歩行する回帰、18.5秒走行の11F EVで予定された降車msと次の人物移動開始msが一致する回帰、イベント優先度・ID・連番のキュー順検査を追加した。旧処理では人物行動・EV降車に秒境界遅れがあり、キュー順検査は未実施だった。修正後 `vc02_clock` は15/15、DET-01/EV負荷回帰を含む限定実行は19/19 PASS。全TRN受入、描画あり移動、長時間性能は未確認のため、VC-06完了とは扱わない。

### VC-12 施設候補の縮小表示レビュー
`build_facility_scale_review.py` で代表5施設を100/50/25%へオフライン縮小し、実表示サイズと確認用nearest拡大を並べた。目視では主要な家具群は各倍率で見分けられるが、25%ではカウンター上の小物や椅子周りの細部が失われ/まとまる。縮小にはPillow bilinearを使った比較用画像であり、Godot実画面・samplingと同一ではない。ゲーム内capture、画風・権利承認は未実施のためART-08/VC-12受入には数えない。

### VC-12 入口・家具座標の追加確認
`mockups/art_candidates/vc12_method_a_v1/review_entry_clearance.py` で代表5施設のassetId/画像寸法/入口座標が `data/facilities/*.json` の正規定義と一致し、入口が仕様歩行ノードに一致すること、仕様歩行グラフから活動位置へ到達できることを照合。さらに、方法A合成器と同じSVG切り抜き/倍率/位置合わせで家具のalphaを再ラスタライズし、半開区間x=0..95の入口予約帯とドア枠 `(45,108,38,36)` の占有ピクセル数を調べた。5施設すべて0ピクセルで、最も近いalphaピクセルもドア枠右端から30px以上離れた。結果JSONはschemaVersion 3、比較PNGは候補 overlay として出力。Godot 4.7.2の `art_04_runtime_entrance` では、5施設それぞれを実際に配置・工事完了し、正規ランタイム入口への `TransportSystem.is_reachable` と `find_route` を確認して5/5 PASS。これは代表施設の入口到達性の実行確認だが、アートの描画・前景遮蔽・画風/権利受入は未確認。ART-04/VC-12の完了とは扱わない。実行: `python mockups/art_candidates/vc12_method_a_v1/review_entry_clearance.py`、Godot headless `-s res://tests/run_tests.gd -- art_04_runtime_entrance`。

### VC-12 昼夜色調候補
`build_day_night_review.py` で昼候補を再生成せず、全体冷色化のみのv1に加えて窓枠/桟を保ったまま交互のガラス面を暖色点灯するv2を作成・目視。v1/v2の計10出力を保存後に再読込し、昼画像と同寸法、生成時画像との画素差分0を確認。これは保存と色変換の局所確認であり、照明の見え方・時刻連動切替・倍率別視認性・画風承認・権利確認は未完了。候補のままで、ART-07/VC-12は未完了。

さらにGodot 4.7.2で代表5施設の昼/夜レイヤーを1920×1080へ並べて描画した。昼/夜で同じ背景画像hashを使い、夜側には冷色調シェーダーと候補の暖色窓マスクを適用し、全施設でmanifestの入力hash/寸法/レイヤー再構成記録を照合した。画像・manifestは `mockups/screenshots/vc12_day_night_layers_godot_1920x1080.*`、再生成スクリプトは `tools/capture_vc12_day_night_layer_review.gd`。描画結果では建物輪郭と家具配置を維持したまま夜側の窓が点灯する。これは独立レビュー画面での候補描画であり、時刻連動runtime切替、実ゲーム画面、LOD、画風承認、配布権利確認は未実施。ART-07/VC-12の受入には数えない。

### VC-12 ゲーム画面と素材寸法の対応
通常起動の `src/ui/main.gd` は施設を矩形、人物を半径4pxの円、EVかごを矩形で描き、施設候補テクスチャを読み込まない。
施設レイアウト仕様は1セル128px、1階160pxを定める一方、ゲーム画面は1セル24px、1階間隔64pxを使う。
ロビーの512×160px素材を4セル×1階の表示枠96×52pxへ合わせると、横縮尺は0.1875、縦縮尺は0.325となり、等方表示にならない。
`--vc12-art-preview` を付けた場合だけ、候補5施設をメイン画面の描画へ一時表示できるようにした。
実際のメイン画面1280×720 captureを `mockups/screenshots/vc12_main_view_candidate_art_1280x720.png`、入力寸法とhashをmanifestへ保存し、目視では画像が表示されラベル重なりがないことを確認した。
再現コマンドはGodot portableで `--path . --script res://tools/capture_vc12_main_view_candidate_art.gd -- --vc12-art-preview`。
このflagは `mockups/` 内の候補だけを読み込み、通常起動とruntime asset registryは変更しない。
同じキャプチャscriptを引数なしでも実行し、候補テクスチャ0件、明示flag付きで5件読み込みを確認した。
同じ新規ゲームfixtureで縦横比を維持する `--vc12-art-preview-preserve-aspect` も撮影した。各画像は現行床間隔64pxに対して素材比率を維持するため、施設画像が床間の高さより低くなり大きな空きが残る。
さらに `--vc12-art-preview-match-floor-scale` を候補比較用に追加した。このモードは横縮尺を24/128=0.1875に揃え、仕様上の160px/階から30px/階、16px床帯から3px床帯を導く。縦横比を保ったまま施設画像の上下端を床列へ合わせられるが、30px床間隔はこのpreviewだけの値であり、通常起動の64px/階・12px床帯や正式な画面座標は変えていない。
三方式のワールド領域を並べた `mockups/screenshots/vc12_scale_mapping_comparison_1920x580.png` を作成し、引き伸ばし、現行階高との余白、素材比率に合わせた階高を比較した。capture PNGは1280×720、比較画像は1920×580で、manifestのSHA-256と5施設の配置記録を照合した。通常起動は候補テクスチャ0件、preview flag付きは5件を読み込む設定である。レビューcaptureは建物領域を見せるため管理/状況ウィンドウを隠しており、通常の画面構成そのものの受入ではない。
さらに `--vc12-art-preview-components` を追加し、2階fixtureの実ワールドへ床スラブ、階段、EVシャフト背景/開閉扉/かご候補を重ねた。`BuildFloor`、`BuildStairs`、`BuildElevator` をcapture fixture内で実行し、素材は構造manifest記載の寸法（床128×16、階段128×320、EV各モジュール256×160、かご64×104）を検査してから読み込む。Anima/Koharu歩行候補の96×96シートから8フレームを切り出し、足アンカー(48,88)を床線へ合わせた静止のrender-only見本も配置した。画像は `mockups/screenshots/vc12_main_view_candidate_art_components_1280x720.png` とmanifestに記録。これは実描画callbackにおける候補レイヤーの配置確認であり、人物はSim上の移動者ではなく、歩行・乗降・動的遮蔽は検証していない。
これらは倍率・階高の候補比較であり、最終倍率、LOD、人物の足元アンカー、床線、前景遮蔽、画風と権利の承認は未受入である。仕様レビューで座標変換と倍率を決めるまで、候補施設画像を通常runtimeへ登録しない。

### VC-12 前景レイヤーの仕様照合
`data/spec/facility_assets_v04.json` の84施設で `furnitureZones[].layer` を集計し、`fg` 指定が0件であることを確認した。
代表5施設も家具ゾーンはすべて `bg` で、方法Aプレビューは単一RGB画像へ合成される。
ART_ASSEMBLY_SPECは前景家具を含む描画順を求めるが、配置する家具、座標、マスクが設計データにない。
空の透明レイヤーを認めるか、代表施設の前景ゾーンを定義するかは仕様レビュー待ちである。
遮蔽受入を完了扱いせず、VC-12は未完了とする。

### Koharu参照画像の来歴確認
指定パス `.../char_student_reaction_b_v002_00001/_.png` はローカルに存在しない。ComfyUI出力名形式の近似パス `.../char_student_reaction_b_v002_00001_.png` を確認し、1024×1024・SHA-256 `6d8baf6afe573ce95dc6bf1d40bc7b042a93dcf84b41c07ea93e082679b9792b`、埋め込みPNG prompt内の15ノードworkflowが `reference_workflow.json` と完全一致することを記録した。マニフェストは指定パス不在と実在出力を区別。参照はクリーム色ブラウス/緑カーディガンだが、候補全身立ち絵は紺色の都市運営 blazer へ変更されている。権利確認・runtime採用は未完了。

2026-11-27にLoRAの出典を追加確認した。ローカル `koharu-char-epoch100.safetensors` はSHA-256 `d7b8ffe2fb9a19f0a98a566301041e5d81b095138ae744bb6655c5aa1139616d`。PixAIの[候補ページ](https://pixai.art/en/model/1688191279638345770)は作者Itakko、trigger `rikkaPerson`、生成画像の商用利用許可を表示し、CivitAI model 153564へリンクする。一方、ローカルファイルのhash一致は確認できず、CivitAIの[公開API](https://civitai.com/api/v1/models/153564)は当日 `No model with id 153564` を返した。したがってPixAI掲載許可をこのローカルLoRAへ適用しない。

[TOKYO6公式ガイドライン](https://tokyo6.tokyo/guidelines/)は2026-10-20改定版で、非商用の個人/同人サークルによる二次創作の公開・配布を許諾し、法人利用またはその他商用目的には事前許諾を求める。ゲームの配布条件に対応する許諾は得ていない。[Anima公式モデルカード](https://huggingface.co/circlestone-labs/Anima)はモデル/派生モデルを非商用としつつ、生成画像の商用利用を認めるが、モデル重みの商用埋込などを別途禁止する。画像の配布とモデル重みの同梱は分けて扱う。Koharu LoRAの出典・条件と小春六花の個別許諾は未解決のため、キャラクター画像を正式runtimeへ登録せず、公開配布/商用リリースを承認済みとしない。

### VC-12 歩行衣装合わせ v7
歩行v6はチャコール色のパンツスーツで、候補全身立ち絵の紺色都市運営 blazer と服装が合わなかったため、生成指示を合わせたv7をComfyUIで生成した。Anima Base、KoharuキャラクターLoRA 0.8、style LoRA 0、Anima-LLLite pose control 0.9。8フレーム、各96×96、足元y=88、横中央x=48のチェックは生成時に通過。`character_walk_candidate_v4/build_integration_review.py --candidate-name character_walk_candidate_v7` で代表5施設の25/50/100%合成、8フレームGIF、3階×3室レビューを生成し、目視した。服装は立ち絵案へ近づいたが、25%表示では人物が小さい。ループ品質、髪/顔一貫性、ランタイム描画/遮蔽、画風/権利は未受入。全アセット候補のままでruntime未登録。

### 2026-11-27 VC-12 代表施設Flat 2D家具候補の拡張
ロビー候補に続き、ChatGPT ImageGen（施設LoRAなし）でオフィス/アパート/コンビニ/カフェの家具シート候補を各1点新規生成した。各シートは1536×1024 RGBA。既存の固定SVGシェルに候補用source cropで合成し、元の方法A候補との同解像度比較画像を作成した。各previewは施設定義に対応する512×160〜768×160、床線y=144、入口アンカーx=64を維持する。

再生成スクリプト `mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/build_candidate_preview.py`、生成prompt/source SHA-256/alpha統計/crop/preview hashを記録する各manifest、および4施設の比較PNGを同ディレクトリに保存した。入力4シートはいずれもalpha範囲0〜254、完全不透明画素0。比較画像では単純化した色面と輪郭が表示寸法でも識別できるが、家具の相対サイズ/配置や半透明エッジはレビュー候補の状態である。

候補画像は正規runtimeに登録していない。背景/家具の正式分離、ART-08前景マスク、夜/閉店表示、ゲーム内描画、画風承認、配布権利確認は未完了であり、ART-01/VC-12の受入証拠とはしない。確認は候補生成スクリプト再実行、Python `py_compile`、PNG寸法/alphaの読取、比較画像の目視、`git diff --check`に限定した。Godot全体試験は実施していない。

同スクリプトに候補家具alphaのcrop/placement投影検査を追加した。オフィス/アパート/コンビニ/カフェの4候補すべてで、入口予約帯x=0〜95、ドア枠 `(45,108,38,36)`、床領域y>=144との交差は0px。`data/facilities/*.json` から導出した `widthCells×128` / `heightFloors×160` とpreview寸法が4件一致し、入口anchor `(64,144)` も4件一致する。これはオフラインalpha投影による候補cropの静的検査で、Godot描画・人物経路・遮蔽を確認していない。

5施設の実寸previewを横並び比較する `flat_facility_candidates_contact_sheet.png` とmanifestを生成した。生成器 `build_contact_sheet.py` は各施設previewの画像寸法を正規施設定義から再計算して照合する。各個別比較画像は1px表示へ修正し、不要な空白帯を除去した。

`build_candidate_grid_review.py` は既存3×3 seam reviewの配置・共有柱検査をflat候補previewで再実行する。lobby同種3連結、lobby/office/apartment混在、convenience/cafe/officeの3階積層を1910×480に合成。共有柱816px、床線のpixel検査PASS、9配置/31活動位置は設計歩行グラフで到達可能と記録。目視では3列×3階の窓・境界柱・床線が揃い、家具候補が各室内に収まる。設計歩行グラフはruntime pathfinding/衝突検査ではなく、候補はGodotへ登録していないためART-05/VC-12受入とはしない。

既存Anima/Koharu歩行v7候補をFlat 2D候補へ合成する際、50%縮小のLanczos補間で非透明pixel bboxが元の足アンカーから3px下へ伸びるケースを検出。縮小後の実alpha bbox下端を基準に配置するよう `character_walk_candidate_v4/build_integration_review.py` を拡張し、出力を `flat_facility_candidates/character_walk_integration_v7/` へ別保存した。5施設×100/50/25%=15配置、3×3の9配置すべてでalpha下端/水平中心が入口床アンカーへ一致し、5施設previewの寸法も正規JSONと一致。3×3人物9人と縮尺比較画像は目視した。25%で人物ディテールが小さい、静的合成で実歩行/ループ/遮蔽/描画順を検証しない、人物LoRA/小春六花の配布権利が未確認のため、ART-03/05/VC-12受入やruntime登録には数えない。

### 2026-11-27 ChatGPT ImageGen候補の利用条件確認

OpenAIの[利用規約](https://openai.com/policies/terms-of-use/)（2026-01-01発効、2026-11-27確認）は、利用者とOpenAIの間では法令の許す範囲でOutputを利用者に帰属させる一方、入力について必要な権利・許諾を利用者が持つこと、Outputが他者の出力と類似する可能性、共有前に適切性を評価する責任を明記する。施設家具候補は施設LoRAなしで生成した記録があり、この規約確認を候補の出力帰属情報として記録できる。ただし第三者権利の非侵害保証や一意性を示すものではない。Koharu/Anima LoRA、キャラクター、他の入力素材の権利確認は別途未完了であり、正式アセット採用・配布許可・ART-10合格の根拠にはしない。

続けて、5施設の候補をGodot 4.7.2の2Dレンダラーで100/50/25%表示する独立キャプチャを追加した（`mockups/screenshots/vc12_flat_candidates_godot_1920x1080.png`）。実行はGodot portableの `--path . --script res://tools/capture_vc12_flat_candidate_review.gd --resolution 1920x1080`。画像寸法はランタイム定義と照合し、manifestに15配置の元/表示寸法と画像hashを記録した。目視で全5施設と3倍率の表示を確認した。これはGodotのテクスチャfilterを使う候補レビューで、メインゲーム画面のズーム・LOD・人物の遮蔽・昼夜切替を確認していない。候補のruntime登録、画風/権利承認、ART-08受入は未完了。

さらに、manifest座標を使って同種3連結/異種3連結/3階積層の9施設を個別テクスチャとしてGodotへ配置するcaptureを追加した（`mockups/screenshots/vc12_flat_candidate_grid_godot_1920x1080.png`）。実行は `--path . --script res://tools/capture_vc12_flat_grid_review.gd --resolution 1920x1080`。100%表示の共有壁816pxと床線42pxは基準色に一致し、50%表示も目視した。Pillow合成画像との全体pixel比較には最大1/255のレンダラー丸め差がある。個別png候補の並べ直しによる描画検査であり、ゲーム内施設接続、経路/衝突、ART-05/VC-12の受入証拠とはしない。

### 2026-11-27 VC-12 Anima歩行候補のゲーム描画確認

候補歩行シートの8フレームを、Godot 4.7.2の実ゲーム描画callbackから100ms間隔でキャプチャし、4×2のレビューシートを作成した（`mockups/screenshots/vc12_character_walk_candidate_v7_game_render_sequence_760x427.png` とmanifest）。目視で8ポーズの差、キャラクター切り出し位置、床線と足元の整合を確認した。`src/ui/main.gd` のフレーム切替と再描画は `--vc12-art-preview-walk-sequence` を含むレビュー用フラグのときだけ有効で、通常ゲームの候補アセット読込・registryは変更しない。統合captureは12:00時点のHUD表示を再更新する。

この確認は固定位置のrender-only見本であり、Simの人物移動、ループ品質、乗降、動的遮蔽、画風/権利承認、runtime登録を受け入れない。確認範囲は当該captureの実行、component captureの再生成、画像/manifest寸法・hash、8フレームシートの目視、`git diff --check`に限定し、全体テストは実施していない。

さらに `--vc12-art-preview-3x3` を追加し、メインゲーム描画callback内に3階×3室の9施設を置くfixtureを正規Sim commandで構成した。1F lobby/office/apartment、2F convenience/cafe/office、3F apartment/cafe/lobbyに、床3層、3停止EV、階段2区間を配置し、候補縮尺30px/階で1280×720 captureした。全9施設の表示と境界を目視した。Sim commandが同一x上で重なる連続階段を拒否するため、上階側の階段はx=23へ1セル移動した。このcaptureはアセット配置レビュー候補であり、3×3経路/衝突試験、連続階段アート、正式倍率・画風・権利、runtime登録、VC-12受入の証拠とはしない。

同じfixtureを現行階高64px/階で撮影する`--vc12-art-preview-3x3-current-scale`も追加し、30px候補とのゲームワールド同一領域比較画像を生成した。元のGodot captureはいずれも1280×720、比較は1584×674。両capture manifestへ床間隔/床帯寸法を記録し、比較manifestへ入力画像hashとcrop座標を保存する。これは仕様画像比率に沿う30px案と現行64px案の表示差を確認するレビュー材料であり、正式階高を選定しない。

### 2026-11-27 VC-12 ワールド階高の選択とruntime反映
3階×3室のGodot実画面比較後、所有者が30px/階・床帯3pxを通常表示値に選択した。`src/ui/main.gd` の既定ワールド階高/床帯を30/3pxへ変更し、64/12pxは旧runtime比較用の明示フラグに限定した。セル幅24px、Sim上の階番号/座標、runtime asset registry、ゲームルールは変更していない。

再生成した3×3 captureは1280×720、9施設配置で床間隔/床帯30/3px。64/12pxの旧runtime captureも保存し、比較画像/manifestを更新。Godot capture toolを引数なしで実行し、通常モードの候補素材読込0件と床間隔/床帯30/3pxを確認した。`git diff --check`を実施。全体テストおよび床/カメラ/交通/選択位置の画面回帰は未実施。施設・人物アート、3×3経路、工事完了時の運行、前景遮蔽、画風/権利、VC-12正式受入は未完了。

### 2026-11-27 VC-12 施設画風方針の記録
所有者の明示指示である「正面フラット2D」「施設画像はChatGPT画像生成・LoRAなし」を施設アートの画風/生成方式として記録した。5施設候補contact sheetをこの方針のレビュー資料としてひも付ける。個別画像の正式採用、ゲーム内レイヤー/遮蔽、人物候補の権利は別途未完了。VC-12は完了していない。

### 2026-11-27 ART-08 代表5施設の前景遮蔽候補
既存候補からロビーソファ、オフィス机、アパートソファ、コンビニレジカウンター、カフェカウンターの5例を選び、各家具の上部をbg、下部帯をfgとしてキャラクター前へ重ねる静的比較シートを生成した。`mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/build_foreground_occlusion_grid_review.py` を実行し、各manifestに入力/出力hash、寸法、家具crop/配置、足アンカー、fg alpha画素、人物との重なりを保存。5施設すべて人物とのalpha交差があり、入口予約帯と床への交差は0px。比較シート `foreground_occlusion_review/five_facility_foreground_occlusion_review.png` を目視した。

水平帯で切り分けた検討用マスクであり、家具ごとの正確な意味マスクや座り姿勢ではない。既存の `data/spec` は編集せず、foreground家具割当て、runtime遮蔽、キャラクター/家具の配布条件を未受入として保持する。確認は候補生成スクリプトの実行と画像目視に限定し、Godot全体試験は実施していない。

候補5施設を別レイヤーとしてGodot 4.7.2の非headless 2Dレンダラーへ読み込み、背景→キャラクター→前景の左右比較を1920×1080でcaptureした。`tools/capture_vc12_foreground_occlusion_godot.gd` は背景・人物・前景PNGの各寸法をランタイム施設定義と照合し、入力hash、配置、出力hashを `mockups/screenshots/vc12_foreground_occlusion_godot_1920x1080_manifest.json` に記録する。出力は `mockups/screenshots/vc12_foreground_occlusion_godot_1920x1080.png`。5行すべてで前景描画後の重なりを目視した。headless captureはframe_post_draw待ちで停止したため当該プロセスだけを終了し、非headless rendererで完了。静的fixtureなので、Sim人物の動き、ゲーム本編の遮蔽、正式マスク/データ契約の受入とは扱わない。

再確認時に、旧Godot比較の基準側が対象家具の下部を除外していたため比較を修正した。左側は現行の `furnitureZones[].layer=bg` に従い全家具を描画してから歩行レーンの人物を重ね、右側だけで対象家具をbg/fgに分割する。新しいcaptureとmanifestを再生成して目視し、施設寸法・hashを再照合した。これで現行契約と未承認候補の差を同じ画像内で比較できるが、水平マスクと家具割当ての意味的妥当性は依然未受入。

### ART-03/08 着席キャラクター姿勢候補
ユーザー指定のAnima + Koharu character LoRA、参照workflowのサンプラー/LoRA重み、変更済み都市運営制服でComfyUIから単一の着席候補を生成した。最初の姿勢制御結果は深いしゃがみに見えたため不採用。膝を曲げ、足を床線へ置くよう骨格ガイドを変更したv2を候補として残し、96×96 RGBA、alpha bbox下端y=88、中央x=47.5、bbox 37×58pxを確認。既存オフィス家具候補へ歩行v7/v1/v2を同じx=198、床線y=144で合成したGodot 4.7.2 captureも追加し、v2は椅子に座る姿勢として読めることを目視した。

証拠は `mockups/art_candidates/vc12_method_a_v1/character_sit_candidate_v2/` のComfyUI prompt guide、raw/alpha出力、sprite、hash manifest、版比較、Godot capture。再生成は `generate_koharu_seated_candidate.py`、比較captureは `tools/capture_vc12_sit_pose_candidate_godot.gd`。v2は1フレームだけで、指定のsit/rest 4フレーム、椅子前景mask、Sim `Using`状態連携、権利確認は未完了。Koharu LoRAの原本ライセンスも未特定で、候補のまま保管しruntime登録しない。VC-12/ART-03/08受入とは扱わない。

### ART-03 sit/rest 4フレーム候補
v2着席姿勢を基準に、呼吸/上半身の小さな差分を付けた4枚をComfyUI Anima/Koharu workflowで生成し、96×96・4fps・loop候補としてまとめた。全フレームalpha bbox下端はy=88、中央xは47.5〜48.0px。生成版は独立サンプルのため、目視では服装と着席姿勢は保たれるが、顔・脚の形に揺れがあり、正式なアニメーション連続性は未承認。GIF、384×96 sprite sheet、Godot 4.7.2のオフィス合成4行captureを追加した。出力hashとcapture manifestを照合。

証拠/再生成: `mockups/art_candidates/vc12_method_a_v1/character_sit_loop_candidate_v1/`、`generate_koharu_sit_loop_candidate.py`、`tools/capture_vc12_sit_loop_candidate_godot.gd`。これは仕様に沿う4枚候補の存在/足位置確認であり、4-frame loop品質、椅子前景mask、Sim `Using`連携、Koharu/LoRA権利が承認済みという意味ではない。runtime登録せず、VC-12/ART-03/08は未完了。

独立seedのv1は足元が揃う一方、胴体alpha幅が26〜37pxに変動したため、同じseed 75113・同じpromptでpose guideだけを変えるv2を追加した。v2の4枚はalpha bbox `[29,30,66,88]` が一致。4fps GIFと384×96 sheetを生成し、Godot 4.7.2 capture `character_sit_loop_candidate_v2/sit_loop_office_godot_1920x1080.png` で同じオフィス・椅子・足位置に重ねて目視した。揺れは抑えられたが動作は小さく、owner acceptance/loop品質は未完了。

v2の再生成: `python mockups/art_candidates/vc12_method_a_v1/generate_koharu_sit_loop_candidate.py --output mockups/art_candidates/vc12_method_a_v1/character_sit_loop_candidate_v2 --same-seed`。全frameの同一性、動作の読みやすさ、chair foreground、runtime `Using`接続、配布権利は未受入。runtime未登録でVC-12/ART-03/08は未完了。

### 2026-11-27 VC-12 ロビーv2メイン画面fixture
`--vc12-art-preview-3x3-lobby-v2` を追加し、3階×3室の正規Sim配置をGodotメインUI描画経路から1280×720で撮影する。ロビー2箇所だけFlat 2D v2へ差し替え、他7室は候補v1を使用。manifestへ配置ごとの元画像hash、寸法、30px/階・床帯3pxを記録し、候補はプレビュー限定でruntime registryを変更しない。初回表示で地面帯がサイドUIへはみ出す問題を見つけ、カメラ変換後の表示範囲に地面描画幅を制限した。再captureでゲーム領域内に収まることを目視確認。これは静止fixtureで、経路/工事完了/衝突/アート・権利/VC-12受入ではない。確認はGodot capture再実行、画像/manifest/hash確認、`git diff --check`に限定し、全体テストは実施していない。

VC-12の代表5施設を審査する候補束 `representative_facility_candidate_bundle.json` と再生成/照合スクリプト `tools/build_vc12_candidate_bundle.py` を追加した。既存のChatGPT ImageGen/no facility LoRA候補（ロビーv2、他4施設v1）について、正規施設JSON由来の画像寸法・入口・床アンカー、ソース画像と候補画像のSHA-256を照合する。接触シートをロビーv2へ更新し、そのmanifest、Godot実画面3×3 captureも束へ記録。再検査ではcaptureの1280×720、9配置の各画像パス/hash、30/3px表示値まで照合する。ローカル実行で5施設とcaptureがPASS。これは候補の出所/幾何証跡をまとめるもので、見た目/権利/前景mask承認やruntime登録ではない。確認は再生成器実行と`git diff --check`のみ。全体試験は実施していない。

### 2026-11-27 VC-12 ロビーカウンターFlat 2D候補v2
ChatGPT ImageGen built-inで透過家具シートを新規生成し、既存ロビー固定SVGシェルにカウンター、ソファ、観葉植物を配置した比較候補を追加した。`mockups/art_candidates/vc12_method_a_v1/build_lobby_flat_candidate_v2_preview.py` が生成シート、512×160 preview、現行/Flat候補v1/v2の比較画像、manifestを出力する。元シートは1983×793 RGBAで完全透明画素を含み、施設LoRAは未使用。ロビー床線y=144、入口アンカー(64,144)を維持し、画像上のalpha投影で入口予約帯と床占有は各0px。さらに `tools/capture_vc12_lobby_flat_v2_godot.gd` で3候補をGodot 4.7.2の2Dレンダラーに同じ175%で描画した1920×720 captureを作成。capture寸法/出力SHAと、入力3画像の各512×160寸法/hashはmanifestと一致した。比較では輪郭と色面が明瞭で光彩/背景がない一方、カウンター前面の明色パネルは家具シート候補v1と構成が異なる。候補PNGは `lobby_flat_candidate_v2/` に保持し、runtime登録しない。個別画風/家具内容の承認、他施設との統一、意味的な前景mask、ゲーム本編表示、配布権利は未完了。確認範囲は生成画像目視、再配置スクリプト実行、寸法/alpha/床・入口占有検査、Godot独立描画、hash照合、`git diff --check`。Godot全体試験は実施していない。

同じロビーv2を既存3階×3室fixtureへ置いたGodot 4.7.2の1920×1080 captureを追加した。`tools/capture_vc12_flat_grid_review.gd --lobby-flat-v2` はcandidate branchだけを切り替え、通常のv1出力は変更しない。9配置のruntime定義寸法と入力hashを照合し、共有壁816px・床線42pxを定義色とpixel compareしてPASS。家具バリアントを差し替えたため旧gridとの全画素比較は適用外とmanifestに明記。これは静的texture boardであり、メインゲームの3×3経路/工事完了、衝突、Sim人物描画、runtime登録、候補受入を検証していない。

### 2026-11-27 ART-05 3階×3室のSim経路検証
`tests/run_tests.gd` に `art_05_runtime_3x3_connectivity` を追加し、実Simへ連続3階、1本の1F〜3F EV、2区間の階段、代表施設9室を配置して工事完了と入口到達性を検査する。通常経路9/9、EVリンクを使う上階6/6、EVを除いた階段経路6/6を確認。限定実行はGodot 4.7.2 headlessの当該テストのみで7 PASS/0 FAIL。これはART-05の実Sim接続確認であり、施設絵の継ぎ目/遮蔽、候補画像の受入、配布権利、VC-12完了を示さない。全体テストは実施していない。

### 2026-11-27 ART-09 遠景人物LOD
`src/ui/agent_lod_renderer.gd` を追加し、描画倍率0.35以下では人物を床・3セル区間・来訪者/その他の色群でマーカーへ集約する。0.35より上は従来どおり個別描画し、通常表示では中間batch配列を作らない。描画時に人物辞書を書き換えない。`tests/run_tests.gd -- art_09_renderer_lod` は48人を近景48バッチ、遠景8バッチへ表示し、表示対象人数48人と全人物状態/位置の不変を3/3 PASS。実ゲームUIの1280×720 captureは同じ床のfixtureで48バッチから2バッチへ集約する1.0/0.25倍率を作成・目視し、manifestに画像hashとactor snapshot一致を記録。これは描画LODの局所確認であり、正式キャラクター素材、30,000人性能、全ズーム操作のUI受入ではない。

### 2026-11-27 ART-06 実ゲームEV・扉状態の描画
通常の簡易EV描画へ各階の着床扉を追加した。`Opening`/`Boarding`中はshaft.floorの着床だけを開放表示し、他の状態は閉扉表示。ゲーム画面capture `tools/capture_vc12_elevator_ui_motion.gd` は実Simで1F→10Fのvisitor移動を開始し、出発/途中/到着開扉/閉扉のworld-viewを接触シート化する。Godot 4.7.2の1280×720画面から772×618 world viewportを4枚取得し、結果は `mockups/screenshots/vc12_elevator_ui_motion_4state.png`、manifestに状態・かご位置・画像hashを記録。サンプルは床index 0.0→4.84375→9.0→9.0、扉はMoving時閉、Opening時開、Closing時閉。`art_06_runtime_car_interpolation` は2/2 PASS。目視で途中移動、着床階だけの開扉を確認した。これはコード描画の局所確認で、階段歩行、正式アート、扉の滑らかな時間補間、配布用品質の受入ではない。

### 2026-11-27 ART-06 EV乗客のかご内描画
EV shaftの`passengers`配列から人物をかご内に色マーカーで描画する。`boarding`は人物stateがBoarding、`alighting`は`on_alight()`までRiding stateの人物を対象にする（降車対象は扉開放中のdwell区間もかご内に残る）。通常倍率は個別表示、縮小時はvisitor/other別に集約。マーカー配置は表示専用でsimulation状態を変更しない。`art_06_runtime_car_interpolation`と`art_06_elevator_passenger_layout`を限定実行して8/8 PASS。コード描画EVの実Sim 1F→10F captureでは、閉扉の移動中と開扉中のかご矩形内に各65 visitor-marker pixelsを検出。候補EV/扉textureの別captureでは、扉パネルを実開度に応じてスライド描画し、移動中は閉扉によりmarker 0px（意図した遮蔽）、到着時door fraction 0.5で66px、全開boarding/dwell中のalighting IDもかご内で66pxを検出。capture manifestには各時点のshaft ID一覧と人物stateを記録し、Riding/marker/carRectの整合を自動判定する。`mockups/screenshots/vc12_elevator_ui_motion_6state.png`と`vc12_elevator_candidate_motion_6state.png`に6状態を保存し、manifestにかご矩形/ID/pixel数/hashを記録した。いずれも候補texture・コード描画マーカーによる確認で、正式キャラクター画像、ライセンス、最終アート受入、ART-06/VC-12全体受入は未完了。

### 2026-11-27 ART-07 通常ゲーム画面の昼夜表示
`tools/capture_vc12_runtime_day_night.gd` を追加し、通常のGodot main UIを同じ新規Sim、施設5件、床間隔30px/床帯3px、カメラで昼12:00と夜22:00にcaptureする。候補画像を読み込まず、Simulationの床・施設・交通辞書が時刻変更前後で同一であること、world viewport画素差471,502、夜の暖色窓pixel 3,351を検査する。初回captureで30px高の1階施設には従来条件の窓行が一つも描かれない不具合が見つかったため、床高に合わせて窓行のy範囲を修正した。比較画像を目視し、同一配置/床線のまま夜側に暖色窓が追加されることを確認。1280×720の昼夜画像、world比較画像、寸法/hash/配置manifestを保存した。これはプレースホルダー描画の時刻連動確認であり、正式night mask、画風/可読性承認、runtimeアート採用、ART-07/VC-12全体受入は未完了。

### 2026-11-27 VC-12 30px階高で階段選択・カメラフォーカス
`main.gd` の階段中心座標を描画、クリック判定、選択フォーカスで共通化した。元の選択矩形は幅48pxの中心が描画中心と一致していたため、既存の視覚ずれを直した変更ではなく、座標の二重管理を解消して回帰検査を追加した。`tools/capture_vc12_stair_focus.gd` は通常のmain UIから新規Simを起動し、2F床と1F〜2F階段を建設、工事完了まで1,800ゲーム秒進める。描画された階段中心を合成クリックし、交通設備ID `1` の選択と30px/階・3px床帯を検査し、選択フォーカス誤差0pxで1280×720 captureを取得した。画像は `mockups/screenshots/vc12_stair_focus_1280x720.png`、manifestは同名の `_manifest.json`、実行ログは `artifacts/verification/vc12_stair_focus.log`。Godot 4.7.2 Compatibility rendererで成功し画像を目視した。これは階段1件の表示/選択/フォーカス確認で、全カメラ操作、全解像度、正式アート/権利、VC-12受入ではない。

### 2026-11-27 ART-03 候補キャラクターの状態別アニメ表示
候補の歩行8フレームを`Walking`/`Stairs`に、同seedで作った立ち待機4フレームを`Waiting`に割り当てるcandidate-only表示選択を追加。`AtWork`/`Home`/`Using`/`ShopQueue`/`Riding`/`Boarding`/`Arrived`は、専用候補と作用条件がないのでfallback markerのまま。Simulation actor stateは読み取りのみ。ComfyUIのAnima Base + KoharuキャラクターLoRA + Anima LLLite pose controlで待機候補を4fps・96×96 RGBAとして作成し、独立seed版v1と同seed/prompt版v2を比較。v2の4 alpha boundsはすべて`[40,16,56,88]`、足元y=88/中心x=48。正規runtime画像は変更せず、候補textureはreview flagだけでロードする。`art_03_candidate_animation_state`限定実行2/2 PASS。Godot通常rendererの1280×720 capture `mockups/screenshots/vc12_character_state_candidate_1280x720.png` は合成Walking/Waiting/AtWork/Using actorを同条件で描画し、4状態を目視した。manifest出力hashはPNG一致。画面上の縮尺でidle候補が細く見える点、顔/衣装/ループ品質、activity actionと配置、前景mask、権利/画風承認は未完了。Godot全体テストは未実施であり、ART-03/VC-12完了とはしない。

### 2026-11-27 ART-03 明示sit actionの候補表示
v0.4の`Using→facility activitySlots.action`に合わせ、候補rendererへ明示review actionによるsit候補選択を追加した。正規runtime facility dataにaction slotがないため、`Using`状態だけではsitを表示せず、review fixtureの`candidateReviewAction`が`sit`/`rest`の時だけ候補4フレームをロード/表示する。captureには「Using/action不明→marker」と「Using/sit明示→sit候補」を並べ、`AtWork`もmarkerのままにした。`art_03_candidate_animation_state`は3/3 PASS、通常Godot 4.7.2 Compatibility rendererの1280×720 captureを `mockups/screenshots/vc12_character_state_candidate_v2_1280x720.png` へ保存。manifestにはfixture/action、walk/idle/sit spritesheetのSHA-256、capture SHA-256があり、PNGとmanifestのhash一致を確認した。これはcandidate-onlyの状態選択証拠で、runtime action mapping、Sim配置、椅子前景mask、animation loop/画風/権利受入ではない。runtime asset registryと正規dataは未変更、VC-12/ART-03は未完了。全体テストは実施していない。
### 2026-11-27 ART-03 sit loopのメインレンダラー連続表示
`--vc12-art-preview-sit-sequence` でcandidate review fixture（`Using` + 明示`sit`）を置き、同じmain UIの描画callbackから250ms刻みで4枚を切り出す処理を追加した。撮影時はオフィス内x=30.5、1F、floor step 30px/band 3px、camera zoom 2。フレーム時刻は43,200,000/43,200,250/43,200,500/43,200,750ms、候補シートindexは0/1/2/3、レンダリングcrop SHA-256は4枚すべて異なる。Contact sheet `mockups/screenshots/vc12_character_sit_candidate_v2_game_render_sequence_759x427.png` とmanifestに入力シートhash、時刻、zoom、crop位置/hash、出力hashを記録し、目視確認。限定Godot test `art_03_candidate_animation_state` 3/3 PASS。これはアニメフレームが実ゲーム描画経路で切り替わる技術確認であり、SimのactivitySlots接続、着席配置、椅子の前景遮蔽、動作品質/画風/権利承認を受け入れない。候補のまま、VC-12/ART-03未完了。全体テストは実施していない。
再確認: sit sequenceのmain-renderer crop hashは4/4相異なり、simulation time 250ms刻みでsheet frame 0→1→2→3へ進む。撮影カメラ倍率は2、実保存画像寸法は759×427。manifestでcaptureと入力sheetのSHA-256を照合済み。

### 2026-11-27 ART-03 候補歩行の左右方向表示
歩行候補v7は右向きシートのみのため、VC-12 review previewに限って移動方向に応じた水平反転を追加した。`Walking`は現在xと現在レッグの目標x、`Stairs`はレッグのfrom/to階から方向を選ぶ（既存階段絵は下階左から上階右へ上がる）。各walkフレームの反転画像を候補ロード時に作る。runtime asset registry、Sim状態、非preview描画は変更しない。`art_03_candidate_animation_state`は右/左移動、昇降段、静止状態の方向選択を4/4 PASS。Godot Compatibility rendererの同条件1280×720 captureを `mockups/screenshots/vc12_character_state_candidate_v2_1280x720.png` へ更新し、manifestへ水平移動の左右、上り/下り階段のrender-only fixture（各25%進行、画面内で重ならない位置）、30px床間隔/3px床帯、入力シートhash、capture hashを記録した。人物辞書はcapture専用に合成したrender-only actorで、Simの経路/移動動作の証明ではない。目視では同じ画面内で4方向ケースの候補表示を確認。小さい表示倍率での向きの判読性、専用左向き素材、階段上の連続姿勢、画風/権利受入は未完了。candidate previewの改善であり、ART-03/VC-12は未完了。確認は限定test、メイン描画capture、manifest hash、`git diff --check`。全体テストは実施していない。

### 2026-11-27 ART-03 Riding中の候補idle表示
Character Animation仕様の`Riding→idle/car occlusion`に合わせ、review previewに限り、EVの`passengers`/`alighting` rosterから`Riding`人物を取得し、4fps idle候補をEVかごのガラス窓領域へ描画する。個別表示位置は既存`ElevatorPassengerRenderer.marker_layout`を使い、遠景LODでは従来の集約マーカーを維持する。EVかごcandidateの後、着床扉candidateの前に人物を描画するため、扉パネルはその上から閉状態/開状態に応じて遮蔽する。通常runtime表示、素材registry、Simulation状態は変更しない。`art_03_candidate_animation_state`は`Riding→idle`を含め4/4 PASS、`art_06_elevator_passenger_layout`は個別/遠景rosterと不変状態を3/3 PASS（限定合計7/7）。Godot 4.7.2 Compatibility rendererの `--vc12-art-preview-rider-sequence` で4枚をmain drawing callbackから250ms刻みに取得し、camera zoom 2、30px/階、床帯3px、扉開度1.0、roster ID 9001/9002/9003、idle sheet frame 0→1→2→3を記録。crop SHAは4件すべて異なり、出力 `mockups/screenshots/vc12_character_riding_idle_candidate_v1_game_render_sequence_344x344.png` とmanifest hash、入力idle sheet hashが一致。capture人物は合成review fixtureで、実Simの乗車/降車遷移、30,000人LOD、最終車内前景mask/画風/権利を検証しない。候補のみでART-03/06/VC-12は未完了。全体テストは実施していない。

追試: `tools/capture_vc12_elevator_ui_motion.gd -- --vc12-art-preview-rider-integration` はseed 314159の実Simで1F→10Fを運行し、降車dwellの`shaft.alighting=[1]`かつperson state `Riding`で候補idleを4fps描画する。開扉中の同じ車内cropから4枚を取得し、crop SHAは4/4異なる。人物を一時的に描画対象外にした同時刻の比較では47 pixelsが変化し、候補乗客の描画を確認。Godot Compatibility rendererのcapture `mockups/screenshots/vc12_character_riding_idle_actual_sim_sequence_344x344.png` は344×344で目視確認し、manifestのPNG SHAと一致した。候補素材/通常runtime/asset registryは変更なし。限定 `art_03_candidate_animation_state art_06_runtime_car_interpolation art_06_elevator_passenger_layout` は12/12 PASS。これは降車dwellの候補表示で、歩行からの乗車開始、車内最終前景mask、LOD、画風/権利受入ではない。全体テストは実施していない。

### ART-03 歩行座標の描画補間（2026-11-27）
固定1秒stepのSim位置は保持し、ゲーム時計のstep内`Game.interpolation_ms()`と正規歩行速度`WALK_CELLS_PER_SEC`からUI表示xだけを補間する。0.35セル/秒、0/500/1000msの右移動・左移動・目標超過を含む`art_03_walk_position_interpolation`と候補方向試験は5/5 PASS。これにより通常表示の点マーカーとcandidate spriteの双方が同じ表示位置を使い、停止時/非Walking状態ではxを変えない。Simulation、保存、乱数状態は変更しない。seed 314159の実Sim visitor 1がfloor1のwalk leg x=25→31にいる間、Game accumulatorを0/100/200/300msへ固定してGodot main rendererから10fpsの候補walkを採取。候補を描画対象外にした同時刻画像との差176 pixelsで人物領域を検出し、4 crop hashはすべて相異なる。`mockups/screenshots/vc12_character_walk_actual_sim_sequence_344x344.png` を目視、source/output SHAを照合。人物の動的座標補間は通常UIへ適用したが、キャラクター画像はレビュー候補のまま。サブstepの実時間プレイ計測、画風/権利、足アンカー全フレーム、低倍率LOD/VC-12受入は未完了。全体テストは実施していない。

補足: 低倍率LODの人物集約前にも同じ歩行補間を適用し、個別/集約表示で時刻基準を統一。`test_art_09_renderer_lod`に半stepの集約位置検査を追加したが、この追加後はGodot実行ファイルが見つからず未実施。LOD実画面は未確認で、ART-03/VC-12受入には含めない。

### 2026-11-27 ART-03/09 低倍率LODの半step描画確認
公式Godot 4.7.2 stable portable版（取得zip SHA-256 `731980f9608d61333e5baf54a2ef17210acc7a538446c0cb9969f002aca1e953`）で、限定 `art_03_candidate_animation_state art_03_walk_position_interpolation art_09_renderer_lod` を実行し10/10 PASS。LOD試験は通常48 actor/48 batchから遠景8 batchへの集約、階段通過者の個別保持、半step歩行の集約位置を確認する。

`tools/capture_vc12_lod_review.gd` を拡張し、Godot 4.7.2 Compatibility rendererのmain UIでzoom 0.25、同じSim/actor状態の0msと500msを撮影。render-onlyの歩行者を別binへ置き、集約位置33.0→33.175セル（正規速度0.35セル/秒）をmanifestで確認。元の1280×720画像の64×40px範囲では2画素が隣接位置へ移り、5倍nearest拡大比較 `mockups/screenshots/vc12_lod_walk_interpolation_detail_640x200.png` で差を目視した。actor辞書は撮影前後で一致。capture画像3枚とmanifestは同フォルダに保存。これはLOD表示と描画補間の技術確認で、正式キャラクター素材、30,000人性能、全ズーム、ART-03/09/VC-12受入を示さない。全体テストは実施していない。

### 2026-11-27 ART-08 前景遮蔽のメイン画面レビュー表示
`--vc12-art-preview-foreground-occlusion` を追加し、候補施設の背景分割画像→歩行者→前景分割候補の順で、通常ゲームのworld描画経路から確認できるようにした。対象は代表5施設で、manifestに各背景/前景ファイルhash、寸法に適合した5組の読込、anchor位置に置いたrender-only actor、同一Sim状態の通常描画baselineと候補描画のhashを記録する。baseline/candidate captureは[比較画像](screenshots/vc12_main_view_foreground_occlusion_detail_1532x432.png)、[baseline](screenshots/vc12_main_view_foreground_occlusion_baseline_1280x720.png)、[前景候補](screenshots/vc12_main_view_foreground_occlusion_1280x720.png)、[manifest](screenshots/vc12_main_view_foreground_occlusion_1280x720_manifest.json)。Godot 4.7.2 Compatibility rendererのmain UIで全5組を読み込んでcaptureし、1280×720とSHA-256を照合。default captureでもVC-12候補textureを読み込まないことを確認した。限定 `art_03_candidate_animation_state art_03_walk_position_interpolation art_09_renderer_lod` は10/10 PASS。人物はレビュー専用でSimulation上のroute actorではなく、前景は家具の水平分割候補にすぎない。意味的なmask、人物との配置/遮蔽品質、権利、runtime登録は未受入で、ART-08/VC-12は未完了。全体テストは未実施。

### 2026-11-27 v0.9 6階ワールド表示レビュー
`--vc12-art-preview-six-floor` を追加し、既存の30px/階・床帯3pxを使って6階、EV6停止、5区間階段、6種7配置の施設候補、render-onlyのAnima/Koharu歩行候補をGodotメインUIから1280×720で撮影した。画像は[6階capture](../mockups/screenshots/vc12_main_view_candidate_art_six_floor_1280x720.png)、[manifest](../mockups/screenshots/vc12_main_view_candidate_art_six_floor_1280x720_manifest.json)。サイドパネルを閉じたworld viewportは1280×618px、camera zoomは2.0、6階分の表示高は360px（58.3%）であり、v0.9目標の60–85%を下回る。zoom上限を含む現在のcamera fitの差として記録し、正式表示受入とはしない。

2Fのpower候補をChatGPT ImageGen/no-LoRAで生成し、正規定義から導いた512×160px、入口アンカー(64,144)、床線y=144へ合成した。v1の画風差を受け、既存5候補contact sheetをstyle reference、v1設備シートをcontent referenceにしたv2へ更新。v1/v2の同寸法比較画像とhash manifestも追加した。v2はより単純な色面と濃色輪郭になったが、個別画像・画風・権利は未承認。素材と固定シェルの寸法/入口/床帯検査、およびゲーム描画callbackから6階captureの再生成を行う。候補textureは6階レビューflag時だけ読み込み、通常runtime asset registryは未変更。これは構図/カメラ/素材レビューで、runtime art、権利、LOD、実ゲーム人口/運行、VC-12受入を示さない。全体テストは未実施。

### v0.9 S2 6階レイアウト比較fixture
仕様にあるS2の階構成を別captureとして追加した。`--vc12-art-preview-six-floor-s2` で、1Fロビー入口、2Fオフィス/電力、3Fオフィス、4Fカフェ、5Fオフィス、6F住宅、6停止EV、5区間階段をGodotメイン描画経路から撮影する。画像は[1280×720 capture](../mockups/screenshots/vc12_main_view_candidate_art_s2_1280x720.png)、[manifest](../mockups/screenshots/vc12_main_view_candidate_art_s2_1280x720_manifest.json)。manifestで6階、7施設配置、candidate texture 6件、30/3px階ピッチ/床帯、viewport占有率58.3%を確認した。

これはv0.9の施設配置を比較するreview fixtureであり、実シナリオ/セーブや建設完了状態を再現しない。Sim人口は0で、画面のKoharu歩行者はrender-only候補。オフィスも入居/実運行状態を示さない。候補アート、rights、LOD、操作、実人口、初回fitの60–85%目標（現行58.3%）は未受入。`--vc12-art-preview-six-floor` の旧配置captureも保持する。
