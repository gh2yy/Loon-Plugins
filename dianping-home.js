// 大众点评 - 去首页签到/金币入口、榜单/免费试运营位与「我的」页运营模块（dpobject 改写）
// AES-128-CBC 解密（静态密钥，逆向自 DPScope）→ gzip 解压 → dpobject 手术 → stored-gzip 重压 → 加密回送。
// - dphomepage/homeframe.bin：删除根部「秒杀权益/签到入口」对象（picasso=pexus-seckill-benefits），即右上角签到/金币入口；
//   并按 [Argument] 开关过滤顶部频道列表 sceneTabList（字段 0x39b6，按 bizType 识别：
//   home=城市频道如上海、hottopic=热点、nearby_2=附近、newfollow=关注、pocketlist=口袋专辑）；
//   2027-01-01 起热点/附近/口袋专辑三个开关默认开=隐藏（用户点名去掉），城市/关注默认保留；
//   过滤后为空时兜底保留城市频道（无则保留第一项），因 App 把空 sceneTabList 判 invalid 并丢弃整份响应。
// - dphomepage/indexmodules.bin：从运营位数组中摘除 HomeOperationIconSectionNew 组件，即金刚区下方「点评榜单 / 免费试」两张卡；
//   并按 [Argument] 开关过滤金刚区功能入口（根字段 0xc149 内 0x9558 数组，按标题字段 0x7ab8 识别），
//   默认只开美食/休闲玩乐/电影演出/全部服务，其余默认关；名单外的新入口默认隐藏，全关时兜底保留全部服务。
// - mytabfeedpromote(v2).bin（JSON 载荷）：从 promotes 中摘除 mianfeishi/assess/mrfl/activitycenter，即「我的」页四宫格（免费试/大众评审/领点金币/活动中心）。
// - getmytabelements(v2|v3).bin（JSON 载荷，v1/v2/v3 都钩：2026-12-14 抓包实证旧版页面由 v1 渲染；2026-12-18 抓包 571 定案灰度新版「我的」页改走 v3、v8 规则只到 v2 故笔记达人中心回来）：开关 hide_note_center 默认开，开启时从 list 摘除「笔记达人中心」元素（title/elementId/tagId 三路识别）并清空 noteList、hitCheckInRefactorExp 置 false；关时原样放行。
// - noble/mytablifeartistcard.bin（JSON 载荷，灰度新版顶部「生活家计划」banner，无开关直接去掉）：cardState 置 0（客户端 Picasso 包 ac() 判定 cardState 不在 1~4 即不建卡、高度 0）并清 unveilingExtra 的 shouldShowUnveiling/mainImageUrl/subText/actText（cardState=1 揭幕态的第二道判定），双路兜底。
// - friendship/mynobleuser.bin（JSON 载荷）：开关 hide_checkin_review_cards 默认开，开启时从 lifeArtistHeadCardList 摘除打卡足迹（cardKey=checkin）与评友中心（cardKey=review）双卡（cardKey/title 双路识别）；客户端 layout() 对空列表回高度 0，不留空白；关时原样放行。
// 无目标对象或任一步异常时原样放行。
// 验证：2026-11-13 以 11.74.2 与 11.75.2 真实抓包样本全链路验证（删除后可重解析、其余字段逐字节不变）。
var DP_KEY = [0x44,0x37,0x43,0x36,0x46,0x37,0x31,0x41,0x31,0x32,0x31,0x35,0x33,0x45,0x45,0x35];
var DP_IV  = [0x35,0x35,0x43,0x39,0x33,0x30,0x44,0x38,0x32,0x37,0x42,0x44,0x41,0x42,0x46,0x44];

