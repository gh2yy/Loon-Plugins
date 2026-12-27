// 知乎 - 搜索结果（综合 t=general）去直答卡与相关搜索段
// 证据：2026-12-27 capture624 抓包实证（记录 id 131214，样本 search_v3-sample.json）。
// 接口 GET https://api.zhihu.com/search_v3，t=general 的响应 data[] 共 20 个元素，
// 每元素带与数组位置一致的 index 字段；其中：
// - type="ai_zhida" ×1（data[0]）：问答式直答卡在结果流中的占位元素（正文走独立的
//   ai_ingress 接口、由卡挂载触发，摘掉占位即摘掉挂载位）；
// - type="relevant_query" ×2（样本 data[2]、data[11]，分页响应也可能出现）：「相关搜索」
//   段，自包含元素，词条全在自身 query_list 里，无其他字段反向引用。
// 本脚本在 data[] 里按元素顶层 type 摘除这两类元素（各自独立开关，默认全开），
// 其余元素 index 按新位置从 0 重排，顶层 item_in_view 引用的 index 按摘除数平移
// （引用正好指向被删元素的整条丢弃）；顶层无 total/count 字段，paging 不动。
// t 非 general（如 AI 搜索页签的 t=ai_zhida）一律原样放行；解析失败/结构不符也原样
// 放行，绝不弄坏搜索。本地验证：2026-12-27 以 capture624 真实样本模拟三项全过
// （双开 20→17 且两段目标词条全文消失、只关相关搜索时 ai_zhida 仍删、t=ai_zhida 放行）。
(function () {
  var url = (typeof $request !== 'undefined' && $request && $request.url) || '';
  if (!/[?&]t=general(?:&|$)/.test(url)) { $done({}); return; }

  function argOn(args, key) {
    // [Argument] 声明默认 true；键缺失（未传参）按默认开处理，不因读不到参数抛错。
    if (!args || typeof args !== 'object') return true;
    var v = args[key];
    if (v === undefined || v === null) return true;
    if (typeof v === 'boolean') return v;
    if (typeof v === 'number') return v !== 0;
    var t = String(v).toLowerCase();
    return t === 'true' || t === '1' || t === 'yes' || t === 'on';
  }
  var args = (typeof $argument !== 'undefined' && $argument) ? $argument : {};
  if (typeof args === 'string') {
    var parsed = {};
    args.split('&').forEach(function (pair) {
      var idx = pair.indexOf('=');
      if (idx > 0) {
        var k = pair.substring(0, idx), v = pair.substring(idx + 1);
        try { parsed[decodeURIComponent(k)] = decodeURIComponent(v); }
        catch (e) { parsed[k] = v; }
      }
    });
    args = parsed;
  }
  if (Array.isArray(args)) {
    // 数组形态按 [Argument] 声明顺序：RemoveZhida, RemoveRelevant
    args = { RemoveZhida: args[0], RemoveRelevant: args[1] };
  }
  var rmZhida = argOn(args, 'RemoveZhida');
  var rmRelevant = argOn(args, 'RemoveRelevant');
  if (!rmZhida && !rmRelevant) { $done({}); return; }

  var body = (typeof $response !== 'undefined' && $response && $response.body) || '';
  if (!body) { $done({}); return; }
  var root = null;
  try { root = JSON.parse(body); } catch (e) { $done({}); return; }
  if (!root || !Array.isArray(root.data)) { $done({}); return; }

  var removed = {}; // 被删元素的原始 index（无 index 字段时用数组位置）
  var kept = [];
  for (var i = 0; i < root.data.length; i++) {
    var el = root.data[i];
    var t = el && el.type;
    var drop = (t === 'ai_zhida' && rmZhida) || (t === 'relevant_query' && rmRelevant);
    if (drop) {
      removed[(el && typeof el.index === 'number') ? el.index : i] = true;
    } else {
      kept.push(el);
    }
  }
  if (kept.length === root.data.length) { $done({}); return; }

  // 其余元素 index 按新位置重排
  for (var j = 0; j < kept.length; j++) {
    if (kept[j] && typeof kept[j].index === 'number') kept[j].index = j;
  }
  root.data = kept;

  // item_in_view 的 index 引用平移：减去其之前被删元素个数；指向被删元素的丢弃
  if (Array.isArray(root.item_in_view)) {
    var removedSorted = Object.keys(removed).map(Number).sort(function (a, b) { return a - b; });
    var newView = [];
    for (var k = 0; k < root.item_in_view.length; k++) {
      var ref = root.item_in_view[k];
      if (!ref || typeof ref.index !== 'number') { newView.push(ref); continue; }
      if (removed[ref.index]) continue;
      var shift = 0;
      for (var m = 0; m < removedSorted.length; m++) if (removedSorted[m] < ref.index) shift++;
      ref.index = ref.index - shift;
      newView.push(ref);
    }
    root.item_in_view = newView;
  }

  $done({ body: JSON.stringify(root) });
})();
