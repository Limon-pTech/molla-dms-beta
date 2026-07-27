import type { PoolClient } from "pg";
import type { RouteDeps } from "./index.js";

async function resolveEmpnumFromEmail(client: PoolClient, email: string, zid: number): Promise<string> {
  const zidsToSearch = [650219, 650221, zid];
  for (const searchZid of zidsToSearch) {
    const r = await client.query(
      `SELECT h.xempnum FROM hrmst h INNER JOIN zxusers u ON u.zemail = h.xemail AND u.zid = h.zid WHERE u.zemail = $1 AND u.zid = $2 AND u.zactive = '1' LIMIT 1`,
      [email, searchZid],
    );
    const empnum = (r.rows[0] as { xempnum?: string })?.xempnum;
    if (empnum) return String(empnum);
  }

  for (const searchZid of zidsToSearch) {
    const r = await client.query(
      `SELECT xempnum FROM hrmst WHERE xemail = $1 AND zid = $2 LIMIT 1`,
      [email, searchZid],
    );
    const empnum = (r.rows[0] as { xempnum?: string })?.xempnum;
    if (empnum) return String(empnum);
  }

  return "";
}

type EmployeeShift = {
  xshift: string;
  xdesc: string;
  xtssch: string;
  xtssch2: string;
};

function formatShiftTime(val: string | Date | undefined): string {
  if (!val) return "00:00:00";
  if (val instanceof Date) return val.toTimeString().split(" ")[0];
  const s = String(val);
  if (s.includes(" ")) return s.split(" ")[1]?.substring(0, 8) ?? s;
  return s.length >= 8 ? s.substring(0, 8) : s;
}

function mapLeaveRow(row: Record<string, unknown>) {
  return {
    xdate: row.xdate instanceof Date ? row.xdate.toISOString().split("T")[0] : row.xdate,
    xdatefromreq: row.xdatefromreq instanceof Date ? row.xdatefromreq.toISOString().split("T")[0] : row.xdatefromreq,
    xdatetoreq: row.xdatetoreq instanceof Date ? row.xdatetoreq.toISOString().split("T")[0] : row.xdatetoreq,
    xcodeleave: row.xcodeleave ?? "",
    xtrnleave: row.xtrnleave ?? "",
    xdaysreq: Number(row.xdaysreq),
    xpurpose: row.xpurpose ?? "",
    xstatusleave: row.xstatusleave ?? "",
    xempnum: row.xempnum ?? "",
    xdateapply: row.xdateapply instanceof Date ? row.xdateapply.toISOString().split("T")[0] : row.xdateapply,
    xrecommendedby: row.xrecommendedby ?? "",
    xapprovedby: row.xapprovedby ?? "",
    employee_name: row.employee_name ?? "",
    zid: Number(row.zid),
    ztime: row.ztime instanceof Date ? row.ztime.toISOString() : row.ztime,
  };
}

async function resolveEmployeeShift(client: PoolClient, xempnum: string, zid: number): Promise<EmployeeShift | null> {
  const r = await client.query(
    `SELECT p.xshift, d.xdesc, d.xtssch, d.xtssch2 FROM premp p LEFT JOIN pratdt d ON d.zid = p.zid AND d.xshift = p.xshift WHERE p.zid = $1 AND p.xempnum = $2 LIMIT 1`,
    [zid, xempnum],
  );
  const row = r.rows[0] as { xshift?: string; xdesc?: string; xtssch?: string | Date; xtssch2?: string | Date } | undefined;
  if (!row?.xshift) return null;
  return {
    xshift: String(row.xshift),
    xdesc: String(row.xdesc ?? ""),
    xtssch: formatShiftTime(row.xtssch),
    xtssch2: formatShiftTime(row.xtssch2),
  };
}

