import type { PoolClient } from "pg";
import type { RouteDeps } from "./index.js";

async function getTableColumns(client: PoolClient, tableName: string): Promise<Set<string>> {
  const r = await client.query(
    `SELECT column_name FROM information_schema.columns WHERE table_schema = current_schema() AND table_name = $1`,
    [tableName],
  );
  return new Set(r.rows.map((row) => String(row.column_name).toLowerCase()));
}

function pickFirstExisting(columns: Set<string>, candidates: string[]): string | null {
  for (const c of candidates) {
    if (columns.has(c.toLowerCase())) return c;
  }
  return null;
}

export async function dealerDeliveries(deps: RouteDeps, req: Request, url: URL, path: string, startTime: number): Promise<Response | null> {
  if (path === "/api/dealer-deliveries" && req.method === "GET") {
    const businessId = Number(url.searchParams.get("businessId"));
    if (Number.isNaN(businessId)) return deps.json({ error: "businessId required" }, 400);
    const client = await deps.pool.connect();
    try {
      const r = await client.query(
        `SELECT d.zid, d.xordernum, d.xdornum, d.xcus, c.xorg as customer_name, d.xdate, d.xstatus, d.xflagdor, COALESCE((SELECT SUM(v.xtotamt) FROM opddtview v WHERE v.zid = d.zid AND v.xdornum = d.xdornum), 0) as total_amount FROM opdor d LEFT JOIN cacus c ON d.zid = c.zid AND d.xcus = c.xcus WHERE d.zid = $1 AND (d.xstatus IS NULL OR d.xstatus = '') AND d.xflagdor = 'Confirmed' ORDER BY d.xdate DESC`,
        [businessId],
      );
      return deps.json(
        r.rows.map((row) => ({
          zid: row.zid,
          xordernum: row.xordernum,
          xdornum: row.xdornum,
          xcus: row.xcus,
          customer_name: row.customer_name ?? '',
          xdate: row.xdate instanceof Date ? row.xdate.toISOString().split('T')[0] : row.xdate,
          xstatus: row.xstatus ?? '',
          xflagdor: row.xflagdor,
          total_amount: row.total_amount,
        })),
      );
    } finally {
      client.release();
    }
  }

  if (path === "/api/dealer-deliveries/confirm" && req.method === "PATCH") {
    const body = await deps.readJson(req);
    const businessId = body.businessId;
    const xordernum = body.xordernum;
    const xdornum = body.xdornum;
    if (businessId == null || !xordernum || !xdornum) {
      return deps.json({ error: "businessId, xordernum, xdornum required" }, 400);
    }
    const client = await deps.pool.connect();
    try {
      await client.query(
        `UPDATE opdor SET xstatus = 'Confirmed', zutime = CURRENT_TIMESTAMP WHERE zid = $1 AND xordernum = $2 AND xdornum = $3 AND xflagdor = 'Confirmed'`,
        [businessId, xordernum, xdornum],
      );
      deps.logger.info("Dealer delivery confirmed", { businessId, xordernum, xdornum });
      return deps.json({ ok: true });
    } finally {
      client.release();
    }
  }

  if (path === "/api/dealer-deliveries/detail" && req.method === "GET") {
    const businessId = Number(url.searchParams.get("businessId"));
    const xdornum = url.searchParams.get("xdornum");
    if (Number.isNaN(businessId)) return deps.json({ error: "businessId required" }, 400);
    if (!xdornum) return deps.json({ error: "xdornum required" }, 400);
    const client = await deps.pool.connect();
    try {
      const r = await client.query(
        `SELECT xdornum, xqty, xitem, xdesc, xwh, xunitsel, xrate, xtotamt FROM opddtview WHERE zid = $1 AND xdornum = $2 ORDER BY xitem`,
        [businessId, xdornum],
      );
      return deps.json(
        r.rows.map((row) => ({
          xdornum: row.xdornum,
          xqty: row.xqty,
          xitem: row.xitem,
          xdesc: row.xdesc,
          xwh: row.xwh,
          xunitsel: row.xunitsel,
          xrate: row.xrate,
          xtotamt: row.xtotamt,
        })),
      );
    } finally {
      client.release();
    }
  }

  return null;
}
