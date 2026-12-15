const db = require('./db');

async function expirePendingOrders() {
  const client = await db.pool.connect();
  try {
    await client.query('BEGIN');
    const expired = await client.query(
      "SELECT id FROM ticket_orders WHERE status='pending_payment' AND expires_at <= NOW() ORDER BY expires_at FOR UPDATE SKIP LOCKED LIMIT 100"
    );
    for (const order of expired.rows) {
      const items = await client.query(
        'SELECT ticket_type_id, seat_id, quantity FROM ticket_order_items WHERE order_id=$1',
        [order.id]
      );
      for (const item of items.rows) {
        if (item.ticket_type_id) {
          await client.query(
            'UPDATE event_ticket_types SET held_count=GREATEST(0, held_count-$1) WHERE id=$2',
            [item.quantity, item.ticket_type_id]
          );
        }
        if (item.seat_id) {
          await client.query(
            "UPDATE event_seats SET status='available', hold_order_id=NULL, hold_expires_at=NULL WHERE id=$1 AND hold_order_id=$2 AND status='held'",
            [item.seat_id, order.id]
          );
        }
      }
      await client.query(
        "UPDATE ticket_orders SET status='expired', updated_at=NOW() WHERE id=$1 AND status='pending_payment'",
        [order.id]
      );
    }
    await client.query('COMMIT');
    return expired.rowCount;
  } catch (error) {
    await client.query('ROLLBACK');
    throw error;
  } finally {
    client.release();
  }
}

function startOrderExpiryWorker() {
  let running = false;
  const tick = async () => {
    if (running) return;
    running = true;
    try {
      const count = await expirePendingOrders();
      if (count) console.log('Expired pending ticket orders:', count);
    } catch (error) {
      console.error('Order expiry worker failed:', error.message);
    } finally {
      running = false;
    }
  };
  const timer = setInterval(tick, 30000);
  timer.unref();
  tick();
  return timer;
}

module.exports = { startOrderExpiryWorker, expirePendingOrders };
