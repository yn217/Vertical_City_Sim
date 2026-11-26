# イベントイラスト制作仕様 v0.8 (2026-11-26)
## 目的
イベントCGを増やし、序盤から達成感・生活感・問題解決を視覚化する。既存 v0.7 の演出カタログを拡張する**イラスト制作仕様**であり、既存の経営効果・発火確率・料金・ゲームルールは変更しない。既存7枚の候補を保持、追加24枚、合計31枚の制作計画。追加画像は未生成。A=先行制作、B=第2バッチ。P4/P5は表示を接続する実装段階で、画像制作自体は先行可能。
## 既存候補の取り扱い
PR #28（5a014e3）の manifest を確認。rank_up / grand_opening / mall_opening / winter_sale / fireworks / media_feature / master_complete の7枚、1920×1080。候補であり main 未マージ。頭の余白不足・髪飾り差・キャラ焼き込み・商用権利未確認・ゲーム内表示未検証が報告されている。重複生成は不要、品質不合格の場合だけ修正案を作成。髪型・衣装・キャラ識別は承認済みリファレンスに揃える。小春六花/LoRAの権利未確認時は試作用に限定。
## 絵の種類と構成
- 今回の24枚はキャラクターと背景を一体化した**イベント一枚絵**。ポーズと背景の相互作用（着席、案内、書類、表情）が重要。既存v0.7の会話用背景単体とは別の種類。キャラ入りCGの上に同じ立ち絵を重ねない。会話モードでは別途背景単体+立ち絵を使用し、必要な場合のみ背景差分を制作する。
- 1920×1080 PNG、16:9、文字・UI・ロゴなし。イベント画面は下20%に会話/UIを載せるため、顔・重要な手・小物は重ならないよう配置。上下左右5%の余白。立ち絵と違い正面断面に限定せず、場面に応じた自然なパース。全身・膝上・腰上・後ろ姿・俯瞰・風景主体を混ぜる。すべて同じ正面腰上・同じ笑顔にしない。
- キャラの特徴とLoRAトリガー/衣装プロンプトは現行承認済み参照設定から別途合成する。個別プロンプトにはシーン・構図・動作・表情を中心に記載。既存PR #28のAnima/ComfyUI設定は候補として参照可、モデル/LoRA/seedを勝手に正式確定しない。原画と加工後を分離。生成サイズが異なる場合は等方拡大+クロップ/余白調整、非等方伸縮禁止。最終確認は1920×1080のUIオーバーレイで行う。
## 追加制作リスト
|優先|段階|ID|イベント|発生条件|表情・構図|
|---|---|---|---|---|---|
|A|P4|first_floor|初めての増築|2F以上の床を初めて完成|joy：地上から建設中の小さなビルを見上げる。左側に全身、右側に増築階。片手で図面を抱え、空いた手で上を指す。|
|B|P4|construction_complete|新施設の完成|初めての非交通施設の工事完了|smile：完成した空のオフィス。斜め横からの膝上、窓や机を見せながら片手で紹介する。|
|A|P4|first_tenant|最初の入居者|初契約成立（first_contract）|joy：入口で来館した新入居者を迎える。右寄り膝上、軽くお辞儀、相手は背中のみ。|
|A|P4|first_customer|初めてのお客様|直営店舗で初取引完了|joy：小さな店のレジ前、斜めからの腰上。買い物客が紙袋を受け取り、管理担当が胸元で小さくガッツポーズ。|
|A|P4|first_profit|初めての黒字|初日次営業利益が正|achievement：夕方の管理室。机に座り、報告書を見て両手を小さく握って喜ぶ。机と窓を含む中景。|
|B|P4|rush_hour|朝の通勤ラッシュ|実際の出勤需要が増えた最初の日|normal：高い位置からロビー全景、人物は手前横顔で小さく。通勤者が列を作り、手元のタブレットを確認する。|
|B|P4|lunch_time|にぎわうランチタイム|初の昼食訪問完了|smile：カフェのテーブル越しの座り姿。飲み物と昼食を手前に、奥で会社員が食事。|
|B|P4|night_lights|街の灯り|営業中のビルで初めて夜景時間帯に到達|smile：窓越しに街を眺める後ろ姿、斜め横から顔が少し見える。夜景が画面の大半。|
|A|P4|elevator_congestion|エレベーターに大行列|既存交通混雑警告の開始（congestion_warning）|warning：右側に実際の待ち列を想起させる人々、左手前に管理担当の膝上。タブレットを持ち、眉を寄せて列を確認。|
|A|P4|traffic_recovered|混雑解消！|同一混雑episodeの回復条件成立（比較可否はv0.7）|joy：混雑絵と同じロビー・カメラ・照明。列が短くなり、人がスムーズに乗る。管理担当は安堵して微笑む。|
|B|P4|utility_shortage|設備容量不足|既存供給不足警告開始（utility_shortage）|warning：設備管理室でモニターを確認。横顔寄りの中景、設備ラックと警告ランプ。誇張した火災は描かない。|
|B|P4|utility_restored|設備復旧|同一設備警告が95%以上で解消（UTILITY_RECOVERED）|joy：容量不足絵と同じ管理室・構図。正常灯が戻り、安堵して胸に手を添える。|
|A|P4|turnaround|赤字からの逆転|3日連続赤字後の3日連続営業黒字|achievement：机から立ち上がり、決算資料を胸に抱えて喜ぶ。朝日の管理室、広めの膝上。|
|A|P4|seasonal_market|季節の商業キャンペーン|PR #26 seasonal_market の選択可能イベント成立|smile：店舗通路で無地の広告パネルを検討。斜め膝上、手に企画用紙。商店装飾は季節を限定しない。|
|A|P4|traffic_challenge_clear|交通改善チャレンジ成功|同一OD比較の合格（v0.6）|achievement：交通管理室で椅子から身を乗り出し、片手を高く掲げる。大きな路線図画面は文字なし、成功感を強く。|
|A|P5|full_house|ホテル満室達成|販売可能客室10以上で初全室泊（ホテル群）|achievement：ホテル受付で予約台帳を見て嬉しそうに驚く。受付越しの腰上、奥に宿泊客と荷物。|
|B|P5|cinema_show_end|上映終了・一斉退場|初の実上映終了|normal：映画館の扉から観客が出てくる。管理担当は奥側の全身で案内。|
|B|P5|business_expo|ビジネス展示会|既存会議場イベント成立|smile：展示会場の入口で来場者を案内。斜め全身、ブースと天井照明、参加者。|
|B|P5|summer_sale|夏の商業フェア|既存夏フェア成立|joy：明るい商業フロア。夏らしい青白の飾り、買物袋を手にした弾むような全身。|
|B|P5|equipment_fault|設備故障|実故障イベント開始|warning：EV機械室の外から保守員と話す。二人の横顔、管理担当はチェック表を持つ。|
|B|P5|typhoon|台風の接近|既存台風イベント成立|warning：高層階の窓から荒天を見る。後ろ斜めの膝上、雨粒と風に揺れる街路樹。安全な室内。|
|B|P5|blackout|停電発生|既存停電イベント成立|warning：薄暗いロビー、非常灯のみ。手元ライトを持ち落ち着いて案内する全身。|
|B|P5|disaster_recovered|通常営業へ復帰|障害効果終了かつ対象供給復旧|joy：復旧したロビーの明るい照明。入口から光、人々が再び歩き始める。管理担当は肩の力を抜いて笑う。|
|B|P5|skyline_milestone|高層ビルの成長記念|連続支持完成階25/50/100/150/200初突破、25FのみP4可|achievement：屋外からビルを見上げる超広角。手前に小さな後ろ姿、片手で記念撮影。階数は画像で断定しない。|
## 個別制作指示
各行の実際の英語プロンプト（共通条件＋個別シーン）、negative、セリフ、保存先は [event_cg_production_v08.json](../data/spec/event_cg_production_v08.json) と [event_cg_prompts_v08.txt](../data/spec/event_cg_prompts_v08.txt) に登録。TXTは1行1画像、ID等を含まないpositive promptのみで、ComfyUIのリスト入力へ使用可能。行番号とIDはJSON内の配列順。negative共通はJSONに保持。キャラLoRAトリガーや制服参照はワークフロー側で共通追加する。
### 01 初めての増築 — first_floor
- 発生: 2F以上の床を初めて完成。表示重複キー: run。
- 画面: 地上から建設中の小さなビルを見上げる。左側に全身、右側に増築階。片手で図面を抱え、空いた手で上を指す。
- セリフ: 「初めの一歩ですね。ここから、私たちのビルを育てていきましょう！」 詳細遷移: 建設。
- Scene prompt: full-body wide shot from street level, standing at the left holding rolled architectural plans against the chest and pointing up with the other hand, looking up at a modest two-story building under construction, scaffolding, clear morning sky, hopeful delighted smile
- 保存: `assets/events/cg/first_floor.png`。状態: 未生成。

