class_name AppLocale
extends RefCounted

enum LanguageMode { AUTO, ZH_TW, EN }

const TITLE_BASE := preload("res://assets/type/BarlowCondensed-BlackItalic.ttf")
const BODY_BASE := preload("res://assets/type/Barlow-SemiBold.ttf")
const CJK_BASE := preload("res://assets/type/NotoSansTC-Variable.ttf")

static var mode: int = LanguageMode.AUTO
static var system_locale_override := ""
static var _title_font: FontVariation
static var _body_font: FontVariation

const METRO_STOP_ZH := {
	"FINANCIAL CORE": "金融中心",
	"CIVIC CIRCLE": "凱旋圓環",
	"UPTOWN PARK": "上城公園",
}

const EXACT_ZH := {
	"POSTCARD RALLY": "明信片拉力賽",
	"WHAT THE": "這是什麼",
	"FUN CAR": "好玩小車",
	"COURSE": "賽道",
	"CAR": "車輛",
	"EVENT": "賽事",
	"ROUTE": "路線",
	"MAP": "地圖",
	"DRIVE  ››": "出發  ››",
	"RACE  ››": "開賽  ››",
	"EXPLORE  ››": "探索  ››",
	"ROOM  ››": "對戰房  ››",
	"TEST DRIVE  ››": "試駕  ››",
	"TAKE CALL  ››": "出勤  ››",
	"TAKE JOB  ››": "接單  ››",
	"FREE DRIVE": "自由駕駛",
	"EVENTS": "賽事模式",
	"ALDER VALE RAILWAY": "阿爾德谷鐵路",
	"Alder Vale Railway": "阿爾德谷鐵路",
	"ORCHARD LANE": "果園巷",
	"SUNBROOK ROAD": "陽溪路",
	"FLY  ›": "飛行  ›",
	"FLY": "飛行模式",
	"RAILWAY": "鐵路模式",
	"METRO": "地鐵",
	"TRAIN": "列車",
	"SERVICE": "行車",
	"START": "起站",
	"START STATION": "選擇起站",
	"WEST ARCADE": "西側拱廊站",
	"LIBRARY SQUARE": "圖書館廣場站",
	"LANTERN WALK": "燈籠步道站",
	"GARDEN COURT": "花園廣場站",
	"EAST ARCADE": "東側拱廊站",
	"UNDERGROUND SHUTTLE": "地下區間車",
	"CROSS-VALE SHUTTLE": "穿谷區間車",
	"SURFACE SHUTTLE": "地面區間車",
	"METRO EMU3000": "地鐵 EMU3000",
	"METRO EMU": "地鐵電車",
	"4-CAR METRO EMU  ·  65 KM/H": "四節地鐵電車  ·  65 公里/時",
	"REVERSE DIRECTION": "反向出發",
	"FORWARD DIRECTION": "正向出發",
	"SWITCH ENDS": "換端駕駛",
	"CHANGE ENDS": "換端駕駛",
	"STOP TO CHANGE ENDS": "停車後換端",
	"CLOSE DOORS": "請關閉車門",
	"TERMINAL ONLY": "限終點站換端",
	"TERMINAL": "終點站",
	"TRACK MAP": "軌道路線圖",
	"CLOSE MAP": "關閉地圖",
	"UNDERGROUND": "地下",
	"SURFACE ENTRY": "地面入口",
	"FREE RUN": "自由行駛",
	"POINTS LOCKED": "道岔已鎖定",
	"CENTRAL MARKET": "中央市場站",
	"NEXT STATION": "下一站",
	"DRIVER VIEW": "駕駛視角",
	"SURFACE": "地面",
	"TUNNEL": "隧道",
	"GARAGE": "車庫",
	"INSPECT": "賞車",
	"PHOTO MODE": "拍照模式",
	"BACK": "返回",
	"RESET": "重生",
	"RESET VIEW": "重設視角",
	"SHOW HUD": "顯示介面",
	"HIDE HUD": "隱藏介面",
	"SETTINGS": "設定",
	"DRIVING SETTINGS": "遊戲設定",
	"CONTROLS": "操控",
	"COMFORT": "畫面與語言",
	"CANCEL": "取消",
	"DEFAULTS": "恢復預設",
	"APPLY": "套用",
	"PAUSED": "已暫停",
	"RESUME": "繼續",
	"RESTART": "重新開始",
	"CALIBRATE": "校正",
	"PAINT": "塗裝",
	"BODY KIT": "外觀套件",
	"CHANGE EVENT": "切換賽事",
	"CHANGE MAP": "切換地圖",
	"CENTRE CONTROLS": "校正操控",
	"FINISH": "完賽",
	"RETRY": "再試一次",
	"REMATCH": "再戰一局",
	"NEXT STAGE": "下一賽段",
	"START CUP": "開始盃賽",
	"START CUP OVER": "重開盃賽",
	"START LESSON": "開始駕訓",
	"REPLAY BEST LAP": "重播最佳單圈",
	"REPLAY UNAVAILABLE": "尚無重播",
	"PLAY": "播放",
	"PAUSE": "暫停",
	"RESULT": "成績",
	"TIME UP": "時間到",
	"TRY AGAIN": "再接再厲",
	"PASSED": "通過考驗",
	"DUTY LOG": "勤務紀錄",
	"METRO DISPATCH": "城市派遣",
	"METRO ROADSIDE TOW": "城市道路救援",
	"WINCH THE COUPE AND UNLOAD AT MIDTOWN REPAIR.": "將故障跑車絞上平板，送到市中心維修站卸車。",
	"BACK UP TO THE DISABLED COUPE": "倒車靠近故障跑車",
	"DISABLED COUPE": "故障跑車",
	"STOP BEFORE OPERATING THE WINCH": "請停妥後操作絞盤",
	"ALIGN THE REAR OF THE BED INSIDE THE MARKED BAY": "把平板後端對準標示格位",
	"UNLOAD AT MIDTOWN REPAIR": "在市中心維修站卸車",
	"PULL FULLY INTO THE MARKED UNLOAD BAY": "請將整輛車駛入卸車格",
	"UNLOADING COUPE FOR HANDOFF": "卸下跑車並交班",
	"WINCH RUNNING": "絞盤操作中",
	"MIDTOWN DRAIN WORK": "市中心排水清障",
	"CLEAR TWO BLOCKAGES ON MIDTOWN BOULEVARD, STOW THE BUCKET AND HAND OVER.": "清除市中心大道的兩處堵塞，收妥鏟斗後交班。",
	"MIDTOWN DRAIN A": "市中心排水溝 A",
	"MIDTOWN DRAIN B": "市中心排水溝 B",
	"YELLOW HOPPER": "黃色料斗",
	"FACE THE BLOCKAGE IN THE MARKED BAY": "停進標示格位並面向堵塞處",
	"CENTER ON THE MARKS AND STOP": "對準中央標線並停穩",
	"BUCKET AT THE BLOCKAGE": "鏟斗已對準堵塞處",
	"TIP THE LOADED BUCKET OVER THE YELLOW HOPPER": "將鏟斗內的土石卸入黃色料斗",
	"HOPPER ALIGNED · TIP NOW": "已對準料斗，可卸料",
	"WAIT FOR THE BUCKET TO SWING OVER YELLOW": "等待鏟斗轉到黃色料斗上方",
	"STOW THE EMPTY BUCKET": "收妥空鏟斗",
	"WAIT FOR THE BUCKET TO RETRACT": "等待鏟斗收回",
	"ALL BLOCKAGES CLEARED": "堵塞已全數清除",
	"CLEARED": "已清除",
	"SPILLS": "灑落",
	"BUCKET STOWED": "鏟斗已收妥",
	"HAND OVER AT THE MARKED BAY": "在標示格位交班",
	"STOP IN THE MARKED BAY": "請停妥於標示格位內",
	"DIG": "挖取",
	"TIP": "卸料",
	"STOW": "收妥鏟斗",
	"HAND OVER": "交班",
	"NORTH RING RANGE": "北環試射場",
	"DAMAGE TWO VACANT BUILDINGS. HAND OVER.": "砲擊兩棟空屋後交班。",
	"VACANT BUILDING A": "指定空屋 A",
	"VACANT BUILDING B": "指定空屋 B",
	"RANGE HANDOVER": "試射交班區",
	"AIM AT A VACANT BUILDING": "瞄準指定空屋",
	"TWO HITS PER BUILDING": "每棟空屋需命中兩次",
	"FIRE": "開砲",
	"FIRE FROM THE GROUND": "戰車落地後再開砲",
	"SHOT IN FLIGHT": "砲彈飛行中",
	"MISSED TARGET": "未命中目標",
	"DIRECT HIT": "命中目標",
	"TARGETS DAMAGED": "已受損空屋",
	"BOTH TARGETS DAMAGED": "兩棟空屋均已受損",
	"MISSES": "未命中",
	"WINCH": "啟動絞盤",
	"UNLOAD": "卸車",
	"SHIFT COMPLETE": "勤務完成",
	"COAST & CANYON CUP": "海岸峽谷盃",
	"CUP TOTAL": "盃賽總計",
	"STAGE 1": "第 1 賽段",
	"STAGE 2": "第 2 賽段",
	"HOT SEAT": "雙人輪流",
	"PASS IT": "換手駕駛",
	"PLAYER A": "玩家 A",
	"PLAYER B": "玩家 B",
	"RETRY A": "重跑玩家 A",
	"START PLAYER B": "換玩家 B 出發",
	"TIE": "平手",
	"A WINS": "玩家 A 獲勝",
	"B WINS": "玩家 B 獲勝",
	"LESSON COMPLETE": "駕訓完成",
	"PRACTISE AGAIN": "再次練習",
	"RETRY STEP": "重試此步驟",
	"FIRST": "緊急",
	"RESPONSE": "出勤",
	"FLEET": "車隊",
	"DISPATCH": "派遣",
	"ROAD": "道路",
	"TRIAL": "考驗",
	"DRIFT!": "甩尾！",
	"BRAKE": "煞車",
	"GO": "油門",
	"HORN": "喇叭",
	"FIRST PERSON": "第一人稱",
	"CHASE CAM": "跟隨視角",
	"WHEEL CENTRED": "方向盤已置中",
	"ENGINE DISABLED": "引擎故障",
	"REPAIR": "維修",
	"REPAIR GPS": "維修導航",
	"CALL CRANE": "呼叫吊車",
	"CRANE ARRIVING": "吊車接近中",
	"LIFTING VEHICLE": "吊起車輛",
	"TOWING TO REPAIR": "吊運送修",
	"ENTERING REPAIR BAY": "駛入維修格",
	"UNLOADING VEHICLE": "到站卸車",
	"REPAIR BAY": "維修格",
	"CANCEL GPS": "取消導航",
	"MIDTOWN REPAIR": "市中心維修站",
	"WEST END REPAIR": "西區維修站",
	"REPAIRED": "修復完成",
	"TUNE   STOCK": "調校  原廠",
	"TUNE   GRIP": "調校  抓地",
	"STOCK TUNE": "原廠調校",
	"GRIP TUNE": "抓地調校",
	"ITEMS   ON": "道具  開啟",
	"ITEMS   OFF": "道具  關閉",
	"TAILWIND ACTIVE": "順風加速中",
	"NO TAILWIND": "尚無順風",
	"USE TAILWIND": "使用順風",
	"USE TAILWIND  /  F": "使用順風 / F",
	"PACE   CLUB": "難度  俱樂部",
	"PACE   EXPERT": "難度  專家",
	"GHOST  OFF": "影子車  關",
	"GHOST   OFF": "影子車  關",
	"GHOST  PREVIOUS": "影子車  上次",
	"GHOST   PREVIOUS": "影子車  上次",
	"GHOST  BEST": "影子車  最佳",
	"GHOST   BEST": "影子車  最佳",
	"GHOST  UNAVAILABLE": "無影子車紀錄",
	"GHOST   UNAVAILABLE": "無影子車紀錄",
	"TILT BACK TO CLIMB   ·   FORWARD TO DIVE   ·   LEAN TO TURN": "後仰爬升  ·  前傾俯衝  ·  側傾轉彎",
	"W / S   CLIMB & DIVE     ·     A / D   TURN": "W / S 爬升俯衝  ·  A / D 轉彎",
	"TILT TO STEER   ·   SLIDE GO UP FOR SPEED, DOWN TO REVERSE": "傾斜轉向  ·  上滑油門加速、下滑倒車",
	"A/D  STEER    W/2/3  DRIVE    S  REVERSE    SPACE  BRAKE": "A/D 轉向   W/2/3 加速   S 倒車   空白鍵 煞車",
	"LANDING": "降落",
	"TAKE OFF": "起飛",
	"BOOST TAKE OFF": "加速起飛",
	"DROP BOMB": "投彈",
	"CANNON": "機砲",
	"FELL OFF COURSE": "駛離賽道",
	"MISSED THE GATE": "錯過檢查門",
	"RAIL CROSSING  /  PREPARE TO STOP": "前方平交道  /  準備停車",
	"TRAIN CROSSING  /  WAIT": "列車通過中  /  請稍候",
	"CROSSING CLEAR": "平交道已淨空",
	"Steering sensitivity": "轉向靈敏度",
	"Steering dead zone": "轉向死區",
	"Pedal height": "踏板高度",
	"Pedal size": "踏板大小",
	"Pedal opacity": "踏板透明度",
	"Camera motion": "鏡頭動態",
	"Field of view offset": "視野調整",
	"Visual effects": "視覺特效",
	"HUD size": "介面大小",
	"Audio volume": "音效音量",
	"Music volume": "音樂音量",
	"Dynamic music": "動態配樂",
	"Language": "語言",
	"Reduced": "減輕",
	"Full": "完整",
	"Off": "關閉",
	"On": "開啟",
	"Standard": "標準",
	"Large": "大尺寸",
	"Auto": "系統",
	"Breakwater Bay": "防波堤海灣",
	"BREAKWATER BAY": "防波堤海灣",
	"Red Mesa": "紅岩台地",
	"RED MESA": "紅岩台地",
	"Port Alder": "阿爾德港",
	"PORT ALDER": "阿爾德港",
	"Copper Basin": "紅銅盆地",
	"COPPER BASIN": "紅銅盆地",
	"Pine Pass": "松林山口",
	"PINE PASS": "松林山口",
	"Sunlit Room": "陽光玩具房",
	"SUNLIT ROOM": "陽光玩具房",
	"Metro City": "都會城市",
	"METRO CITY": "都會城市",
	"MIDTOWN STRIP": "中城商業區",
	"FINANCIAL CORE": "金融核心區",
	"CIVIC CIRCLE": "凱旋圓環區",
	"UPTOWN PARK": "上城公園區",
	"OLD TOWN ALLEYS": "舊城巷弄區",
	"TRANSIT QUARTER": "轉運站區",
	"ARTS DISTRICT": "東城藝文區",
	"HARBORFRONT": "海濱港灣區",
	"WEST END": "西城區",
	"EAST SHORE": "東岸區",
	"NORTHGATE": "北門區",
	"SOUTHBANK": "南岸區",
	"MIDTOWN PLAZA": "中城廣場",
	"CENTRAL TERMINAL": "中央轉運站",
	"METRO CITY ELEVATED": "都會高架線",
	"MUSEUM AVENUE": "美術館大道",
	"METRO DRIVER ENTRY": "捷運駕駛入口",
	"DRIVE METRO": "駕駛捷運",
	"PARK TO BOARD": "請停穩後上車",
	"RETURN TO ROAD": "返回道路",
	"ARTS MUSEUM": "美術館廣場",
	"HARBOR PIER": "海濱碼頭",
	"OLD TOWN MARKET": "舊城市場",
	"MID": "中城",
	"FIN": "金融",
	"CIVIC": "圓環",
	"UPT": "公園",
	"CENT": "轉運",
	"ARTS": "藝文",
	"PIER": "碼頭",
	"OLD": "舊城",
	"BUS STOP": "公車停靠區",
	"M1 CITY LOOP": "M1 都會環線",
	"M2 DIAGONAL EXPRESS": "M2 對角快線",
	"M3 HARBOR RING": "M3 海濱環城線",
	"METRO PLAZA": "大都會廣場",
	"APEX PLAZA": "頂峰廣場",
	"MIDTOWN CINEMA": "中城戲院",
	"GRAND HOTEL": "大飯店",
	"CIVIC GALLERY": "市民藝廊",
	"LIBERTY CAFE": "自由咖啡館",
	"BOTANICAL GATE": "植物園入口",
	"POND WALK": "池畔步道",
	"MARKET HALL": "市場大廳",
	"LANTERN LANE": "燈籠巷",
	"TERMINAL WEST": "轉運站西口",
	"RAILWAY HOTEL": "鐵道旅館",
	"SCULPTURE COURT": "雕塑廣場",
	"ARTS BOOKSHOP": "藝文書店",
	"BEACON WALK": "燈塔步道",
	"HARBOR CAFE": "港灣咖啡館",
	"TURN LEFT": "左轉",
	"TURN RIGHT": "右轉",
	"ROUNDABOUT": "進入圓環",
	"STRAIGHT": "直行",
	"ARRIVING": "即將抵達",
	"GPS ON": "GPS 開",
	"GPS OFF": "GPS 關",
	"DEST": "地標",
	"FARE": "找乘客",
	"BUS FULL": "公車已滿",
	"ALL ABOARD": "全員上車",
	"PERFECT STOP": "完美停靠",
	"RUSH HOUR": "尖峰人潮",
	"HOLD ON!": "抓緊了！",
	"ROUGH BUMP": "猛烈碰撞",
	"TAXI": "計程車",
	"VACANT": "空車",
	"LATE": "已超時",
	"PICKING UP": "接客中",
	"DROPPING OFF": "乘客下車中",
	"PASSENGER ABOARD": "乘客已上車",
	"CAREFUL!": "小心駕駛！",
	"ROUGH RIDE": "行車顛簸",
	"LATE FARE": "超時車資",
	"ARRIVED": "已抵達",
	"TAXI!": "計程車！",
	"SHORT": "短程",
	"CROSS": "跨區",
	"VIP": "特快",
	"DROP · %s": "下車 · %s",
	"HAILERS": "位乘客招手",
	"FAST": "快速",
	"TIMELY": "準時",
	"SMOOTH": "平穩",
	"STREAK": "連勝",
	"%d s": "%d 秒",
	"Island streets, orchard hills and coastal switchbacks.": "島嶼街區、果園丘陵與濱海髮夾彎。",
	"Quarry terraces, red rock and haul roads.": "階梯採石場、紅岩峽谷與礦區道路。",
	"Forested climbs, an alpine pass and a meadow trail.": "森林爬坡、高山隘口與草原小徑。",
	"Giant sunlit room with blocks, books and ruler ramps.": "巨大陽光房間，充滿積木、書堆與長尺坡道。",
	"Roundabout, diagonals, waterfront promenade.\nBus stops, taxi fares and GPS route assist.": "圓環、對角大道與海濱步道。\n公車站、計程車載客與 GPS 路線輔助。",
	"Orchard Lane and Sunbrook Road level crossings.": "果園巷與陽溪路的平交道。",
	"Taxi the runway or follow the marked taxiway into town.": "沿跑道滑行，或順著滑行道駛入小鎮。",
	"RIDGE ASCENT": "山脊爬坡挑戰",
	"MEADOW RUN": "草原奔馳挑戰",
	"Seagull": "海鷗",
	"SEAGULL": "海鷗",
	"Pigeon": "鴿子",
	"PIGEON": "鴿子",
	"Eagle": "老鷹",
	"EAGLE": "老鷹",
	"Time Trial": "計時賽",
	"Stamp Run": "集章挑戰",
	"Dispatch Duty": "勤務派遣",
	"Road Trial": "道路考驗",
	"Reverse Time Trial": "逆向計時賽",
	"3-Lap Time Trial": "三圈計時賽",
	"Circuit Race": "巡迴賽",
	"3-Lap Circuit Race": "三圈巡迴賽",
	"Drift Challenge": "甩尾挑戰",
	"Signal Practice": "號誌練習",
	"Rail Crossing": "平交道考驗",
	"Coastal Fog": "海岸濃霧",
	"Coast & Canyon Cup": "海岸峽谷盃",
	"Hot Seat": "雙人輪流",
	"First Driving Lesson": "新手駕訓課",
	"Local Race": "雙人連線賽",
	"Postcard Editor": "明信片編輯器",
	"Seeded Postcard": "序號明信片",
	"Steer through all three stamp gates. +5 s per miss.": "穿過全部三個集章門，漏門加罰 5 秒。",
	"One timed lap across three sectors.": "三個計時區段的一圈競速。",
	"Stop at the flashing lights. Cross once the gates rise.": "閃燈時停車等候，遮斷桿升起後再通過。",
	"Two circuits. One lap each.": "兩條賽道，各跑一圈。",
	"One lap each. Pass the controls between turns.": "每人一圈，輪流交接操作。",
	"Two desktop windows. One lap. Both drivers ready to start.": "雙視窗區域連線，一圈競速，雙方就緒後開賽。",
	"Tap the brake into a turn. Score on the road for 45 seconds.": "入彎輕點煞車甩尾，限時 45 秒累積分數。",
	"Cross the stop line on green, then park in the teal box across the junction.": "綠燈時通過停止線，再停進路口對面的青色格內。",
	"Cross the stop line on green": "綠燈時通過停止線",
	"Stop in the teal box": "停進青色方格內",
	"Hold the iPad level with both hands.": "雙手將裝置保持水平。",
	"Centre the steering.": "將方向回正置中。",
	"Hold GO to reach 20 km/h.": "按住油門加速到 20 km/h。",
	"Hold GO (W) to reach 20 km/h.": "按住油門（W）加速到 20 km/h。",
	"Hold GO, then add BRAKE to stop.": "按住油門後再按煞車停下。",
	"Hold GO (W), then add BRAKE (Space) to stop.": "按住油門（W），再按煞車（空白鍵）停下。",
	"Release both pedals.": "放開油門與煞車。",
	"Press GO again and steer through the gate.": "再次踩油門並轉向穿過閘門。",
	"Press GO (W) again. Steer through the gate with A/D.": "再次按住油門（W），用 A/D 轉向穿過閘門。",
	"Rally Pickup": "拉力皮卡",
	"Comet GT": "彗星 GT",
	"Patrol Car": "警車",
	"Fire Engine": "消防車",
	"Ambulance": "救護車",
	"Box Truck": "廂型貨車",
	"Road Roller": "壓路機",
	"City Bus": "城市公車",
	"Parade Tank": "遊行坦克",
	"Alder Vale Locomotive": "阿爾德柴油機車",
	"Airplane": "螺旋槳飛機",
	"Biplane": "雙翼機",
	"Twin Turboprop": "雙發螺旋槳機",
	"Jet Airliner": "噴射客機",
	"Passenger Van": "商旅廂車",
	"Family SUV": "家庭休旅車",
	"City Hatch": "都會掀背車",
	"Family Sedan": "家庭房車",
	"Flatbed Tow": "拖吊車",
	"Mail Van": "郵務車",
	"Baggage Tug": "行李牽引車",
	"Refuse Truck": "垃圾車",
	"Street Sweeper": "掃街車",
	"Snowplow": "鏟雪車",
	"Bucket Truck": "高空作業車",
	"Mobile Crane": "吊車",
	"Concrete Mixer": "水泥攪拌車",
	"Excavator": "挖掘機",
	"Forklift": "堆高機",
	"Farm Tractor": "農用曳引機",
	"Broadcast Truck": "轉播車",
	"Offroad Pickup": "越野皮卡",
	"Metro Taxi": "都會計程車",
	"METRO TAXI": "都會計程車",
	"Metro Bus": "都會巴士",
	"METRO BUS": "都會巴士",
	"GOLD": "金黃",
	"LAGOON": "潟湖青",
	"VERMILION": "朱紅",
	"IVORY": "象牙白",
	"OLIVE": "橄欖綠",
	"Alder Vale 27": "阿爾德 27 號",
	"ALDER VALE 27": "阿爾德 27 號",
	"ALDER 27": "27號車",
	"2-CAR DIESEL  ·  126 KM/H": "2 節柴油列車  ·  極速 126 km/h",
	"Puyuma Express": "普悠瑪號",
	"PUYUMA EXPRESS": "普悠瑪號",
	"PUYUMA": "普悠瑪",
	"4-CAR TILTING EMU  ·  140 KM/H": "4 節傾斜式電聯車  ·  極速 140 km/h",
	"Taroko Express": "太魯閣號",
	"TAROKO EXPRESS": "太魯閣號",
	"TAROKO": "太魯閣",
	"Tengyun EMU3000": "騰雲號 EMU3000",
	"TENGYUN EMU3000": "騰雲號 EMU3000",
	"EMU3000": "騰雲號",
	"4-CAR INTERCITY EMU  ·  150 KM/H": "4 節城際電聯車  ·  極速 150 km/h",
	"Acorn Town": "橡果小鎮",
	"ACORN TOWN": "橡果小鎮",
	"Apple Mill": "蘋果風車",
	"APPLE MILL": "蘋果風車",
	"Bubble Brook": "泡泡溪小鎮",
	"BUBBLE BROOK": "泡泡溪小鎮",
	"Woolly Meadow": "綿羊牧場",
	"WOOLLY MEADOW": "綿羊牧場",
	"Seagull Cape": "海鷗燈塔",
	"SEAGULL CAPE": "海鷗燈塔",
	"Crab Quay": "螃蟹碼頭",
	"CRAB QUAY": "螃蟹碼頭",
	"Squirrel Woods": "松鼠森林",
	"SQUIRREL WOODS": "松鼠森林",
	"Seashell Bay": "貝殼海灣",
	"SEASHELL BAY": "貝殼海灣",
	"Puffing Kiln": "紅磚煙囪",
	"PUFFING KILN": "紅磚煙囪",
	"Butterfly Vale": "蝴蝶花谷",
	"BUTTERFLY VALE": "蝴蝶花谷",
	"Frog Pond": "青蛙蘆葦塘",
	"FROG POND": "青蛙蘆葦塘",
	"Pebble Canyon": "積木石頭谷",
	"PEBBLE CANYON": "積木石頭谷",
	"West Coast Return": "橡果西岸環線",
	"Orchard Line": "蘋果風車線",
	"Kiln West Cut": "紅磚西支線",
	"Sunbrook Line": "泡泡溪主線",
	"Meadow Line": "綿羊牧場線",
	"Quarry Loop": "積木石谷線",
	"East Cliff Return": "海鷗海角環線",
	"Harbour Line": "螃蟹碼頭線",
	"Reed East Cut": "花谷東支線",
	"Highland Line": "松鼠森林線",
	"Lagoon Line": "貝殼海灣線",
	"Marsh Loop": "青蛙蘆葦線",
	"Kiln North Cut": "紅磚北線",
	"Valley South Dip": "南谷穿越線",
	"Kiln East Cut": "紅磚東支線",
	"River South Cut": "蝴蝶花谷線",
	"Valley North Arch": "北谷拱橋線",
	"Reed West Cut": "蘆葦西支線",
	"ACORN": "橡果鎮",
	"APPLE": "蘋果村",
	"KILN CUT": "紅磚線",
	"BROOK": "泡泡溪",
	"WOOLLY": "綿羊場",
	"PEBBLE": "石頭谷",
	"CAPE": "海鷗角",
	"CRAB": "螃蟹港",
	"VALLEY": "花谷線",
	"SQUIRREL": "松鼠林",
	"SHELL": "貝殼灣",
	"FROG": "青蛙塘",
	"KILN": "紅磚窯",
	"SOUTH DIP": "南谷線",
	"EAST CUT": "東支線",
	"BUTTERFLY": "蝴蝶谷",
	"NORTH ARCH": "北谷線",
	"WEST CUT": "西支線",
	"West Point": "西口道岔",
	"Orchard Merge": "果園會合口",
	"Sunbrook Fork": "泡泡溪岔口",
	"Meadow East": "牧場東口",
	"Harbour East": "碼頭東口",
	"Quay Merge": "港灣會合口",
	"Pine Fork": "松林岔口",
	"Harbour West": "碼頭西口",
	"Kiln West": "磚窯西口",
	"Kiln East": "磚窯東口",
	"Valley East": "花谷東口",
	"Valley West": "花谷西口",
	"Throttle": "電門",
	"POINTS  ⇄": "道岔  ⇄",
	"OPEN DOOR": "開門",
	"CLOSE DOOR": "關門",
	"CAB VIEW": "駕駛室",
	"CHASE VIEW": "跟隨視角",
	"OBSERVATION": "車尾瞭望",
	"ALL STOP": "全車暫停",
	"RETURN TO STATION": "返回起點站",
	"CENTRE VIEW": "置中視角",
	"VIEW CENTRED": "視角已置中",
	"STOP TRAIN": "請先停車",
	"AT PLATFORM ONLY": "僅限月台開門",
	"ALIGHTING": "乘客下車中",
	"BOARDING": "乘客上車中",
	"ALIGN DOOR": "請對齊車門",
	"FULL": "座位已滿",
	"TILT TO LOOK   ·   POINTS SET YOUR ROUTE": "傾斜檢視風景  ·  按道岔切換路線",
	"A / D   LOOK   ·   F   SWITCH POINTS": "A / D 轉頭看風景  ·  F 切換道岔",
	"POSTCARD EDITOR": "明信片編輯器",
	"SEEDED POSTCARD": "序號明信片",
	"CLEAR": "清除",
	"SAVE DRAFT": "儲存草稿",
	"TEST LAP  ›": "試跑一圈  ›",
	"LEFT": "左側",
	"CENTRE": "中央",
	"RIGHT": "右側",
	"METRO PLAZA  ·  FINANCIAL CORE": "大都會廣場  ·  金融核心區",
	"Shift complete": "勤務完成",
	"UNMUTE SIREN": "開啟警笛聲",
	"MUTE SIREN": "靜音警笛",
	"PAINT PACK": "塗裝包",
	"CHOOSE JSON": "選擇 JSON",
	"Host room": "建立房間",
	"Join room": "加入房間",
	"Ready": "準備完成",
	"Race again": "再跑一局",
	"Garage": "車庫",
	"Local private race · Breakwater Bay": "區域雙人賽 · 防波堤海灣",
	"Local Private Race": "雙人連線賽",
	"Coastal Time Trial": "海岸計時賽",
	"Parade Escort": "遊行前導",
	"Dock Fire": "碼頭滅火",
	"Alley Fires": "巷弄滅火",
	"Put out both Old Town fires. Refill midway along Market Passage.": "撲滅舊城兩個火點，可在市場巷中段補水。",
	"Fire Bay A": "消防作業格 A",
	"Fire Bay B": "消防作業格 B",
	"Passage Refill": "市場巷補水格",
	"Water": "水量",
	"Fires out": "已滅火",
	"Out": "已滅",
	"Wasted": "偏離耗水",
	"Refills": "補水次數",
	"REFILL": "補水",
	"PUMP ON": "開啟水泵",
	"PUMP OFF": "關閉水泵",
	"Both fires out": "兩處火點已熄滅",
	"Stop in either bay and face its fire": "停入任一作業格並對準火點",
	"Stop in the marked bay and face the fire": "停入標示的作業格並對準火點",
	"Stop the pump and aim at the fire": "關閉水泵，對準火點",
	"Stop in the refill bay": "停入補水格",
	"Water on target": "水柱對準火點",
	"Smooth Transfer": "平穩接送",
	"Old Town Transfer": "舊城轉送",
	"Pick up the patient and drive to Metro Hospital. Choose the tight shortcut or the wide streets.": "接到病患後送往大都會醫院，可走窄巷捷徑或寬敞街道。",
	"Old Town Pickup": "舊城接送格",
	"Metro Hospital": "大都會醫院",
	"Pick up the patient": "接送病患",
	"Stop in the marked bay": "停穩於標示的停車格內",
	"PICK UP": "接病患",
	"HAND OFF": "交接病患",
	"Awaiting patient": "等候接送",
	"Patient aboard": "病患已上車",
	"Patient delivered": "病患已送達",
	"Rough events": "不平穩次數",
	"Rough ride": "行車不平穩",
	"Short · Market Passage\nWide · Arts Diagonal via Foundry": "近路 · 市場巷\n寬路 · 藝術斜路經鑄造街",
	"Short · Market Passage": "近路 · 市場巷",
	"Wide · Arts Diagonal": "寬路 · 藝術斜路",
	"Market Cleanup": "市場清掃",
	"Clear both market curbs with the right brush. Raise it and wait when pedestrians cross.": "用右側掃刷清理兩段市場路緣，行人穿越時收刷等候。",
	"Market Curb 1": "市場路緣 1",
	"Market Curb 2": "市場路緣 2",
	"Line up the right brush": "將右側掃刷對準路緣",
	"PAUSE WORK": "暫停清掃",
	"Pedestrians crossing": "行人正在穿越",
	"Raise brush and wait": "收刷等候",
	"Wait here": "在此等候",
	"Crossing clear": "穿越區已清空",
	"Sweep the remaining litter": "補掃剩餘垃圾",
	"Pause entry counted": "已記一次暫停區闖入",
	"Bring the right brush onto the litter": "將右側掃刷對準垃圾",
	"LOWER BRUSH": "放下掃刷",
	"RAISE BRUSH": "收起掃刷",
	"%d/%d cleaned": "已清除 %d/%d",
	"Pause entries": "暫停區闖入",
	"Empty brush": "空刷時間",
	"%.1f s": "%.1f 秒",
	"Night Market Collection": "夜市收運",
	"Collect the three night market bins. The truck holds two, so unload at the transfer station along the way.": "收取夜市的三個垃圾桶。車斗只能裝兩桶，請在途中到轉運站卸載。",
	"Market Bin 1": "夜市垃圾桶 1",
	"Market Bin 2": "夜市垃圾桶 2",
	"Market Bin 3": "夜市垃圾桶 3",
	"Transfer Station": "轉運站",
	"LIFT BIN": "舉升垃圾桶",
	"Lift and compact": "正在舉升並壓縮",
	"Emptying at transfer": "正在轉運站卸載",
	"Body full · empty at transfer": "車斗已滿 · 請到轉運站卸載",
	"Stop at the marked bin or transfer hopper": "請停妥並對準標示的垃圾桶或轉運站",
	"%d m to marker": "距標記 %d 公尺",
	"%d/2 loaded": "已裝載 %d/2",
	"%d/%d delivered": "已送達 %d/%d",
	"%d full-load attempt": "滿載操作 %d 次",
	"%d full-load attempts": "滿載操作 %d 次",
	"Evening Light Repair": "傍晚路燈搶修",
	"Repair the Old Town and Transit Quarter lamps. Match each height and stow before driving.": "修復舊城與轉運區的路燈。對準各盞燈的高度，收妥高空斗後再開車。",
	"Old Town Corner": "舊城街口",
	"Transit Crosswalk": "轉運區行穿線",
	"Stop inside the lamp bay first": "請先停妥於路燈作業格內",
	"DEPLOY": "展開高空斗",
	"Raise the bucket to the marked height": "將高空斗升至標示高度",
	"Lamp height": "路燈高度",
	"Gas up / Brake down": "油門升／煞車降",
	"Wrong height. Adjust and retry": "高度有誤，請調整後再試",
	"Stow the bucket before driving": "收妥高空斗後再開車",
	"STOW BUCKET": "收妥高空斗",
	"Lamp restored": "路燈已恢復",
	"Lamps lit": "已恢復",
	"Height errors": "高度失誤",
	"Apron Reverse": "停機坪倒車",
	"Drain & Deliver": "疏通與清運",
}


