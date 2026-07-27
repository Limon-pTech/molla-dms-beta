import type { RouteDeps } from "./index.js";

export async function businesses(deps: RouteDeps, req: Request, url: URL, path: string, startTime: number): Promise<Response | null> {
  if (path === "/api/zbusinesses" && req.method === "GET") {
    const r = await deps.pool.query("SELECT zid, xshort, xcur FROM zbusiness ORDER BY xshort");
    return deps.json(
      r.rows.map((row: { zid: number; xshort: string; xcur: string }) => ({
        zid: row.zid,
        xshort: row.xshort,
        xcur: row.xcur,
      })),
    );
  }

  if (path === "/api/user-businesses" && req.method === "GET") {
    const email = url.searchParams.get("email");
    if (!email) return deps.json({ error: "email required" }, 400);
    const r = await deps.pool.query(
      `SELECT b.zid, b.xshort, b.xcur FROM zbusiness b JOIN zxusers u ON b.zid = u.zid WHERE u.zemail = $1`,
      [email],
    );
    return deps.json(
      r.rows.map((row: { zid: number; xshort: string; xcur: string }) => ({
        id: row.zid,
        name: row.xshort,
        currency: row.xcur,
      })),
    );
  }

  if (path === "/api/businesses" && req.method === "POST") {
    const body = await deps.readJson(req);
    const name = body.name;
    const email = body.email;
    if (!name || !email) return deps.json({ error: "name and email required" }, 400);
    const client = await deps.pool.connect();
    try {
      await client.query("BEGIN");
      const bus = await client.query(
        "INSERT INTO zbusiness (xshort) VALUES ($1) RETURNING zid",
        [name],
      );
      const busId = (bus.rows[0] as { zid: number }).zid;
      await client.query(
        `INSERT INTO xusers (zid, zemail, xname, ztime, zactive) VALUES ($1, $2, $3, CURRENT_TIMESTAMP, '1')`,
        [busId, email, name],
      );
      await client.query("COMMIT");
      deps.logger.info("Business created", { busId, name, email });
      return deps.json({ ok: true });
    } catch (e) {
      await client.query("ROLLBACK");
      deps.logger.error("Failed to create business", { error: deps.errMessage(e), name, email });
      throw e;
    } finally {
      client.release();
    }
  }

  return null;
}