### 02 新施設の完成 — construction_complete
- 発生: 初めての非交通施設の工事完了。表示重複キー: run。
- 画面: 完成した空のオフィス。斜め横からの膝上、窓や机を見せながら片手で紹介する。
- セリフ: 「工事が終わりました。営業できる状態か確認しましょう。」 詳細遷移: 施設詳細。
- Scene prompt: three-quarter knee-up shot, standing beside a newly finished empty office, one open palm presenting clean desks and chairs, sunlight streaming through tall windows, satisfied smile, freshly completed interior
- 保存: `assets/events/cg/construction_complete.png`。状態: 未生成。

### 03 最初の入居者 — first_tenant
- 発生: 初契約成立（first_contract）。表示重複キー: run。
- 画面: 入口で来館した新入居者を迎える。右寄り膝上、軽くお辞儀、相手は背中のみ。
- セリフ: 「ついに最初のテナントが決まりました！」 詳細遷移: 契約詳細。
- Scene prompt: medium-wide three-quarter shot at a bright modest building entrance, welcoming the first office tenant with a small polite bow and open hand, visitor seen from behind carrying a briefcase, cheerful relieved smile, morning sunlight
- 保存: `assets/events/cg/first_tenant.png`。状態: 未生成。

### 04 初めてのお客様 — first_customer
- 発生: 直営店舗で初取引完了。表示重複キー: run。
- 画面: 小さな店のレジ前、斜めからの腰上。買い物客が紙袋を受け取り、管理担当が胸元で小さくガッツポーズ。
- セリフ: 「最初の売上が入りました！ お客様に来ていただけましたね。」 詳細遷移: 店舗売上。
- Scene prompt: medium shot beside a small shop checkout counter, a customer receiving a plain paper shopping bag from a clerk, coordinator making a small celebratory fist close to her chest, beaming delighted expression, stocked shelves, warm daylight
- 保存: `assets/events/cg/first_customer.png`。状態: 未生成。