static func is_chinese_locale(locale_name: String) -> bool:
	return locale_name.to_lower().begins_with("zh")


static func active_locale() -> String:
	if mode == LanguageMode.ZH_TW:
		return "zh_TW"
	if mode == LanguageMode.EN:
		return "en"
	var sys := system_locale_override
	if sys.is_empty():
		sys = OS.get_environment("LC_ALL")
	if sys.is_empty():
		sys = OS.get_locale()
	return "zh_TW" if is_chinese_locale(sys) else "en"


static func is_zh() -> bool:
	return active_locale() == "zh_TW"


static func set_mode(new_mode: int) -> void:
	mode = clampi(new_mode, LanguageMode.AUTO, LanguageMode.EN)
	TranslationServer.set_locale(active_locale())


static func language_value_label(value: int) -> String:
	match value:
		LanguageMode.ZH_TW:
			return "繁體中文"
		LanguageMode.EN:
			return "English"
		_:
			return "系統" if is_zh() else "Auto"


static func title_font() -> Font:
	if _title_font == null:
		_title_font = _font_with_cjk(TITLE_BASE, 800)
	return _title_font


static func body_font() -> Font:
	if _body_font == null:
		_body_font = _font_with_cjk(BODY_BASE, 600)
	return _body_font


static func _font_with_cjk(base_font: Font, cjk_weight: int) -> FontVariation:
	var cjk := FontVariation.new()
	cjk.base_font = CJK_BASE
	cjk.variation_opentype = {"weight": cjk_weight}
	var font := FontVariation.new()
	font.base_font = base_font
	font.fallbacks = [cjk]
	return font


