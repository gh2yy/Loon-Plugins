// 盒马去广告 v7 脚本
// 基于盒马 8.14.0 IPA 接口普查 + 杏九原版思路：sceneType/bizCode 优先，标题兜底。
var url = ($request.url || "").toLowerCase();
var body = $response.body || "";
var text = typeof body === "string" ? body : "";

function toBool(v, def) {
  if (v === undefined || v === null || v === "") return def;
  if (typeof v === "boolean") return v;
  var s = String(v).toLowerCase().trim();
  return s === "true" || s === "1" || s === "yes" || s === "on";
}
function getArg(name, def) {
  try {
    if (typeof $argument === "undefined" || $argument === null) return def;
    var list = Array.isArray($argument) ? $argument : [$argument];
    for (var i = 0; i < list.length; i++) {
      var item = list[i];
      if (item && typeof item === "object" && name in item) return toBool(item[name], def);
      if (typeof item === "string") {
        var m = item.match(new RegExp('"' + name + '"\\s*:\\s*"?([^",}]+)"?'));
        if (m) return toBool(m[1], def);
      }
    }
  } catch (e) {}
  return def;
}

var OPT = {
  splash: getArg("splash", true),
  homeAd: getArg("home_ad", true),
  homeBanner: getArg("home_banner", true),
  homeCircle: getArg("home_circle", true),
  homeNewPeople: getArg("home_newpeople", true),
  homeMember: getArg("home_member", true),
  feedAd: getArg("feed_ad", true),
  cartMineFeed: getArg("cart_mine_feed", true),
  searchSlim: getArg("search_slim", true),
  noshop: getArg("noshop_banner", true),
  diag: getArg("diag_log", true)
};

// sceneType -> 开关（出自 8.14.0.db 动态模板种子库 biz_key）
var SCENE_TYPE_RULES = {
  "100004": "homeAd",     // hm_home_feeds_ad
  "100044": "homeAd",     // feeds marketing card
  "100046": "homeAd",     // feeds marketing card v2
  "110077": "homeAd",     // big promotion
  "110001": "homeBanner", // banner
  "110028": "homeBanner",
  "110094": "homeBanner",
  "110229": "homeCircle",   // 三排圈/十频道
  "110229_2": "homeCircle",
  "130060": "homeNewPeople",
  "130061": "homeNewPeople",
  "555561": "homeMember",
  "555562": "homeMember",
  "555565": "homeMember",
  "700013": "searchSlim"  // 搜索热榜
};
var BLOCK_TITLES = ["新人商品", "新人三单券", "互动专区", "三排圈", "一拖四", "广告", "推广"];
var SEARCH_TITLES = ["搜索底纹", "文字搜索发现", "搜索热榜"];
var SPLASH_BIZ = ["poweron_ad", "poweronad", "startup", "explosion_screen", "home_page_splash"];

var j;
try { j = JSON.parse(text); } catch (e) { $done({}); throw new Error("parse"); }

var removed = 0;
var seen = [];

function hit(list, s) {
  if (typeof s !== "string") return false;
  for (var i = 0; i < list.length; i++) if (s.indexOf(list[i]) >= 0) return true;
  return false;
}
function sceneKey(sc) {
  return String(sc.sceneType || sc.scenetype || sc.bizKey || sc.biz_key || "");
}
function shouldDrop(sc, surface) {
  if (!sc || typeof sc !== "object") return false;
  var type = sceneKey(sc);
  var rule = SCENE_TYPE_RULES[type];
  if (rule && OPT[rule]) return true;
  if (OPT.homeCircle && sc.bizCode === "three_row_circle") return true;
  if (surface === "search" && OPT.searchSlim && hit(SEARCH_TITLES, sc.title)) return true;
  if ((surface === "home" || surface === "feed") && OPT.homeAd && hit(BLOCK_TITLES, sc.title)) return true;
  if (surface === "feed" && OPT.feedAd && sc.bizCode === "bottom_feed_stream" && Array.isArray(sc.content)) {
    for (var i = 0; i < sc.content.length; i++) {
      if (String(sc.content[i].feedStreamType || "") === "3") return true;
    }
  }
  return false;
}
function filterScenes(scenes, surface) {
  if (!Array.isArray(scenes)) return scenes;
  var kept = [];
  for (var i = 0; i < scenes.length; i++) {
    var sc = scenes[i];
    if (OPT.diag && sc && typeof sc === "object") {
      seen.push(sceneKey(sc) + ":" + (sc.bizCode || "") + ":" + (sc.title || ""));
    }
    if (shouldDrop(sc, surface)) { removed++; continue; }
    if (sc && Array.isArray(sc.subScenes)) sc.subScenes = filterScenes(sc.subScenes, surface);
    kept.push(sc);
  }
  // 删空保护：客户端可能把 0 scene 当错误，删空时保留原样
  if (kept.length === 0 && scenes.length > 0) {
    removed -= scenes.length;
    if (OPT.diag) console.log("HEMA_V7 keep-all surface=" + surface + " scenes=" + scenes.length);
    return scenes;
  }
  return kept;
}
function walk(o, surface, depth) {
  if (!o || typeof o !== "object" || depth > 10) return;
  if (Array.isArray(o)) {
    for (var i = 0; i < o.length; i++) walk(o[i], surface, depth + 1);
    return;
  }
  for (var k in o) {
    if (k === "scenes" && Array.isArray(o[k])) o[k] = filterScenes(o[k], surface);
    else walk(o[k], surface, depth + 1);
  }
}

var surface = "other";
if (url.indexOf("querysinglepage") >= 0) surface = "splash";
else if (url.indexOf("querysearchpage") >= 0 || url.indexOf("querysinglescene") >= 0) surface = "search";
else if (url.indexOf("querytabfeedstream") >= 0 || url.indexOf("querychannelfeedstream") >= 0) surface = "feed";
else if (url.indexOf("querynoshopbanner") >= 0) surface = "noshop";
else if (url.indexOf("queryindexpage") >= 0 || url.indexOf("queryindextabpage") >= 0 ||
         url.indexOf("querychannelpage") >= 0 || url.indexOf("querymypage") >= 0) surface = "home";

if (surface === "splash" && OPT.splash) {
  var scenes = (j.data || {}).scenes;
  if (Array.isArray(scenes)) {
    j.data.scenes = scenes.filter(function (sc) {
      var code = String((sc && sc.bizCode) || "").toLowerCase();
      if (hit(SPLASH_BIZ, code)) { removed++; return false; }
      return true;
    });
  }
} else if (surface === "noshop" && OPT.noshop) {
  try {
    if (j.data && j.data.model && Array.isArray(j.data.model.banners)) {
      removed = j.data.model.banners.length;
      j.data.model.banners = [];
      j.data.empty = "true";
      j.data.successAndHasData = "false";
    }
  } catch (e) {}
} else if (surface === "feed") {
  var pageName = String((j.data || {}).pageName || "");
  if (OPT.cartMineFeed && (pageName.indexOf("购物车") >= 0 || pageName.indexOf("我的") >= 0) &&
      Array.isArray((j.data || {}).scenes)) {
    removed = j.data.scenes.length;
    j.data.scenes = [];
  } else {
    walk(j, surface, 0);
  }
} else if (surface === "home" || surface === "search") {
  walk(j, surface, 0);
}

if (OPT.diag) {
  console.log("HEMA_V7 surface=" + surface + " removed=" + removed +
    " scenes=[" + seen.slice(0, 40).join("|") + "]");
}
$done({ body: JSON.stringify(j) });