### 05 初めての黒字 — first_profit
- 発生: 初日次営業利益が正。表示重複キー: run。
- 画面: 夕方の管理室。机に座り、報告書を見て両手を小さく握って喜ぶ。机と窓を含む中景。
- セリフ: 「やりました、初めての黒字です！」 詳細遷移: 日次収支。
- Scene prompt: medium shot of the coordinator seated at a management desk, looking at a financial report with abstract unreadable graphs, both hands making small excited fists near her chest, bright relieved smile, orange sunset city skyline through the window
- 保存: `assets/events/cg/first_profit.png`。状態: 未生成。

### 06 朝の通勤ラッシュ — rush_hour
- 発生: 実際の出勤需要が増えた最初の日。表示重複キー: run。
- 画面: 高い位置からロビー全景、人物は手前横顔で小さく。通勤者が列を作り、手元のタブレットを確認する。
- セリフ: 「朝の通勤時間です。人の流れを観察してみましょう。」 詳細遷移: 交通分析。
- Scene prompt: wide elevated interior shot of a busy morning office lobby, coordinator in side profile at the near edge checking a tablet, streams of office workers and orderly elevator queues, cool morning light, focused attentive expression
- 保存: `assets/events/cg/rush_hour.png`。状態: 未生成。

### 07 にぎわうランチタイム — lunch_time
- 発生: 初の昼食訪問完了。表示重複キー: run。
- 画面: カフェのテーブル越しの座り姿。飲み物と昼食を手前に、奥で会社員が食事。
- セリフ: 「お昼時は飲食店にも人が集まりますね。」 詳細遷移: 飲食店利用。
- Scene prompt: seated three-quarter medium shot across a cafe table, holding a cup of coffee, cheerful relaxed smile, lunch tray in foreground, office workers eating at nearby tables, bright noon light, lively comfortable atmosphere
- 保存: `assets/events/cg/lunch_time.png`。状態: 未生成。

