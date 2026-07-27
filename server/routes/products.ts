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

export async function products(deps: RouteDeps, req: Request, url: URL, path: string, startTime: number): Promise<Response | null> {
  if (path === "/api/products" && req.method === "GET") {
    const businessId = Number(url.searchParams.get("businessId"));
    if (Number.isNaN(businessId)) return deps.json({ error: "businessId required" }, 400);
    const client = await deps.pool.connect();
    try {
      const columns = await getTableColumns(client, "caitem");
      if (columns.size === 0) return deps.json([]);
      const idColumn = pickFirstExisting(columns, ["xrow", "id", "xitem", "xref"]);
      const nameColumn = pickFirstExisting(columns, ["xitem", "xname", "xdesc"]);
      const descColumn = pickFirstExisting(columns, ["xdesc", "xlongdesc", "description"]);
      const unitColumn = pickFirstExisting(columns, ["xunitstk", "xunit", "unit"]);
      const priceColumn = pickFirstExisting(columns, ["xstdprice", "xprice", "price", "xrate", "xmrp"]);
      const stockColumn = pickFirstExisting(columns, ["xstock", "stock", "xqty", "xbal"]);
      const showColumn = pickFirstExisting(columns, ["xshow", "show", "xdisplay", "display"]);
      const convColumn = pickFirstExisting(columns, ["xconv", "conv", "xconversion"]);
      const altUnitColumn = pickFirstExisting(columns, ["xunitalt", "xaltunit", "altunit", "xunit2"]);
      if (!nameColumn) return deps.json([]);
      const whereByZid = columns.has("zid");
      const selectId = idColumn ? `${idColumn} as id` : "ROW_NUMBER() OVER () as id";
      const selectDesc = descColumn ? `${descColumn} as description` : "'' as description";
      const selectUnit = unitColumn ? `${unitColumn} as unit` : "'' as unit";
      const selectPrice = priceColumn ? `${priceColumn} as price` : "0 as price";
      const selectStock = stockColumn ? `${stockColumn} as stock` : "0 as stock";
      const selectConv = convColumn ? `${convColumn} as xconv` : "1 as xconv";
      const selectAltUnit = altUnitColumn ? `${altUnitColumn} as xunitalt` : "'' as xunitalt";

      let whereClause = whereByZid ? "WHERE zid = $1" : "";
      if (showColumn) {
        whereClause = whereByZid
          ? `WHERE zid = $1 AND ${showColumn} = '1'`
          : `WHERE ${showColumn} = '1'`;
      }
      const q = `SELECT ${selectId}, ${nameColumn} as name, ${selectDesc}, ${selectUnit}, ${selectPrice}, ${selectStock}, ${selectConv}, ${selectAltUnit} FROM caitem ${whereClause} ORDER BY ${nameColumn}`;
      const r = whereByZid ? await client.query(q, [businessId]) : await client.query(q);
      return deps.json(
        r.rows.map((row) => ({
          id: row.id,
          name: row.name,
          description: row.description ?? '',
          unit: row.unit ?? '',
          price: row.price,
          stock: row.stock,
          xconv: Number(row.xconv) || 1,
          xunitalt: row.xunitalt ?? '',
        })),
      );
    } finally {
      client.release();
    }
  }

  if (path === "/api/products" && req.method === "POST") {
    const body = await deps.readJson(req);
    const { businessId, name, price, stock } = body;
    if (businessId == null || !name || price == null || stock == null) {
      return deps.json({ error: "missing fields" }, 400);
    }
    await deps.pool.query(
      "INSERT INTO products (business_id, name, price, stock) VALUES ($1, $2, $3, $4)",
      [businessId, name, price, stock],
    );
    return deps.json({ ok: true });
  }

  return null;
}
