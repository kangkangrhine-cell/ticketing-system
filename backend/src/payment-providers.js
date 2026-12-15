const crypto = require('crypto');
const fs = require('fs');

const readKey = (path, inline) => {
  if (path) return fs.readFileSync(path, 'utf8');
  if (inline) return inline.replace(/\\n/g, '\n');
  throw new Error('支付证书/密钥尚未配置');
};
const moneyFen = value => Math.round(Number(value) * 100);
const amountYuan = value => Number((Number(value) / 100).toFixed(2));

function rsaSign(message, privateKey) {
  return crypto.createSign('RSA-SHA256').update(message).end().sign(privateKey, 'base64');
}
function rsaVerify(message, signature, publicKey) {
  return crypto.createVerify('RSA-SHA256').update(message).end().verify(publicKey, signature, 'base64');
}
function sortedAlipayContent(params) {
  return Object.keys(params).filter(k => k !== 'sign' && k !== 'sign_type' && params[k] !== '' && params[k] != null)
    .sort().map(k => k + '=' + params[k]).join('&');
}
function wechatAuthorization(method, path, body, mchid, serial, privateKey) {
  const timestamp = Math.floor(Date.now() / 1000).toString();
  const nonce = crypto.randomBytes(16).toString('hex');
  const message = method + '\n' + path + '\n' + timestamp + '\n' + nonce + '\n' + body + '\n';
  const signature = rsaSign(message, privateKey);
  return { timestamp, nonce, authorization: 'WECHATPAY2-SHA256-RSA2048 mchid="' + mchid + '",nonce_str="' + nonce + '",timestamp="' + timestamp + '",serial_no="' + serial + '",signature="' + signature + '"' };
}

async function createWechatNative(order, eventTitle) {
  const appid = process.env.WECHAT_PAY_APP_ID;
  const mchid = process.env.WECHAT_PAY_MCH_ID;
  const serial = process.env.WECHAT_PAY_CERT_SERIAL;
  const notifyUrl = process.env.WECHAT_PAY_NOTIFY_URL;
  if (!appid || !mchid || !serial || !notifyUrl) throw new Error('微信支付商户配置不完整');
  const privateKey = readKey(process.env.WECHAT_PAY_PRIVATE_KEY_PATH, process.env.WECHAT_PAY_PRIVATE_KEY);
  const path = '/v3/pay/transactions/native';
  const body = JSON.stringify({
    appid, mchid, description: String(eventTitle || '莱茵艺术厅演出票').slice(0, 120),
    out_trade_no: order.order_no, notify_url: notifyUrl,
    amount: { total: moneyFen(order.total_amount), currency: 'CNY' }
  });
  const auth = wechatAuthorization('POST', path, body, mchid, serial, privateKey);
  const response = await fetch('https://api.mch.weixin.qq.com' + path, {
    method: 'POST', headers: { Authorization: auth.authorization, Accept: 'application/json', 'Content-Type': 'application/json' }, body
  });
  const responseText = await response.text();
  if (!verifyWechatNotification(response.headers, Buffer.from(responseText, 'utf8'))) throw new Error('微信支付接口响应验签失败');
  const data = JSON.parse(responseText || '{}');
  if (!response.ok || !data.code_url) throw new Error('微信支付下单失败：' + (data.message || response.status));
  return { qrCodeUrl: data.code_url, providerTradeNo: null, raw: data };
}