### 08 街の灯り — night_lights
- 発生: 営業中のビルで初めて夜景時間帯に到達。表示重複キー: run。
- 画面: 窓越しに街を眺める後ろ姿、斜め横から顔が少し見える。夜景が画面の大半。
- セリフ: 「夜になると、ビルの表情も変わりますね。」 詳細遷移: 観察。
- Scene prompt: wide rear three-quarter shot, standing beside a large window watching the illuminated city at blue hour, one hand resting lightly on the window sill, quiet contented profile, warm interior lights against deep blue skyline, scenery dominates
- 保存: `assets/events/cg/night_lights.png`。状態: 未生成。

### 09 エレベーターに大行列 — elevator_congestion
- 発生: 既存交通混雑警告の開始（congestion_warning）。表示重複キー: episode。
- 画面: 右側に実際の待ち列を想起させる人々、左手前に管理担当の膝上。タブレットを持ち、眉を寄せて列を確認。
- セリフ: 「待ち時間が長くなっています。交通分析で原因を確認しましょう。」 詳細遷移: 交通分析。
- Scene prompt: medium-wide shot of a crowded elevator lobby, long orderly queue of tired office workers in the right background, coordinator at left foreground holding a tablet, knitted eyebrows and concerned focused gaze toward the queue, busy daylight, no panic
- 保存: `assets/events/cg/elevator_congestion.png`。状態: 未生成。

### 10 混雑解消！ — traffic_recovered
- 発生: 同一混雑episodeの回復条件成立（比較可否はv0.7）。表示重複キー: episode。
- 画面: 混雑絵と同じロビー・カメラ・照明。列が短くなり、人がスムーズに乗る。管理担当は安堵して微笑む。
- セリフ: 「混雑が落ち着きました！ 待ち時間の変化を確認してみましょう。」 詳細遷移: 改善結果。
- Scene prompt: same elevator lobby, camera angle and daylight as the congestion illustration, short orderly queue and passengers boarding smoothly, coordinator at left foreground lowering the tablet with a relieved open smile and a small celebratory fist, calm bright atmosphere
- 保存: `assets/events/cg/traffic_recovered.png`。状態: 未生成。

### 11 設備容量不足 — utility_shortage
- 発生: 既存供給不足警告開始（utility_shortage）。表示重複キー: episode。
- 画面: 設備管理室でモニターを確認。横顔寄りの中景、設備ラックと警告ランプ。誇張した火災は描かない。
- セリフ: 「設備の供給が不足しています。必要容量を確認しましょう。」 詳細遷移: 設備分析。
- Scene prompt: side-profile medium shot in a building utility control room, pointing at an abstract amber warning indicator on a control monitor, serious attentive expression, electrical cabinets and pipes in background, subdued cool light, no fire, no smoke
- 保存: `assets/events/cg/utility_shortage.png`。状態: 未生成。

### 12 設備復旧 — utility_restored
- 発生: 同一設備警告が95%以上で解消（UTILITY_RECOVERED）。表示重複キー: episode。
- 画面: 容量不足絵と同じ管理室・構図。正常灯が戻り、安堵して胸に手を添える。
- セリフ: 「供給が回復しました。ひと安心ですね。」 詳細遷移: 供給実績。
- Scene prompt: same utility control room and framing as the shortage illustration, normal steady green indicators, coordinator relaxing her shoulders with one hand over her chest, relieved warm smile, brighter neutral lighting
- 保存: `assets/events/cg/utility_restored.png`。状態: 未生成。

