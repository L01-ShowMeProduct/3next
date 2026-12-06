// Chạy: npm run build && node test/accuracy/run.cjs
// Đo độ chính xác của parser local trên bộ câu trong cases.cjs. Không nằm trong `npm test`.
const { parseLocal } = require('../../dist/shared/parse-local');
const { REFERENCE, cases } = require('./cases.cjs');

const VN_OFFSET_MS = 7 * 3600 * 1000;
function toVn(iso, hasTime) {
  if (!iso) return null;
  const d = new Date(new Date(iso).getTime() + VN_OFFSET_MS).toISOString();
  return hasTime ? d.slice(0, 16) : d.slice(0, 10);
}

let tasksExpected = 0, dueOk = 0, countOk = 0, prioExpected = 0, prioOk = 0, minExpected = 0, minOk = 0;
const fails = [];
for (const c of cases) {
  const got = parseLocal(c.text, REFERENCE);
  const sameCount = got.length === c.tasks.length;
  if (sameCount) countOk++;
  else fails.push(`SỐ VIỆC  "${c.text}": mong đợi ${c.tasks.length}, nhận ${got.length} [${got.map(g => g.title).join(' | ')}]`);
  c.tasks.forEach((exp, i) => {
    tasksExpected++;
    const g = got[i];
    const gotDue = g ? toVn(g.due, g.hasTime) : 'THIẾU';
    // Hạn "chỉ có ngày" được chấp nhận khi mong đợi 23:59 cùng ngày
    const expDue = exp.due;
    const ok = gotDue === expDue || (expDue && expDue.endsWith('T23:59') && gotDue === expDue.slice(0, 10));
    if (ok) dueOk++; else fails.push(`HẠN      "${c.text}" [việc ${i + 1}]: mong đợi ${expDue}, nhận ${gotDue}`);
    if (exp.priority) { prioExpected++; if (g && g.priority === exp.priority) prioOk++; else fails.push(`ƯU TIÊN  "${c.text}": mong đợi ${exp.priority}, nhận ${g && g.priority}`); }
    if (exp.minutes) { minExpected++; if (g && g.minutes === exp.minutes) minOk++; else fails.push(`THỜI LƯỢNG "${c.text}": mong đợi ${exp.minutes}, nhận ${g && g.minutes}`); }
  });
}
const pct = (a, b) => (b ? Math.round((100 * a) / b) + '%' : 'n/a');
console.log(`Số câu: ${cases.length}, số việc mong đợi: ${tasksExpected}`);
console.log(`Tách đúng số việc : ${countOk}/${cases.length} (${pct(countOk, cases.length)})`);
console.log(`Hạn đúng          : ${dueOk}/${tasksExpected} (${pct(dueOk, tasksExpected)})`);
console.log(`Ưu tiên đúng      : ${prioOk}/${prioExpected} (${pct(prioOk, prioExpected)})`);
console.log(`Thời lượng đúng   : ${minOk}/${minExpected} (${pct(minOk, minExpected)})`);
console.log('\nCác trường hợp sai:'); console.log(fails.length ? fails.join('\n') : '(không có)');
