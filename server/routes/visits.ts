import type { RouteDeps } from "./index.js";
import { updateRoutePlanDt } from "./orders.js";

function pad(n: number) {
  return String(n).padStart(2, '0');
}

function formatLocalDateTime(value: unknown): string {
  if (value instanceof Date) {
    const d = value;
    return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())} ${pad(d.getHours())}:${pad(d.getMinutes())}:${pad(d.getSeconds())}`;
  }
  if (value == null) return '';
  return String(value);
}

function formatLocalDate(value: unknown): string {
  if (value instanceof Date) {
    const d = value;
    return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`;
  }
  if (value == null) return '';
  return String(value);
}

export async function visits(deps: RouteDeps, req: Request, url: URL, path: string, startTime: number): Promise<Response | null> {
  if (path === "/api/visits" && req.method === "POST") {
    const body = await deps.readJson(req);
    const businessId = body.businessId;
    const customerId = body.customerId;
    const latitude = body.latitude;
    const longitude = body.longitude;
    const xnote = body.xnote;
    const remarks = body.remarks;
    const email = body.email;
    const startTime = body.startTime ?? null;
    const xtype = body.xtype ?? null;
    if (businessId == null || !customerId || latitude == null || longitude == null) {
      return deps.json({ error: "businessId, customerId, latitude, longitude required" }, 400);
    }

    const client = await deps.pool.connect();
    try {
      await client.query("BEGIN");

      const now = new Date();
      const dateStr = formatLocalDate(now).replace(/-/g, '');
      const visitNumResult = await client.query(
        `SELECT COALESCE(MAX(CAST(SUBSTRING(xvisitnum FROM '[0-9]+$') AS INTEGER)), 0) + 1 as next_num FROM opvisit WHERE zid = $1 AND xvisitnum LIKE $2`,
        [businessId, `VIS-${dateStr}-%`],
      );
      const nextNum = (visitNumResult.rows[0] as { next_num: number }).next_num;
      const xvisitnum = `VIS-${dateStr}-${String(nextNum).padStart(4, '0')}`;

      const formattedStartTime = startTime != null ? String(startTime).trim() : null;

      let customerType = xtype;
      if (!customerType) {
        const cacusResult = await client.query(
          `SELECT xgcus FROM cacus WHERE zid = $1 AND xcus = $2 LIMIT 1`,
          [businessId, customerId],
        );
        customerType = cacusResult.rows[0]?.xgcus ?? null;
      }

      await client.query(
        `INSERT INTO opvisit (zid, xvisitnum, xcus, xlat, xlon, xnote, xremarks, xstatus, xdate, zemail, ztime, zutime, xmastime, xmaetime, xtype) VALUES ($1, $2, $3, $4, $5, $6, $7, 'Completed', CURRENT_DATE, $8, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP, $9::timestamp, CURRENT_TIMESTAMP, $10)`,
        [businessId, xvisitnum, customerId.toString(), latitude.toString(), longitude.toString(), xnote ?? '', remarks ?? '', email ?? '', formattedStartTime, customerType ?? ''],
      );

      await updateRoutePlanDt(deps, client, businessId as number, customerId.toString(), (email ?? '').toString(), formattedStartTime, now.toISOString().split('T')[0]);

      await client.query("COMMIT");
      deps.logger.info("Visit created", { xvisitnum, businessId, customerId, xnote, email, startTime });
      return deps.json({ ok: true, xvisitnum: xvisitnum });
    } catch (e) {
      await client.query("ROLLBACK");
      deps.logger.error("Failed to create visit", { error: deps.errMessage(e), businessId, customerId });
      throw e;
    } finally {
      client.release();
    }
  }

  if (path === "/api/visits" && req.method === "GET") {
    const businessId = Number(url.searchParams.get("businessId"));
    if (Number.isNaN(businessId)) return deps.json({ error: "businessId required" }, 400);
    const client = await deps.pool.connect();
    try {
      const r = await client.query(
        `SELECT v.zid, v.xvisitnum, v.xcus, c.xorg as customer_name, v.xlat, v.xlon, v.xnote, v.xremarks, v.xstatus, v.xdate, v.zemail, v.ztime, v.xmastime, v.xmaetime, v.xtype FROM opvisit v LEFT JOIN cacus c ON v.zid = c.zid AND v.xcus = c.xcus WHERE v.zid = $1 ORDER BY v.xmastime DESC`,
        [businessId],
      );
      return deps.json(
        r.rows.map((row) => ({
          zid: row.zid,
          xvisitnum: row.xvisitnum,
          xcus: row.xcus,
          customer_name: row.customer_name ?? '',
          xlat: row.xlat,
          xlon: row.xlon,
          xnote: row.xnote,
          xremarks: row.xremarks,
          xstatus: row.xstatus,
          xdate: formatLocalDate(row.xdate),
          zemail: row.zemail,
          ztime: formatLocalDateTime(row.ztime),
          xmastime: formatLocalDateTime(row.xmastime),
          xmaetime: formatLocalDateTime(row.xmaetime),
          xtype: row.xtype ?? '',
        })),
      );
    } finally {
      client.release();
    }
  }

  if (path === "/api/visit-reasons" && req.method === "GET") {
    const businessId = Number(url.searchParams.get("businessId"));
    if (Number.isNaN(businessId)) return deps.json({ error: "businessId required" }, 400);
    const client = await deps.pool.connect();
    try {
      const r = await client.query(
        `SELECT xcode FROM xcodes WHERE zid = $1 AND xtype = 'Reason' AND zactive = '1' ORDER BY xcode`,
        [businessId],
      );
      return deps.json(
        r.rows.map((row) => ({
          code: row.xcode,
          description: row.xcode,
        })),
      );
    } finally {
      client.release();
    }
  }

  return null;
}
