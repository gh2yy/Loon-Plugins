// 京东精简 v4: 删底栏「逛」(find) + 首页只留搜索框与商品流
(function () {
  var url = ($request && $request.url) || "";
  var body = $response && $response.body;
  if (!body) return $done({});
  var obj;
  try { obj = JSON.parse(body); } catch (e) { return $done({}); }
  var changed = false;
  if (/functionId=readCustomSurfaceList(?:&|$)/.test(url)) {
    var r = obj && obj.result;
    if (r) {
      if (typeof r.navigationOrder === "string" && r.navigationOrder) {
        var order = r.navigationOrder.split(",").filter(function (x) { return x && x !== "find"; });
        var joined = order.join(",");
        if (joined !== r.navigationOrder) { r.navigationOrder = joined; changed = true; }
      }
      var mm = r.modeMap || {};
      Object.keys(mm).forEach(function (mode) {
        var list = mm[mode] && mm[mode].navigationAll;
        if (!Array.isArray(list)) return;
        var kept = list.filter(function (t) { return t && t.functionId !== "find"; });
        if (kept.length !== list.length) {
          kept.forEach(function (t, i) { t.position = String(i + 1); });
          mm[mode].navigationAll = kept;
          changed = true;
        }
      });
    }
  } else if (/functionId=welcomeHome(?:&|$)/.test(url)) {
    if (Array.isArray(obj.floorList)) {
      var keep = { searchC: 1, recommend: 1 };
      var keptFloors = obj.floorList.filter(function (f) { return f && keep[f.type]; });
      if (keptFloors.length && keptFloors.length !== obj.floorList.length) {
        obj.floorList = keptFloors;
        changed = true;
      }
    }
  } else if (/functionId=personinfoBusiness(?:&|$)/.test(url)) {
    // 我的页：删最下面「钱包/京东服务/互动游戏」模块 (simpleCardFloor) 与推荐流 (recommendfloor)
    if (Array.isArray(obj.floors)) {
      obj.floors = obj.floors.filter(function (f) {
        if (!f) return false;
        if (f.mId === "recommendfloor") return false;
        return !(f.data && f.data.tnConfig && f.data.tnConfig.mId === "simpleCardFloor");
      });
      changed = true;
    }
  }
  return $done(changed ? { body: JSON.stringify(obj) } : {});
})();