function gfMul(a, b) { var p = 0; for (var i = 0; i < 8; i++) { if (b & 1) p ^= a; var hi = a & 0x80; a = (a << 1) & 0xff; if (hi) a ^= 0x1b; b >>= 1; } return p; }
var SBOX = [], INV_SBOX = [], MUL2 = [], MUL3 = [], MUL9 = [], MUL11 = [], MUL13 = [], MUL14 = [];
(function buildTables() {
  var inv = [0];
  for (var i = 1; i < 256; i++) { for (var j = 1; j < 256; j++) if (gfMul(i, j) === 1) { inv[i] = j; break; } }
  function affine(x) { return (x ^ ((x << 1) | (x >> 7)) ^ ((x << 2) | (x >> 6)) ^ ((x << 3) | (x >> 5)) ^ ((x << 4) | (x >> 4)) ^ 0x63) & 0xff; }
  for (var k = 0; k < 256; k++) {
    var s = affine(inv[k]); SBOX[k] = s; INV_SBOX[s] = k;
    MUL2[k] = gfMul(k, 2); MUL3[k] = gfMul(k, 3); MUL9[k] = gfMul(k, 9);
    MUL11[k] = gfMul(k, 11); MUL13[k] = gfMul(k, 13); MUL14[k] = gfMul(k, 14);
  }
})();
var RCON = [1, 2, 4, 8, 16, 32, 64, 128, 27, 54];
function aesExpandKey(key) {
  var w = key.slice(0, 16);
  for (var i = 4; i < 44; i++) {
    var t = [w[(i - 1) * 4], w[(i - 1) * 4 + 1], w[(i - 1) * 4 + 2], w[(i - 1) * 4 + 3]];
    if (i % 4 === 0) t = [SBOX[t[1]] ^ RCON[i / 4 - 1], SBOX[t[2]], SBOX[t[3]], SBOX[t[0]]];
    for (var j = 0; j < 4; j++) w.push(w[(i - 4) * 4 + j] ^ t[j]);
  }
  return w;
}
function aesBlock(block, w, decrypt) {
  var s = block.slice(0, 16), r, c;
  function addKey(round) { for (var i = 0; i < 16; i++) s[i] ^= w[round * 16 + i]; }
  function sub(inv) { for (var i = 0; i < 16; i++) s[i] = inv ? INV_SBOX[s[i]] : SBOX[s[i]]; }
  function shift(inv) {
    var o = s.slice(0, 16);
    for (var row = 0; row < 4; row++) for (var col = 0; col < 4; col++) {
      var src = inv ? (col - row + 4) % 4 : (col + row) % 4;
      s[col * 4 + row] = o[src * 4 + row];
    }
  }
  function mix() {
    for (c = 0; c < 4; c++) { var a0 = s[c*4], a1 = s[c*4+1], a2 = s[c*4+2], a3 = s[c*4+3];
      s[c*4]   = MUL2[a0] ^ MUL3[a1] ^ a2 ^ a3;
      s[c*4+1] = a0 ^ MUL2[a1] ^ MUL3[a2] ^ a3;
      s[c*4+2] = a0 ^ a1 ^ MUL2[a2] ^ MUL3[a3];
      s[c*4+3] = MUL3[a0] ^ a1 ^ a2 ^ MUL2[a3]; }
  }
  function invMix() {
    for (c = 0; c < 4; c++) { var a0 = s[c*4], a1 = s[c*4+1], a2 = s[c*4+2], a3 = s[c*4+3];
      s[c*4]   = MUL14[a0] ^ MUL11[a1] ^ MUL13[a2] ^ MUL9[a3];
      s[c*4+1] = MUL9[a0] ^ MUL14[a1] ^ MUL11[a2] ^ MUL13[a3];
      s[c*4+2] = MUL13[a0] ^ MUL9[a1] ^ MUL14[a2] ^ MUL11[a3];
      s[c*4+3] = MUL11[a0] ^ MUL13[a1] ^ MUL9[a2] ^ MUL14[a3]; }
  }
  if (!decrypt) {
    addKey(0);
    for (r = 1; r < 10; r++) { sub(false); shift(false); mix(); addKey(r); }
    sub(false); shift(false); addKey(10);
  } else {
    addKey(10);
    for (r = 9; r >= 1; r--) { sub(true); shift(true); addKey(r); invMix(); }
    sub(true); shift(true); addKey(0);
  }
  return s;
}
function aesCbc(data, key, iv, decrypt) {
  var w = aesExpandKey(key), out = [], prev = iv.slice(0, 16), i, j;
  for (i = 0; i < data.length; i += 16) {
    var blk = []; for (j = 0; j < 16; j++) blk[j] = data[i + j];
    if (!decrypt) { for (j = 0; j < 16; j++) blk[j] ^= prev[j]; var enc = aesBlock(blk, w, false); for (j = 0; j < 16; j++) out.push(enc[j]); prev = enc; }
    else { var dec = aesBlock(blk, w, true); for (j = 0; j < 16; j++) out.push(dec[j] ^ prev[j]); prev = blk; }
  }
  return out;
}

