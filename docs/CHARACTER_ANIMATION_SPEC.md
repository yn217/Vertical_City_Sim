# 人物・衣装・アニメーション v0.4
## 表現
人物は施設に焼き込まず動的スプライト。正面断面の側面歩行、斜め見下ろし不可。基本スプライト96×96 RGBA、成人描画高72px（64〜80許容、足元固定）、アンカー(48,88)。歩行方向は左/右、正面待機、後ろ姿は必要時のみ。左右反転は対称衣装に限定。全フレームで頭身・足位置・色・服を保持。輪郭の線幅・陰影は代表施設との組合せで承認。遠景LODで個体描画を省略しても人数・状態は維持。
|ID|種別|衣装/小物|必要アクション|
|---|---|---|---|
|office_m|会社員|ネイビースーツ、鞄|walk,idle,work,sit,eat,phone|
|office_f|会社員|グレー系スーツ、トート|walk,idle,work,sit,eat,phone|
|resident_m|住民|カジュアルシャツ、買物袋|walk,idle,sit,rest,shop|
|resident_f|住民|カーディガン、パンツ/スカート|walk,idle,sit,rest,shop|
|visitor_m|来客|休日ジャケット、バッグ|walk,idle,shop,eat,sit|
|visitor_f|来客|カジュアルコート、バッグ|walk,idle,shop,eat,sit|
|tourist|観光客|旅行服、キャリーケース|walk,idle,photo,checkin,rest|
|hotel_guest|宿泊客|旅行服、手荷物|walk,idle,checkin,rest,eat|
|vip|VIP|上質ジャケット、鞄|walk,idle,checkin,sit|
|shop_staff|店員|無地エプロン、名札|walk,idle,checkout,stock|
|food_staff|飲食店員|白シャツ、エプロン|walk,idle,serve,prep|
|hotel_staff|ホテル係|濃紺制服、名札|walk,idle,checkin,serve|
|cleaner|清掃|作業服、清掃台車|walk,idle,clean,push|
|security|警備|警備制服、無線|walk,idle,patrol|
|delivery|物流|作業ジャケット、台車|walk,idle,push,load,unload|
|maintenance|保守|作業服、工具箱|walk,idle,repair|
|medical|医療|白衣、名札|walk,idle,work,serve|
|construction_worker|工事|ヘルメット、作業服|walk,idle,repair|
## フレーム
|action|frames|FPS|loop|
|---|---:|---:|---|
|walk|8|10|yes|
|idle|4|4|yes|
|sit/rest|4|4|yes|
|work/phone/shop/eat/photo|6|6|yes|
|checkout/serve/prep/checkin/stock|6|8|yes|
|clean/push/patrol/load/unload/repair|8|8|yes|
各actionの左右（必要時正面）を別ファイルに保存。スプライトシートは横一列・各96px均等、フレーム間余白0、原点一定。ファイル assets/characters/<id>/<action>_<direction>.png。manifestに frameWidth/Height、frames、fps、loop、anchor、direction、source、license。歩行速度はシミュレーションのm/sに従い位置を補間、アニメは見た目のみ、倍速でも必要に応じ再生FPSを制限する。階段は専用歩行モーションを拡張、EV乗車中はかご内に固定、降車時に正しい床へ。
## 生成
共通: consistent detailed 2D side-view miniature game character, clean silhouette, neutral lighting, same outfit and proportions, transparent background, no text, feet on fixed baseline. 個別衣装を表の通り追加し、1枚の基準立ち姿→左右→歩行→作業の順。同一人物の顔/衣装を参照。生成シートのサイズは後加工で正規化。人物差分は色違い2〜4種を基礎（同一フレームの色マスク可）。台車・鞄は必要時別レイヤー、足/車輪位置の検査。
## 動作対応
AgentState Walking→walk、Waiting→idle、Riding→idle/car occlusion、Using→facility activitySlots.actionに応じwork/sit/eat等、Outside→非表示。装飾スタッフと実物流スタッフを区別、装飾を人数/輸送へ加算しない。表示枠が不足しても論理人数を減らさない。警告時はアイコン、人物の表情は近景のみ。
## 管理アシスタント
等身大アニメイラストを別系統で制作。正面/軽い斜め、通常・笑顔・喜び・困惑・警告・達成の6差分、透過PNG 1024×1536目安、頭・腰位置統一、左右手や小物は差分可。名前・正式衣装・キャラクターデザインは承認待ち。イベントCGは1920×1080基準、UI・文字なしの背景と立ち絵を分離。
## 検査
全フレーム足元誤差0px、寸法一致、透過、服装連続性、左右の向き、歩行ループ、床/EV接続、LOD切替、人物が家具前景で不自然に切れない。代表施設3×3に人物を重ねて承認してから量産。素材は未制作。
