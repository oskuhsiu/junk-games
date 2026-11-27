# 共用公務車和工作車的車殼與字樣建構

**P2 · Standards / Simplification**

## 證據與影響

兩個車身建構器各自從剖面生成相同的八點倒角截面、側面和三組端蓋四邊形，也各自建立設定完全相同的 `Label3D`。後續擴充車身已透過繼承使用工作車版本。調整共同的面序、法線或字樣樣式需要同步兩份實作。[公務車車殼](../what-the-fun-car/assets/cars/emergency_bodywork.gd#L218) · [公務車字樣](../what-the-fun-car/assets/cars/emergency_bodywork.gd#L332) · [工作車車殼](../what-the-fun-car/assets/cars/fleet_bodywork.gd#L401) · [工作車字樣](../what-the-fun-car/assets/cars/fleet_bodywork.gd#L454) · [擴充車身](../what-the-fun-car/assets/cars/vehicle_bodywork.gd#L154)

## 建議

在兩者已引用的 `rally_bodywork.gd` 共用倒角車殼和車身字樣的建構，透過參數指定父節點。改接所有呼叫端後刪除兩份舊實作。車型剖面、材質、字樣與位置由原本的車型傳入，維持網格面序和子節點加入順序。[既有建構工具](../what-the-fun-car/assets/cars/rally_bodywork.gd#L176)

## 驗收

以巡邏車、貨車及一款擴充工作車走過車庫檢視與出車，並比較重構前後代表車身的網格頂點、法線、材質及標籤屬性。`dispatch_smoke.gd`、`haul_smoke.gd` 和 `works_smoke.gd` 涵蓋車輛實際建構與勤務用法。