function inflate(data) {
  var pos = 0, bitbuf = 0, bitcnt = 0, out = [];
  function bits(n) { while (bitcnt < n) { bitbuf |= data[pos++] << bitcnt; bitcnt += 8; } var v = bitbuf & ((1 << n) - 1); bitbuf >>= n; bitcnt -= n; return v; }
  function huff(lengths) {
    var max = 0, i; for (i = 0; i < lengths.length; i++) if (lengths[i] > max) max = lengths[i];
    var bl = new Array(max + 1).fill(0); for (i = 0; i < lengths.length; i++) if (lengths[i]) bl[lengths[i]]++;
    var code = 0, next = new Array(max + 1).fill(0);
    for (i = 1; i <= max; i++) { code = (code + bl[i - 1]) << 1; next[i] = code; }
    var map = {};
    for (i = 0; i < lengths.length; i++) if (lengths[i]) { var c = next[lengths[i]]++; map[lengths[i] + ':' + c] = i; }
    return { map: map, max: max };
  }
  function decode(h) {
    var code = 0;
    for (var len = 1; len <= h.max; len++) { code = (code << 1) | bits(1); var k = len + ':' + code; if (k in h.map) return h.map[k]; }
    throw new Error('inflate: bad code');
  }
  var LB = [3,4,5,6,7,8,9,10,11,13,15,17,19,23,27,31,35,43,51,59,67,83,99,115,131,163,195,227,258];
  var LE = [0,0,0,0,0,0,0,0,1,1,1,1,2,2,2,2,3,3,3,3,4,4,4,4,5,5,5,5,0];
  var DB = [1,2,3,4,5,7,9,13,17,25,33,49,65,97,129,193,257,385,513,769,1025,1537,2049,3073,4097,6145,8193,12289,16385,24577];
  var DE = [0,0,0,0,1,1,2,2,3,3,4,4,5,5,6,6,7,7,8,8,9,9,10,10,11,11,12,12,13,13];
  var last = 0;
  while (!last) {
    last = bits(1); var type = bits(2);
    if (type === 0) {
      bitbuf = 0; bitcnt = 0;
      var len = data[pos] | (data[pos + 1] << 8); pos += 4;
      for (var i = 0; i < len; i++) out.push(data[pos++]);
    } else {
      var lh, dh;
      if (type === 2) {
        var hlit = bits(5) + 257, hdist = bits(5) + 1, hclen = bits(4) + 4;
        var order = [16,17,18,0,8,7,9,6,10,5,11,4,12,3,13,2,14,1,15];
        var cl = new Array(19).fill(0);
        for (var j = 0; j < hclen; j++) cl[order[j]] = bits(3);
        var ch = huff(cl), lens = [];
        while (lens.length < hlit + hdist) {
          var sym = decode(ch);
          if (sym < 16) lens.push(sym);
          else if (sym === 16) { var rep = 3 + bits(2), pv = lens[lens.length - 1]; while (rep--) lens.push(pv); }
          else if (sym === 17) { var r2 = 3 + bits(3); while (r2--) lens.push(0); }
          else { var r3 = 11 + bits(7); while (r3--) lens.push(0); }
        }
        lh = huff(lens.slice(0, hlit)); dh = huff(lens.slice(hlit));
      } else {
        var fl = [], fd = [], q;
        for (q = 0; q < 288; q++) fl.push(q < 144 ? 8 : q < 256 ? 9 : q < 280 ? 7 : 8);
        for (q = 0; q < 32; q++) fd.push(5);
        lh = huff(fl); dh = huff(fd);
      }
      while (true) {
        var s2 = decode(lh);
        if (s2 === 256) break;
        if (s2 < 256) out.push(s2);
        else {
          var li = s2 - 257, length = LB[li] + bits(LE[li]);
          var ds = decode(dh), dist = DB[ds] + bits(DE[ds]);
          for (var m = 0; m < length; m++) out.push(out[out.length - dist]);
        }
      }
    }
  }
  return out;
}
function gunzip(data) {
  if (data[0] !== 0x1f || data[1] !== 0x8b || data[2] !== 8) throw new Error('not gzip');
  var flg = data[3], pos = 10;
  if (flg & 4) { var xlen = data[pos] | (data[pos + 1] << 8); pos += 2 + xlen; }
  if (flg & 8) { while (data[pos++]) {} }
  if (flg & 16) { while (data[pos++]) {} }
  if (flg & 2) pos += 2;
  return inflate(data.slice(pos));
}
var CRC_TABLE = (function () { var t = []; for (var n = 0; n < 256; n++) { var c = n; for (var k = 0; k < 8; k++) c = (c & 1) ? (0xedb88320 ^ (c >>> 1)) : (c >>> 1); t[n] = c >>> 0; } return t; })();
function crc32(data) { var c = 0xffffffff; for (var i = 0; i < data.length; i++) c = CRC_TABLE[(c ^ data[i]) & 0xff] ^ (c >>> 8); return (c ^ 0xffffffff) >>> 0; }
function gzipStored(data) {
  var out = [0x1f, 0x8b, 8, 0, 0, 0, 0, 0, 0, 3], pos = 0;
  if (data.length === 0) out.push(1, 0, 0, 0xff, 0xff);
  while (pos < data.length) {
    var chunk = Math.min(65535, data.length - pos);
    out.push(pos + chunk >= data.length ? 1 : 0, chunk & 0xff, (chunk >> 8) & 0xff, (~chunk) & 0xff, ((~chunk) >> 8) & 0xff);
    for (var i = 0; i < chunk; i++) out.push(data[pos + i]);
    pos += chunk;
  }
  var crc = crc32(data), sz = data.length >>> 0;
  out.push(crc & 0xff, (crc >>> 8) & 0xff, (crc >>> 16) & 0xff, (crc >>> 24) & 0xff, sz & 0xff, (sz >>> 8) & 0xff, (sz >>> 16) & 0xff, (sz >>> 24) & 0xff);
  return out;
}