async function createAlipayPrecreate(order, eventTitle) {
  const appId = process.env.ALIPAY_APP_ID;
  const notifyUrl = process.env.ALIPAY_NOTIFY_URL;
  if (!appId || !notifyUrl) throw new Error('支付宝商户配置不完整');
  const privateKey = readKey(process.env.ALIPAY_PRIVATE_KEY_PATH, process.env.ALIPAY_PRIVATE_KEY);
  const params = {
    app_id: appId, method: 'alipay.trade.precreate', format: 'JSON', charset: 'utf-8',
    sign_type: 'RSA2', timestamp: new Date().toISOString().replace('T', ' ').slice(0, 19),
    version: '1.0', notify_url: notifyUrl,
    biz_content: JSON.stringify({
      out_trade_no: order.order_no, total_amount: Number(order.total_amount).toFixed(2),
      subject: String(eventTitle || '莱茵艺术厅演出票').slice(0, 128)
    })
  };
  params.sign = rsaSign(sortedAlipayContent(params), privateKey);
  const form = new URLSearchParams(params);
  const response = await fetch(process.env.ALIPAY_GATEWAY || 'https://openapi.alipay.com/gateway.do', {
    method: 'POST', headers: { 'Content-Type': 'application/x-www-form-urlencoded;charset=utf-8' }, body: form
  });
  const data = await response.json().catch(() => ({}));
  const result = data.alipay_trade_precreate_response || {};
  if (!response.ok || result.code !== '10000' || !result.qr_code) throw new Error('支付宝下单失败：' + (result.sub_msg || result.msg || response.status));
  return { qrCodeUrl: result.qr_code, providerTradeNo: result.trade_no || null, raw: result };
}

function verifyWechatNotification(headers, rawBody) {
  const header = key => typeof headers.get === 'function' ? headers.get(key) : headers[key];
  const timestamp = header('wechatpay-timestamp');
  const nonce = header('wechatpay-nonce');
  const signature = header('wechatpay-signature');
  const serial = header('wechatpay-serial');
  const expectedSerial = process.env.WECHAT_PAY_PLATFORM_SERIAL;
  if (!timestamp || !nonce || !signature || !serial || !expectedSerial || serial !== expectedSerial) return false;
  const seconds = Number(timestamp);
  if (!Number.isFinite(seconds) || Math.abs(Date.now() / 1000 - seconds) > 300) return false;
  const publicKey = readKey(process.env.WECHAT_PAY_PLATFORM_PUBLIC_KEY_PATH, process.env.WECHAT_PAY_PLATFORM_PUBLIC_KEY);
  const message = timestamp + '\n' + nonce + '\n' + rawBody.toString('utf8') + '\n';
  return rsaVerify(message, signature, publicKey);
}
function decryptWechatResource(resource) {
  const key = process.env.WECHAT_PAY_API_V3_KEY;
  if (!key || Buffer.byteLength(key, 'utf8') !== 32) throw new Error('微信支付 APIv3 密钥必须为32字节');
  const ciphertext = Buffer.from(resource.ciphertext, 'base64');
  const tag = ciphertext.subarray(ciphertext.length - 16);
  const encrypted = ciphertext.subarray(0, ciphertext.length - 16);
  const decipher = crypto.createDecipheriv('aes-256-gcm', Buffer.from(key, 'utf8'), Buffer.from(resource.nonce, 'utf8'));
  decipher.setAuthTag(tag);
  if (resource.associated_data) decipher.setAAD(Buffer.from(resource.associated_data, 'utf8'));
  return JSON.parse(Buffer.concat([decipher.update(encrypted), decipher.final()]).toString('utf8'));
}
function verifyAlipayNotification(params) {
  if (!params.sign) return false;
  const publicKey = readKey(process.env.ALIPAY_PUBLIC_KEY_PATH, process.env.ALIPAY_PUBLIC_KEY);
  return rsaVerify(sortedAlipayContent(params), params.sign, publicKey);
}
function channels(){
  const env=process.env;
  const key=name=>Boolean(env[name] || (env[name+'_PATH']&&fs.existsSync(env[name+'_PATH'])));
  const output=[];
  if(env.WECHAT_PAY_APP_ID&&env.WECHAT_PAY_MCH_ID&&env.WECHAT_PAY_CERT_SERIAL&&env.WECHAT_PAY_NOTIFY_URL&&env.WECHAT_PAY_PLATFORM_SERIAL&&env.WECHAT_PAY_API_V3_KEY&&key('WECHAT_PAY_PRIVATE_KEY')&&key('WECHAT_PAY_PLATFORM_PUBLIC_KEY'))output.push('wechat');
  if(env.ALIPAY_APP_ID&&env.ALIPAY_NOTIFY_URL&&key('ALIPAY_PRIVATE_KEY')&&key('ALIPAY_PUBLIC_KEY'))output.push('alipay');
  return output;
}
module.exports = { channels, createWechatNative, createAlipayPrecreate, verifyWechatNotification, decryptWechatResource, verifyAlipayNotification, amountYuan };
