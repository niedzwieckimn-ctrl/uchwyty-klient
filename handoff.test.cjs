const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');

const html = fs.readFileSync(`${__dirname}/index.html`, 'utf8');
const script = html.slice(html.lastIndexOf('<script>') + 8, html.lastIndexOf('</script>'));
new vm.Script(script);
assert.match(html, /Od 1 grudnia realizujemy zamówienia wyłącznie z produktów dostępnych w magazynie/);
assert.match(html, /<th data-i18n="orders.handoffTitle">Wydanie klientowi<\/th>/);

function sourceOf(name) {
  const start = script.indexOf(`async function ${name}(`);
  assert.ok(start >= 0, `${name} exists`);
  const end = script.indexOf('\n}', start);
  assert.ok(end > start, `${name} ends`);
  return script.slice(start, end + 2);
}

const handoffs = new Map();
const writes = [];
const context = {
  Map, Set, Number, Error,
  CUSTOMER_HANDOFFS: handoffs,
  CUSTOMER_HANDOFFS_AVAILABLE: false,
  CUSTOMER_HANDOFF_VALUES: new Set(['unissued', 'partial', 'issued']),
  CLIENT_ORDERS: [{id: 5}, {id: 6}],
  sbAuth: {
    from(table) {
      assert.equal(table, 'client_order_handoffs');
      return {
        select() { return { in: async () => ({data: [{order_id: 5, status: 'partial'}], error: null}) }; },
        insert(payload) { writes.push(['insert', payload]); return Promise.resolve({error: null}); },
        update(payload) {
          writes.push(['update', payload]);
          return { eq(_key, id) {
            writes.push(['id', id]);
            return { select: async () => ({data: [{order_id: id, status: payload.status}], error: null}) };
          }};
        }
      };
    }
  }
};
vm.createContext(context);
vm.runInContext(`${sourceOf('loadCustomerHandoffs')}\n${sourceOf('saveCustomerHandoff')}`, context);

(async () => {
  await context.loadCustomerHandoffs(context.CLIENT_ORDERS);
  assert.equal(handoffs.get(5), 'partial');
  assert.equal(handoffs.has(6), false); // no row means default "Niewydane"
  assert.equal(context.CUSTOMER_HANDOFFS_AVAILABLE, true);

  await context.saveCustomerHandoff(6, 'issued');
  assert.equal(writes[0][0], 'insert');
  assert.equal(writes[0][1].order_id, 6);
  assert.equal(writes[0][1].status, 'issued');

  await context.saveCustomerHandoff(5, 'unissued');
  assert.equal(writes[1][0], 'update');
  assert.equal(writes[1][1].status, 'unissued');

  await assert.rejects(context.saveCustomerHandoff(7, 'issued'));
  await assert.rejects(context.saveCustomerHandoff(5, 'wrong'));
  assert.equal(writes.length, 3);
  console.log('handoff tests passed');
})().catch(error => { console.error(error); process.exitCode = 1; });