// dpobject: A=u16计数数组 B=u32长度字节串 D=8B I=u32 J=u64 F/T/N=无载荷 O=u16 schema对象 Q=u32 schema对象; 字段=0x4D+u16哈希+value; 对象以0x5A结束
function parseValue(buf, st) {
  var start = st.p, type = buf[st.p++], node = { type: type, start: start };
  function u16() { var v = (buf[st.p] << 8) | buf[st.p + 1]; st.p += 2; return v; }
  function u32() { var v = ((buf[st.p] << 24) | (buf[st.p + 1] << 16) | (buf[st.p + 2] << 8) | buf[st.p + 3]) >>> 0; st.p += 4; return v; }
  if (type === 0x41) { node.count = u16(); node.children = []; for (var i = 0; i < node.count; i++) node.children.push(parseValue(buf, st)); }
  else if (type === 0x42) { var len = u32(); node.dataStart = st.p; node.dataLen = len; st.p += len; }
  else if (type === 0x44) { st.p += 8; }
  else if (type === 0x49) { st.p += 4; }
  else if (type === 0x4a || type === 0x4c) { st.p += 8; }
  else if (type === 0x46 || type === 0x54 || type === 0x4e) { }
  else if (type === 0x4f || type === 0x51) {
    node.schema = (type === 0x4f) ? u16() : u32(); node.fields = [];
    while (buf[st.p] !== 0x5a) {
      if (buf[st.p] !== 0x4d) throw new Error('dpobject: field marker expected');
      st.p++; var hash = u16(); var val = parseValue(buf, st);
      node.fields.push({ hash: hash, value: val });
    }
    st.p++;
  } else throw new Error('dpobject: unknown type 0x' + type.toString(16));
  node.end = st.p; node.raw = buf.slice(node.start, node.end);
  return node;
}
function utf8Decode(bytes) {
  var s = '', i = 0;
  while (i < bytes.length) {
    var b = bytes[i];
    if (b < 0x80) { s += String.fromCharCode(b); i++; }
    else if (b < 0xe0) { s += String.fromCharCode(((b & 0x1f) << 6) | (bytes[i + 1] & 0x3f)); i += 2; }
    else if (b < 0xf0) { s += String.fromCharCode(((b & 0x0f) << 12) | ((bytes[i + 1] & 0x3f) << 6) | (bytes[i + 2] & 0x3f)); i += 3; }
    else {
      var cp = ((b & 0x07) << 18) | ((bytes[i + 1] & 0x3f) << 12) | ((bytes[i + 2] & 0x3f) << 6) | (bytes[i + 3] & 0x3f);
      cp -= 0x10000;
      s += String.fromCharCode(0xd800 + (cp >> 10), 0xdc00 + (cp & 0x3ff));
      i += 4;
    }
  }
  return s;
}
function utf8Encode(str) {
  var out = [];
  for (var i = 0; i < str.length; i++) {
    var c = str.charCodeAt(i);
    if (c < 0x80) out.push(c);
    else if (c < 0x800) { out.push(0xc0 | (c >> 6), 0x80 | (c & 0x3f)); }
    else if (c >= 0xd800 && c <= 0xdbff && i + 1 < str.length) {
      var cp = 0x10000 + ((c - 0xd800) << 10) + (str.charCodeAt(++i) - 0xdc00);
      out.push(0xf0 | (cp >> 18), 0x80 | ((cp >> 12) & 0x3f), 0x80 | ((cp >> 6) & 0x3f), 0x80 | (cp & 0x3f));
    } else { out.push(0xe0 | (c >> 12), 0x80 | ((c >> 6) & 0x3f), 0x80 | (c & 0x3f)); }
  }
  return out;
}
function serialize(node) {
  if (node.replRaw) return node.replRaw;
  if (node.type === 0x42 && node.repl) {
    var d = node.repl;
    return [0x42, (d.length >>> 24) & 0xff, (d.length >>> 16) & 0xff, (d.length >>> 8) & 0xff, d.length & 0xff].concat(d);
  }
  if (node.type === 0x41) {
    var out = [0x41, (node.children.length >> 8) & 0xff, node.children.length & 0xff];
    node.children.forEach(function (ch) { out = out.concat(serialize(ch)); });
    return out;
  }
  if (node.type === 0x4f || node.type === 0x51) {
    var o = [node.type];
    if (node.type === 0x4f) o.push((node.schema >> 8) & 0xff, node.schema & 0xff);
    else o.push((node.schema >>> 24) & 0xff, (node.schema >>> 16) & 0xff, (node.schema >>> 8) & 0xff, node.schema & 0xff);
    node.fields.forEach(function (f) { o.push(0x4d, (f.hash >> 8) & 0xff, f.hash & 0xff); o = o.concat(serialize(f.value)); });
    o.push(0x5a);
    return o;
  }
  return node.raw;
}
function strOf(node, buf) {
  if (!node || node.type !== 0x42) return null;
  var s = '';
  for (var j = 0; j < node.dataLen; j++) s += String.fromCharCode(buf[node.dataStart + j]);
  return s;
}
function isSidebarComponent(objNode, buf) {
  if (!objNode.fields) return false;
  for (var i = 0; i < objNode.fields.length; i++) {
    var s = strOf(objNode.fields[i].value, buf);
    if (s && (s.indexOf('SideBar') !== -1 || s.indexOf('PeanutOpSection') !== -1)) return true;
  }
  return false;
}
function isSeckillEntry(objNode, buf) {
  if (!objNode.fields) return false;
  for (var i = 0; i < objNode.fields.length; i++) {
    var s = strOf(objNode.fields[i].value, buf);
    if (s && s.indexOf('pexus-seckill-benefits') !== -1) return true;
  }
  return false;
}
function isOpIconSection(objNode, buf) {
  if (!objNode.fields) return false;
  for (var i = 0; i < objNode.fields.length; i++) {
    var s = strOf(objNode.fields[i].value, buf);
    if (s === 'HomeOperationIconSectionNew') return true;
  }
  return false;
}