static func t(source: String, stop_names := false) -> String:
	if not is_zh() or source.is_empty():
		return source
	var upper := source.to_upper()
	if stop_names and METRO_STOP_ZH.has(upper):
		return METRO_STOP_ZH[upper]
	if EXACT_ZH.has(source):
		return EXACT_ZH[source]
	if EXACT_ZH.has(upper):
		return EXACT_ZH[upper]
	if source.begins_with("PAINT  /  "):
		return "塗裝  /  " + t(source.substr(10))
	if source.begins_with("BODY KIT  /  "):
		var suffix := source.substr(13)
		return "套件  /  " + ("已安裝" if suffix == "FITTED" else "原廠")
	if source.begins_with("RIVALS   "):
		return "對手  " + source.substr(9)
	if source.begins_with("DAMAGE   "):
		return "損傷  " + source.substr(9)
	if source.begins_with("CANCEL  "):
		return "取消  " + source.trim_prefix("CANCEL  ")
	if source.begins_with("ALT   "):
		return "高度  " + source.substr(6)
	if source.begins_with("BEST   "):
		return "最佳  " + t(source.substr(7))
	if source.begins_with("NEW BEST   "):
		return "新紀錄  " + t(source.substr(11))
	if source.begins_with("CUP BEST   "):
		return "盃賽最佳  " + source.substr(11)
	if source.begins_with("NEW CUP BEST   "):
		return "盃賽新紀錄  " + source.substr(15)
	if source.begins_with("ELAPSED  "):
		return "時間  " + source.substr(9)
	if source.begins_with("SIREN VOLUME  "):
		return "警笛音量  " + source.substr(14)
	if source.begins_with("SIREN ON"):
		return source.replace("SIREN ON", "警笛 開").replace("MUTED", "靜音")
	if source.begins_with("SIREN OFF"):
		return source.replace("SIREN OFF", "警笛 關").replace("MUTED", "靜音")
	if source.begins_with("WEATHER   ‹   "):
		return "天氣  ‹  " + ("微霧" if "FOG" in source else "晴朗") + "  ›"
	if source.begins_with("SECTOR ") or source.begins_with("LAP "):
		return source.replace("SECTOR ", "區段 ").replace("LAP ", "第 ").replace("STAMPS ", "集章 ")
	if source.begins_with("GATE "):
		return source.replace("GATE ", "閘門 ")
	if source.begins_with("PLACE   "):
		return "名次  " + source.substr(8)
	if source.begins_with("STAMPS   "):
		return "集章  " + source.substr(9)
	if source.begins_with("STAMP ") and source.ends_with("COLLECTED"):
		return source.replace("STAMP ", "集章 ").replace("COLLECTED", "已收集")
	if source.begins_with("MISSED STAMP"):
		return "錯過集章  /  +5 秒"
	if source.ends_with(" FINISHED"):
		return t(source.substr(0, source.length() - 9)) + " 已完賽"
	var shortcut := source.right(6)
	if shortcut in ["  /  F", "  /  G", "  /  R", "  /  N", "  /  L", "  /  J", "  /  K"]:
		return t(source.substr(0, source.length() - 6), stop_names) + shortcut
	if source.begins_with("DROP · "):
		return t("DROP · %s") % t(source.trim_prefix("DROP · "))
	for separator: String in ["    /    ", "   /   ", "  ·  ", " · ", " + "]:
		if separator in source:
			var translated := PackedStringArray()
			for part in source.split(separator):
				if separator == "  ·  " and part.begins_with("ON "):
					translated.append("位於 " + t(part.substr(3), stop_names))
				else:
					translated.append(t(part, stop_names))
			var translated_separator := "  /  " if "/" in separator else separator
			return translated_separator.join(translated)
	if "    " in source:
		var parts := source.split("    ", false)
		if parts.size() >= 2:
			var translated := PackedStringArray()
			for part in parts:
				translated.append(t(part))
			return "    ".join(translated)
	var space := source.find(" ")
	if space > 0:
		var first := source.left(space)
		var rest := source.substr(space + 1)
		var amount := first.trim_prefix("$")
		if (amount.is_valid_int() or amount == "%d") and rest in ["HAILERS", "FAST", "TIMELY", "SMOOTH", "STREAK"]:
			return first + " " + t(rest)
		if first.is_valid_int() and rest == "s":
			return t("%d s") % int(first)
		if (rest.begins_with("×") or rest.begins_with("$")) and rest.substr(1).is_valid_int():
			return t(first) + " " + rest
	return source
