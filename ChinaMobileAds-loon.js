// 原作者：ddgksf2013（墨鱼手记，QX 版 ChinaMobileAds.conf）；Loon 转换 gh2yy/Muse。
(function () {
  'use strict';
  const BLANK_BASE = 'https://ddgksf2013.top/__qx_chinamobile_blank__/';
  const BLANK_HTML = '<!doctype html><html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title></title></head><body></body></html>';
  function blankResponse(request) {
    const match=/^https:\/\/ddgksf2013\.top\/__qx_chinamobile_blank__\/(aigou|entertainment)(?:\?[^#]*)?(?:#.*)?$/.exec(request.url || '');
    const real=/^https:\/\/dev\.coc\.10086\.cn\/coc3\/canvas\/rightsmarket-h5-canvas\/online\/home\?([^#]*)/.exec(request.url || '');
    const actualBottom=real && /(?:^|&)channelCode=P00000008211(?:&|$)/.test(real[1]);
    if (!match && !actualBottom) return null;
    return {status:'HTTP/1.1 200 OK', headers:{'Content-Type':'text/html; charset=utf-8','Cache-Control':'no-store','Content-Security-Policy':"default-src 'none'; base-uri 'none'; form-action 'none'",'Referrer-Policy':'no-referrer'}, body:request.method==='HEAD'?'':BLANK_HTML};
  }
  // These two synthetic URLs are intercepted by script-echo-response, not hosted pages.
  if (typeof module==='undefined' && typeof $request!=='undefined' && typeof $response==='undefined') {
    const blank=blankResponse($request);
    if (blank) { $done({response:{status:200,headers:blank.headers,body:blank.body}}); return; }
  }
  // Filled locally from the supplied IPA's static response codec, never from an account.
  const MATERIAL = {"key":[82,89,86,48,104,67,86,49,108,86,50,53,75,89,86,74],"iv":[86,106,70,83,81,49,90,116,86,107,81,120,82,84,108,81]};
  const HOSTS = ['client.app.coc.10086.cn', 'apm.app.coc.10086.cn'];
  const BASE = '/biz-orange/';
  const ROUTES = {
    'DN/init/startInit': 'launch',
    'DN/bottomNavigationService/getNavigationInfo': 'navigation',
    'DN/init/getNavigation': 'initialNavigation',
    'DN/homePage/getTopAreaList': 'home',
    'DN/myPageNew/getMyPageNew': 'my',
    'DN/mypage/getMyPageWaterFall': 'myWaterfall',
    'DN/multipleInterfaces/aggregationData': 'aggregate',
    'DN/homepagePopup/getSortInfo': 'popupOrder',
    'DN/dropsAdverService/getDropsAdverNew': 'drops',
    'DN/titleBar/getMetaverse': 'titleBar',
    'DN/explorePage/getAdverListNew': 'entertainment'
  };
  const isObject = v => v !== null && typeof v === 'object' && !Array.isArray(v);
  const has = (o, k) => Object.prototype.hasOwnProperty.call(o, k);
  const keepNav = new Set(['CT00033', 'ZF10001']);
  const keepTabs = new Set(['1081277021', '1319224075', '1473045001']);
  const screenshotIcons = ['1455263005', '1490032001', '1456605011', '1513986001', '1455126002', '1574010003', '1456175005', '1455362003', '1390478183', '1515306003'];
  const screenshotNames = ['当月热销', '送话费流量', '充值·缴费', '宽带电视', '办业务', '国际漫游', '会员优选', '选号码', '资费专区', '查询服务'];
  const homeAreas = new Set(['20250829002', '20250829006', '20250829008']);
  const myRemoveAreas = new Set([
    '20230721008', // 签到浮窗
    '20230721012', // 营销区域
    '20230721020', // 数字人
    '20230721030', // 我的优选
    '20260610006', // 卡券弹出提醒配置
    '20260610004', // 新通话推广卡片
    '20251230002'  // 彩铃扩展卡片
  ]);
  const myRemoveCubes = new Set(['20240528002', '20260610008', '20260910004']);
  const myRemoveItems = new Set([
    '1196776002', // 我的服务/专属优惠
    '1563973001', // 我的服务/流量补给
    '1242610017', // 标题栏/元宇宙
    '1073275004', // 集团/店铺宽带销售
    '1073275010', // 集团/打卡赢好礼
    '1072215017', '1072215001', '1072267016', '1073189005', // 百宝箱/会员包、拉新、礼包、语音加油
    '1574796002', '1574796001', '1497195010', '1497195005', '1072055087' // 家庭区已确认的宽带/硬件/专区推广
  ]);
  const featureRemoveItems = new Set(['1075468007', '1075388008', '1258486002']);
  const lifeRemoveItems = new Set(['1288458003', '1078630012', '1078630007']);
  const popupRemove = new Set(['1', '3', '4', '5', '6', '7', '10', '16', '17', '18']);

  function nav(list) {
    if (!Array.isArray(list)) return list;
    // Native 12.5.9 fills missing middle slots with built-in commerce/entertainment pages.
    // User authorized replacing those destinations with empty pages while retaining slots.
    const retained=list.filter(x => isObject(x) && keepNav.has(String(x.navigationId)));
    const home=retained.find(x=>String(x.navigationId)==='CT00033');
    const my=retained.find(x=>String(x.navigationId)==='ZF10001');
    if (!home || !my) return retained;
    function placeholder(iconType,name,slug,id) {
      return {navigationId:id,navigationName:name,navigationTitle:'',navigationUrl:BLANK_BASE+slug,navigationType:'1',iconType:iconType,nativeFunc:'',sdkType:'',homeVer:'',nativeVersion:'',markId:0,loginType:0,isSso:0,lingxiFlag:'0',bubble:'0',bubbleShow:'0',imgSelected:'',imgUnSelected:''};
    }
    return [home,placeholder('4','爱购','aigou','QX_CMCC_BLANK_AIGOU'),placeholder('7','娱乐','entertainment','QX_CMCC_BLANK_ENTERTAINMENT'),my];
  }
  function array(o, k, f) { if (isObject(o) && Array.isArray(o[k])) o[k] = f(o[k]); }
  function emptyExisting(o, k) {
    if (!isObject(o) || !has(o, k)) return;
    if (Array.isArray(o[k])) o[k] = [];
    else if (isObject(o[k])) o[k] = {};
  }
  function emptyString(o, k) { if (isObject(o) && typeof o[k] === 'string') o[k] = ''; }
  function cleanMyModules(area) {
    if (!Array.isArray(area.moduleList)) return;
    area.moduleList = area.moduleList.filter(m => !isObject(m) || m.moduleId !== 'hyrkmd');
    for (const m of area.moduleList) {
      if (!isObject(m)) continue;
      array(m, 'adverList', xs => xs.filter(x => {
        if (!isObject(x)) return true;
        const id = String(x.markId);
        if (myRemoveItems.has(id)) return false;
        if (String(area.areaId) === '20230721040' && featureRemoveItems.has(id)) return false;
        if (String(area.areaId) === '20230928004' && lifeRemoveItems.has(id)) return false;
        return true;
      }));
      // Keep the shopping-cart function while removing its captured sales slogan.
      if (String(area.areaId) === '20230721044' && Array.isArray(m.adverList))
        for (const item of m.adverList) if (isObject(item) && String(item.markId) === '1287710001' && item.vSubject1 === '多订多折') item.vSubject1 = '';
    }
  }
  function transform(data, route) {
    if (!isObject(data) || data.retCode !== '000000') return false;
    const r = data.rspBody;
    if (route === 'drops') {
      // Four successful empty samples omit rspBody altogether; keep their exact convention.
      if (isObject(r) && has(r, 'iconUrl') && has(r, 'showNum')) delete data.rspBody;
      return true;
    }
    if (route === 'myWaterfall') {
      // The captured endpoint uses an array payload and has two successful empty responses.
      if (Array.isArray(r)) { data.rspBody = []; return true; }
      return false;
    }
    if (!isObject(r)) return false;
    if (route === 'navigation') {
      if (Array.isArray(r.configProvinceList)) for (const g of r.configProvinceList) array(g, 'navigationList', nav);
    } else if (route === 'initialNavigation') {
      array(r.bnavigationService, 'navigationList', nav);
      array(r.labelList, 'topTabList', xs => xs.filter(x => isObject(x) && keepTabs.has(String(x.markId))));
    } else if (route === 'home') {
      if (r.pageCode !== '00278' || !Array.isArray(r.areaList)) return false;
      // Native 12.5.9 tabs come from the top-floor module, not only init/getNavigation.
      r.areaList = r.areaList.filter(a => isObject(a) && homeAreas.has(String(a.areaId)));
      if (typeof r.lastPage === 'boolean') r.lastPage = true;
      for (const a of r.areaList) if (String(a.areaId) === '20250829002') {
        array(a, 'moduleList', xs => xs.filter(m => isObject(m) && m.moduleId === 'XBTB01'));
        for (const m of a.moduleList || []) array(m, 'codeTableList', xs => xs.filter(t => isObject(t) && ['20250829004','20250829008'].includes(String(t.tabMarkId))));
        // The native controller prepends its recommendation tab; these two retain their full routes.
        // Its other native-home branch reads TYTB02.adverList instead of XBTB01.codeTableList.
        // Mirror only the two captured destinations; never change native-home/version switches.
        const tabs=(a.moduleList || []).find(m => Array.isArray(m.codeTableList));
        if (tabs) {
          const ads=[];
          for (const id of ['20250829004','20250829008']) {
            const t=tabs.codeTableList.find(x => String(x.tabMarkId) === id);
            const tm=t && Array.isArray(t.tabModuleList) && t.tabModuleList[0];
            const ad=isObject(tm) && Array.isArray(tm.tabModuleAdVerList) && tm.tabModuleAdVerList[0];
            if (isObject(ad) && typeof ad.vSubject4 === 'string' && ad.vSubject4.trim() && typeof ad.vLinkUrl === 'string' && ad.vLinkUrl)
              ads.push(Object.assign({},ad,{vDiyParameter:'1',adverLocation:String(ads.length+2).padStart(2,'0')}));
          }
          if (ads.length) a.moduleList.push({moduleId:'TYTB02',adverList:ads});
        }
      }
      for (const a of r.areaList) for (const m of a.moduleList || []) {
        if (!isObject(m) || m.moduleId !== 'XBZB01' || !Array.isArray(m.adverList)) continue;
        const found = screenshotIcons.map(id => m.adverList.find(x => isObject(x) && String(x.markId) === id));
        // Pre-login/other-province icon sets do not contain the ten supplied entries: leave them intact.
        if (found.every(Boolean)) m.adverList = found;
      }
    } else if (route === 'my') {
      array(r, 'areaList', xs => xs.filter(a => !isObject(a) || !myRemoveAreas.has(String(a.areaId))));
      for (const a of r.areaList || []) if (isObject(a)) cleanMyModules(a);
      array(r, 'cubeList', xs => xs.filter(a => !isObject(a) || !myRemoveCubes.has(String(a.areaId))));
      // Retain device-management and family/service cards; remove only evidenced phone sales.
      for (const a of r.cubeList || []) {
        if (!isObject(a)) continue;
        if (String(a.areaId) === '20251016004') {
          for (const m of a.moduleList || []) if (isObject(m) && m.moduleId === 'mydevice')
            array(m, 'adverList', xs => xs.filter(x => !isObject(x) || !(String(x.advBusiType)==='627' && ['04','05','06'].includes(String(x.adverLocation)))));
        }
        if (String(a.areaId) === '20240429006') {
          for (const m of a.moduleList || []) for (const t of m.tabList || []) {
            if (!isObject(t)) continue;
            array(t, 'tabModuleList', xs => xs.filter(tm => !isObject(tm) || !['tab1md1','tab1md2','tab1md3','tytab02','tytab03'].includes(String(tm.tabModuleId))));
            for (const tm of t.tabModuleList || []) if (isObject(tm) && tm.tabModuleId === 'tytab05')
              array(tm, 'tabModuleAdVerList', xs => xs.filter(x => !isObject(x) || !['1434997149','1434997036','1488146001'].includes(String(x.markId))));
            // A mixed shortcut module is repeated twice: strip sales destinations in both copies.
            for (const tm of t.tabModuleList || []) if (isObject(tm) && tm.tabModuleId === 'tab1md4')
              array(tm, 'tabModuleAdVerList', xs => xs.filter(x => !isObject(x) || !['1434997037','1434997148','1434997078','1434997132','1169514329'].includes(String(x.markId))));
          }
        }
      }
    } else if (route === 'aggregate') {
      for (const k of ['iopBirthdayPopup', 'iopBridalGiftPopup', 'popUpList', 'drawerOpens', 'englishPop', 'topPullSecond', 'systematicNotification', 'lingxiEpiphany', 'cardPopup', 'clipboardPop', 'cardReminderPopup']) emptyExisting(r, k);
      emptyExisting(r.maskedInfoDbList, 'maskedInfoDb');
      if (isObject(r.suspensionAdver)) for (const k of ['pageList', 'suspensionList', 'liveSuspensionList', 'lingXiPageList', 'floatingWindow']) array(r.suspensionAdver, k, () => []);
      // cutOver, progressNotification, notSufficientFundsAdver, provinceCodeChanage, esimPopup stay unchanged.
    } else if (route === 'popupOrder') {
      array(r, 'popupSort', xs => xs.filter(x => !isObject(x) || !popupRemove.has(String(x.popupType))));
    } else if (route === 'launch') {
      // Strip only launch artwork/navigation; retain version, privacy, login, cache and business switches.
      for (const k of ['startImgurl', 'videoUrl', 'actionUrl', 'marketId', 'videoMarketId']) emptyString(r, k);
      emptyExisting(r, 'startImgInfo');
    } else if (route === 'titleBar') {
      array(r, 'areaList', xs => xs.filter(x => !isObject(x) || !['20230906002', '20250327002'].includes(String(x.areaId))));
    } else if (route === 'entertainment') {
      if (r.pageCode !== '00134') return false;
      // Native fallback can still enter this page: empty its actual content source as a second control.
      for (const k of ['areaList','waterTabList','filterFloor','waterTopologyList','activityCalendarList','provinceModule']) emptyExisting(r,k);
    }
    return true;
  }

  // Self-contained AES-CBC / PKCS#7; no remote libraries or QX-specific binary APIs.
  function mul(a,b) { let r=0; for(let i=0;i<8;i++){ if(b&1)r^=a; a=((a<<1)^((a&128)?283:0))&255; b>>>=1; } return r; }
  function power(a,n) { let r=1; while(n){if(n&1)r=mul(r,a);a=mul(a,a);n>>>=1;}return r; }
  const SB=[], ISB=[];
  for(let i=0;i<256;i++) { const a=i?power(i,254):0; let b=a; for(let n=1;n<=4;n++)b^=((a<<n)|(a>>>(8-n)))&255; b^=99; SB[i]=b; ISB[b]=i; }
  const GM={};for(const n of [2,3,9,11,13,14]){GM[n]=[];for(let i=0;i<256;i++)GM[n][i]=mul(i,n);}
  const TE=[[],[],[],[]],TD=[[],[],[],[]];
  for(let i=0;i<256;i++){
    const a=SB[i],b=ISB[i];
    let e=(GM[2][a]<<24)|(a<<16)|(a<<8)|GM[3][a];
    let d=(GM[14][b]<<24)|(GM[9][b]<<16)|(GM[13][b]<<8)|GM[11][b];
    for(let j=0;j<4;j++){TE[j][i]=e;TD[j][i]=d;e=(e>>>8)|(e<<24);d=(d>>>8)|(d<<24);}
  }
  function word(a,b,c,d){return (a<<24)|(b<<16)|(c<<8)|d;}
  function invKey(v){const a=v>>>24,b=v>>>16&255,c=v>>>8&255,d=v&255;return word(GM[14][a]^GM[11][b]^GM[13][c]^GM[9][d],GM[9][a]^GM[14][b]^GM[11][c]^GM[13][d],GM[13][a]^GM[9][b]^GM[14][c]^GM[11][d],GM[11][a]^GM[13][b]^GM[9][c]^GM[14][d]);}
  function expand(key) {
    const nk=key.length/4,nr=nk+6,w=key.slice();let rc=1;
    if (![4,6,8].includes(nk)) throw Error('key-size');
    for(let i=nk;i<4*(nr+1);i++) {
      let t=w.slice((i-1)*4,i*4);
      if(i%nk===0){t.push(t.shift());t=t.map(x=>SB[x]);t[0]^=rc;rc=mul(rc,2);}
      else if(nk>6&&i%nk===4)t=t.map(x=>SB[x]);
      for(let j=0;j<4;j++)w[i*4+j]=w[(i-nk)*4+j]^t[j];
    }
    const ek=[],dk=[];
    for(let i=0;i<w.length;i+=4)ek.push(word(w[i],w[i+1],w[i+2],w[i+3]));
    for(let r=0;r<=nr;r++)for(let c=0;c<4;c++){const v=ek[(nr-r)*4+c];dk[r*4+c]=(r===0||r===nr)?v:invKey(v);}
    return {w,nr,ek,dk};
  }
  function block(input,ctx,dec) {
    const k=dec?ctx.dk:ctx.ek,t=dec?TD:TE,nr=ctx.nr;
    let a=word(input[0],input[1],input[2],input[3])^k[0],b=word(input[4],input[5],input[6],input[7])^k[1],c=word(input[8],input[9],input[10],input[11])^k[2],d=word(input[12],input[13],input[14],input[15])^k[3];
    for(let r=1;r<nr;r++){
      let aa,bb,cc,dd;const o=r*4;
      if(!dec){aa=t[0][a>>>24]^t[1][b>>>16&255]^t[2][c>>>8&255]^t[3][d&255]^k[o];bb=t[0][b>>>24]^t[1][c>>>16&255]^t[2][d>>>8&255]^t[3][a&255]^k[o+1];cc=t[0][c>>>24]^t[1][d>>>16&255]^t[2][a>>>8&255]^t[3][b&255]^k[o+2];dd=t[0][d>>>24]^t[1][a>>>16&255]^t[2][b>>>8&255]^t[3][c&255]^k[o+3];}
      else{aa=t[0][a>>>24]^t[1][d>>>16&255]^t[2][c>>>8&255]^t[3][b&255]^k[o];bb=t[0][b>>>24]^t[1][a>>>16&255]^t[2][d>>>8&255]^t[3][c&255]^k[o+1];cc=t[0][c>>>24]^t[1][b>>>16&255]^t[2][a>>>8&255]^t[3][d&255]^k[o+2];dd=t[0][d>>>24]^t[1][c>>>16&255]^t[2][b>>>8&255]^t[3][a&255]^k[o+3];}
      a=aa;b=bb;c=cc;d=dd;
    }
    const s=dec?ISB:SB,o=nr*4;
    const aa=(dec?word(s[a>>>24],s[d>>>16&255],s[c>>>8&255],s[b&255]):word(s[a>>>24],s[b>>>16&255],s[c>>>8&255],s[d&255]))^k[o];
    const bb=(dec?word(s[b>>>24],s[a>>>16&255],s[d>>>8&255],s[c&255]):word(s[b>>>24],s[c>>>16&255],s[d>>>8&255],s[a&255]))^k[o+1];
    const cc=(dec?word(s[c>>>24],s[b>>>16&255],s[a>>>8&255],s[d&255]):word(s[c>>>24],s[d>>>16&255],s[a>>>8&255],s[b&255]))^k[o+2];
    const dd=(dec?word(s[d>>>24],s[c>>>16&255],s[b>>>8&255],s[a&255]):word(s[d>>>24],s[a>>>16&255],s[b>>>8&255],s[c&255]))^k[o+3];
    return [aa>>>24,aa>>>16&255,aa>>>8&255,aa&255,bb>>>24,bb>>>16&255,bb>>>8&255,bb&255,cc>>>24,cc>>>16&255,cc>>>8&255,cc&255,dd>>>24,dd>>>16&255,dd>>>8&255,dd&255];
  }
  const B64='ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';
  function b64decode(str) {
    str=str.replace(/\s/g,'');if(!str || str.length%4 || !/^[A-Za-z0-9+/]*={0,2}$/.test(str))throw Error('base64');
    const out=[];let bits=0,value=0;for(const ch of str){if(ch==='=')break;value=(value<<6)|B64.indexOf(ch);bits+=6;if(bits>=8){bits-=8;out.push((value>>>bits)&255);}}return out;
  }
  function b64encode(bytes) {
    let out='';for(let i=0;i<bytes.length;i+=3){const n=(bytes[i]<<16)|((bytes[i+1]||0)<<8)|(bytes[i+2]||0);out+=B64[n>>>18&63]+B64[n>>>12&63]+(i+1<bytes.length?B64[n>>>6&63]:'=')+(i+2<bytes.length?B64[n&63]:'=');}return out;
  }
  function utf8encode(str){const a=[];for(let i=0;i<str.length;i++){let c=str.charCodeAt(i);if(c>=0xd800&&c<=0xdbff){const l=str.charCodeAt(++i);if(!(l>=0xdc00&&l<=0xdfff))throw Error('utf8');c=0x10000+((c-0xd800)<<10)+l-0xdc00;}else if(c>=0xdc00&&c<=0xdfff)throw Error('utf8');if(c<128)a.push(c);else if(c<2048)a.push(192|(c>>>6),128|(c&63));else if(c<65536)a.push(224|(c>>>12),128|((c>>>6)&63),128|(c&63));else a.push(240|(c>>>18),128|((c>>>12)&63),128|((c>>>6)&63),128|(c&63));}return a;}
  function utf8decode(a){const chunks=[],units=[];for(let i=0;i<a.length;){const lead=a[i++];let c=lead,n=0,min=0;if(lead>=0xc2&&lead<=0xdf){c=lead&31;n=1;min=128;}else if(lead>=0xe0&&lead<=0xef){c=lead&15;n=2;min=2048;}else if(lead>=0xf0&&lead<=0xf4){c=lead&7;n=3;min=65536;}else if(lead>=128)throw Error('utf8');for(let j=0;j<n;j++){const b=a[i++];if(b===undefined||(b&192)!==128)throw Error('utf8');c=(c<<6)|(b&63);}if(c<min||c>0x10ffff||(c>=0xd800&&c<=0xdfff))throw Error('utf8');if(c>0xffff){c-=0x10000;units.push(0xd800|(c>>>10),0xdc00|(c&1023));}else units.push(c);if(units.length>=8192){chunks.push(String.fromCharCode.apply(null,units));units.length=0;}}if(units.length)chunks.push(String.fromCharCode.apply(null,units));return chunks.join('');}
  function cbc(bytes,dec) {
    const ctx=expand(MATERIAL.key);let prev=MATERIAL.iv.slice(),out=[];bytes=bytes.slice();
    if(!dec){const n=16-bytes.length%16;for(let i=0;i<n;i++)bytes.push(n);}
    else if(!bytes.length || bytes.length%16)throw Error('cipher-size');
    for(let i=0;i<bytes.length;i+=16){const src=bytes.slice(i,i+16);let dst;if(dec){dst=block(src,ctx,true).map((x,j)=>x^prev[j]);prev=src;}else{dst=block(src.map((x,j)=>x^prev[j]),ctx,false);prev=dst;}for(let j=0;j<16;j++)out.push(dst[j]);}
    if(dec){const n=out[out.length-1];if(n<1||n>16||!out.slice(-n).every(x=>x===n))throw Error('padding');out.length-=n;}
    return out;
  }
  function header(headers,name){for(const k of Object.keys(headers||{}))if(k.toLowerCase()===name)return String(headers[k]);return '';}
  function rewrite(request,response) {
    const match=/^https:\/\/([^/:?#]+)(?::\d+)?([^?#]*)/.exec(request.url||'');
    if(!match || !HOSTS.includes(match[1]) || match[2].indexOf(BASE)!==0 || request.method!=='POST')return null;
    const route=ROUTES[match[2].slice(BASE.length)];if(!route || typeof response.body!=='string')return null;
    const _sc=(response.statusCode!==undefined?response.statusCode:response.status);if(_sc && _sc!==200)return null;
    const enc=header(response.headers,'x-pen');let plain;
    if(enc==='14')plain=utf8decode(cbc(b64decode(response.body),true));
    else if(!enc && /^\s*\{/.test(response.body))plain=response.body;
    else return null;
    const obj=JSON.parse(plain),before=JSON.stringify(obj);
    if(!transform(obj,route))return null;
    const after=JSON.stringify(obj);if(before===after)return null;
    return enc==='14'?b64encode(cbc(utf8encode(after),false)):after;
  }

  if (typeof module!=='undefined' && module.exports) {
    module.exports={rewrite,transform,cbc,b64encode,b64decode,utf8encode,utf8decode,block,expand,screenshotIcons,screenshotNames,ROUTES,blankResponse};
  } else {
    let result;
    try {
      const trace=/\/DN\/bottomNavigationService\/getNavigationInfo(?:\?|$)/.test($request.url || '');
      if(trace && typeof console!=='undefined')console.log('CMCC 180050 navigation started');
      const body=rewrite($request,$response);if(body!==null)result={body};
      if(trace && typeof console!=='undefined')console.log(body===null?'CMCC 180050 navigation unchanged':'CMCC 180050 navigation rewritten');
    }
    catch (_) { if(typeof console!=='undefined')console.log('CMCC 180050 rewrite failed; original response retained'); }
    $done(result || {});
  }
}());