function bizTypeOf(objNode, buf) {
  if (!objNode.fields) return null;
  for (var i = 0; i < objNode.fields.length; i++) {
    if (objNode.fields[i].hash === 0x44c3) return strOf(objNode.fields[i].value, buf);
  }
  return null;
}
function argBool(v) {
  if (v === undefined || v === null) return false;
  if (typeof v === 'boolean') return v;
  if (typeof v === 'number') return v !== 0;
  var t = String(v).toLowerCase();
  return t === 'true' || t === '1' || t === 'yes' || t === 'on';
}
// 顶部频道隐藏开关，默认全关（保留现状）；数组形态顺序与插件 argument 列表一致
var HIDE_TAB = {};
(function parseTabArgs() {
  var reqUrl = (typeof $request !== 'undefined' && $request && $request.url) || '';
  if (typeof $argument !== 'undefined' && Array.isArray($argument) && reqUrl.indexOf('homeframe') === -1) return;
  var names = ['hide_tab_city', 'hide_tab_hottopic', 'hide_tab_nearby', 'hide_tab_follow', 'hide_tab_pocket'];
  var biz = { hide_tab_city: 'home', hide_tab_hottopic: 'hottopic', hide_tab_nearby: 'nearby_2', hide_tab_follow: 'newfollow', hide_tab_pocket: 'pocketlist' };
  if (typeof $argument === 'undefined' || $argument === null) return;
  for (var i = 0; i < names.length; i++) {
    var v = Array.isArray($argument) ? $argument[i] : $argument[names[i]];
    if (argBool(v)) HIDE_TAB[biz[names[i]]] = 1;
  }
})();
function filterSceneTabs(root, dp) {
  var any = false;
  for (var k in HIDE_TAB) { any = true; break; }
  if (!any) return 0;
  for (var i = 0; i < root.fields.length; i++) {
    var f = root.fields[i];
    if (f.hash !== 0x39b6 || f.value.type !== 0x41) continue;
    var orig = f.value.children;
    var kept = orig.filter(function (el) { return !HIDE_TAB[bizTypeOf(el, dp)]; });
    if (kept.length === orig.length) return 0;
    if (kept.length === 0 && orig.length > 0) {
      // 兜底：空列表会被 App 判 invalid 丢弃整份响应，保留城市频道（无则第一项）
      var fallback = orig[0];
      for (var j = 0; j < orig.length; j++) {
        if (bizTypeOf(orig[j], dp) === 'home') { fallback = orig[j]; break; }
      }
      kept = [fallback];
    }
    f.value.children = kept;
    return orig.length - kept.length;
  }
  return 0;
}


