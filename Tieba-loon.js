// Tieba-loon.js — 百度贴吧去广告（JSON 部分）
// 原作者：nekosayax, app2smile, ZenmoFeiShi
// 上游：https://codeberg.org/nekosayax/neko.hub/raw/branch/modules/Surge/Tieba.AdBlock.sgmodule
// Loon 转换：gh2yy/Muse（2026-12-18）
// 说明：上游 Surge 版的 13 条 http-response-jq 在 Loon 无等价的带参数 jq 写法，
// 这里逐条等价翻译为 JS，按接口路径分发；判定条件与上游 jq 保持一致
//（含 profile 接口 common_func 过滤嵌在 zone_info 为数组时才执行的原结构）。
// 参数（仅 profile 接口传入）：[hide_auxiliary_func, hide_vip_banner]，默认均关（显示）。

(function () {
  function toBool(v, dflt) {
    if (typeof v === "boolean") return v;
    if (typeof v === "number") return v !== 0;
    if (typeof v === "string") return v === "1" || v.toLowerCase() === "true";
    return dflt;
  }

  var cfg = { hideAux: false, hideVip: false };
  try {
    if (typeof $argument !== "undefined" && $argument !== null) {
      if (Array.isArray($argument)) {
        cfg.hideAux = toBool($argument[0], false);
        cfg.hideVip = toBool($argument[1], false);
      } else if (typeof $argument === "object") {
        cfg.hideAux = toBool($argument.hide_auxiliary_func, false);
        cfg.hideVip = toBool($argument.hide_vip_banner, false);
      }
    }
  } catch (e) {}

  function isArr(v) { return Array.isArray(v); }
  function truthy(v) { return v !== null && v !== undefined && v !== false; }
  function clearGoods(list) {
    if (!isArr(list)) return;
    for (var i = 0; i < list.length; i++) {
      var it = list[i];
      if (it && isArr(it.goods_info) && it.goods_info.length > 0) it.goods_info = [];
    }
  }
  function bannerGoods(obj) {
    if (obj && obj.banner_list) clearGoods(obj.banner_list.app);
  }
  function filterAla(list) {
    return list.filter(function (it) {
      return !it || it.ala_info === null || it.ala_info === undefined;
    });
  }

  var url = ($request && $request.url) || "";
  var body = $response && $response.body;
  if (!body || typeof body !== "string") { $done({}); return; }

  var obj;
  try { obj = JSON.parse(body); } catch (e) { $done({}); return; }
  if (!obj || typeof obj !== "object") { $done({}); return; }

  var path = url.split("?")[0];

  if (/\/c\/f\/ad\/getSplashAd$/.test(path)) {
    if (obj.error_code === 0) { obj.error_code = 2230209; obj.data = null; }
  } else if (/\/tiebaads\/commonbatch$/.test(path)) {
    if (obj.error_code === 0 && obj.res && isArr(obj.res.ad) && obj.res.ad.length > 0) obj.res.ad = [];
  } else if (/\/c\/f\/pb\/picpage$/.test(path)) {
    if (isArr(obj.recom_live_list) && obj.recom_live_list.length > 0) obj.recom_live_list = [];
  } else if (/\/c\/s\/sync$/.test(path)) {
    if (truthy(obj.floating_icon)) obj.floating_icon = null;
    if (obj.advertisement_config && truthy(obj.advertisement_config.advertisement_str)) obj.advertisement_config = null;
    var cc = obj.cloud_control_data_info && obj.cloud_control_data_info.common_config;
    if (cc && truthy(cc.external_abtest_switch)) cc.external_abtest_switch = null;
    if (obj.config && isArr(obj.config.switch)) {
      var adSwitches = ["platform_csj_init", "platform_ks_init", "platform_gdt_init",
        "platform_baidu_bqt_init", "platform_jy_init", "platform_ubix_init",
        "platform_hw_init", "ad_baichuan_open"];
      obj.config.switch.forEach(function (s) {
        if (s && adSwitches.indexOf(s.name) !== -1 && s.type !== "0") s.type = "0";
      });
    }
    var sf = obj.screen_fill_data_result;
    if (sf) {
      ["screen_fill_advertisement_bear_switch",
       "screen_fill_advertisement_plj_cpc_switch",
       "screen_fill_advertisement_plj_switch"].forEach(function (k) {
        if (sf[k] === "1") sf[k] = "0";
      });
    }
    if (obj.ad_stlog_switch === "1") obj.ad_stlog_switch = "0";
    if (obj.lcs_strategy && obj.lcs_strategy.conn_conf === "0") obj.lcs_strategy.conn_conf = "1";
    ["index_tab_info", "new_index_tab_info"].forEach(function (k) {
      if (isArr(obj[k])) obj[k] = obj[k].filter(function (t) { return !t || t.show_type !== "1"; });
    });
  } else if (/\/c\/f\/frs\/page$/.test(path)) {
    if (isArr(obj.live_fuse_forum) && obj.live_fuse_forum.length > 0) obj.live_fuse_forum = [];
    if (obj.activityhead && truthy(obj.activityhead.is_ad)) obj.activityhead = {};
    if (isArr(obj.thread_list) && obj.thread_list.length > 0) obj.thread_list = filterAla(obj.thread_list);
    if (obj.forum) bannerGoods(obj.forum);
  } else if (/\/c\/f\/frs\/threadlist$/.test(path)) {
    bannerGoods(obj);
  } else if (/\/c\/f\/pb\/page$/.test(path)) {
    if (obj.recom_ala_info && truthy(obj.recom_ala_info.live_id)) obj.recom_ala_info = null;
    if (isArr(obj.post_list) && obj.post_list.length > 0) {
      obj.post_list.forEach(function (p) { if (p && truthy(p.outer_item)) p.outer_item = null; });
    }
    bannerGoods(obj);
    var pbAd = obj.banner_list && obj.banner_list.pb_banner_ad;
    if (pbAd && isArr(pbAd.goods_info) && pbAd.goods_info.length > 0) pbAd.goods_info = [];
  } else if (/\/c\/f\/excellent\/personalized$/.test(path)) {
    bannerGoods(obj);
    if (isArr(obj.thread_list) && obj.thread_list.length > 0) obj.thread_list = filterAla(obj.thread_list);
    if (truthy(obj.live_answer)) obj.live_answer = null;
  } else if (/\/c\/f\/frs\/generalTabList$/.test(path)) {
    clearGoods(obj.app_list);
  } else if (/\/c\/u\/user\/profile$/.test(path)) {
    if (cfg.hideVip) delete obj.vip_banner;
    delete obj.duxiaoman_entry;
    delete obj.duxiaoman;
    delete obj.finance_tab;
    if (isArr(obj.custom_grid)) {
      obj.custom_grid = obj.custom_grid.filter(function (g) { return !g || g.title !== "游戏大厅"; });
    }
    if (isArr(obj.zone_info)) {
      obj.zone_info = obj.zone_info.filter(function (z) {
        if (!z) return true;
        if (z.type === "game" || z.type === "commerce" || z.type === "banner") return false;
        if (cfg.hideAux && z.type === "auxiliary_func") return false;
        return true;
      });
      var dropName = function (n) {
        return n === "兑换商城" || n === "印记中心" ||
          (typeof n === "string" && n.indexOf("贴贝") !== -1);
      };
      ["common_func_other", "common_func_other_new"].forEach(function (k) {
        if (obj.common_func && isArr(obj.common_func[k])) {
          obj.common_func[k] = obj.common_func[k].filter(function (it) {
            return !it || !dropName(it.name);
          });
        }
      });
    }
  } else if (/\/c\/f\/sidebar\/home$/.test(path)) {
    delete obj.game_center;
    delete obj.task_list;
    delete obj.vip_banner;
    delete obj.aiapps;
  } else if (/\/c\/f\/forum\/getForumAlbum$/.test(path)) {
    obj.forum_album = [];
  } else if (/\/c\/f\/frs\/frsBottom$/.test(path)) {
    delete obj.card_activity;
    delete obj.friend_forum;
    if (isArr(obj.area_data)) {
      obj.area_data = obj.area_data.filter(function (a) {
        return !a || (a.area_type !== "activity-card" && a.area_type !== "core-card");
      });
    }
  } else {
    $done({});
    return;
  }

  $done({ body: JSON.stringify(obj) });
})();
