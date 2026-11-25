# 全84施設 個別アセット制作仕様 v0.4
## データ
[data/spec/facility_assets_v04.json](../data/spec/facility_assets_v04.json) を個別制作の基準とする。84 IDのそれぞれに画像寸法、家具ゾーン（矩形）、入口、歩行ノード/リンク、活動位置、レイヤー、英語positive/negativeプロンプトを定義。設計座標は初期案で画像作成後に実測検査し、承認済みmanifestへ反映する。画像自体は含まない。
## 座標契約
左上原点、1セル128px、1階160px、床線 y=144+160k（kは上から）、床厚16。論理 floorOffset=h-1-k、xOffsetCells=xPx/128（半セル等の小数可、占有セル座標は整数のまま）。入口は原則x=64、交通は個別定義。公開通路に接続する点を各階に置く。内部歩行は見た目用の前面レーン、家具は奥行き方向の背面ゾーン（矩形は配置ガイド、衝突判定ではない）。人物の足アンカーは床線、活動位置も足基準。着席は専用スプライトと椅子前景の重ね順で表現。活動位置は視覚的代表枠であり実シミュレーション定員と別。利用者が枠を超えれば一部省略し実人数はUIに表示。
複数階施設は初版では各階独立の公開通路入口を持つ。館内階移動は公共交通グラフを利用し、視覚ノードから階を瞬間移動しない。吹抜け・大水槽等の個別断面は承認後に入口/床/家具を修正する。EVは高さ可変のため1階タイル+別かご・扉、ダブルデッキは上下連結。階段/エスカレーターは2階モジュール。駐車/屋上などは設置制約を維持。
## 制作順・納品
1. A0床・外壁・柱 → A1ロビー、office、apartment、convenience、cafe → A2階段/EV → A3人物 → A4残MVP → A5拡張70種。
2. 生成モデルが指定比率を出せない場合は大きく生成し、切り出し/余白/再配置で正確な寸法に加工（非等方伸縮禁止）。横長施設はセル境界で分割生成・接合し照明と床線を一致。生成時の数値指示だけで座標精度を保証しない。
3. 施設画像は人物・文字なし、実ブランドなし。各レイヤーは同一原点・同一寸法。EVかごのみ個別サイズ、アンカー記録。照明差分は背景を再生成せずマスクで制御。
4. 保存先 assets/facilities/<id>/、manifest.json、bg/fg/night/closed/construction等。source、モデル・LoRA・seed・prompt・加工手順・license・版番号を記録。公開素材の権利未確認は不合格。
5. 比較シーン: 同種3連続、異種3連続、3階積層、EV接続、25/50/100%倍率、昼夜同一構造。床線誤差0px、人物アンカー誤差0px、入口から代表位置への連結、レイヤー境界、白縁・不要人物なしを検査。
## 個別施設一覧
|ID|施設|画像寸法px|家具/設備|
|---|---|---|---|
|lobby|ロビー|512×160|reception desk; bench seating; indoor planters|
|office|一般オフィス|768×160|computer desks; task chairs; filing cabinets; meeting table|
|apartment|一般住宅|640×160|sofa; dining table; kitchenette; bed; wardrobe|
|convenience|コンビニ|512×160|refrigerated display; snack shelving; checkout counter|
|cafe|カフェ|640×160|espresso counter; pastry case; two-person tables|
|restaurant|レストラン|1024×160|booth seating; dining tables; service counter; kitchen pass|
|retail|一般店舗|768×160|display shelves; product island; checkout|
|restroom|トイレ|256×160|washbasins; opaque cubicle doors; accessible stall|
|cleaning|清掃室|256×160|mop rack; cleaning cart; utility sink|
|security|警備室|384×160|CCTV monitors; duty desk; lockers|
|power|電力設備|512×160|switchgear cabinets; transformer; cable trays|
|water|給水設備|384×160|water tank; pumps; pipe manifold|
|stairs|階段|128×320|straight staircase; handrails; landing|
|elevator_standard|一般EV|256×160（1階モジュール）|steel lift doors; guide rails; compact passenger car|
|office_large|大型オフィス|1536×160|long workstation clusters; glass meeting rooms; printers|
|headquarters|企業本社|2560×320|executive desks; boardroom; reception lounge; conference screens|
|it_office|IT企業|1024×160|dual-monitor workstations; server alcove; collaboration whiteboard|
|bank|銀行|1024×160|teller counters; consultation desks; secure back office|
|law_office|法律事務所|640×160|law bookshelves; consultation table; private desks|
|coworking|コワーキング|1024×160|shared benches; phone booths; lounge seats|
|research_lab|研究所|1536×160|instrument benches; microscopes; clean workstations|
|conference_center|会議センター|1792×320|conference seating rows; lectern; presentation wall; foyer|
|supermarket|スーパー|1536×160|produce bins; refrigerated aisles; checkout lanes|
|bookstore|書店|896×160|tall bookcases; book display table; register|
|apparel|アパレル|768×160|clothing racks; mannequins; fitting-room curtains|
|electronics|家電量販店|1536×160|TV display wall; laptop counters; appliance shelves|
|drugstore|ドラッグストア|768×160|medicine shelving; toiletries; pharmacy-style counter|
|department_store|百貨店|2560×320|cosmetics counters; apparel displays; department checkout|
|gift_shop|雑貨・土産店|640×160|souvenir shelves; gift-wrap counter; display cabinets|
|bakery|ベーカリー|640×160|bread display baskets; glass pastry case; oven behind counter|
|florist|花屋|384×160|flower buckets; potted plants; wrapping bench|
|luxury_boutique|高級ブランド店|1024×160|luxury display vitrines; velvet seating; discreet checkout|
|ramen|ラーメン店|640×160|ramen bar stools; noodle kitchen pass; soup pots|
|diner|定食屋|768×160|family booths; counter seats; open service kitchen|
|fast_food|ファストフード|896×160|order counter; menu board without text; trays; booths|
|izakaya|居酒屋|1024×160|wooden booths; bar counter; lanterns; small plate service|
|fine_dining|高級レストラン|1536×160|linen-covered tables; wine cabinets; elegant service station|
|food_court|フードコート|2304×160|multiple food counters; shared tables; tray return|
|sweets_shop|スイーツ店|640×160|cake display refrigerator; confectionery shelves; small tables|
|buffet|ビュッフェ|1280×160|buffet stations; warming trays; dining tables|
|studio|ワンルーム|384×160|single bed; compact kitchenette; small desk|
|family_home|ファミリー住宅|1024×160|family sofa; dining area; two sleeping zones; kitchen|
|luxury_home|高級住宅|1280×160|designer sofa; spacious kitchen island; master bedroom|
|penthouse|ペントハウス|2304×320|double-height living room; panoramic windows; upper bedroom|
|student_dorm|学生寮|1024×160|bunk beds; study desks; lockers; communal table|
|shared_house|シェアハウス|1024×160|shared kitchen; communal sofa; private room doors|
|hotel_room|ホテル客室|384×160|double bed; bedside lamps; luggage rack; bathroom door|
|hotel_twin|ツインルーム|512×160|two single beds; desk; luggage bench|
|hotel_suite|スイート|1024×160|king bed; separate lounge; premium desk; minibar|
|hotel_lobby|ホテルロビー|1024×160|reception counters; luggage trolley; sofas; check-in queue|
|public_bath|大浴場|1536×160|tiled bathing pools; opaque changing area; wash stations|
|banquet|宴会場|2048×320|round banquet tables; stage; service stations|
|hotel_laundry|リネン室|512×160|industrial washers; dryers; linen racks; folding bench|
|executive_lounge|ラウンジ|1280×160|premium sofas; buffet counter; quiet worktables|
|cinema|映画館|2048×320|tiered theater seats; cinema screen; aisle; entrance foyer|
|arcade|ゲームセンター|1280×160|arcade cabinets; rhythm games; prize counter|
|karaoke|カラオケ|1024×160|soundproof booth doors; sofa; microphones; display screen|
|aquarium|水族館|2816×480|large viewing tanks; blue lighting; visitor promenade|
|gym|フィットネス|1536×160|treadmills; strength machines; mats; changing room door|
|observatory|展望台|2560×160|panoramic windows; telescopes; viewing benches|
|event_hall|イベントホール|2560×320|large stage; audience seats; lighting truss|
|museum|美術館|1792×320|exhibit plinths; framed artworks; gallery partitions|
|spa|スパ|1536×160|treatment couches; warm towels; private opaque partitions|
|library|図書館|1280×160|bookshelves; reading tables; quiet study desks|
|elevator_highspeed|高速EV|256×160（1階モジュール）|high-speed lift doors; glass car; guide rails|
|elevator_express|急行EV|256×160（1階モジュール）|express elevator portal; large passenger car; rails|
|elevator_double_deck|ダブルデッキEV|384×160（1階モジュール）|two linked passenger cabins; paired doors; guide rails|
|elevator_freight|貨物EV|384×160（1階モジュール）|wide industrial freight doors; cargo car; protective rails|
|elevator_vip|VIP EV|256×160（1階モジュール）|premium brushed-metal doors; elegant cabin; rails|
|escalator|エスカレーター|256×320|inclined moving steps; glass balustrade; lower and upper landing|
|sky_lobby|スカイロビー|1536×160|transfer concourse; benches; wayfinding panels without text|
|parking|駐車場|1536×160|marked parking bays; parked unbranded cars; pedestrian strip|
|subway_gate|地下鉄接続|1536×160|ticket gates; station entrance; concourse|
|pedestrian_deck|歩行者デッキ|768×160|covered pedestrian bridge; railings; walking lane|
|hvac|空調設備|640×160|air-handling units; ventilation ducts; control panel|
|network_room|通信設備|512×160|server racks; network patch panels; cable trays|
|waste_room|ゴミ処理|640×160|sealed recycling bins; waste compactor; collection carts|
|loading_dock|搬入口|1024×160|loading bay; pallet racks; hand carts; shutter|
|maintenance|保守室|512×160|tool cabinets; workbench; spare parts shelves|
|fire_control|防災センター|640×160|alarm control consoles; emergency equipment cabinets|
|battery|蓄電池|768×160|battery racks; inverter cabinets; safety partition|
|solar|太陽光設備|1024×160|flat solar panel arrays; support frames; inverter box|
|clinic|診療所|768×160|reception desk; examination couch; privacy screen|
|roof_garden|屋上庭園|1536×160|planters; trees; benches; paved path|
