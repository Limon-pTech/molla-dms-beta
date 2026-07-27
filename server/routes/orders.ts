import type { PoolClient } from "pg";
import type { RouteDeps } from "./index.js";

let opordTempColumnsCache: Set<string> | null = null;

async function getTableColumns(client: PoolClient, tableName: string): Promise<Set<string>> {
  if (tableName === "opord_temp" && opordTempColumnsCache) {
    return opordTempColumnsCache;
  }
  const r = await client.query(
    `SELECT column_name FROM information_schema.columns WHERE table_schema = current_schema() AND table_name = $1`,
    [tableName],
  );
  const columns = new Set(r.rows.map((row) => String(row.column_name).toLowerCase()));
  if (tableName === "opord_temp") {
    opordTempColumnsCache = columns;
  }
  return columns;
}

function pickFirstExisting(columns: Set<string>, candidates: string[]): string | null {
  for (const c of candidates) {
    if (columns.has(c.toLowerCase())) return c;
  }
  return null;
}

function formatXmastime(value: unknown): string | null {
  if (value == null) return null;
  const s = String(value).trim();
  if (s.length < 16) return null;
  try {
    let cleaned = s.replace('T', ' ');
    cleaned = cleaned.replace(/[+-]\d{2}:\d{2}$/, '');
    cleaned = cleaned.replace(/Z$/, '');
    cleaned = cleaned.replace(/\.\d+/, '');
    if (cleaned.length >= 19) {
      return cleaned.substring(0, 19);
    }
    if (cleaned.length === 10 && cleaned.includes('-')) {
      return cleaned + ' 00:00:00';
    }
    return cleaned;
  } catch {
    return s.length >= 19 ? s.substring(0, 19) : s;
  }
}

function getTodayDhaka(): string {
  return new Date().toLocaleString("sv-SE", { timeZone: "Asia/Dhaka" }).slice(0, 10);
}

function formatDateLocal(date: Date): string {
  const y = date.getFullYear();
  const m = String(date.getMonth() + 1).padStart(2, "0");
  const d = String(date.getDate()).padStart(2, "0");
  return `${y}-${m}-${d}`;
}

/**
 * After an order is placed, update routeplandt with timing info so the
 * route plan reflects the visit. The update is performed in the same
 * transaction as the order INSERT.
 */