// 金刚区功能入口开关（indexmodules 规则 argument 数组顺序与插件一致）；默认只开四项
var KING_ENTRIES = [["美食", "show_meishi", true], ["休闲玩乐", "show_xiuxian", true], ["酒店民宿", "show_jiudian", false], ["景点游玩", "show_jingdian", false], ["美团外卖", "show_waimai", false], ["医疗口腔", "show_yiliao", false], ["特价团", "show_tejia", false], ["商场购物", "show_shangchang", false], ["养车用车", "show_yangche", false], ["电影演出", "show_dianying", true], ["生活服务", "show_shenghuo", false], ["闪购", "show_shangou", false], ["小象超市", "show_xiaoxiang", false], ["看病买药", "show_kanbing", false], ["男士理发", "show_lifa", false], ["按摩足疗", "show_anmo", false], ["洗浴汗蒸", "show_xiyu", false], ["KTV", "show_ktv", false], ["医学美容", "show_yimei", false], ["酒吧", "show_jiuba", false], ["游泳健身", "show_jianshen", false], ["亲子乐园", "show_qinzi", false], ["美容SPA", "show_spa", false], ["资质规则", "show_zizhi", false], ["全部服务", "show_all", true], ["员工餐", "show_yuangongcan", false], ["丽人美发", "show_liren", false]];
var KING_SHOW = {};
(function parseKingArgs() {
  KING_ENTRIES.forEach(function (e) { KING_SHOW[e[0]] = e[2]; });
  if (typeof $argument === 'undefined' || $argument === null) return;
  for (var i = 0; i < KING_ENTRIES.length; i++) {
    var v = Array.isArray($argument) ? $argument[i] : $argument[KING_ENTRIES[i][1]];
    if (v !== undefined && v !== null) KING_SHOW[KING_ENTRIES[i][0]] = argBool(v);
  }
})();
function kingTitleOf(objNode, buf) {
  if (!objNode.fields) return null;
  for (var i = 0; i < objNode.fields.length; i++) {
    var f = objNode.fields[i];
    if (f.hash === 0x7ab8 && f.value.type === 0x42) {
      return utf8Decode(buf.slice(f.value.dataStart, f.value.dataStart + f.value.dataLen));
    }
  }
  return null;
}
function filterKingKong(root, dp) {
  for (var i = 0; i < root.fields.length; i++) {
    var f = root.fields[i];
    if (f.hash !== 0xc149 || !f.value.fields) continue;
    for (var j = 0; j < f.value.fields.length; j++) {
      var af = f.value.fields[j];
      if (af.hash !== 0x9558 || af.value.type !== 0x41) continue;
      var orig = af.value.children;
      var kept = orig.filter(function (el) { return !!KING_SHOW[kingTitleOf(el, dp)]; });
      if (kept.length === orig.length) return 0;
      if (kept.length === 0 && orig.length > 0) {
        var fallback = orig[orig.length - 1];
        for (var k = 0; k < orig.length; k++) {
          if (kingTitleOf(orig[k], dp) === '全部服务') { fallback = orig[k]; break; }
        }
        kept = [fallback];
      }
      af.value.children = kept;
      // 同步布局配置（0x8796：列数 0x0dfe/0xe685、行数 0xbedf），否则客户端按 5列x2行
      // 旧布局排版、把入口重复填充（2026-12-14 真机实测只剩 4 项时出现重复电影演出/休闲玩乐）
      for (var m = 0; m < f.value.fields.length; m++) {
        var lf = f.value.fields[m];
        if (lf.hash !== 0x8796 || !lf.value.fields) continue;
        var cols = Math.min(5, kept.length);
        var rows = kept.length <= 5 ? 1 : 2;
        lf.value.fields.forEach(function (x) {
          if (x.value.type !== 0x49) return;
          if (x.hash === 0x0dfe || x.hash === 0xe685) x.value.replRaw = [0x49, 0, 0, 0, cols];
          else if (x.hash === 0xbedf) x.value.replRaw = [0x49, 0, 0, 0, rows];
        });
      }
      return orig.length - kept.length;
    }
  }
  return 0;
}

