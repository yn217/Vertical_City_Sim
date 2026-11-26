# 建築・コマンド詳細 v0.2
## 座標
floorIndex(f)=f-1 (f≥1), f (f≤-1)。逆変換は index≥0 なら index+1、それ以外は index。階差は index の差の絶対値。全フロアの表示Yは -160×floorIndex を基本に、カメラ原点から変換。x=0..width-1。占有矩形は半開区間。シャフトは床とは別占有レイヤーだが施設とは重複不可。階段の接続は隣接2階の同一Xに予約する。
## 建築ルール
- 床: 地上1Fは土地支持、上階は各セルの直下床が必要。地下は指定階まで連続掘削・支持条件を満たす。建築中の床は支持・移動には使えない。床を先に完成させる。
- 施設: 完成床、占有空き、ランク、費用を確認。接続不足は警告で配置可能。工事完了後、未接続なら BlockedAccess（契約・利用不可）とし、接続後に Vacant/Operating へ進む。
- 入口: 1Fの外部入口は初期床の中央に存在。ロビー施設は魅力・混雑緩和設備で、外部入口そのものと別。水平公開通路は床が連続した区間、EV/階段入口に接続。
- EV: シャフトの通過階にも建設用床が必要。かごが止まる階の公開通路との接続が必要。途中階非停止を選択可能。配置時は最低2停止階（隣接階でなくても可）。工事期間は60分+10分/階（仮）。
- シャフト延長: 既設EVの上端/下端を外側へ延長できる。追加する各階のシャフト2セルに完成床が必要で、施設・階段・別シャフトとの重複を拒否する。追加階は停止階へ加える。費用は20万円/階、工期は10分/階（初期値）。工事中は既存範囲の運行を維持し、追加範囲は占有予約して他設備との重複を防ぐ。完了時に範囲・停止階・経路グラフを更新する。
- 撤去: 未完成工事の取消は返金なし（初版）。完成施設は新規利用停止→残存人物を退出→撤去。契約中は退去通知、契約解約費=日次賃料×2（仮）を確認画面に表示。参照中シャフトの撤去は禁止。既存稼働施設または人物が唯一の退出経路を失うなら拒否。床の上に物がある場合も拒否。
## コマンド契約
|Command|主要引数|結果|
|---|---|---|
|BuildFloor|floor,xStart,xEnd,expectedRevision|新規床ID一覧、費用|
|PlaceFacility|definitionId,x,floor,expectedRevision|施設ID、完了時刻、警告|
|BuildStairs|x,lowerFloor|接続ID|
|BuildElevator|typeId,x,minFloor,maxFloor,stops[]|shaft/car ID|
|ExtendShaft|shaftId,minFloor,maxFloor|追加費用・工期|
|SetStops|shaftId,stops[]|設定の予約または適用|
|CloseFacility|facilityId,confirmTermination|契約解約確認後に閉鎖開始|
|OpenFacility|facilityId|Closedから再開|
|RemoveFacility|facilityId,confirmTermination|撤去開始/拒否|
|RemoveFloor|floor,xStart,xEnd|撤去セル|
プレビューでは副作用なし。確定時は最新 worldRevision で再検証。STALE_REVISION は再プレビュー。成功時 revision++。無効コマンドは資金・ID採番・占有を変えない。工事開始・完了のイベントは各1回。
## エラーコード
OUT_OF_BOUNDS, RANK_LOCKED, NO_SUPPORT, FLOOR_UNFINISHED, OCCUPIED, INSUFFICIENT_FUNDS, INVALID_STOP, INVALID_EXTENSION, SHAFT_EXTENDING, DEPENDENT_STRUCTURE, WOULD_ISOLATE, ACTIVE_PASSENGERS, CONTRACT_ACTIVE, INVALID_FACILITY_STATE, ALREADY_CLOSED, ACCESS_MISSING, STALE_REVISION。未接続は WARN_ACCESS_MISSING。UIはコードを日本語に変換する。
## 例
1F→2F床建設→工事完了→2Fオフィス配置（未接続警告）→階段建設→接続成立→空室募集。逆順でも不正な稼働は発生しない。階段撤去でオフィスが孤立する場合は拒否し、先に別経路を作るよう案内。
