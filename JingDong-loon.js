// 京东精简 v14: 首页/顶栏/我的页各项均可由插件开关控制（默认全开）
(function () {
  var ARG_KEYS = ["home_hide_floors", "top_hide_miaosong", "top_hide_xinpin", "top_hide_banner", "mine_hide_wallet", "mine_hide_recommend", "home_hide_second_floor", "top_hide_tejia", "search_only_history", "mine_hide_equity_card"];
  var cfg = {};
  ARG_KEYS.forEach(function (k) { cfg[k] = true; });
  function toBool(v, dflt) {
    if (typeof v === "boolean") return v;
    if (typeof v === "number") return v !== 0;
    if (typeof v === "string") return !/^(false|0|no|off)$/i.test(v.trim());
    return dflt;
  }
  if (typeof $argument !== "undefined" && $argument !== null) {
    if (Array.isArray($argument)) {
      for (var i = 0; i < ARG_KEYS.length && i < $argument.length; i++) cfg[ARG_KEYS[i]] = toBool($argument[i], true);
    } else if (typeof $argument === "object") {
      ARG_KEYS.forEach(function (k) { if (k in $argument) cfg[k] = toBool($argument[k], true); });
    }
  }
  var url = ($request && $request.url) || "";
  var body = $response && $response.body;
  if (!body) return $done({});
  var obj;
  try { obj = JSON.parse(body); } catch (e) { return $done({}); }
  var changed = false;
  if (/functionId=welcomeHome(?:&|$)/.test(url)) {
    if (cfg.home_hide_floors && Array.isArray(obj.floorList)) {
      var keep = { searchC: 1, recommend: 1 };
      var keptFloors = obj.floorList.filter(function (f) { return f && keep[f.type]; });
      if (keptFloors.length && keptFloors.length !== obj.floorList.length) {
        obj.floorList = keptFloors;
        changed = true;
      }
    }
    // 顶栏：特价 tabType 2，秒送/外卖 tabType 1，新品 tabType 3（首页 0 保留）
    var tabs = obj.multipleTabs && obj.multipleTabs.content && obj.multipleTabs.content.data;
    if (Array.isArray(tabs) && (cfg.top_hide_miaosong || cfg.top_hide_xinpin || cfg.top_hide_tejia)) {
      var keptTabs = tabs.filter(function (t) {
        if (!t) return false;
        if (cfg.top_hide_miaosong && t.tabType === 1) return false;
        if (cfg.top_hide_xinpin && t.tabType === 3) return false;
        if (cfg.top_hide_tejia && t.tabType === 2) return false;
        return true;
      });
      if (keptTabs.length && keptTabs.length !== tabs.length) {
        keptTabs.forEach(function (t, i) { t.order = i; });
        obj.multipleTabs.content.data = keptTabs;
        changed = true;
      }
    }
    // 顶部最右边小 banner
    if (cfg.top_hide_banner && obj.promotionTabs) { delete obj.promotionTabs; changed = true; }
    // 首页下拉二楼：webViewFloorList 是二楼页，calender 是下拉引导
    if (cfg.home_hide_second_floor) {
      if (Array.isArray(obj.webViewFloorList) && obj.webViewFloorList.length) { obj.webViewFloorList = []; changed = true; }
      if (obj.calender) { delete obj.calender; changed = true; }
    }
  } else if (/functionId=personinfoBusiness(?:&|$)/.test(url)) {
    if (Array.isArray(obj.floors) && (cfg.mine_hide_wallet || cfg.mine_hide_recommend)) {
      var before = obj.floors.length;
      obj.floors = obj.floors.filter(function (f) {
        if (!f) return false;
        if (cfg.mine_hide_recommend && f.mId === "recommendfloor") return false;
        // 钱包模块：旧标识 simpleCardFloor，新版服务端已撤 tnConfig.mId，改认 tnData.nodes+verticalLine 特征
        var td0 = (f.data && f.data.tnData) || {};
        if (cfg.mine_hide_wallet && ((f.data && f.data.tnConfig && f.data.tnConfig.mId === "simpleCardFloor") || (Array.isArray(td0.nodes) && "verticalLine" in td0))) return false;
        return true;
      });
      if (obj.floors.length !== before) changed = true;
    }
    // 资产行下方横幅卡（优惠券去使用/红包去领取一类），资产行本身保留
    if (cfg.mine_hide_equity_card && Array.isArray(obj.floors)) {
      obj.floors.forEach(function (f) {
        // 资产楼层：旧标识 equityFloor，新版改认 tnData.equityList 特征
        if (f && f.data && f.data.tnData && ((f.data.tnConfig && f.data.tnConfig.mId === "equityFloor") || Array.isArray(f.data.tnData.equityList))) {
          ["cardList", "cardListStatic", "bigSaleFloor"].forEach(function (k) {
            if (k in f.data.tnData) { delete f.data.tnData[k]; changed = true; }
          });
        }
      });
    }
  } else if (cfg.search_only_history && /functionId=hotSearchTerms(?:&|$)/.test(url)) {
    // 搜索页京东热榜/今日热搜榜单
    if (Array.isArray(obj.data) && obj.data.length) { obj.data = []; changed = true; }
  } else if (cfg.search_only_history && /functionId=search_recommendRanking(?:&|$)/.test(url)) {
    if (Array.isArray(obj.result) && obj.result.length) { obj.result = []; changed = true; }
  } else if (cfg.search_only_history && /functionId=hotWords(?:&|$)/.test(url)) {
    // 搜索发现词表（搜索历史是本地数据，不在此响应里）
    if (Array.isArray(obj.hotwords) && obj.hotwords.length) { obj.hotwords = []; changed = true; }
  }
  return $done(changed ? { body: JSON.stringify(obj) } : {});
})();
