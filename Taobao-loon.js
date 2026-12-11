/*
 * Taobao-Splash-v4.js（淘宝开屏去广告 v4 自托管脚本）
 * 只处理冷启动/热启动开屏：splash.awesome.get 开屏配置 + cloudvideo 开屏视频。
 * 中和方式沿用可莉/RuCu6 原脚本验证过的字段改法（hotStart/coldStart 置 false、
 * 生效时间推到 2090 年、素材地址清空），v4 改为全树递归遍历：
 * 凡带 hotStart/coldStart 的对象、以及 taobao-splash 节点下的条目，一律中和，
 * 不依赖写死的 containers/splash_home_base 路径，容器或键名变更也能兜住。
 * 2026-12-11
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
    console.log(`[淘宝开屏v4] splash 配置已处理，中和 ${neutralized} 条`);
  } else if (/mtop\.taobao\.cloudvideo\.video\.query/.test(url)) {
    const obj = JSON.parse(body);
    if (obj?.data) {
      if ("duration" in obj.data) obj.data.duration = "0";
      if (Array.isArray(obj.data.resources)) obj.data.resources = [];
      if (Array.isArray(obj.data.caches)) obj.data.caches = [];
      if ("respTimeInMs" in obj.data) obj.data.respTimeInMs = FUTURE_MS;
    }
    body = JSON.stringify(obj);
    console.log("[淘宝开屏v4] cloudvideo 开屏视频已清空");
  }
} catch (err) {
  console.log("[淘宝开屏v4] 处理异常，原样放行: " + err);
}

$done({ body });