### 13 赤字からの逆転 — turnaround
- 発生: 3日連続赤字後の3日連続営業黒字。表示重複キー: episode。
- 画面: 机から立ち上がり、決算資料を胸に抱えて喜ぶ。朝日の管理室、広めの膝上。
- セリフ: 「赤字から立て直せました！ ここまでの改善を振り返りましょう。」 詳細遷移: 経営比較。
- Scene prompt: knee-up dynamic shot beside a management desk, rising from the chair with a report held close to the chest, triumphant relieved smile and bright eyes, early morning sunlight, scattered previous reports without readable text, sense of a hard-earned recovery
- 保存: `assets/events/cg/turnaround.png`。状態: 未生成。

### 14 季節の商業キャンペーン — seasonal_market
- 発生: PR #26 seasonal_market の選択可能イベント成立。表示重複キー: event_instance。
- 画面: 店舗通路で無地の広告パネルを検討。斜め膝上、手に企画用紙。商店装飾は季節を限定しない。
- セリフ: 「商業キャンペーンの機会です。広告の規模を選びましょう。」 詳細遷移: 広告選択。
- Scene prompt: three-quarter knee-up shot in a small shopping arcade with colorful neutral seasonal decorations, examining a blank advertising mockup on a clipboard, thoughtful excited smile, shop windows and shoppers in background, no specific holiday
- 保存: `assets/events/cg/seasonal_market.png`。状態: 未生成。

### 15 交通改善チャレンジ成功 — traffic_challenge_clear
- 発生: 同一OD比較の合格（v0.6）。表示重複キー: challenge_attempt。
- 画面: 交通管理室で椅子から身を乗り出し、片手を高く掲げる。大きな路線図画面は文字なし、成功感を強く。
- セリフ: 「成功です！ 同じ需要条件で、輸送を改善できました。」 詳細遷移: チャレンジ結果。
- Scene prompt: dynamic medium-wide shot in a transport control room, leaning forward from a chair and raising one fist high in celebration, delighted open smile, large abstract elevator route diagrams and green indicators on screens without readable text, energetic cinematic lighting
- 保存: `assets/events/cg/traffic_challenge_clear.png`。状態: 未生成。

### 16 ホテル満室達成 — full_house
- 発生: 販売可能客室10以上で初全室泊（ホテル群）。表示重複キー: hotel_group。
- 画面: ホテル受付で予約台帳を見て嬉しそうに驚く。受付越しの腰上、奥に宿泊客と荷物。
- セリフ: 「満室達成です！ 清掃とチェックインも確認しましょう。」 詳細遷移: ホテル稼働率。
- Scene prompt: medium shot across an elegant hotel reception counter, looking down at a reservation tablet in delighted surprise, one hand near the cheek, luggage and arriving guests softly visible behind, warm polished hotel interior
- 保存: `assets/events/cg/full_house.png`。状態: 未生成。

### 17 上映終了・一斉退場 — cinema_show_end
- 発生: 初の実上映終了。表示重複キー: run。
- 画面: 映画館の扉から観客が出てくる。管理担当は奥側の全身で案内。
- セリフ: 「上映が終わりました。これから退出するお客様の交通に注目です。」 詳細遷移: 交通分析。
- Scene prompt: wide shot of a cinema foyer after a screening, groups of visitors exiting theater doors toward the elevator lobby, coordinator standing full body off-center gesturing politely toward the exit, warm cinema lighting, organized crowd
- 保存: `assets/events/cg/cinema_show_end.png`。状態: 未生成。

