# マップ・キャンペーン仕様 v0.4
データ: [campaign_maps_v04.json](../data/spec/campaign_maps_v04.json)。実在都市を参考にした架空の条件。各章は独立した新規ビル、資金や施設は引き継がず称号とクリア記録のみ。章の開始前に条件、地域需要、制約、期限、達成目標を表示。
|章|地域|主課題|初期資金|上限|
|---|---|---|---:|---|
|tutorial|初めてのビル|T01-T09|10000万円|地上25/地下3|
|tokyo|都心オフィス街|population:1500 / profitDays:3 / satisfaction:75|15000万円|地上200/地下20|
|osaka|商業都市|commercialFacilities:20 / profitDays:5 / trafficP95Max:100|16000万円|地上200/地下15|
|kobe|港湾観光地区|hotelRooms:20 / hotelOccupancyMin:70 / satisfaction:80|18000万円|地上200/地下15|
|kyoto|景観観光地区|floorsMax:25 / profitDays:5 / satisfaction:85|12000万円|地上25/地下8|
|regional|地方都市|population:300 / profitDays:7 / cashMin:0|9000万円|地上200/地下10|
|airport|空港周辺|hotelRooms:30 / logisticsCompletionMin:90 / trafficP95Max:120|22000万円|地上200/地下20|
|future|未来都市|floors:200 / population:20000 / masterComplete:1|50000万円|地上200/地下20|
|sandbox|フリーランド|自由|100000万円|地上200/地下20|
## 初期条件
全マップ1F中央16セルの完成床＋入口1つ、基礎電力50kW/水20、Day1 06:00停止。施設なし（チュートリアルは専用イベントで契約保証）。seedは固定初期値、フリープレイは変更可。ランク上限とマップ上限の小さい方を採用。未来都市はランク2開始、サンドボックスはMaster/資金無制限切替可能。地下鉄・デッキ接続は研究・立地条件を別途検査。
## 達成条件
populationは恒常人口、profitDaysは連続日次黒字、satisfactionは直近3日評価、trafficP95Maxは観測窓で乗車サンプル5以上・未完了率10%以下も要求、hotelOccupancyMinは直近7日室泊、logisticsCompletionMinは期限内配送率%、floorsは地上最高連続支持階、floorsMaxは地上最高階が指定値以下（京都の建築制約も併用）、commercialFacilitiesは営業中店舗数、cashMinは現金。masterCompleteは研究仕様の最終条件。T01-T09はチュートリアル仕様。判定は日次締め後、期限日の締めも含む。目標をすべて同時満足でクリア、期限超過はチャレンジ失敗表示・継続自由。期限や目標値は暫定で、達成可能性を実測してから正式採用。
## キャンペーンUI
章選択・未解放理由・目標ごとの現在値・期限・達成演出・再挑戦。失敗でデータ消去しない。別スロットで再開/新規。難易度係数と地域係数を各一度適用し、建設費=基準×地域×難易度。外部需要は商業/観光別に乗算、契約需要はオフィス地域係数適用。地域の外部入口流入は総需要を重み配分し二重発生禁止。
## テスト
MAP-01章順ロック、02京都25F制限、03初期資金/設備一致、04期限境界、05目標欠測時未達、06クリア保存と再挑戦、07各章Normal固定シードで達成可能性検証。全章のゲームバランスは未検証。
