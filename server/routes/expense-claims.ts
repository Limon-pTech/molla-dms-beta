import type { PoolClient } from "pg";
import type { RouteDeps } from "./index.js";
import { getConfiguredZids } from "../utils/config.js";

function formatLocalDate(value: unknown): string {
  if (value instanceof Date) {
    const d = value;
    return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}-${String(d.getDate()).padStart(2, "0")}`;
  }
  if (value == null) return "";
  return String(value);
}

function formatLocalDateTime(value: unknown): string {
  if (value instanceof Date) {
    const d = value;
    return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}-${String(d.getDate()).padStart(2, "0")} ${String(d.getHours()).padStart(2, "0")}:${String(d.getMinutes()).padStart(2, "0")}:${String(d.getSeconds()).padStart(2, "0")}`;
  }
  if (value == null) return "";
  return String(value);
}

async function resolveEmpnumFromEmail(client: PoolClient, email: string, zid: number): Promise<string> {
  const r = await client.query(
    `SELECT h.xempnum FROM hrmst h WHERE h.xemail = $1 AND h.zid = $2 LIMIT 1`,
    [email, zid],
  );
  return String((r.rows[0] as { xempnum?: string })?.xempnum ?? "");
}

function mapExpenseRow(row: Record<string, unknown>) {
  return {
    zid: Number(row.zid),
    xertrn: row.xertrn ?? "",
    xdate: formatLocalDate(row.xdate),
    xdesc: row.xdesc ?? "",
    xexpcat: row.xexpcat ?? "",
    xcur: row.xcur ?? "",
    xexch: row.xexch ?? "",
    xacc: row.xacc ?? "",
    xempnum: row.xempnum ?? "",
    xstatus: row.xstatus ?? "",
    xprime: row.xprime ?? "0",
    ztime: formatLocalDateTime(row.ztime),
  };
}

