import type { Pool } from "pg";

export type RouteDeps = {
  pool: Pool;
  json: (data: unknown, status?: number) => Response;
  readJson: (req: Request) => Promise<Record<string, unknown>>;
  errMessage: (e: unknown) => string;
  logger: {
    debug: (msg: string, meta?: Record<string, unknown>) => void;
    info: (msg: string, meta?: Record<string, unknown>) => void;
    warn: (msg: string, meta?: Record<string, unknown>) => void;
    error: (msg: string, meta?: Record<string, unknown>) => void;
  };
};

export type RouteHandler = (
  deps: RouteDeps,
  req: Request,
  url: URL,
  path: string,
  startTime: number,
) => Response | null | Promise<Response | null>;

import { auth } from "./auth.js";
import { businesses } from "./businesses.js";
import { customers } from "./customers.js";
import { products } from "./products.js";
import { orders } from "./orders.js";
import { deliveries } from "./deliveries.js";
import { visits } from "./visits.js";
import { dealerDeliveries } from "./dealer-deliveries.js";
import { retailDeliveries } from "./retail-deliveries.js";
import { collection } from "./collection.js";
import { leave } from "./leave.js";
import { attendance } from "./attendance.js";
import { routeplans } from "./routeplans.js";
import { expenseClaims } from "./expense-claims.js";
import { journeyTracks } from "./journey-tracks.js";
import { dashboard } from "./dashboard.js";
import { menus } from "./menus.js";

export async function runRouter(deps: RouteDeps, req: Request, url: URL, path: string, startTime: number): Promise<Response> {
  const handlers: RouteHandler[] = [
    auth,
    businesses,
    customers,
    products,
    orders,
    deliveries,
    visits,
    dealerDeliveries,
    retailDeliveries,
    collection,
    leave,
    attendance,
    routeplans,
    expenseClaims,
    journeyTracks,
    dashboard,
    menus,
  ];

  for (const handler of handlers) {
    const result = await handler(deps, req, url, path, startTime);
    if (result) return result;
  }

  return deps.json({ error: "Not found", method: req.method, path }, 404);
}
