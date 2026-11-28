# イベント・シーン・キャラクター演出カタログ v0.7
関連: GAME_EXPERIENCE_PRESENTATION_SPEC.md / EVENT_AUDIO_PRESENTATION_SPEC.md。既存イベント効果・発火条件を勝手に変えず、表示演出を追加。カタログは data/spec/presentation_cues_v07.json（設計用・runtime自動読込不可）。シーンごとにプレイヤーに見せる実績、次の操作、頻度を決める。名目時間は実秒（worldは継続状態、panelは任意表示）。
## 演出一覧
|ID|段階|名称|発火|表示|次の操作|
|---|---|---|---|---|---|
|first_floor|P4|初めての増築|初めて2F以上の床が完成|ribbon|新階へ建設可能|
|construction_start|P4|工事開始|施設の配置確定|world|工期と完成予定を表示|
|construction_complete|P4|施設完成|Constructing→Completed|world|営業条件を確認|
|first_tenant|P4|最初の入居者|初契約成立|ribbon|初契約の施設に移動|
|first_customer|P4|初めてのお客様|直営店舗の初取引完了|toast|実売上を表示|
|first_profit|P4|黒字経営達成|最初の日次営業利益>0|ribbon|収支内訳を見る|
|population_milestone|P4|人口の節目|恒常人口50/300/1500/5000/12000/20000を初めて突破|ribbon|今後の需要を確認|
|rank_up|P4|ビル評価上昇|実際のランク昇格|celebration|新施設の建設候補を開く|
|rush_hour|P4|朝の通勤風景|出勤需要の実増加|world|混雑状況を見る|
|lunch_time|P4|ランチタイム|実際の昼食訪問|world|店舗の利用を確認|
|evening_home|P4|お疲れさま|実際の退勤・帰宅|world|なし|
|night_lights|P4|夜景への移行|ゲーム時刻の昼夜切替|world|なし|
|elevator_congestion|P4|エレベーターが混雑|既存混雑警告の発生|toast|対象に移動・交通分析|
|traffic_recovered|P4|混雑が解消|警告回復条件を満たし比較サンプル有|ribbon|改善結果を見る|
|utility_shortage|P4|設備供給が不足|供給90%未満の警告発生|toast|設備画面へ|
|utility_restored|P4|設備復旧|同一警告が95%以上で解消|ribbon|供給率を見る|
|turnaround|P4|赤字からの回復|赤字3連続後に黒字3連続|ribbon|改善要因の候補を見る|
|daily_digest|P4|本日のビル便り|前日締め完了|panel|詳細へ移動|
|traffic_challenge_clear|P4|交通改善成功|v0.6の同一OD比較合格|celebration|結果確認|
|mall_opening|P5|商業フロアの開業|商業10施設の初同時営業|cg|交通・店舗を確認|
|grand_opening|P5|ホテルグランドオープン|ホテル群初営業|cg|予約と清掃を管理|
|full_house|P5|ホテル満室|販売可能客室10以上の初全室泊|ribbon|稼働率を見る|
|cinema_show_end|P5|上映終了|実上映終了イベント|world|交通負荷を見る|
|business_expo|P5|ビジネス展示会|既存会議場イベント成立|banner|ピーク需要に備える|
|summer_sale|P5|夏の商業フェア|既存季節イベント成立|banner|混雑を予測|
|winter_sale|P5|冬のイルミネーション|既存冬セール成立|cg|来客増への準備|
|fireworks|P5|屋上から見る花火|既存花火イベント成立|cg|観光需要と退出交通|
|media_feature|P5|街の話題のビル|既存取材イベント成立|cg|需要増に備える|
|equipment_fault|P5|設備故障|実故障イベント|toast|点検・代替経路|
|typhoon|P5|台風の接近|既存台風イベント|banner|供給/屋上営業を見る|
|blackout|P5|停電|既存停電イベント|toast|供給と運休確認|
|disaster_recovered|P5|通常営業へ復帰|障害効果終了かつ対象供給復旧|ribbon|復旧結果を見る|
|skyline_milestone|P5|高層ビルの節目|連続支持完成階25/50/100/150/200を初突破|ribbon|任意で全体表示|
|master_complete|P6|垂直都市の完成|v0.6最終条件達成|cg|継続プレイ/記念撮影|
|construction_dust|P4|建設の粉塵（2026-11-28追加）|施設の新規追加（配置確定）|world（1.8秒）|なし|
|opening_sign|P4|営業開始の看板点灯（2026-11-28追加）|施設状態が Operating に遷移|world（3秒）|なし|
|street_passersby|P4|歩道の通行人（2026-11-28追加）|人物の Outside→館内／館内→Outside・退去（実際の到着・退館）|world（2.6秒、同時最大36人）|なし|
skyline_milestoneの25F閾値はP4で使用可、それ以上はP5以降。施工/通常通知は対象ごと再発可能（同一イベントIDを重複再生しない）。一度限りはdedupeScopeのキーで管理。
## 1. イベントは経営判断に結びつける
既存の季節需要倍率・ホテル開業等を活用。発火予定が暦で分かる場合は事前通知（前ゲーム日、直前1ゲーム時間のいずれか一度、設定でOFF）。予測は「来客増加見込み」と明記し実績と区別。ランダムイベントは発火前の確定予告をしない。効果期間・終了時刻・影響施設、選択肢がある場合は費用・期待効果・取消条件を表示。MVPの選択イベントはPR #26に報告のある季節商業キャンペーン（無料15%/有料50万円25%、2日）など実装済みの定義を使用する場合は正規仕様とデータのレビューを行う。下記P5の選択案は追加候補、バランス確認前に正規runtime化しない。
|シーン|予告と判断|結果演出|
|---|---|---|
|商業フェア|既存イベントの需要増、追加店舗/交通を検討。広告の有料選択は費用・倍率を示す|売上・来客・混雑の実績、イベント終了後まとめ|
|ホテル開業|予約状況、清掃枠、チェックインの混雑|実入館と宿泊実績、満室/欠室、終了後まとめ|
|展示会|予約セッションの開始/終了、ピーク交通|来館→会場→一斉退場を観察|
|花火|18〜22時の既存観光イベント、展望台/飲食/退出輸送|背景花火、観客と夜景、実績まとめ|
|取材|既存評価条件、外来需要変化|架空ニュースカードと実績|
|停電・台風|供給低下、運休、営業制限、復旧候補|実復旧までの状況、復帰演出|
P5追加選択候補: ホテル団体予約を受ける/断る（既存空室・清掃余力を検査、価格・需要は別バランス承認）、展示会の時間帯を調整（予約セッションの衝突・交通を検査）。選択肢は既存機能で実際に効果を処理できる段階のみ実装。正解を強制せず、費用と負荷・収益のトレードオフを表示。放置時の既定は無料/変更なし、金銭支出・契約変更を勝手に選ばない。演出スキップとイベント選択の取消を区別。重大選択以外は通常進行可能、期限を明示し期限到達で既定の安全選択。
## 2. 管理アシスタント
同じキャラクターが建設・交通・経営の場面で表情を変える。経営者を褒めるだけでなく状況→根拠→選べる対策を短く話す。通常1〜2文、重要時3文以内。数値を含める場合は実測またはラベル付き予測、差分は母集団を揃える。未検証の改善を保証しない。毎日必須の挨拶、恋愛/好感度のためのクリック、必須業務を追加しない。
|表情|使う場面|セリフ例（例示、数値は実値で置換）|
|---|---|---|
|normal|日次案内・初回操作|「今日のビルの状況を確認しましょう。」|
|smile|初めての施設・営業|「お店が完成しました。営業条件を確認できます。」|
|joy|初入居・初黒字・回復|「初めての黒字です！ どの施設が利益に貢献したか見てみましょう。」|
|confused|原因確認・需要不足|「空室が続いています。アクセスと募集条件を確認しませんか？」|
|warning|供給不足・混雑・故障|「{floor}階の待ち時間が長くなっています。交通分析を開けます。」|
|achievement|ランク・完成・チャレンジ|「ランク{rank}に到達しました。新しい施設が解放されています！」|
左下の立ち絵は通常非表示、通知を開いたとき/祝賀を選んだときだけ。高さは中央表示域の45%以下、既存操作パネルと重ならない。立ち絵と会話枠は分離、文章はローカライズキー。通常助言は最大1件/ゲーム日かつ30実秒クールダウン、同一原因はepisode中に繰り返さない。緊急通知は別制御。頻度設定でOFF可。
## 3. CG制作指示
PR #28には小春六花候補の立ち絵6表情・イベントCG7枚があり、キャラ焼き込み、髪飾り差、権利未確認、実ゲーム表示未確認が報告されている。候補を破棄せず参考として保持するが、正式採用は別判断。背景単体と立ち絵を分けることを優先し、権利未確認の素材は配布しない。以下は背景単体の制作指示（共通: high-quality anime-style architectural illustration, cinematic but readable, 16:9, no people in foreground reserved for standing sprite, no text, no logos, no UI, consistent tower materials and lighting）。背景の群衆は匿名の遠景として可、プレイヤーの実際のビル構造とは区別したイメージCGと明記。実績カードの建物は実ゲーム描画を使用。
|assetId|構図・背景プロンプト要素|表情|発火時の実績/情報|
|---|---|---|---|
|rank_up|sunlit modern tower lobby, festive gold ribbons, upward architectural lines, left clear|achievement|実ランクと解放一覧|
|grand_opening|luxury hotel lobby, reception, flowers, opening ribbon, luggage in distance|joy|販売可能客室・予約状況|
|mall_opening|bright multi-level shopping atrium, opening decorations, distant shoppers|joy|営業店舗数・需要効果|
|winter_sale|warmly lit shopping atrium, winter ornaments, soft snow outside windows|smile|期間・需要効果|
|fireworks|night rooftop observation deck, panoramic city skyline, fireworks behind windows|joy|時間帯・観光効果|
|media_feature|modern office lobby, camera crew in distant background, daylight|smile|取材期間と需要効果|
|master_complete|dramatic illuminated supertall tower skyline, dawn or blue hour, celebratory light|achievement|最終条件・記録|
追加P4候補（優先度低、コードUIで代用可）: first_tenant=明るい入口、first_profit=執務室の窓と夕景、traffic_challenge_clear=EVロビーの明るい通路。CG量産より実ゲーム内の生活・建設・改善演出を優先する。7既存候補は個別に背景/表情/セーフエリアの再検査。アセット制作担当は画像、manifest、prompt、seed/参照、ライセンス、実画面比較を提出。
## 4. 日次便り・イベント履歴
前日締め後に任意パネルを更新。見出し「昨日のビル」、営業利益と前日差、人口/入居、来客/輸送、改善した警告、新規の課題（最大3件）、任意の次のおすすめ1件。欠測は—。当日値と前日値を混ぜない。日次の強制ポップアップなし、HUDの小さな未読マーク。既読は保存、過去の履歴はv0.6集計保持方針。既存イベント履歴から対象・効果・結果・CGへアクセス。終了まとめは期間内の実績のみ、因果を断定しない。
## 5. 実装・検証
#11 HUD/通知/便り、#12/13 代表施設・生活動作、#14 MVP体験、#23 拡張イベント/音響、#24 全画面・演出アセット、#25 性能と長期品質。PR #26の既存機能を再利用、PR #28の試作候補は権利・画風承認待ち。受入FUN-01〜15に加え SCENE-01 各カタログIDの発火・重複キー、02 予告とランダムイベント区別、03 選択期限/費用/スキップ、04 実績カードに実値、05 表情/ローカライズ、06 CG無しでも利用可能、07 イベント結果まとめ、08 設定/履歴/既読の保存。CGの見た目だけで合格しない。