async function updateRoutePlanDt(
  deps: RouteDeps,
  client: PoolClient,
  businessId: number,
  customerId: string,
  email: string,
  xmastime: string | null,
  orderDate: string,
): Promise<void> {
  if (!email) {
    deps.logger.warn("updateRoutePlanDt skipped: no email provided");
    return; // cannot resolve employee – skip
  }
  if (!xmastime) {
    deps.logger.warn("updateRoutePlanDt skipped: no xmastime provided");
    return; // no start time – skip
  }

  deps.logger.info("updateRoutePlanDt start", { businessId, customerId, email, xmastime, orderDate });

  // Step 1: resolve employee number from hrmst via email
  // Try both business zids since the employee record may exist under either
  let xempnum: string | null = null;
  let empZid: number | null = null;
  
  for (const zid of [650219, 650221, businessId]) {
    const empRes = await client.query(
      `SELECT xempnum FROM hrmst WHERE zid = $1 AND xemail = $2 LIMIT 1`,
      [zid, email],
    );
    if (empRes.rows[0]?.xempnum) {
      xempnum = empRes.rows[0].xempnum;
      empZid = zid;
      deps.logger.info("updateRoutePlanDt hrmst lookup", { zid, email, xempnum });
      break;
    }
  }
  
  if (!xempnum) {
    deps.logger.warn("updateRoutePlanDt skipped: employee not found for email", { email });
    return;
  }

  // Step 2: find the approved route-plan for this employee & date
  // Search across all zids (650219, 650221, businessId) for the routeplan
  // Try the order date first, then the next day (route plans may be created in advance)
  let xplanno: string | null = null;
  let planZid: number | null = null;
  
  const datesToTry = [orderDate];
  const nextDay = new Date(orderDate);
  nextDay.setDate(nextDay.getDate() + 1);
  datesToTry.push(nextDay.toISOString().split('T')[0]);
  
  for (const zid of [650219, 650221, businessId]) {
    for (const tryDate of datesToTry) {
      const planRes = await client.query(
        `SELECT xplanno FROM routeplan WHERE zid = $1 AND xdate = $2 AND xsrid = $3 AND LOWER(xflag) = 'approved' LIMIT 1`,
        [zid, tryDate, xempnum],
      );
      if (planRes.rows[0]?.xplanno) {
        xplanno = planRes.rows[0].xplanno;
        planZid = zid;
        deps.logger.info("updateRoutePlanDt routeplan lookup", { zid: planZid, orderDate: tryDate, xempnum, xplanno, planCount: planRes.rows.length });
        break;
      }
    }
    if (xplanno) break;
  }
  
  if (!xplanno) {
    deps.logger.warn("updateRoutePlanDt skipped: no approved routeplan found", { xempnum, orderDate, datesToTry });
    return;
  }

  // Step 3: update routeplandt for the matching customer & plan
  const updateRes = await client.query(
    `UPDATE routeplandt
        SET xmastime    = $1::timestamp,
            xmaetime    = CURRENT_TIMESTAMP,
            xmastatus   = 'Visited'
      WHERE xplanno = $2
        AND xcus    = $3`,
    [xmastime, xplanno, customerId],
  );

  deps.logger.info("updateRoutePlanDt routeplandt update", { zid: planZid, xplanno, customerId, rowCount: updateRes.rowCount });
  if (updateRes.rowCount != null && updateRes.rowCount > 0) {
    deps.logger.info("updateRoutePlanDt success", { zid: planZid, xplanno, customerId });
  } else {
    deps.logger.warn("updateRoutePlanDt no rows updated", { zid: planZid, xplanno, customerId });
  }
}

