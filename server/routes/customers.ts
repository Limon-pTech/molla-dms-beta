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

export async function customers(deps: RouteDeps, req: Request, url: URL, path: string, startTime: number): Promise<Response | null> {
  if (path === "/api/customer-groups" && req.method === "GET") {
    const r = await deps.pool.query(
      `SELECT xcode FROM xcodes WHERE xtype = 'Customer Group' AND zactive = '1' ORDER BY xcode`,
    );
    const groups = [...new Set(r.rows.map((row) => String(row.xcode ?? "").trim()).filter(Boolean))].sort();
    return deps.json(groups);
  }

  if (path === "/api/customers" && req.method === "GET") {
    const businessId = Number(url.searchParams.get("businessId"));
    if (Number.isNaN(businessId)) return deps.json({ error: "businessId required" }, 400);
    const r = await deps.pool.query(
      `SELECT xrow as id, xorg as name, xmobile as phone, xadd1 as address, xgcus as gcus, xlat as lat, xlon as lon, xrad as rad, xstatus as status, xdealertype, xdealer FROM cacus_temp WHERE zid = $1 ORDER BY xorg`,
      [businessId],
    );
    return deps.json(
      r.rows.map((row) => ({
        id: row.id,
        name: row.name,
        phone: row.phone,
        address: row.address,
        gcus: row.gcus,
        lat: row.lat,
        lon: row.lon,
        rad: row.rad,
        status: row.status,
        xdealertype: row.xdealertype,
        xdealer: row.xdealer,
      })),
    );
  }

  if (path === "/api/customers/next-xrow" && req.method === "GET") {
    const businessId = Number(url.searchParams.get("businessId"));
    if (Number.isNaN(businessId)) return deps.json({ error: "businessId required" }, 400);
    const r = await deps.pool.query(
      `SELECT COALESCE(MAX(xrow), 0) + 1 as next_xrow FROM cacus_temp WHERE zid = $1`,
      [businessId],
    );
    const nextXrow = (r.rows[0] as { next_xrow: number }).next_xrow;
    return deps.json({ nextXrow });
  }

  if (path === "/api/order-customers" && req.method === "GET") {
    const businessId = Number(url.searchParams.get("businessId"));
    if (Number.isNaN(businessId)) return deps.json({ error: "businessId required" }, 400);
    const client = await deps.pool.connect();
    try {
      const columns = await getTableColumns(client, "cacus");
      const idColumn = pickFirstExisting(columns, ["xrow", "xcus", "id", "xref"]);
      const nameColumn = pickFirstExisting(columns, ["xorg", "xname", "xitem"]);
      const groupColumn = pickFirstExisting(columns, ["xgcus", "xcusgroup", "group"]);
      const phoneColumn = pickFirstExisting(columns, ["xphone", "xmobile", "phone", "mobile"]);
      const latColumn = pickFirstExisting(columns, ["xlat"]);
      const lonColumn = pickFirstExisting(columns, ["xlon"]);
      const radColumn = pickFirstExisting(columns, ["xrad"]);
      if (!nameColumn) return deps.json([]);
      const whereByZid = columns.has("zid");
      const selectId = idColumn ? `${idColumn} as id` : "ROW_NUMBER() OVER () as id";
      const selectGroup = groupColumn ? `${groupColumn} as gcus` : "'' as gcus";
      const selectPhone = phoneColumn ? `${phoneColumn} as phone` : "'' as phone";
      const selectLat = latColumn ? `${latColumn} as lat` : "NULL as lat";
      const selectLon = lonColumn ? `${lonColumn} as lon` : "NULL as lon";
      const selectRad = radColumn ? `${radColumn} as rad` : "NULL as rad";
      const q = whereByZid
        ? `SELECT ${selectId}, ${nameColumn} as name, ${selectGroup}, ${selectPhone}, ${selectLat}, ${selectLon}, ${selectRad} FROM cacus WHERE zid = $1 ORDER BY ${nameColumn}`
        : `SELECT ${selectId}, ${nameColumn} as name, ${selectGroup}, ${selectPhone}, ${selectLat}, ${selectLon}, ${selectRad} FROM cacus ORDER BY ${nameColumn}`;
      const r = whereByZid ? await client.query(q, [businessId]) : await client.query(q);
      return deps.json(
        r.rows.map((row) => ({
          id: row.id,
          name: row.name,
          gcus: row.gcus ?? '',
          phone: row.phone ?? '',
          lat: row.lat,
          lon: row.lon,
          rad: row.rad,
        })),
      );
    } finally {
      client.release();
    }
  }

  if (path === "/api/customers" && req.method === "POST") {
    const body = await deps.readJson(req);
    const {
      businessId,
      xrow,
      name,
      phone,
      address,
      lat,
      lon,
      rad,
      group: grp,
      status,
      email,
      xdealertype,
      xdealer,
    } = body;
    if (
      businessId == null ||
      xrow == null ||
      !name ||
      phone == null ||
      address == null ||
      lat == null ||
      lon == null ||
      rad == null ||
      grp == null
    ) {
      return deps.json({ error: "missing fields" }, 400);
    }
    await deps.pool.query(
      `INSERT INTO cacus_temp (zid, xrow, xorg, xmobile, xadd1, xlat, xlon, xrad, xgcus, xstatus, zemail, ztime, xdealertype, xdealer) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, CURRENT_TIMESTAMP, $12, $13)`,
      [businessId, xrow, name, phone, address, lat, lon, rad, grp, status ?? 'Requested', email ?? '', xdealertype ?? null, xdealer ?? null],
    );
    return deps.json({ ok: true });
  }

  if (path === "/api/customers" && req.method === "PATCH") {
    const body = await deps.readJson(req);
    const {
      businessId,
      xrow,
      name,
      phone,
      address,
      lat,
      lon,
      rad,
      group: grp,
      status,
      email,
      xdealertype,
      xdealer,
    } = body;
    if (businessId == null || xrow == null) {
      return deps.json({ error: "businessId and xrow required" }, 400);
    }
    const updates: string[] = [];
    const values: unknown[] = [];
    let paramIndex = 3;
    if (name !== undefined) { updates.push(`xorg = $${paramIndex++}`); values.push(name); }
    if (phone !== undefined) { updates.push(`xmobile = $${paramIndex++}`); values.push(phone); }
    if (address !== undefined) { updates.push(`xadd1 = $${paramIndex++}`); values.push(address); }
    if (lat !== undefined) { updates.push(`xlat = $${paramIndex++}`); values.push(lat); }
    if (lon !== undefined) { updates.push(`xlon = $${paramIndex++}`); values.push(lon); }
    if (rad !== undefined) { updates.push(`xrad = $${paramIndex++}`); values.push(rad); }
    if (grp !== undefined) { updates.push(`xgcus = $${paramIndex++}`); values.push(grp); }
    if (status !== undefined) { updates.push(`xstatus = $${paramIndex++}`); values.push(status); }
    if (email !== undefined) { updates.push(`zemail = $${paramIndex++}`); values.push(email); }
    if (xdealertype !== undefined) { updates.push(`xdealertype = $${paramIndex++}`); values.push(xdealertype); }
    if (xdealer !== undefined) { updates.push(`xdealer = $${paramIndex++}`); values.push(xdealer); }
    if (updates.length === 0) {
      return deps.json({ error: "no fields to update" }, 400);
    }
    updates.push(`zutime = CURRENT_TIMESTAMP`);
    const q = `UPDATE cacus_temp SET ${updates.join(", ")} WHERE zid = $1 AND xrow = $2`;
    await deps.pool.query(q, [businessId, xrow, ...values]);
    deps.logger.info("Customer updated", { businessId, xrow, fields: updates.map(u => u.split(" ")[0]) });
    return deps.json({ ok: true });
  }

  return null;
}
