// 京东精简 v5: 首页只留搜索框与商品流 + 我的页删钱包模块与推荐流（底栏 tab 删除已放弃，客户端回退）
(function () {
  var url = ($request && $request.url) || "";
  var body = $response && $response.body;
  if (!body) return $done({});
  var obj;
  try { obj = JSON.parse(body); } catch (e) { return $done({}); }
  var changed = false;
  if (/functionId=welcomeHome(?:&|$)/.test(url)) {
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