var PROMOTE_DROP = { mianfeishi: 1, assess: 1, mrfl: 1, activitycenter: 1 };
var NOTE_CENTER_TITLE = '笔记达人中心';
// 单开关 argument 读取：数组形态取 [0]、对象形态按名取；未声明/未传时默认开（保持旧版无条件隐藏行为）
// 注意 $argument 未声明时直接引用抛 ReferenceError（v3 教训），必须先 typeof 判断
function argSwitch(name) {
  if (typeof $argument === 'undefined' || $argument === null) return true;
  var v = Array.isArray($argument) ? $argument[0] : $argument[name];
  if (v === undefined || v === null) return true;
  return argBool(v);
}
function isNoteCenterEl(el) {
  return !!el && (el.title === NOTE_CENTER_TITLE || el.elementId === 'CreatorCenter' || el.tagId === 'me.CreatorCenter');
}
function isCheckinReviewCard(el) {
  return !!el && (el.cardKey === 'checkin' || el.cardKey === 'review' || el.title === '打卡足迹' || el.title === '评友中心');
}
function editJsonPayload(root, dp, mode) {
  // 根字段 0xef84 为 B 串，内含 JSON 文本；就地改写后以 repl 换入新串
  for (var i = 0; i < root.fields.length; i++) {
    var f = root.fields[i];
    if (f.hash !== 0xef84 || f.value.type !== 0x42) continue;
    var bytes = dp.slice(f.value.dataStart, f.value.dataStart + f.value.dataLen);
    var obj = JSON.parse(utf8Decode(bytes));
    var changed = false;
    if (mode === 'promote') {
      if (obj.promotes && obj.promotes.length) {
        var keptP = obj.promotes.filter(function (p) { return !PROMOTE_DROP[p.promoteId]; });
        if (keptP.length !== obj.promotes.length) { obj.promotes = keptP; changed = true; }
      }
    } else if (mode === 'mytab') {
      if (argSwitch('hide_note_center')) {
        if (obj.list && obj.list.length) {
          var keptL = obj.list.filter(function (el) { return !isNoteCenterEl(el); });
          if (keptL.length !== obj.list.length) { obj.list = keptL; changed = true; }
        }
        if (obj.simpleList && obj.simpleList.length) {
          var keptS = obj.simpleList.filter(function (el) { return !isNoteCenterEl(el); });
          if (keptS.length !== obj.simpleList.length) { obj.simpleList = keptS; changed = true; }
        }
        if (obj.noteList && obj.noteList.length) { obj.noteList = []; changed = true; }
        // 笔记模块实验标记：旧版页面以 hitCheckInRefactorExp===true 判定笔记实验命中，
        // 命中才渲染达人中心节与「发布第一篇笔记」引导；置 false 后旧版整模块不渲染。
        // 灰度新版（v3）该值本为 false、模块靠 noteList 非空渲染，清 noteList 后新版模块
        // 可能回落「发布你的第一篇笔记」引导条（Picasso 包 pf.resolveLayoutMode 实证），待真机确认
        if (obj.hitCheckInRefactorExp) { obj.hitCheckInRefactorExp = false; changed = true; }
      }
    } else if (mode === 'lifeartistcard') {
      // 顶部「生活家计划」banner，无开关直接去掉：cardState 置 0 让客户端不建卡，
      // 再清揭幕态内容字段作第二道判定（任一字段被服务端改名时另一道仍生效）
      if (obj.cardState) { obj.cardState = 0; changed = true; }
      var ue = obj.unveilingExtra;
      if (ue) {
        if (ue.shouldShowUnveiling) { ue.shouldShowUnveiling = false; changed = true; }
        if (ue.mainImageUrl) { ue.mainImageUrl = null; changed = true; }
        if (ue.subText) { ue.subText = null; changed = true; }
        if (ue.actText) { ue.actText = null; changed = true; }
      }
    } else if (mode === 'nobleuser') {
      if (argSwitch('hide_checkin_review_cards') && obj.lifeArtistHeadCardList && obj.lifeArtistHeadCardList.length) {
        var keptC = obj.lifeArtistHeadCardList.filter(function (el) { return !isCheckinReviewCard(el); });
        if (keptC.length !== obj.lifeArtistHeadCardList.length) { obj.lifeArtistHeadCardList = keptC; changed = true; }
      }
    }
    if (changed) { f.value.repl = utf8Encode(JSON.stringify(obj)); return 1; }
    return 0;
  }
  return 0;
}