export async function expenseClaims(
  deps: RouteDeps,
  req: Request,
  url: URL,
  path: string,
  startTime: number,
): Promise<Response | null> {
  if (path === "/api/expense-categories" && req.method === "GET") {
    const businessId = Number(url.searchParams.get("businessId"));
    const ALLOWED_ZIDS = getConfiguredZids();
    const zids = Number.isNaN(businessId) ? ALLOWED_ZIDS : Array.from(new Set([...ALLOWED_ZIDS, businessId]));
    const client = await deps.pool.connect();
    try {
      const r = await client.query(
        `SELECT DISTINCT xcode FROM xcodes WHERE zid = ANY($1::int[]) AND xtype = 'Expense Category' AND zactive = '1' ORDER BY xcode`,
        [zids],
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

  if (path === "/api/expense-claims" && req.method === "GET") {
    const businessId = Number(url.searchParams.get("businessId"));
    const email = url.searchParams.get("email") ?? "";
    const limit = Number(url.searchParams.get("limit") ?? "15");
    const offset = Number(url.searchParams.get("offset") ?? "0");
    if (Number.isNaN(businessId)) return deps.json({ error: "businessId required" }, 400);

    const client = await deps.pool.connect();
    try {
      let xempnum = url.searchParams.get("xempnum") ?? "";
      if (!xempnum && email) {
        xempnum = await resolveEmpnumFromEmail(client, email, businessId);
      }

      const params: (number | string)[] = [businessId];
      let empClause = "";
      if (xempnum) {
        empClause = "AND e.xempnum = $2";
        params.push(xempnum);
      }

      const countResult = await client.query(
        `SELECT COUNT(*) as total FROM ertrn e WHERE e.zid = $1 ${empClause}`,
        params,
      );
      const total = Number((countResult.rows[0] as { total: string | number }).total);

      const dataResult = await client.query(
        `SELECT e.zid, e.xertrn, e.xdate, e.xdesc, e.xexpcat, e.xcur, e.xexch, e.xacc, e.xempnum, e.xstatus, e.xprime, e.ztime FROM ertrn e WHERE e.zid = $1 ${empClause} ORDER BY e.ztime DESC LIMIT $${params.length + 1} OFFSET $${params.length + 2}`,
        [...params, limit, offset],
      );

      return deps.json({
        data: dataResult.rows.map(mapExpenseRow),
        total,
        limit,
        offset,
      });
    } finally {
      client.release();
    }
  }

  if (path === "/api/expense-claims" && req.method === "POST") {
    const body = await deps.readJson(req);
    const businessId = body.businessId;
    const xdesc = body.xdesc;
    const xexpcat = body.xexpcat;
    const email = body.email;

    if (businessId == null || !xdesc || !xexpcat) {
      return deps.json({ error: "businessId, xdesc, xexpcat required" }, 400);
    }

    const client = await deps.pool.connect();
    try {
      await client.query("BEGIN");

      const nextNumResult = await client.query(
        `SELECT COALESCE(MAX(CAST(SUBSTRING(xertrn FROM '[0-9]+$') AS INTEGER)), 0) + 1 as next_num FROM ertrn WHERE zid = $1 AND xertrn LIKE 'EXP-%'`,
        [businessId],
      );
      const nextNum = (nextNumResult.rows[0] as { next_num: number }).next_num;
      const xertrn = `EXP-${String(nextNum).padStart(6, "0")}`;

      let xempnum = typeof body.xempnum === "string" ? body.xempnum : "";
      if (!xempnum && email) {
        xempnum = await resolveEmpnumFromEmail(client, email.toString(), Number(businessId));
      }
      if (!xempnum) {
        return deps.json({ error: "xempnum required: could not resolve employee from email" }, 400);
      }

      await client.query(
        `INSERT INTO ertrn (zid, xertrn, xdate, xdesc, xexpcat, xcur, xexch, xacc, xempnum, xstatus, xprime, ztime, zutime) VALUES ($1, $2, CURRENT_DATE, $3, $4, 'BDT', '1.0000', '510006', $5, 'Open', 0, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP)`,
        [businessId, xertrn, xdesc, xexpcat, xempnum],
      );

      await client.query("COMMIT");
      deps.logger.info("Expense claim created", { xertrn, businessId, xempnum, xexpcat });
      return deps.json({ ok: true, xertrn: xertrn });
    } catch (e) {
      await client.query("ROLLBACK");
      deps.logger.error("Failed to create expense claim", { error: deps.errMessage(e), businessId });
      throw e;
    } finally {
      client.release();
    }
  }

  if (path === "/api/expense-claims/details" && req.method === "GET") {
    const xertrn = url.searchParams.get("xertrn") ?? "";
    const businessId = Number(url.searchParams.get("businessId"));
    if (!xertrn) return deps.json({ error: "xertrn required" }, 400);
    if (Number.isNaN(businessId)) return deps.json({ error: "businessId required" }, 400);

    const client = await deps.pool.connect();
    try {
      const r = await client.query(
        `SELECT d.zid, d.xertrn, d.xrow, d.xsubhead, d.xamount, d.xrem, d.xstr06, d.ztime FROM ertrndt d WHERE d.zid = $1 AND d.xertrn = $2 ORDER BY d.xrow`,
        [businessId, xertrn],
      );
      return deps.json(
        r.rows.map((row) => ({
          zid: Number(row.zid),
          xertrn: row.xertrn ?? "",
          xrow: Number(row.xrow),
          xsubhead: row.xsubhead ?? "",
          xamount: row.xamount ?? "",
          xrem: row.xrem ?? "",
          xstr06: row.xstr06 ?? "",
          ztime: formatLocalDateTime(row.ztime),
        })),
      );
    } finally {
      client.release();
    }
  }

  if (path === "/api/expense-claims/details" && req.method === "POST") {
    const body = await deps.readJson(req);
    const businessId = body.businessId;
    const xertrn = body.xertrn;
    const xsubhead = body.xsubhead;
    const xamount = body.xamount;
    const xrem = body.xrem;
    const xstr06 = body.xstr06 ?? "";

    if (businessId == null || !xertrn || xsubhead == null || xamount == null) {
      return deps.json({ error: "businessId, xertrn, xsubhead, xamount required" }, 400);
    }

    const client = await deps.pool.connect();
    try {
      await client.query("BEGIN");

      const nextRowResult = await client.query(
        `SELECT COALESCE(MAX(xrow), 0) + 1 as next_row FROM ertrndt WHERE zid = $1 AND xertrn = $2`,
        [businessId, xertrn],
      );
      const nextRow = (nextRowResult.rows[0] as { next_row: number }).next_row;

      await client.query(
        `INSERT INTO ertrndt (zid, xertrn, xrow, xsubhead, xamount, xrem, xstr06, ztime, zutime) VALUES ($1, $2, $3, $4, $5, $6, $7, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP)`,
        [businessId, xertrn, nextRow, xsubhead, xamount, xrem ?? "", xstr06],
      );

      await client.query(
        `UPDATE ertrn SET xprime = (SELECT COALESCE(SUM(xamount), 0) FROM ertrndt WHERE zid = $1 AND xertrn = $2), zutime = CURRENT_TIMESTAMP WHERE zid = $1 AND xertrn = $2`,
        [businessId, xertrn],
      );

      await client.query("COMMIT");
      deps.logger.info("Expense claim detail added", { xertrn, businessId, xrow: nextRow, xsubhead, xamount, xstr06 });
      return deps.json({ ok: true, xrow: nextRow });
    } catch (e) {
      await client.query("ROLLBACK");
      deps.logger.error("Failed to add expense claim detail", { error: deps.errMessage(e), businessId, xertrn });
      throw e;
    } finally {
      client.release();
    }
  }

  return null;
}