### 18 ビジネス展示会 — business_expo
- 発生: 既存会議場イベント成立。表示重複キー: event_instance。
- 画面: 展示会場の入口で来場者を案内。斜め全身、ブースと天井照明、参加者。
- セリフ: 「展示会が始まりました。来館ピークに備えましょう。」 詳細遷移: 予約・交通。
- Scene prompt: full-body three-quarter wide shot at a modern business exhibition entrance, presenting the exhibition hall with an open arm, professional bright smile, booth displays and attendees in the distance, architectural ceiling lights, no readable signs
- 保存: `assets/events/cg/business_expo.png`。状態: 未生成。

### 19 夏の商業フェア — summer_sale
- 発生: 既存夏フェア成立。表示重複キー: year。
- 画面: 明るい商業フロア。夏らしい青白の飾り、買物袋を手にした弾むような全身。
- セリフ: 「夏のフェアです！ いつもより多くのお客様が見込まれます。」 詳細遷移: 需要・交通。
- Scene prompt: full-body candid shot in a sunlit shopping atrium decorated with blue and white summer ornaments, carrying plain shopping bags, light lively step and cheerful smile, distant shoppers, bright summery colors, no readable signs
- 保存: `assets/events/cg/summer_sale.png`。状態: 未生成。

### 20 設備故障 — equipment_fault
- 発生: 実故障イベント開始。表示重複キー: episode。
- 画面: EV機械室の外から保守員と話す。二人の横顔、管理担当はチェック表を持つ。
- セリフ: 「設備が故障しました。修理と代替経路を確認しましょう。」 詳細遷移: 保守。
- Scene prompt: side-angle medium-wide shot outside an elevator machine room, coordinator holding a maintenance checklist and listening to a technician in workwear, serious concerned expression, closed equipment panels and steady amber indicator, no sparks or injuries
- 保存: `assets/events/cg/equipment_fault.png`。状態: 未生成。

### 21 台風の接近 — typhoon
- 発生: 既存台風イベント成立。表示重複キー: event_instance。
- 画面: 高層階の窓から荒天を見る。後ろ斜めの膝上、雨粒と風に揺れる街路樹。安全な室内。
- セリフ: 「台風が接近しています。屋上施設と設備の状況を確認しましょう。」 詳細遷移: 設備・営業。
- Scene prompt: rear three-quarter knee-up shot inside a tower management office during a storm, looking through rain-streaked windows at windy trees and gray city buildings, holding a tablet, worried focused profile, muted storm light, safely indoors
- 保存: `assets/events/cg/typhoon.png`。状態: 未生成。

### 22 停電発生 — blackout
- 発生: 既存停電イベント成立。表示重複キー: event_instance。
- 画面: 薄暗いロビー、非常灯のみ。手元ライトを持ち落ち着いて案内する全身。
- セリフ: 「停電が発生しました。安全な移動経路と電力供給を確認しましょう。」 詳細遷移: 復旧状況。
- Scene prompt: medium-wide full-body shot in a dim tower lobby during a power outage, steady emergency lighting, coordinator holding a small flashlight aimed down and calmly directing visitors with an open palm, concerned but composed expression, no panic, no fire
- 保存: `assets/events/cg/blackout.png`。状態: 未生成。

### 23 通常営業へ復帰 — disaster_recovered
- 発生: 障害効果終了かつ対象供給復旧。表示重複キー: episode。
- 画面: 復旧したロビーの明るい照明。入口から光、人々が再び歩き始める。管理担当は肩の力を抜いて笑う。
- セリフ: 「通常営業に戻りました。復旧までの対応を振り返りましょう。」 詳細遷移: 復旧結果。
- Scene prompt: wide shot of a restored bright tower lobby, normal ceiling lighting and visitors walking calmly again, coordinator near the entrance with relaxed shoulders and a relieved smile, soft daylight, hopeful atmosphere
- 保存: `assets/events/cg/disaster_recovered.png`。状態: 未生成。