(function main() {
  try {
    var body = $response.body;
    if (!body || body.length === 0 || body.length % 16 !== 0) { $done({}); return; }
    var cipher = []; for (var i = 0; i < body.length; i++) cipher.push(body[i]);
    var plain = aesCbc(cipher, DP_KEY, DP_IV, true);
    var dp = gunzip(plain);
    var st = { p: 0 };
    var root = parseValue(dp, st);
    var removed = 0;
    var url = ($request && $request.url) || '';
    if (root.fields && url.indexOf('mytabfeedpromote') !== -1) {
      removed = editJsonPayload(root, dp, 'promote');
    } else if (root.fields && url.indexOf('getmytabelements') !== -1) {
      removed = editJsonPayload(root, dp, 'mytab');
    } else if (root.fields && url.indexOf('mytablifeartistcard') !== -1) {
      removed = editJsonPayload(root, dp, 'lifeartistcard');
    } else if (root.fields && url.indexOf('mynobleuser') !== -1) {
      removed = editJsonPayload(root, dp, 'nobleuser');
    } else if (root.fields && url.indexOf('operationcomponents') !== -1) {
      var hideFloat = true;
      if (typeof $argument !== 'undefined' && Array.isArray($argument) && $argument.length) hideFloat = argBool($argument[0]);
      else if (typeof $argument !== 'undefined' && $argument && $argument.hide_sidebar_float !== undefined) hideFloat = argBool($argument.hide_sidebar_float);
      if (hideFloat) {
        for (var oi = 0; oi < root.fields.length; oi++) {
          var of = root.fields[oi];
          if (of.value.type === 0x41) {
            var ob = of.value.children.length;
            of.value.children = of.value.children.filter(function (el) { return !isSidebarComponent(el, dp); });
            removed += ob - of.value.children.length;
          }
        }
      }
    } else if (root.fields && url.indexOf('indexmodules') !== -1) {
      for (var ai = 0; ai < root.fields.length; ai++) {
        var af = root.fields[ai];
        if (af.hash === 0x95f4 && af.value.type === 0x41) {
          var before = af.value.children.length;
          af.value.children = af.value.children.filter(function (el) { return !isOpIconSection(el, dp); });
          removed = before - af.value.children.length;
        }
      }
      removed += filterKingKong(root, dp);
    } else if (root.fields) {
      var kept = [];
      for (var fi = 0; fi < root.fields.length; fi++) {
        var fld = root.fields[fi];
        if (fld.hash === 0x5708 && (fld.value.type === 0x4f || fld.value.type === 0x51) && isSeckillEntry(fld.value, dp)) { removed++; continue; }
        kept.push(fld);
      }
      if (removed) root.fields = kept;
      if (url.indexOf('homeframe') !== -1) removed += filterSceneTabs(root, dp);
    }
    if (!removed) { $done({}); return; }
    var newDp = serialize(root);
    var gz = gzipStored(newDp);
    while (gz.length % 16 !== 0) gz.push(0);
    var enc = aesCbc(gz, DP_KEY, DP_IV, false);
    $done({ body: new Uint8Array(enc) });
  } catch (e) {
    $done({});
  }
})();
