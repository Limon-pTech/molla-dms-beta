import type { RouteDeps } from "./index.js";

export async function deliveries(deps: RouteDeps, req: Request, url: URL, path: string, startTime: number): Promise<Response | null> {
  if (path === "/api/deliveries" && req.method === "GET") {
    const businessId = Number(url.searchParams.get("businessId"));
    if (Number.isNaN(businessId)) return deps.json({ error: "businessId required" }, 400);
    const r = await deps.pool.query(
      `SELECT d.id, o.id as order_id, c.name as customer_name, c.address, d.delivery_status FROM deliveries d JOIN orders o ON d.order_id = o.id JOIN customers c ON o.customer_id = c.id WHERE o.business_id = $1`,
      [businessId],
    );
    return deps.json(
      r.rows.map((row) => ({
        id: row.id,
        order_id: row.order_id,
        customer_name: row.customer_name,
        address: row.address,
        status: row.delivery_status,
      })),
    );
  }

  if (path === "/api/deliveries" && req.method === "POST") {
    const body = await deps.readJson(req);
    const orderId = body.orderId;
    if (orderId == null) return deps.json({ error: "orderId required" }, 400);
    await deps.pool.query(
      `INSERT INTO deliveries (order_id, delivery_status) VALUES ($1, 'assigned')`,
      [orderId],
    );
    await deps.pool.query(`UPDATE orders SET status = 'packed' WHERE id = $1`, [orderId]);
    return deps.json({ ok: true });
  }

  if (path === "/api/deliveries/status" && req.method === "PATCH") {
    const body = await deps.readJson(req);
    const deliveryId = body.deliveryId;
    const orderId = body.orderId;
    const status = body.status;
    if (deliveryId == null || orderId == null || !status) {
      return deps.json({ error: "deliveryId, orderId, status required" }, 400);
    }
    await deps.pool.query(`UPDATE deliveries SET delivery_status = $1 WHERE id = $2`, [
      status,
      deliveryId,
    ]);
    if (status === "delivered") {
      await deps.pool.query(`UPDATE orders SET status = 'delivered' WHERE id = $1`, [orderId]);
    }
    return deps.json({ ok: true });
  }

  return null;
}