### 24 高層ビルの成長記念 — skyline_milestone
- 発生: 連続支持完成階25/50/100/150/200初突破、25FのみP4可。表示重複キー: run_threshold。
- 画面: 屋外からビルを見上げる超広角。手前に小さな後ろ姿、片手で記念撮影。階数は画像で断定しない。
- セリフ: 「また一つ、高さの節目に到達しました！」 詳細遷移: 成長記録。
- Scene prompt: extreme wide architectural shot from a plaza looking up at a tall modern tower, coordinator small in the foreground seen from behind taking a commemorative photo with a phone, clear blue sky and upward architectural lines, proud celebratory mood, no floor numbers
- 保存: `assets/events/cg/skyline_milestone.png`。状態: 未生成。
## 比較ペア・制作順
最初に A から first_tenant / first_profit / elevator_congestion / traffic_recovered / seasonal_market の5枚を生成し、同じ画風・制服・髪飾り・表情差・手・構図の品質を確認。混雑→解消は同じロビー・カメラ・時刻帯・構造を画像参照/部分編集で固定し、待ち列と表情を変える。utility_shortage→utility_restored も同様に同一管理室・カメラを保持。改善カードの数値や実際の施設形状はゲームUIで生成し、CGはイメージ絵として使用。残A→Bの順。通常日常CGは初回だけ任意で見られる記念絵とし、毎日ポップアップを発生させない。
## 発火・表示・実装
- v0.7 cueIdを既存DomainEvent/通知コードに紐付ける。PR #26の runtime data/events/definitions.json を確認した範囲では first_tenant→first_contract、elevator_congestion→congestion_warning、utility_restored→utility_shortage の endNotificationCode UTILITY_RECOVERED。seasonal_market は既存選択イベントID。その他は該当システムから確定イベントを受ける。未実装の発火条件を画像用に捏造しない。演出フック不足は関連Issueで追加、ゲームルールは変更しない。
- 通常は通知・リボン・バナー・履歴に「イラストを見る」を追加、ユーザーが開いた時だけCGを表示。警告は画像よりも原因/対象/対策を優先し、毎回CGを強制表示しない。初達成はrun/閾値ごと、警告・回復はepisodeごと、季節は年ごと。回復の比較データ不足時は改善率を出さない。選択イベントのみ既存の確認画面から費用/効果を選ぶ。seasonal_market の広告費や倍率は正規実行時定義を参照（PRの値は無料15%、有料50万円25%、2日だが仕様レビュー未完）、絵・セリフから効果を二重適用しない。CGを閉じてもイベント選択を勝手に確定しない。
- 画像を読み込めない、未生成、権利未承認、設定OFFの場合でも同じ通知/選択/実績/詳細への導線を提供。CGは実ゲームスクショではなくイメージ、階数/売上/実人数を絵に固定しない。セーブは既読とdedupeキー、選択の状態のみ。ロード直後の再生連打なし。
## 納品・レビュー
1枚ごとにassetId、source、model、LoRA、weights、seed、positive/negative、参照画像、加工手順、最終寸法、license、approvalをmanifestに記録。既存manifestを上書き消去せず追記/版管理。正式候補と試作を分離する。ファイル名はIDのまま、大小文字統一。比較ペアはcontact sheetで確認。AI出力をそのまま合格にしない。
|試験|合格条件|
|---|---|
|CG-01|全24ID重複なし、既存7と非重複、画像/manifest/プロンプト一致|
|CG-02|1920×1080・文字/ロゴ/不要UIなし、顔/手/髪飾りが切れない|
|CG-03|キャラ衣装・顔・髪型/飾り一貫、指・小物・建築の破綻なし|
|CG-04|同一比較ペアの構造・画角・光を保持、状況差が明確|
|CG-05|24枚の場面・表情・動作・構図の違いが一覧で識別可能|
|CG-06|実画面で下部会話/ボタンに重要部分が隠れない、1280×720/1920×1080|
|CG-07|発火条件・重複・画像なし/スキップ・セーブ復元、ゲーム結果が一致|
|CG-08|権利、生成元・ライセンス、正式承認が確認済みでない画像は配布しない|
関連: #23（イベント・音響）、#24（アセット品質）、#14（P4体験）、PR #28（既存候補）。本作業で画像を生成したりPRをマージしたりしない。
