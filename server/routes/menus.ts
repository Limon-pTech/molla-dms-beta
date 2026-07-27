import type { RouteDeps } from "./index.js";

export async function menus(deps: RouteDeps, req: Request, url: URL, path: string, startTime: number): Promise<Response | null> {
  if (path === "/api/menus" && req.method === "GET") {
    const businessId = Number(url.searchParams.get("businessId"));
    const minRole = Number(url.searchParams.get("minRole"));
    if (Number.isNaN(businessId) || Number.isNaN(minRole)) {
      return deps.json({ error: "businessId and minRole required" }, 400);
    }

    const r = await deps.pool.query(
      `SELECT menu_id, menu_name, parent_id, route, sort_order, min_role 
       FROM appmenu 
       WHERE zid = $1 AND is_active = '1' AND min_role >= $2 
       ORDER BY sort_order`,
      [businessId, minRole],
    );

    return deps.json(r.rows.map((row) => ({
      menu_id: row.menu_id,
      menu_name: row.menu_name,
      parent_id: row.parent_id,
      route: row.route,
      sort_order: row.sort_order,
      min_role: row.min_role,
    })));
  }

  return null;
}