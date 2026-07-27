import type { RouteDeps } from "./index.js";

async function resolveEmpnumFromEmail(deps: RouteDeps, email: string, zid: number): Promise<string> {
  const client = await deps.pool.connect();
  try {
    const r = await client.query(
      `SELECT h.xempnum FROM hrmst h WHERE h.zid = $1 AND h.xemail = $2 LIMIT 1`,
      [zid, email],
    );
    return String((r.rows[0] as { xempnum?: string })?.xempnum ?? "");
  } finally {
    client.release();
  }
}

function mapRoutePlanRow(row: Record<string, unknown>) {
  return {
    zid: Number(row.zid),
    xplanno: row.xplanno ?? "",
    xroutename: row.xroutename ?? "",
    xflag: row.xflag ?? "",
    xsrid: row.xsrid ?? "",
    xdayname: row.xdayname ?? "",
    xdate: row.xdate instanceof Date ? `${row.xdate.getFullYear()}-${String(row.xdate.getMonth()+1).padStart(2,'0')}-${String(row.xdate.getDate()).padStart(2,'0')}` : row.xdate,
    xfull: row.xfull ?? "",
    ztime: row.ztime instanceof Date ? row.ztime.toISOString() : row.ztime,
  };
}

function mapRoutePlanDetailRow(row: Record<string, unknown>) {
  return {
    zid: Number(row.zid),
    xplanno: row.xplanno ?? "",
    xrow: Number(row.xrow),
    xcus: row.xcus ?? "",
    xshopname: row.xshopname ?? "",
    xshopaddress: row.xshopaddress ?? "",
    xphone: row.xphone ?? "",
    xshoptype: row.xshoptype ?? "",
    xmastatus: row.xmastatus ?? "",
  };
}

export async function routeplans(deps: RouteDeps, req: Request, url: URL, path: string, startTime: number): Promise<Response | null> {
  if (path === "/api/employees/id-by-email" && req.method === "GET") {
    const businessId = Number(url.searchParams.get("businessId"));
    const email = url.searchParams.get("email") ?? "";
    if (Number.isNaN(businessId)) return deps.json({ error: "businessId required" }, 400);
    if (!email) return deps.json({ error: "email required" }, 400);

    const xempnum = await resolveEmpnumFromEmail(deps, email, businessId);
    if (!xempnum) {
      return deps.json({ error: "employee not found in hrmst for user email" }, 404);
    }
    return deps.json({ xempnum });
  }

  if (path === "/api/routeplans" && req.method === "GET") {
    const businessId = Number(url.searchParams.get("businessId"));
    const xsrid = url.searchParams.get("xsrid") ?? "";
    const xdate = url.searchParams.get("xdate") ?? "";
    if (Number.isNaN(businessId)) return deps.json({ error: "businessId required" }, 400);

    const client = await deps.pool.connect();
    try {
      const params: (number | string)[] = [businessId];
      let whereClause = "WHERE r.zid = $1";

      if (xsrid) {
        whereClause += " AND r.xsrid = $2";
        params.push(xsrid);
      }

      if (xdate) {
        whereClause += ` AND r.xdate = $${params.length + 1}`;
        params.push(xdate);
      }

      const r = await client.query(
        `SELECT r.zid, r.xplanno, r.xroutename, r.xflag, r.xsrid, r.xdate, r.xdayname, r.ztime, h.xfull FROM routeplan r LEFT JOIN hrmst h ON h.zid = r.zid AND h.xempnum = r.xsrid ${whereClause} ORDER BY r.ztime DESC`,
        params,
      );
      deps.logger.debug("RoutePlan list rows", { count: r.rows.length, zids: r.rows.map((row) => row.zid) });
      return deps.json(r.rows.map((row) => mapRoutePlanRow(row)));
    } finally {
      client.release();
    }
  }

  if (path === "/api/routeplans/my-detail" && req.method === "GET") {
    const email = url.searchParams.get("email") ?? "";
    const xdate = url.searchParams.get("xdate") ?? "";
    const zid = Number(url.searchParams.get("zid"));
    const hrmstZid = Number(url.searchParams.get("hrmstZid"));
    if (!email) return deps.json({ error: "email required" }, 400);
    if (!xdate) return deps.json({ error: "xdate required" }, 400);
    if (Number.isNaN(zid)) return deps.json({ error: "zid required" }, 400);
    if (Number.isNaN(hrmstZid)) return deps.json({ error: "hrmstZid required" }, 400);

    const client = await deps.pool.connect();
    try {
      const empResult = await client.query(
        `SELECT h.xempnum FROM hrmst h WHERE h.zid = $1 AND h.xemail = $2 LIMIT 1`,
        [hrmstZid, email],
      );
      const xsrid = String((empResult.rows[0] as { xempnum?: string })?.xempnum ?? "");
      if (!xsrid) {
        return deps.json({ error: "employee not found in hrmst for user email" }, 404);
      }

      const planResult = await client.query(
        `SELECT r.zid, r.xplanno, r.xroutename, r.xflag, r.xsrid, r.xdate, r.xdayname, r.ztime, h.xfull FROM routeplan r LEFT JOIN hrmst h ON h.zid = r.zid AND h.xempnum = r.xsrid WHERE r.zid = $1 AND r.xdate = $2 AND r.xsrid = $3 LIMIT 1`,
        [zid, xdate, xsrid],
      );
      const planRow = planResult.rows[0];
      if (!planRow) {
        return deps.json({ plan: null, shops: [] });
      }

      const xplanno = String(planRow.xplanno ?? "");
      const detailResult = await client.query(
        `SELECT zid, xplanno, xrow, xcus, xshopname, xshopaddress, xphone, xshoptype, xmastatus FROM routeplandt WHERE zid = $1 AND xplanno = $2 ORDER BY xrow ASC`,
        [zid, xplanno],
      );
      deps.logger.debug("RoutePlan my-detail rows", { count: detailResult.rows.length, zid, xplanno });
      return deps.json({
        plan: mapRoutePlanRow(planRow),
        shops: detailResult.rows.map((row) => mapRoutePlanDetailRow(row)),
      });
    } finally {
      client.release();
    }
  }

  if (path === "/api/routeplans/detail" && req.method === "GET") {
    const businessId = Number(url.searchParams.get("businessId"));
    const xplanno = url.searchParams.get("xplanno") ?? "";
    if (Number.isNaN(businessId)) return deps.json({ error: "businessId required" }, 400);
    if (!xplanno) return deps.json({ error: "xplanno required" }, 400);

    const client = await deps.pool.connect();
    try {
      deps.logger.debug("RoutePlan detail query", { businessId, xplanno });
      const r = await client.query(
        `SELECT zid, xplanno, xrow, xcus, xshopname, xshopaddress, xphone, xshoptype, xmastatus FROM routeplandt WHERE zid = $1 AND xplanno = $2 ORDER BY xrow ASC`,
        [businessId, xplanno],
      );
      deps.logger.debug("RoutePlan detail rows", { count: r.rows.length });
      return deps.json(r.rows.map((row) => mapRoutePlanDetailRow(row)));
    } finally {
      client.release();
    }
  }

  return null;
}