export async function leave(deps: RouteDeps, req: Request, url: URL, path: string, startTime: number): Promise<Response | null> {
  if (path === "/api/leave-codes" && req.method === "GET") {
    const businessId = Number(url.searchParams.get("businessId"));
    if (Number.isNaN(businessId)) return deps.json({ error: "businessId required" }, 400);
    const client = await deps.pool.connect();
    try {
      const r = await client.query(
        `SELECT xcode FROM xcodes WHERE zid = $1 AND xtype = 'Leave Code' AND zactive = '1' ORDER BY xcode`,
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

  if (path === "/api/leave/list" && req.method === "GET") {
    const businessId = Number(url.searchParams.get("businessId"));
    const email = url.searchParams.get("email") ?? "";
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
        empClause = "AND l.xempnum = $2";
        params.push(xempnum);
      }

      const r = await client.query(
        `SELECT l.xdatefromreq, l.xdatetoreq, l.xcodeleave, l.xdaysreq, l.xpurpose, l.xstatusleave, l.xempnum, l.xdateapply, l.zid, l.ztime FROM lmtrn l WHERE l.zid = $1 ${empClause} ORDER BY l.ztime DESC LIMIT 200`,
        params,
      );
      return deps.json(
        r.rows.map((row) => ({
          xdatefromreq: row.xdatefromreq instanceof Date ? row.xdatefromreq.toISOString().split("T")[0] : row.xdatefromreq,
          xdatetoreq: row.xdatetoreq instanceof Date ? row.xdatetoreq.toISOString().split("T")[0] : row.xdatetoreq,
          xcodeleave: row.xcodeleave ?? "",
          xdaysreq: Number(row.xdaysreq),
          xpurpose: row.xpurpose ?? "",
          xstatusleave: row.xstatusleave ?? "",
          xempnum: row.xempnum ?? "",
          xdateapply: row.xdateapply instanceof Date ? row.xdateapply.toISOString().split("T")[0] : row.xdateapply,
          zid: Number(row.zid),
          ztime: row.ztime instanceof Date ? row.ztime.toISOString() : row.ztime,
        })),
      );
    } finally {
      client.release();
    }
  }

  if (path === "/api/leave/submit" && req.method === "POST") {
    const body = await deps.readJson(req);
    const {
      xdatefromreq,
      xdatetoreq,
      xcodeleave,
      xdaysreq,
      xpurpose,
      xemail,
      zid,
      xempnum: bodyEmpnum,
    } = body;

    if (!xdatefromreq || !xdatetoreq || !xcodeleave || xdaysreq == null || !zid) {
      return deps.json({ error: "missing required fields" }, 400);
    }

    const client = await deps.pool.connect();
    try {
      let xempnum = typeof bodyEmpnum === "string" ? bodyEmpnum : "";
      if (!xempnum && typeof xemail === "string" && xemail) {
        xempnum = await resolveEmpnumFromEmail(client, xemail, Number(zid));
      }
      if (!xempnum) {
        return deps.json({ error: "employee not found in hrmst for user email" }, 400);
      }

      const today = new Date().toISOString().split("T")[0];

      await client.query(
        `INSERT INTO lmtrn (xdatefromreq, xdatetoreq, xcodeleave, xdaysreq, xpurpose, xnote, xcc, xtrnleave, xdate, xsign, xdateto, xdateapply, xdateapd, xstatusleave, xrecommendedby, xapprovedby, xcancelreqby, xcancelledby, xposted, xcarried, xempnum, ztime, zid) VALUES ($1, $2, $3, $4, $5, '', '', 'Consumption(-)', $1, -1, $2, $6, '2999-12-31', '1-Open', '', '', '', '', '', '', $7, CURRENT_TIMESTAMP, $8)`,
        [
          xdatefromreq,
          xdatetoreq,
          xcodeleave,
          Number(xdaysreq),
          xpurpose ?? "",
          today,
          xempnum,
          Number(zid),
        ],
      );

      deps.logger.info("Leave application submitted", { xempnum, zid, xcodeleave, xdatefromreq, xdatetoreq });
      return deps.json({ ok: true });
    } catch (e) {
      deps.logger.error("Failed to submit leave application", { error: deps.errMessage(e), zid });
      throw e;
    } finally {
      client.release();
    }
  }

  if (path === "/api/leave/recommend/list" && req.method === "GET") {
    const businessId = Number(url.searchParams.get("businessId"));
    const email = url.searchParams.get("email") ?? "";
    if (Number.isNaN(businessId)) return deps.json({ error: "businessId required" }, 400);
    if (!email) return deps.json({ error: "email required" }, 400);

    const client = await deps.pool.connect();
    try {
      const supervisorEmpnum = await resolveEmpnumFromEmail(client, email, businessId);
      deps.logger.info("Leave recommend list resolve", { email, businessId, supervisorEmpnum });
      if (!supervisorEmpnum) {
        return deps.json({ error: "employee not found in hrmst for user email" }, 404);
      }

      const r = await client.query(
        `SELECT l.xdate, l.xdatefromreq, l.xdatetoreq, l.xcodeleave, l.xtrnleave, l.xdaysreq, l.xpurpose, l.xstatusleave, l.xempnum, l.xdateapply, l.xrecommendedby, l.xapprovedby, l.zid, l.ztime, h.xfull as employee_name FROM lmtrn l INNER JOIN hrmst h ON h.xempnum = l.xempnum AND h.zid = l.zid WHERE l.zid = $1 AND l.xstatusleave = '1-Open' AND l.xtrnleave = 'Consumption(-)' AND l.xsign = -1 AND h.xsuper = $2 ORDER BY l.ztime DESC LIMIT 200`,
        [businessId, supervisorEmpnum],
      );
      deps.logger.info("Leave recommend list result", { businessId, supervisorEmpnum, count: r.rows.length });
      return deps.json(r.rows.map((row: Record<string, unknown>) => mapLeaveRow(row)));
    } finally {
      client.release();
    }
  }

  if (path === "/api/leave/sanction/list" && req.method === "GET") {
    const businessId = Number(url.searchParams.get("businessId"));
    const email = url.searchParams.get("email") ?? "";
    if (Number.isNaN(businessId)) return deps.json({ error: "businessId required" }, 400);
    if (!email) return deps.json({ error: "email required" }, 400);

    const client = await deps.pool.connect();
    try {
      const authorityEmpnum = await resolveEmpnumFromEmail(client, email, businessId);
      deps.logger.info("Leave sanction list resolve", { email, businessId, authorityEmpnum });
      if (!authorityEmpnum) {
        return deps.json({ error: "employee not found in hrmst for user email" }, 404);
      }

      const r = await client.query(
        `SELECT l.xdate, l.xdatefromreq, l.xdatetoreq, l.xcodeleave, l.xtrnleave, l.xdaysreq, l.xpurpose, l.xstatusleave, l.xempnum, l.xdateapply, l.xrecommendedby, l.xapprovedby, l.zid, l.ztime, h.xfull as employee_name FROM lmtrn l INNER JOIN hrmst h ON h.xempnum = l.xempnum AND h.zid = l.zid WHERE l.zid = $1 AND l.xstatusleave = '2-Recommended' AND h.xsppoi = $2 ORDER BY l.ztime DESC LIMIT 200`,
        [businessId, authorityEmpnum],
      );
      deps.logger.info("Leave sanction list result", { businessId, authorityEmpnum, count: r.rows.length });
      return deps.json(r.rows.map((row: Record<string, unknown>) => mapLeaveRow(row)));
    } finally {
      client.release();
    }
  }

  if (path === "/api/leave/recommend" && req.method === "POST") {
    const body = await deps.readJson(req);
    const { zid, xdate, xempnum, xcodeleave, xtrnleave, action, xemail } = body;

    if (!zid || !xdate || !xempnum || !xcodeleave || !xtrnleave || !action || !xemail || typeof xemail !== "string") {
      return deps.json({ error: "missing required fields" }, 400);
    }
    if (action !== "recommend" && action !== "deny") {
      return deps.json({ error: "action must be recommend or deny" }, 400);
    }

    const client = await deps.pool.connect();
    try {
      const supervisorEmpnum = await resolveEmpnumFromEmail(client, xemail, Number(zid));
      if (!supervisorEmpnum) {
        return deps.json({ error: "employee not found in hrmst for user email" }, 404);
      }

      const authCheck = await client.query(
        `SELECT 1 FROM hrmst WHERE zid = $1 AND xempnum = $2 AND xsuper = $3 LIMIT 1`,
        [Number(zid), xempnum, supervisorEmpnum],
      );
      if (authCheck.rows.length === 0) {
        return deps.json({ error: "not authorized to recommend for this employee" }, 403);
      }

      const status = action === "recommend" ? "2-Recommended" : "D-Denied";
      const recommendedBy = action === "recommend" ? xemail : "";
      const cancelledBy = action === "deny" ? xemail : "";

      deps.logger.info("Leave recommendation payload", { zid, xdate, xempnum, xcodeleave, xtrnleave, action, xemail, supervisorEmpnum });

      // Match by zid + xempnum + xcodeleave + xtrnleave + xstatusleave
      // xdate/xdatefromreq removed from WHERE due to potential date/timezone mismatch
      const result = await client.query(
        `UPDATE lmtrn SET zutime = CURRENT_TIMESTAMP, xstatusleave = $1, xrecommendedby = $2, xcancelledby = $3 WHERE zid = $4 AND xempnum = $5 AND xcodeleave = $6 AND TRIM(LOWER(xtrnleave)) = TRIM(LOWER($7)) AND xstatusleave = '1-Open'`,
        [status, recommendedBy, cancelledBy, Number(zid), xempnum, xcodeleave, xtrnleave],
      );

      deps.logger.info("Leave recommendation update result", { rowCount: result.rowCount, status });

      if (result.rowCount === 0) {
        return deps.json({ error: "leave application not found or already processed" }, 404);
      }

      deps.logger.info("Leave recommendation processed", { action, xempnum, zid, xcodeleave, xdate, by: xemail });
      return deps.json({ ok: true, xstatusleave: status });
    } catch (e) {
      deps.logger.error("Failed to process leave recommendation", { error: deps.errMessage(e), zid, xempnum });
      throw e;
    } finally {
      client.release();
    }
  }

  if (path === "/api/leave/sanction" && req.method === "POST") {
    const body = await deps.readJson(req);
    const { zid, xdate, xempnum, xcodeleave, xtrnleave, action, xemail } = body;

    if (!zid || !xdate || !xempnum || !xcodeleave || !xtrnleave || !action || !xemail || typeof xemail !== "string") {
      return deps.json({ error: "missing required fields" }, 400);
    }
    if (action !== "approve" && action !== "deny") {
      return deps.json({ error: "action must be approve or deny" }, 400);
    }

    const client = await deps.pool.connect();
    try {
      const authorityEmpnum = await resolveEmpnumFromEmail(client, xemail, Number(zid));
      deps.logger.info("Leave sanction action resolve", { email: xemail, businessId: Number(zid), authorityEmpnum });
      if (!authorityEmpnum) {
        return deps.json({ error: "employee not found in hrmst for user email" }, 404);
      }

      const authCheck = await client.query(
        `SELECT 1 FROM hrmst WHERE zid = $1 AND xempnum = $2 AND xsppoi = $3 LIMIT 1`,
        [Number(zid), xempnum, authorityEmpnum],
      );
      deps.logger.info("Leave sanction auth check", { businessId: Number(zid), xempnum, authorityEmpnum, authorized: authCheck.rows.length > 0 });
      if (authCheck.rows.length === 0) {
        return deps.json({ error: "not authorized to sanction for this employee" }, 403);
      }

      const status = action === "approve" ? "3-Sanctioned" : "D-Denied";
      const approvedBy = action === "approve" ? xemail : "";
      const cancelledBy = action === "deny" ? xemail : "";

      // Match by zid + xempnum + xcodeleave + xtrnleave + xstatusleave
      const result = await client.query(
        `UPDATE lmtrn SET zutime = CURRENT_TIMESTAMP, xstatusleave = $1, xapprovedby = $2, xcancelledby = $3 WHERE zid = $4 AND xempnum = $5 AND xcodeleave = $6 AND TRIM(LOWER(xtrnleave)) = TRIM(LOWER($7)) AND xstatusleave = '2-Recommended'`,
        [status, approvedBy, cancelledBy, Number(zid), xempnum, xcodeleave, xtrnleave],
      );
      deps.logger.info("Leave sanction update result", { businessId: Number(zid), xdate, xempnum, xcodeleave, xtrnleave, status, rowCount: result.rowCount, row: result.rows[0] ?? null });

      if (result.rowCount === 0) {
        return deps.json({ error: "leave application not found or already processed" }, 404);
      }

      deps.logger.info("Leave sanction processed", { action, xempnum, zid, xcodeleave, xdate, by: xemail });
      return deps.json({ ok: true, xstatusleave: status });
    } catch (e) {
      deps.logger.error("Failed to process leave sanction", { error: deps.errMessage(e), zid, xempnum });
      throw e;
    } finally {
      client.release();
    }
  }

  return null;
}