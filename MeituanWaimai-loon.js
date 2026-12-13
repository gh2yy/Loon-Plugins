// 美团外卖精简 v8（Muse，2026-12-13）
// 独立重构版：wmapi 精简 + loadInfo 关 Shark 配置；可与大众点评精简同开、勿与美团精简同开。
// 开关经 Loon [Argument] 传入 $argument；解析失败或开关关时原样放行。
(function () {
  var ARG_KEYS = ['hide_home_cards', 'hide_shenquan_tab', 'hide_my_redbox', 'hide_my_recommend'];
  var cfg = {}; ARG_KEYS.forEach(function (k) { cfg[k] = true; });
  function toBool(v) { if (typeof v === 'boolean') return v; if (typeof v === 'number') return v !== 0; if (typeof v === 'string') return !/^(false|0|no|off)$/i.test(v.trim()); return true; }
  if (typeof $argument !== 'undefined' && $argument !== null) {
    if (Array.isArray($argument)) { for (var i = 0; i < ARG_KEYS.length && i < $argument.length; i++) cfg[ARG_KEYS[i]] = toBool($argument[i]); }
    else if (typeof $argument === 'object') { ARG_KEYS.forEach(function (k) { if (k in $argument) cfg[k] = toBool($argument[k]); }); }
  }
  function on(name) { return cfg[name] !== false; }
  var url = ($request && $request.url) || '';
  try { console.log('[MeituanWaimai v8] hit ' + url.split('?')[0]); } catch (e) {}
  var body = $response && $response.body;
  if (!body) { $done({}); return; }
  var obj;
  try { obj = JSON.parse(body); } catch (e) { $done({}); return; }
  var data = obj && obj.data;
  if (!data || typeof data !== 'object') { $done({}); return; }
  var changed = false;

  function dropModules(list, ids) {
    if (!Array.isArray(list)) return list;
    var out = list.filter(function (m) { return !m || ids.indexOf(m.module_id) === -1; });
    if (out.length !== list.length) changed = true;
    return out;
  }

  if (url.indexOf('/api/v7/loadInfo') !== -1) {
    // 配置层关 Shark：抓包实证 data.shark_switch_x=1，置 0 尝试让 App 自行放弃 Shark 长连
    if (data.shark_switch_x !== undefined && data.shark_switch_x !== 0) { data.shark_switch_x = 0; changed = true; }
  } else if (url.indexOf('/api/v6/home/bottom/tabs') !== -1) {
    // 底部 tab 神券 id=9（抓包 capture529 实证 dynamic_tab_list 下发）
    if (on('hide_shenquan_tab') && Array.isArray(data.dynamic_tab_list)) {
      var before = data.dynamic_tab_list.length;
      data.dynamic_tab_list = data.dynamic_tab_list.filter(function (t) { return !t || (t.id !== 9 && t.name !== '神券'); });
      if (data.dynamic_tab_list.length !== before) changed = true;
    }
  } else if (url.indexOf('/api/v6/home/feeds/rcmdboard') !== -1) {
    // 金刚区下方拼好饭精选/神抢手双卡 = rcmd_horizontal_double_windows 楼层
    if (on('hide_home_cards')) data.module_list = dropModules(data.module_list, ['rcmd_horizontal_double_windows']);
  } else if (url.indexOf('/api/v6/home/feeds/tabs') !== -1) {
    // 商家流中运营横幅（品质周末天天半价）= marketing_banner_module；附近商家 poi 卡保留
    if (on('hide_home_cards')) data.module_list = dropModules(data.module_list, ['marketing_banner_module']);
  } else if (url.indexOf('/api/v10/user/functions/list') !== -1) {
    if (on('hide_my_redbox')) {
      // 神券膨胀条 wm_card、我的收藏 my_favorite、食安横幅 food_safety_banner：置 show=false 并清空关键字段
      if (data.wm_card) { data.wm_card.show = false; data.wm_card.string_data = '{}'; data.wm_card.title=''; data.wm_card.description=''; data.wm_card.link=''; changed = true; }
      if (data.my_favorite) { data.my_favorite.fun_list = []; data.my_favorite.show_title = 0; data.my_favorite.cat_title=''; changed = true; }
      if (data.food_safety_banner) { data.food_safety_banner.title = ''; data.food_safety_banner.link = ''; data.food_safety_banner.button_text=''; data.food_safety_banner.bg_image=null; changed = true; }
      // 神券待使用条 = 我的资产首项 func_tips
      if (Array.isArray(data.category_list)) {
        data.category_list.forEach(function (c) {
          (c.fun_list || []).forEach(function (f) { if (f && f.func_tips) { delete f.func_tips; changed = true; } });
        });
        // 我的钱包 code=5 整段删
        var b = data.category_list.length;
        data.category_list = data.category_list.filter(function (c) { return !c || c.code !== 5; });
        if (data.category_list.length !== b) changed = true;
      }
    }
    if (on('hide_my_recommend') && Array.isArray(data.category_list)) {
      // 更多推荐 code=4 整段删（你可能还喜欢不在此接口，待抓包）
      var b2 = data.category_list.length;
      data.category_list = data.category_list.filter(function (c) { return !c || c.code !== 4; });
      if (data.category_list.length !== b2) changed = true;
    }
  }

  if (changed) {
    var headers = {};
    try { var rh = ($response && $response.headers) || {}; for (var k in rh) { if (!/^(content-encoding|content-length)$/i.test(k)) headers[k] = rh[k]; } } catch (e) {}
    $done({ body: JSON.stringify(obj), headers: headers });
  }
  else $done({});
})();
