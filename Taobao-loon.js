/*
 * Taobao-loon.js（淘宝去广告 v10 合并版开屏脚本 自托管脚本）
 * 只处理冷启动/热启动开屏：splash.awesome.get 开屏配置 + cloudvideo 开屏视频。
 * 中和方式沿用可莉/RuCu6 原脚本验证过的字段改法（hotStart/coldStart 置 false、
 * 生效时间推到 2090 年、素材地址清空），v4 改为全树递归遍历：
 * 凡带 hotStart/coldStart 的对象、以及 taobao-splash 节点下的条目，一律中和，
 * 不依赖写死的 containers/splash_home_base 路径，容器或键名变更也能兜住。
 * 2026-12-11 v5：热启开屏会先全屏展示再缩小成首页推荐流右上角广告卡，
 * 故新增首页流接口过滤，删带 x_ad=1 标记的广告 section/条目（开屏的落点卡）；
 * 其余信息流内容不动。
 */

const url = $request.url;
let body = typeof $response !== "undefined" ? $response.body : "";

const FUTURE_MS = "3818332800000"; // 2090-12-31
const FUTURE_END_MS = "3818419199000";

function neutralize(item) {
  const setBool = (key) => {
    item[key] = typeof item[key] === "boolean" ? false : "false";
  };
  const setZero = (key) => {
    item[key] = typeof item[key] === "number" ? 0 : "0";
  };
  setBool("hotStart");
  setBool("coldStart");
  setBool("haveVoice");
  setBool("enable4G");
  setZero("waitTime");
  setZero("times");
  if ("startTime" in item) item.startTime = FUTURE_MS;
  if ("endTime" in item) item.endTime = FUTURE_END_MS;
  if ("gmtStart" in item) item.gmtStart = "2090-12-31 00:00:00";
  if ("gmtEnd" in item) item.gmtEnd = "2090-12-31 23:59:59";
  if ("gmtStartMs" in item) item.gmtStartMs = FUTURE_MS;
  if ("gmtEndMs" in item) item.gmtEndMs = FUTURE_END_MS;
  for (const key of ["imgUrl", "imageUrl", "videoUrl"]) {
    if (typeof item[key] === "string" && item[key]) item[key] = "";
  }
}

function looksLikeSplashItem(node) {
  return (
    "hotStart" in node ||
    "coldStart" in node ||
    (("imgUrl" in node || "videoUrl" in node) &&
      ("waitTime" in node || "times" in node || "startTime" in node))
  );
}

let neutralized = 0;
function walk(node, inSplash) {
  if (Array.isArray(node)) {
    for (const child of node) walk(child, inSplash);
    return;
  }
  if (!node || typeof node !== "object") return;
  const inSplashItem =
    inSplash &&
    ("hotStart" in node || "coldStart" in node || "imgUrl" in node ||
      "videoUrl" in node || "waitTime" in node || "times" in node);
  if (inSplashItem || looksLikeSplashItem(node)) {
    neutralize(node);
    neutralized++;
  }
  for (const [key, value] of Object.entries(node)) {
    walk(value, inSplash || key === "taobao-splash" || key === "splash_home_base");
  }
}

try {
  if (/mtop\.taobao\.wireless\.home\.splash\.awesome\.get/.test(url)) {
    const obj = JSON.parse(body);
    walk(obj, false);
    body = JSON.stringify(obj);
    console.log(`[淘宝开屏v10] splash 配置已处理，中和 ${neutralized} 条`);
  } else if (/mtop\.taobao\.cloudvideo\.video\.query/.test(url)) {
    const obj = JSON.parse(body);
    if (obj?.data) {
      if ("duration" in obj.data) obj.data.duration = "0";
      if (Array.isArray(obj.data.resources)) obj.data.resources = [];
      if (Array.isArray(obj.data.caches)) obj.data.caches = [];
      if ("respTimeInMs" in obj.data) obj.data.respTimeInMs = FUTURE_MS;
    }
    body = JSON.stringify(obj);
    console.log("[淘宝开屏v10] cloudvideo 开屏视频已清空");

  } else if (/mtop\.taobao\.wireless\.home\.(?:newface\.(?:awesome|stream)\.(?:get|newget)|awesome\.(?:get|recommend|homepage\.recommend|update)|refresh)/.test(url)) {
    const obj = JSON.parse(body);
    let removed = 0;
    const isAdNode = (node) => {
      try { return /"x_ad"\s*:\s*"?1"?/.test(JSON.stringify(node)); } catch (_) { return false; }
    };
    const cleanSections = (node) => {
      if (Array.isArray(node)) { for (const c of node) cleanSections(c); return; }
      if (!node || typeof node !== "object") return;
      for (const [key, value] of Object.entries(node)) {
        if (key === "sections" && Array.isArray(value)) {
          const kept = value.filter((sec) => {
            const drop = isAdNode(sec);
            if (drop) removed++;
            return !drop;
          });
          node[key] = kept;
          for (const sec of kept) cleanSections(sec);
        } else if (key === "data" && Array.isArray(value) && value.length && typeof value[0] === "object") {
          const kept = value.filter((it) => {
            const drop = it && (it.x_ad === "1" || it.x_ad === 1);
            if (drop) removed++;
            return !drop;
          });
          if (kept.length !== value.length) node[key] = kept;
          for (const it of kept) cleanSections(it);
        } else {
          cleanSections(value);
        }
      }
    };
    cleanSections(obj);
    body = JSON.stringify(obj);
    console.log(`[淘宝开屏v10] 首页流已处理，删广告卡 ${removed} 个`);
  }
} catch (err) {
  console.log("[淘宝开屏v10] 处理异常，原样放行: " + err);
}

$done({ body });
