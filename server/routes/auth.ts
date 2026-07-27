import type { Pool } from "pg";
import type { RouteDeps } from "./index.js";
import { getConfiguredZids } from "../utils/config.js";

export async function auth(deps: RouteDeps, req: Request, url: URL, path: string, startTime: number): Promise<Response | null> {
  if (path === "/api/login" && req.method === "POST") {
    const body = await deps.readJson(req);
    const email = body.email as string;
    const password = body.password as string;
    const org = body.org as string | undefined;
    if (!email || !password) {
      return deps.json({ error: "email and password required" }, 400);
    }

    const configuredZids = getConfiguredZids();
    const params: (string | number | number[])[] = [email, password];
    let zidFilter = "";
    let selectedZid: number | null = null;

    if (org) {
      const selected = org === "molla_salt" ? process.env.ZID_MOLLA_SALT :
                       org === "molla_agro" ? process.env.ZID_MOLLA_AGRO : null;
      if (!selected || Number.isNaN(Number(selected))) {
        return deps.json({ error: "Invalid organization" }, 400);
      }
      selectedZid = Number(selected);
      params.push(selectedZid);
      if (configuredZids.length > 0) {
        zidFilter = "AND u.zid = ANY($3::int[])";
      } else {
        zidFilter = "AND u.zid = $3";
      }
    } else if (configuredZids.length > 0) {
      params.push(configuredZids);
      zidFilter = "AND u.zid = ANY($3::int[])";
    }

    const caAppUserParams: (string | number | number[])[] = [email];
    let caAppUserZidFilter = "AND zactive = '1'";
    if (org && selectedZid !== null) {
      caAppUserZidFilter += " AND zid = $2";
      caAppUserParams.push(selectedZid);
    } else if (!org && configuredZids.length > 0) {
      caAppUserZidFilter += " AND zid = ANY($2::int[])";
      caAppUserParams.push(configuredZids);
    }

    const caAppUserCheck = await deps.pool.query(
      `SELECT min_role FROM caappuserlist WHERE xemail = $1 ${caAppUserZidFilter} LIMIT 1`,
      caAppUserParams,
    );
    if (caAppUserCheck.rows.length === 0) {
      return deps.json({ error: "You are not Authorized to Login" }, 401);
    }
    const userRole = (caAppUserCheck.rows[0] as { min_role: number | null }).min_role ?? 3;

    const userQuery = await deps.pool.query(
      `SELECT u.zemail, u.xname, u.zid, b.xshort, b.xcur FROM zxusers u JOIN zbusiness b ON u.zid = b.zid WHERE u.zemail = $1 AND u.xpassword = $2 AND u.zactive = '1' ${zidFilter} LIMIT 1`,
      params,
    );
    if (userQuery.rows.length === 0) {
      return deps.json({ error: "Invalid credentials or not authorized for this app" }, 401);
    }
    const row = userQuery.rows[0] as { zemail: string; xname: string; zid: number; xshort: string; xcur: string };
    deps.logger.info("User logged in", { email: row.zemail, name: row.xname, zid: row.zid });
    return deps.json({
      user: { id: row.zemail, email: row.zemail, name: row.xname, min_role: userRole },
      business: { id: row.zid, name: row.xshort, currency: row.xcur },
    });
  }

  if (path === "/api/signup" && req.method === "POST") {
    const body = await deps.readJson(req);
    const name = body.name as string;
    const email = body.email as string;
    const password = body.password as string;
    const businessId = body.businessId as number;
    if (!name || !email || !password || businessId == null) {
      return deps.json({ error: "name, email, password, businessId required" }, 400);
    }
    await deps.pool.query(
      `INSERT INTO xusers (zid, zemail, xname, xpassword, ztime, zactive) VALUES ($1, $2, $3, $4, CURRENT_TIMESTAMP, '1')`,
      [businessId, email, name, password],
    );
    deps.logger.info("User signed up", { email, name, businessId });
    return deps.json({ ok: true });
  }

  return null;
}
