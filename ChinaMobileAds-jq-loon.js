// 原作者：ddgksf2013（墨鱼手记，QX 版 ChinaMobileAds.conf 的 jsonjq 规则）；Loon 等价翻译 gh2yy/Muse。
// ChinaMobileAds jsonjq 替代脚本（Loon 版）
// 原 QX .conf 里 3 条 jsonjq-response-body 在 Loon 无对应语法，逐条等价翻译为 JS：
// 1) ad.mcloud.139.com .../getAdInfos        : .body 为数组时删 adPosId == 66283 的项
// 2) fintech.12580life.com .../floor/banner  : .list 为数组时清空
// 3) fintech.12580life.com .../cornerContentQuery : .list 为数组时只留 angularContent 不是非空字符串的项
(function () {
  try {
    var url = ($request && $request.url) || '';
    var body = $response && $response.body;
    if (typeof body !== 'string' || !body) return $done({});
    var obj = JSON.parse(body);
    if (/AdInfoFilter\/getAdInfos/.test(url)) {
      if (Array.isArray(obj.body)) obj.body = obj.body.filter(function (x) { return !x || x.adPosId != 66283; });
    } else if (/\/floor\/banner/.test(url)) {
      if (Array.isArray(obj.list)) obj.list = [];
    } else if (/\/cornerContentQuery/.test(url)) {
      if (Array.isArray(obj.list)) obj.list = obj.list.filter(function (x) {
        return !(x && typeof x.angularContent === 'string' && x.angularContent !== '');
      });
    } else {
      return $done({});
    }
    $done({ body: JSON.stringify(obj) });
  } catch (e) {
    $done({});
  }
})();