export { updateRoutePlanDt };
export async function orders(deps: RouteDeps, req: Request, url: URL, path: string, startTime: number): Promise<Response | null> {
  if (path === "/api/orders" && req.method === "POST") {
    const body = await deps.readJson(req);
    const businessId = body.businessId;
    const customerId = body.customerId;
    const totalAmount = body.totalAmount;
    const items = body.items;
    const email = body.email;
    const xtype = body.xtype;
    const xmastime = body.xmastime ?? null;
    if (
      businessId == null ||
      customerId == null ||
      totalAmount == null ||
      !Array.isArray(items)
    ) {
      return deps.json({ error: "businessId, customerId, totalAmount, items required" }, 400);
    }
    const client = await deps.pool.connect();
    try {
      await client.query("BEGIN");

      if (xtype) {
        const custRes = await client.query(
          `SELECT xgcus FROM cacus WHERE zid = $1 AND xcus = $2 LIMIT 1`,
          [businessId, customerId.toString()],
        );
        const xgcus = custRes.rows[0]?.xgcus?.toString() ?? '';
        const expected = xtype === 'Dealer' ? 'Dealer' : 'Retail';
        if (xgcus !== expected) {
          await client.query("ROLLBACK");
          return deps.json({ error: `Invalid customer type for ${xtype} order. Customer must be ${expected}.` }, 400);
        }
      }

      const now = new Date();
      const yearMonth = `${now.getFullYear()}${String(now.getMonth() + 1).padStart(2, '0')}`;
      const orderNumResult = await client.query(
        `SELECT COALESCE(MAX(CAST(SUBSTRING(xordernum FROM '[0-9]+$') AS INTEGER)), 0) + 1 as next_num FROM opord_temp WHERE zid = $1 AND xordernum LIKE $2`,
        [businessId, `ORD-${yearMonth}-%`],
      );
      const nextNum = (orderNumResult.rows[0] as { next_num: number }).next_num;
      const xordernum = `ORD-${yearMonth}-${String(nextNum).padStart(6, '0')}`;

      // Format xmastime to PostgreSQL-friendly yyyy-mm-dd HH:mm:ss
      const formattedXmastime = formatXmastime(xmastime);

      const emailStr = (email ?? '').toString();

      // Resolve xempnum from hrmst for the logged-in user (by email)
      let xsrid: string | null = null;
      for (const zid of [650219, 650221, businessId]) {
        const empRes = await client.query(
          `SELECT xempnum FROM hrmst WHERE zid = $1 AND xemail = $2 LIMIT 1`,
          [zid, emailStr],
        );
        if (empRes.rows[0]?.xempnum) {
          xsrid = empRes.rows[0].xempnum;
          break;
        }
      }

      await client.query(
        `INSERT INTO opord_temp (zid, xordernum, xcus, xdate, xstatus, xamount, zemail, xtype, xsrid, ztime, zutime, xmastime, xmaetime, xtotamttemp) VALUES ($1, $2, $3, $8, 'Requested', $4, $5, $6, $7, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP, $9::timestamp, CURRENT_TIMESTAMP, $10)`,
        [businessId, xordernum, customerId.toString(), totalAmount, email ?? '', xtype ?? '', xsrid ?? '', getTodayDhaka(), formattedXmastime, 0],
      );

      let detailXrow = 1;

      // Get customer details for retail commission check
      const customerResult = await client.query(
        `SELECT xdealertype FROM cacus WHERE zid = $1 AND xcus = $2 LIMIT 1`,
        [businessId, customerId.toString()],
      );
      const customerDealerType = customerResult.rows.length > 0 ? customerResult.rows[0].xdealertype?.toString() : '';

      for (const item of items as { product_id: unknown; quantity: unknown; price: unknown }[]) {
        const mainItemId = item.product_id?.toString();
        const mainItemQty = Number(item.quantity) || 0;
        const mainItemPrice = item.price;
        const mainItemXrow = detailXrow++;

        // Insert main item
        await client.query(
          `INSERT INTO oporddet_temp (zid, xordernum, xitem, xqty, xprice, xrow, ztime, zutime) VALUES ($1, $2, $3, $4, $5, $6, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP)`,
          [businessId, xordernum, mainItemId, mainItemQty, mainItemPrice, mainItemXrow],
        );

        // Check for commission entry for this item
        const commissionResult = await client.query(
          `SELECT xfreeitem, xvalue01, xint01, xamt, xint02, xint03, xdate, xexdate FROM commisiondlr 
           WHERE zid = $1 AND xitem = $2 AND xdate <= CURRENT_DATE AND xexdate >= CURRENT_DATE 
           LIMIT 1`,
          [businessId, mainItemId],
        );

        if (commissionResult.rows.length > 0) {
          const commission = commissionResult.rows[0];

          if (xtype === 'Dealer') {
            // Dealer commission: add free item based on quantity
            const threshold = Number(commission.xvalue01) || 1;
            const freeQtyPerThreshold = Number(commission.xint01) || 0;
            const freeItemQty = Math.floor(mainItemQty / threshold) * freeQtyPerThreshold;

            if (freeItemQty > 0) {
              const freeItemId = commission.xfreeitem?.toString();
              if (freeItemId) {
                await client.query(
                  `INSERT INTO oporddet_temp (zid, xordernum, xitem, xqty, xprice, xrow, ztime, zutime) VALUES ($1, $2, $3, $4, $5, $6, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP)`,
                  [businessId, xordernum, freeItemId, freeItemQty, 0, detailXrow++],
                );
              }
            }

            // Set xcomm1 on main item = mainItemQty * xamt (per unit discount)
            const xcomm1 = mainItemQty * (Number(commission.xamt) || 0);
            if (xcomm1 > 0) {
              await client.query(
                `UPDATE oporddet_temp SET xcomm1 = $1 WHERE zid = $2 AND xordernum = $3 AND xrow = $4`,
                [xcomm1, businessId, xordernum, mainItemXrow],
              );

              deps.logger.info("Dealer commission applied", {
                orderId: xordernum,
                mainItem: mainItemId,
                mainItemQty,
                freeItemQty,
                perUnitDiscount: Number(commission.xamt) || 0,
                totalCommission: xcomm1,
              });
            }
          } else if (xtype === 'Retail') {
            // Retail commission: discount based on customer dealer type
            let perUnitDiscount = 0;
            if (customerDealerType === 'Retail') {
              perUnitDiscount = Number(commission.xint03) || 0;
            } else if (customerDealerType === 'Wholesale') {
              perUnitDiscount = Number(commission.xint02) || 0;
            }

            const xcomm1 = mainItemQty * perUnitDiscount;
            if (xcomm1 > 0) {
              await client.query(
                `UPDATE oporddet_temp SET xcomm1 = $1 WHERE zid = $2 AND xordernum = $3 AND xrow = $4`,
                [xcomm1, businessId, xordernum, mainItemXrow],
              );

              deps.logger.info("Retail commission applied", {
                orderId: xordernum,
                mainItem: mainItemId,
                mainItemQty,
                customerDealerType,
                perUnitDiscount,
                totalCommission: xcomm1,
              });
            }
          }
        }
      }

      // ---- Task 1: Update routeplandt with visit timing ----
      const custIdStr = customerId.toString();
      const orderDate = new Date().toISOString().split('T')[0]; // yyyy-MM-dd format
      deps.logger.info("Order before routeplan update", { businessId, customerId: custIdStr, email: emailStr, xmastime: formattedXmastime, orderDate });
      await updateRoutePlanDt(deps, client, businessId as number, custIdStr, emailStr, formattedXmastime, orderDate);
      deps.logger.info("Order after routeplan update");

      await client.query(
        `UPDATE opord_temp SET xtotamttemp = (
           SELECT COALESCE(SUM(xprice*xqty), 0) - COALESCE(SUM(xcomm1), 0)
           FROM oporddet_temp
           WHERE zid = opord_temp.zid AND xordernum = opord_temp.xordernum
         ) WHERE zid = $1 AND xordernum = $2`,
        [businessId, xordernum],
      );

      await client.query("COMMIT");
      deps.logger.info("Order created", { xordernum, businessId, customerId, totalAmount, itemCount: items.length, email, xtype });
      return deps.json({ orderId: xordernum });
    } catch (e) {
      await client.query("ROLLBACK");
      deps.logger.error("Failed to create order", { error: deps.errMessage(e), businessId, customerId });
      throw e;
    } finally {
      client.release();
    }
  }

  if (path === "/api/orders" && req.method === "GET") {
    const businessId = Number(url.searchParams.get("businessId"));
    const xtype = url.searchParams.get("xtype") ?? "";
    const limit = Number(url.searchParams.get("limit")) || 15;
    const offset = Number(url.searchParams.get("offset")) || 0;
    const email = url.searchParams.get("email") ?? "";
    if (Number.isNaN(businessId)) return deps.json({ error: "businessId required" }, 400);
    const client = await deps.pool.connect();
    try {
      const columns = await getTableColumns(client, "opord_temp");
      const hasXordernum = columns.has("xordernum");

      if (hasXordernum) {
        // Resolve employee ID from hrmst for logged-in user, then filter orders by xsrid
        let xempnum: string | null = null;
        if (email) {
          for (const zid of [650219, 650221, businessId]) {
            const empRes = await client.query(
              `SELECT xempnum FROM hrmst WHERE zid = $1 AND xemail = $2 LIMIT 1`,
              [zid, email],
            );
            if (empRes.rows[0]?.xempnum) {
              xempnum = empRes.rows[0].xempnum;
              break;
            }
          }
        }

        let sql = `SELECT o.zid, o.xordernum as id, o.xcus as customer_id, c.xorg as customer_name, o.xamount as total_amount, o.xstatus as status, o.xdate as order_date, o.ztime as created_at, o.xtotamttemp, COALESCE(SUM(COALESCE(d.xcomm1, 0)), 0) as commission FROM opord_temp o LEFT JOIN cacus c ON o.zid = c.zid AND o.xcus = c.xcus LEFT JOIN oporddet_temp d ON o.zid = d.zid AND o.xordernum = d.xordernum WHERE o.zid = $1`;
        const params: (number | string)[] = [businessId];
        if (xempnum) {
          sql += ` AND o.xsrid = $${params.length + 1}`;
          params.push(xempnum);
        }
        if (xtype) {
          sql += ` AND LOWER(o.xtype) = LOWER($${params.length + 1})`;
          params.push(xtype);
        }
        sql += ` GROUP BY o.zid, o.xordernum, o.xcus, c.xorg, o.xamount, o.xstatus, o.xdate, o.ztime, o.xtotamttemp ORDER BY o.ztime DESC LIMIT $${params.length + 1} OFFSET $${params.length + 2}`;
        params.push(limit);
        params.push(offset);
        const r = await client.query(sql, params);
        return deps.json(
          r.rows.map((row) => ({
            zid: Number(row.zid),
            id: row.id,
            customer_id: row.customer_id,
            customer_name: row.customer_name ?? '',
            total_amount: row.total_amount,
            xtotamttemp: row.xtotamttemp,
            commission: Number(row.commission),
            status: row.status,
            order_date: row.order_date instanceof Date ? formatDateLocal(row.order_date) : row.order_date,
            created_at: row.created_at instanceof Date ? row.created_at.toISOString() : row.created_at,
          })),
        );
      } else {
        const r = await client.query(
          `SELECT o.id, c.name as customer_name, o.total_amount, o.status, o.created_at FROM orders o JOIN customers c ON o.customer_id = c.id WHERE o.business_id = $1 ORDER BY o.created_at DESC LIMIT $2 OFFSET $3`,
          [businessId, limit, offset],
        );
        return deps.json(
          r.rows.map((row) => ({
            id: row.id,
            customer_name: row.customer_name,
            total_amount: row.total_amount,
            status: row.status,
            created_at: row.created_at instanceof Date ? row.created_at.toISOString() : row.created_at,
          })),
        );
      }
    } finally {
      client.release();
    }
  }

  if (path === "/api/order-items" && req.method === "GET") {
    const businessId = Number(url.searchParams.get("businessId"));
    const orderId = url.searchParams.get("orderId");
    if (Number.isNaN(businessId)) return deps.json({ error: "businessId required" }, 400);
    if (!orderId) return deps.json({ error: "orderId required" }, 400);
    const client = await deps.pool.connect();
    try {
      const r = await client.query(
        `SELECT d.xitem, d.xqty, d.xprice, COALESCE(i.xdesc, '') as description, (d.xqty * d.xprice) as xtotamt, COALESCE(d.xcomm1, 0) as xcomm1 FROM oporddet_temp d LEFT JOIN caitem i ON d.zid = i.zid AND d.xitem = i.xitem WHERE d.zid = $1 AND d.xordernum = $2 ORDER BY d.xrow`,
        [businessId, orderId],
      );
      return deps.json(
        r.rows.map((row) => ({
          xitem: row.xitem,
          xqty: row.xqty,
          xprice: row.xprice,
          description: row.description,
          xtotamt: Number(row.xtotamt),
          xcomm1: Number(row.xcomm1),
        })),
      );
    } finally {
      client.release();
    }
  }

  if (path === "/api/commission/free-item" && req.method === "GET") {
    const businessId = Number(url.searchParams.get("businessId"));
    const itemCode = url.searchParams.get("itemCode") ?? "";
    if (Number.isNaN(businessId)) return deps.json({ error: "businessId required" }, 400);
    if (!itemCode) return deps.json({ error: "itemCode required" }, 400);

    const client = await deps.pool.connect();
    try {
      const commissionResult = await client.query(
        `SELECT xfreeitem, xvalue01, xint01, xdate, xexdate FROM commisiondlr 
         WHERE zid = $1 AND xitem = $2 AND xdate <= CURRENT_DATE AND xexdate >= CURRENT_DATE 
         LIMIT 1`,
        [businessId, itemCode],
      );

      if (commissionResult.rows.length === 0) {
        return deps.json({ hasFreeItem: false });
      }

      const commission = commissionResult.rows[0];
      const freeItemId = commission.xfreeitem?.toString();
      if (!freeItemId) {
        return deps.json({ hasFreeItem: false });
      }

      const itemResult = await client.query(
        `SELECT xitem, xdesc, xunitstk, xunitalt FROM caitem WHERE zid = $1 AND xitem = $2 LIMIT 1`,
        [businessId, freeItemId],
      );

      const itemDesc = itemResult.rows.length > 0 ? itemResult.rows[0].xdesc?.toString() : '';
      const unitStk = itemResult.rows.length > 0 ? itemResult.rows[0].xunitstk?.toString() ?? '' : '';
      const unitAlt = itemResult.rows.length > 0 ? itemResult.rows[0].xunitalt?.toString() ?? '' : '';

      return deps.json({
        hasFreeItem: true,
        freeItem: {
          xitem: freeItemId,
          xdesc: itemDesc ?? '',
          xunitstk: unitStk,
          xunitalt: unitAlt,
          xvalue01: Number(commission.xvalue01) || 0,
          xint01: Number(commission.xint01) || 0,
        },
      });
    } finally {
      client.release();
    }
  }

  if (path === "/api/commission/info" && req.method === "GET") {
    const businessId = Number(url.searchParams.get("businessId"));
    const itemCode = url.searchParams.get("itemCode") ?? "";
    const salesType = url.searchParams.get("salesType") ?? "";
    const customerId = url.searchParams.get("customerId") ?? "";
    if (Number.isNaN(businessId)) return deps.json({ error: "businessId required" }, 400);
    if (!itemCode) return deps.json({ error: "itemCode required" }, 400);

    const client = await deps.pool.connect();
    try {
      const commissionResult = await client.query(
        `SELECT xamt, xint02, xint03, xdate, xexdate FROM commisiondlr 
         WHERE zid = $1 AND xitem = $2 AND xdate <= CURRENT_DATE AND xexdate >= CURRENT_DATE 
         LIMIT 1`,
        [businessId, itemCode],
      );

      if (commissionResult.rows.length === 0) {
        return deps.json({ hasCommission: false, commissionPerUnit: 0 });
      }

      const commission = commissionResult.rows[0];
      let commissionPerUnit = 0;

      if (salesType === 'Dealer') {
        commissionPerUnit = Number(commission.xamt) || 0;
      } else if (salesType === 'Retail' && customerId) {
        const customerResult = await client.query(
          `SELECT xdealertype FROM cacus WHERE zid = $1 AND xcus = $2 LIMIT 1`,
          [businessId, customerId],
        );
        const customerDealerType = customerResult.rows.length > 0 ? customerResult.rows[0].xdealertype?.toString() : '';
        if (customerDealerType === 'Retail') {
          commissionPerUnit = Number(commission.xint03) || 0;
        } else if (customerDealerType === 'Wholesale') {
          commissionPerUnit = Number(commission.xint02) || 0;
        }
      }

      return deps.json({
        hasCommission: commissionPerUnit > 0,
        commissionPerUnit,
      });
    } finally {
      client.release();
    }
  }

  return null;
}