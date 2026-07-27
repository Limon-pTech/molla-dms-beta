import type { RouteDeps } from "./index.js";

function formatLocalDateTime(value: unknown): string {
  if (value instanceof Date) {
    const d = value;
    return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}-${String(d.getDate()).padStart(2, "0")} ${String(d.getHours()).padStart(2, "0")}:${String(d.getMinutes()).padStart(2, "0")}:${String(d.getSeconds()).padStart(2, "0")}`;
  }
  if (value == null) return "";
  return String(value);
}

function mapJourneyRow(row: Record<string, unknown>) {
  return {
    zid: Number(row.zid),
    xtrnnum: row.xtrnnum ?? "",
    xh101: formatLocalDateTime(row.xh101),
    xh102: formatLocalDateTime(row.xh102),
    xstr01: row.xstr01 ?? "",
    xstr02: row.xstr02 ?? "",
    xstr05: row.xstr05 ?? "",
    xempnum: row.xempnum ?? "",
    xemail: row.xemail ?? "",
    znote: row.znote ?? "",
  };
}

export async function journeyTracks(
  deps: RouteDeps,
  req: Request,
  url: URL,
  path: string,
  startTime: number,
): Promise<Response | null> {
  if (path === "/api/journey-tracks" && req.method === "GET") {
    const businessId = Number(url.searchParams.get("businessId"));
    const limit = Number(url.searchParams.get("limit") ?? "15");
    const offset = Number(url.searchParams.get("offset") ?? "0");
    if (Number.isNaN(businessId)) return deps.json({ error: "businessId required" }, 400);

    const client = await deps.pool.connect();
    try {
      const countResult = await client.query(
        `SELECT COUNT(*) as total FROM journeytrack WHERE zid = $1`,
        [businessId],
      );
      const total = Number((countResult.rows[0] as { total: string | number }).total);

      const dataResult = await client.query(
        `SELECT zid, xtrnnum, xh101, xh102, xstr05, xstr01, xstr02, xstr03, xstr04, znote, xnote, xvalue01 FROM journeytrack WHERE zid = $1 ORDER BY ztime DESC LIMIT $2 OFFSET $3`,
        [businessId, limit, offset],
      );

      return deps.json({
        data: dataResult.rows.map((row: Record<string, unknown>) => ({
          zid: Number(row.zid),
          xtrnnum: row.xtrnnum ?? "",
          xh101: formatLocalDateTime(row.xh101),
          xh102: formatLocalDateTime(row.xh102),
          xstr01: row.xstr01 ?? "",
          xstr02: row.xstr02 ?? "",
          xstr03: row.xstr03 ?? "",
          xstr04: row.xstr04 ?? "",
          xstr05: row.xstr05 ?? "",
          xempnum: row.xempnum ?? "",
          xemail: row.xemail ?? "",
          znote: row.znote ?? "",
          xnote: row.xnote ?? "",
          xvalue01: row.xvalue01 ?? "",
        })),
        total,
        limit,
        offset,
      });
    } finally {
      client.release();
    }
  }

  if (path === "/api/journey-tracks/start" && req.method === "POST") {
    const body = await deps.readJson(req);
    const businessId = Number(body.businessId);
    const xemail = String(body.xemail ?? "");
    const xstr01 = String(body.xstr01 ?? "");
    const xstr02 = String(body.xstr02 ?? "");
    const znote = String(body.znote ?? "");
    const xh101 = String(body.xh101 ?? "");

    if (Number.isNaN(businessId) || !xemail) {
      return deps.json({ error: "businessId and xemail are required" }, 400);
    }

    const client = await deps.pool.connect();
    try {
      await client.query("BEGIN");

      const nextNumResult = await client.query(
        `SELECT COALESCE(MAX(CAST(SUBSTRING(xtrnnum FROM '[0-9]+$') AS INTEGER)), 0) + 1 as next_num FROM journeytrack WHERE zid = $1 AND xtrnnum LIKE 'JOUR%'`,
        [businessId],
      );
      const nextNum = (nextNumResult.rows[0] as { next_num: number }).next_num;
      const xtrnnum = `JOUR${String(nextNum).padStart(6, "0")}`;

      const xempnumResult = await client.query(
        `SELECT h.xempnum FROM hrmst h WHERE h.zid = $1 AND h.xemail = $2 LIMIT 1`,
        [businessId, xemail],
      );
      const xempnum = String((xempnumResult.rows[0] as { xempnum?: string })?.xempnum ?? "");

      if (!xempnum) {
        await client.query("ROLLBACK");
        return deps.json({ error: "Employee profile not found for this email" }, 400);
      }

      await client.query(
        `INSERT INTO journeytrack (zid, xtrnnum, xempnum, xh101, xstr01, xstr02, znote, xemail, xstr05, ztime, zutime) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, 'Running', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP)`,
         [businessId, xtrnnum, xempnum, xh101 || new Date().toISOString(), xstr01, xstr02, znote, xemail],
      );

      await client.query("COMMIT");
      deps.logger.info("Journey track started", { xtrnnum, businessId, xempnum });
      return deps.json({ ok: true, xtrnnum, xh101: xh101 || formatLocalDateTime(new Date()), znote });
    } catch (e) {
      await client.query("ROLLBACK");
      deps.logger.error("Failed to start journey track", { error: deps.errMessage(e), businessId });
      throw e;
    } finally {
      client.release();
    }
  }

  if (path === "/api/journey-tracks/stop" && req.method === "POST") {
    const body = await deps.readJson(req);
    const businessId = Number(body.businessId);
    const xtrnnum = String(body.xtrnnum ?? "");
    const xemail = String(body.xemail ?? "");
    const xh102 = String(body.xh102 ?? "");
    const xstr03 = String(body.xstr03 ?? "");
    const xstr04 = String(body.xstr04 ?? "");
    const xnote = String(body.xnote ?? "");
    const xvalue01 = String(body.xvalue01 ?? "0");

    if (Number.isNaN(businessId) || !xtrnnum || !xemail) {
      return deps.json({ error: "businessId, xtrnnum and xemail are required" }, 400);
    }

    const client = await deps.pool.connect();
    try {
      const xempnumResult = await client.query(
        `SELECT h.xempnum FROM hrmst h WHERE h.zid = $1 AND h.xemail = $2 LIMIT 1`,
        [businessId, xemail],
      );
      const xempnum = String((xempnumResult.rows[0] as { xempnum?: string })?.xempnum ?? "");

      if (!xempnum) {
        return deps.json({ error: "Employee profile not found for this email" }, 400);
      }

      await client.query(
        `UPDATE journeytrack SET xempnum = $1, xh102 = $2, xstr03 = $3, xstr04 = $4, xnote = $5, xvalue01 = $6, xemail = $7, xstr05 = 'Done', zutime = CURRENT_TIMESTAMP WHERE zid = $8 AND xtrnnum = $9`,
         [xempnum, xh102 || new Date().toISOString(), xstr03, xstr04, xnote, xvalue01, xemail, businessId, xtrnnum],
      );

      deps.logger.info("Journey track stopped", { xtrnnum, businessId, xempnum, xvalue01 });
      return deps.json({ ok: true, xtrnnum, xh102: xh102 || formatLocalDateTime(new Date()), xnote, xvalue01 });
    } finally {
      client.release();
    }
  }

  return null;
}
