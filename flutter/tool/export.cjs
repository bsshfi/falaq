// يصدّر النصوص والبيانات من نسخة الويب إلى assets/data حتى يطابق التطبيق الويب حرفياً
// node tool/export.cjs (من مجلد flutter)
const path = require('path'), fs = require('fs');
const R = path.join(__dirname, '..', '..'), O = path.join(__dirname, '..', 'assets', 'data');
global.window = global;
require(path.join(R, 'astro.js')); require(path.join(R, 'i18n.js')); require(path.join(R, 'wmm.js'));
try { require(path.join(R, 'azkar.js')); } catch (e) {}
const I = global.I18N, A = global.Astro;
const out = {};
for (const L of ['ar', 'en']) {
  const src = I[L], o = {};
  for (const k in src) if (k !== 's' && typeof src[k] !== 'function') o[k] = src[k];
  o.s = {};
  for (const k in src.s) {
    const v = src.s[k];
    if (typeof v === 'function') {
      const args = Array.from({ length: v.length }, (_, i) => '{' + i + '}');
      try { const r = v(...args); if (typeof r === 'string') o.s[k] = r; } catch (e) {}
    } else o.s[k] = v;
  }
  out[L] = o;
}
fs.mkdirSync(O, { recursive: true });
fs.writeFileSync(path.join(O, 'i18n.json'), JSON.stringify(out));
// الانحراف المغناطيسي: نعيد بناء الشبكتين من ملف الويب
const src = fs.readFileSync(path.join(R, 'wmm.js'), 'utf8');
const grab = n => { const m = new RegExp('const ' + n + " = '([^']+)'").exec(src); return m ? m[1] : ''; };
fs.writeFileSync(path.join(O, 'wmm.json'), JSON.stringify({ deca: grab('DECA'), decw: grab('DECW') }));
if (global.AZKAR) fs.writeFileSync(path.join(O, 'azkar.json'), JSON.stringify(global.AZKAR));
console.log('✓ exported', Object.keys(out.ar.s).length, 'strings');
