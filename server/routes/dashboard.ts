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

/**
 * Returns the list of xempnums to include for target/achievement calculation
 * based on the logged-in user's market structure (causrlocsetv).
 *
 * Logic:
 * - If the user's xseq is the maximum in causrlocsetv, only the user's xempnum is returned.
 * - If the user's xseq is NOT the maximum, also include all users with xseq > user's xseq
 *   whose xsourceid contains the logged-in user's xsourceid.
 *
 * This logic is reusable for collection targets and similar dashboards; only the
 * source table (e.g. srtarget) changes.
 */
async function getMarketStructureEmpnums(
  client: PoolClient,
  businessId: number,
  xempnum: string,
): Promise<string[]> {
  const empnums: string[] = [xempnum];

  const userLocResult = await client.query(
    `SELECT xsourceid, xseq FROM causrlocsetv WHERE zid = $1 AND xuserid = $2 LIMIT 1`,
    [businessId, xempnum],
  );
  if (!userLocResult.rows[0]) return empnums;

  const userXsourceId = userLocResult.rows[0].xsourceid;
  const userXseq = Number(userLocResult.rows[0].xseq);

  const maxSeqResult = await client.query(
    `SELECT MAX(xseq) as max_seq FROM causrlocsetv WHERE zid = $1`,
    [businessId],
  );
  const maxXseq = Number(maxSeqResult.rows[0]?.max_seq ?? 0);

  if (userXseq < maxXseq && userXsourceId) {
    const higherUsersResult = await client.query(
      `SELECT xuserid FROM causrlocsetv WHERE zid = $1 AND xseq > $2 AND xsourceid LIKE $3`,
      [businessId, userXseq, `%${userXsourceId}%`],
    );
    for (const row of higherUsersResult.rows) {
      const uid = row.xuserid;
      if (uid && !empnums.includes(uid)) {
        empnums.push(uid);
      }
    }
  }

  return empnums;
}

export async function dashboard(deps: RouteDeps, req: Request, url: URL, path: string, startTime: number): Promise<Response | null> {
  if (path === "/api/dashboard/summary" && req.method === "GET") {
    const businessId = Number(url.searchParams.get("businessId"));
    if (Number.isNaN(businessId)) return deps.json({ error: "businessId required" }, 400);

    const client = await deps.pool.connect();
    try {
      // Get customer count
      const customerResult = await client.query(
        `SELECT COUNT(*) as count FROM cacus_temp WHERE zid = $1`,
        [businessId],
      );
      const customerCount = Number(customerResult.rows[0]?.count ?? 0);

      // Get order count and total amount
      const orderResult = await client.query(
        `SELECT COUNT(*) as count, COALESCE(SUM(xamount), 0) as total FROM opord_temp WHERE zid = $1`,
        [businessId],
      );
      const orderCount = Number(orderResult.rows[0]?.count ?? 0);
      const orderTotal = Number(orderResult.rows[0]?.total ?? 0);

      // Get delivery count
      const deliveryResult = await client.query(
        `SELECT COUNT(*) as count FROM opdor WHERE zid = $1`,
        [businessId],
      );
      const deliveryCount = Number(deliveryResult.rows[0]?.count ?? 0);

      // Get product count
      const productResult = await client.query(
        `SELECT COUNT(*) as count FROM caitem WHERE zid = $1`,
        [businessId],
      );
      const productCount = Number(productResult.rows[0]?.count ?? 0);

      // Get dealer count (customers with gcus = 'Dealer')
      const dealerResult = await client.query(
        `SELECT COUNT(*) as count FROM cacus_temp WHERE zid = $1 AND LOWER(xgcus) = 'dealer'`,
        [businessId],
      );
      const dealerCount = Number(dealerResult.rows[0]?.count ?? 0);

      // Get pending orders (Requested status)
      const pendingOrderResult = await client.query(
        `SELECT COUNT(*) as count FROM opord_temp WHERE zid = $1 AND LOWER(xstatus) = 'requested'`,
        [businessId],
      );
      const pendingOrders = Number(pendingOrderResult.rows[0]?.count ?? 0);

      // Get today's visits count
      const today = new Date().toISOString().split('T')[0];
      const visitResult = await client.query(
        `SELECT COUNT(*) as count FROM opvisit WHERE zid = $1 AND xdate = $2`,
        [businessId, today],
      );
      const todayVisits = Number(visitResult.rows[0]?.count ?? 0);

      return deps.json({
        customers: customerCount,
        orders: orderCount,
        orderTotal: orderTotal,
        deliveries: deliveryCount,
        products: productCount,
        dealers: dealerCount,
        pendingOrders: pendingOrders,
        todayVisits: todayVisits,
      });
    } finally {
      client.release();
    }
  }

  if (path === "/api/dashboard/sales" && req.method === "GET") {
    const businessId = Number(url.searchParams.get("businessId"));
    const period = url.searchParams.get("period") || "monthly";
    const email = url.searchParams.get("email") || "";
    if (Number.isNaN(businessId)) return deps.json({ error: "businessId required" }, 400);

    const client = await deps.pool.connect();
    try {
      const now = new Date();
      const currentMonth = now.getMonth() + 1; // 1-12
      const currentYear = now.getFullYear();

      let xempnum: string | null = null;
      if (email) {
        const empResult = await client.query(
          `SELECT xempnum FROM hrmst WHERE zid = $1 AND xemail = $2 LIMIT 1`,
          [businessId, email],
        );
        xempnum = empResult.rows[0]?.xempnum ?? null;
      }

      deps.logger.info("dashboard sales lookup", { businessId, email, xempnum });

      const targetEmpnums: string[] = xempnum ? await getMarketStructureEmpnums(client, businessId, xempnum) : [];

      deps.logger.info("dashboard market structure empnums", { businessId, xempnum, targetEmpnums });

      // Get targets from srtarget grouped by xcat
      let targetResult;
      if (targetEmpnums.length > 0) {
        const placeholders = targetEmpnums.map((_, i) => `$${i + 4}`).join(", ");
        targetResult = await client.query(
          `SELECT xcat, COALESCE(SUM(xqty), 0) as target FROM srtarget WHERE zid = $1 AND xper = $2 AND xyear = $3 AND xempnum IN (${placeholders}) GROUP BY xcat`,
          [businessId, currentMonth, currentYear, ...targetEmpnums],
        );
      } else {
        targetResult = await client.query(
          `SELECT xcat, COALESCE(SUM(xqty), 0) as target FROM srtarget WHERE zid = $1 AND xper = $2 AND xyear = $3 AND xempnum = $4 GROUP BY xcat`,
          [businessId, currentMonth, currentYear, xempnum || ''],
        );
      }

      deps.logger.info("dashboard srtarget result", { businessId, currentMonth, currentYear, targetEmpnums, rows: targetResult.rows });

      const targetMap = new Map<string, number>();
      for (const row of targetResult.rows) {
        targetMap.set(row.xcat, Number(row.target));
      }

      // Achievement from opord -> opidtview -> caitem (quantity-based, grouped by xcitem)
      // Filter opord.xempnum by the market-structure empnum list
      let achievementResult;
      if (targetEmpnums.length > 0) {
        const placeholders = targetEmpnums.map((_, i) => `$${i + 3}`).join(", ");
        if (period === "monthly") {
          const yearMonth = `${now.getFullYear()}-${String(now.getMonth() + 1).padStart(2, '0')}`;
          achievementResult = await client.query(
            `SELECT i.xcitem as category, COALESCE(SUM(v.xqty), 0) as achievement FROM opord o JOIN opidtview v ON o.xordernum = v.xordernum JOIN caitem i ON v.xitem = i.xitem WHERE o.zid = $1 AND TO_CHAR(o.xdate, 'YYYY-MM') = $2 AND o.xempnum IN (${placeholders}) GROUP BY i.xcitem`,
            [businessId, yearMonth, ...targetEmpnums],
          );
        } else {
          const currentYearForFY = now.getFullYear();
          const currentMonthForFY = now.getMonth(); // 0-11
          let fyStart, fyEnd;
          if (currentMonthForFY >= 6) {
            fyStart = `${currentYearForFY}-07-01`;
            fyEnd = `${currentYearForFY + 1}-06-30`;
          } else {
            fyStart = `${currentYearForFY - 1}-07-01`;
            fyEnd = `${currentYearForFY}-06-30`;
          }
          achievementResult = await client.query(
            `SELECT i.xcitem as category, COALESCE(SUM(v.xqty), 0) as achievement FROM opord o JOIN opidtview v ON o.xordernum = v.xordernum JOIN caitem i ON v.xitem = i.xitem WHERE o.zid = $1 AND o.xdate >= $2 AND o.xdate <= $3 AND o.xempnum IN (${targetEmpnums.map((_, i) => `$${i + 3}`).join(", ")}) GROUP BY i.xcitem`,
            [businessId, fyStart, fyEnd, ...targetEmpnums],
          );
        }
      } else if (xempnum) {
        if (period === "monthly") {
          const yearMonth = `${now.getFullYear()}-${String(now.getMonth() + 1).padStart(2, '0')}`;
          achievementResult = await client.query(
            `SELECT i.xcitem as category, COALESCE(SUM(v.xqty), 0) as achievement FROM opord o JOIN opidtview v ON o.xordernum = v.xordernum JOIN caitem i ON v.xitem = i.xitem WHERE o.zid = $1 AND TO_CHAR(o.xdate, 'YYYY-MM') = $2 AND o.xempnum = $3 GROUP BY i.xcitem`,
            [businessId, yearMonth, xempnum],
          );
        } else {
          const currentYearForFY = now.getFullYear();
          const currentMonthForFY = now.getMonth(); // 0-11
          let fyStart, fyEnd;
          if (currentMonthForFY >= 6) {
            fyStart = `${currentYearForFY}-07-01`;
            fyEnd = `${currentYearForFY + 1}-06-30`;
          } else {
            fyStart = `${currentYearForFY - 1}-07-01`;
            fyEnd = `${currentYearForFY}-06-30`;
          }
          achievementResult = await client.query(
            `SELECT i.xcitem as category, COALESCE(SUM(v.xqty), 0) as achievement FROM opord o JOIN opidtview v ON o.xordernum = v.xordernum JOIN caitem i ON v.xitem = i.xitem WHERE o.zid = $1 AND o.xdate >= $2 AND o.xdate <= $3 AND o.xempnum = $4 GROUP BY i.xcitem`,
            [businessId, fyStart, fyEnd, xempnum],
          );
        }
      } else {
        if (period === "monthly") {
          const yearMonth = `${now.getFullYear()}-${String(now.getMonth() + 1).padStart(2, '0')}`;
          achievementResult = await client.query(
            `SELECT i.xcitem as category, COALESCE(SUM(v.xqty), 0) as achievement FROM opord o JOIN opidtview v ON o.xordernum = v.xordernum JOIN caitem i ON v.xitem = i.xitem WHERE o.zid = $1 AND TO_CHAR(o.xdate, 'YYYY-MM') = $2 GROUP BY i.xcitem`,
            [businessId, yearMonth],
          );
        } else {
          const currentYearForFY = now.getFullYear();
          const currentMonthForFY = now.getMonth(); // 0-11
          let fyStart, fyEnd;
          if (currentMonthForFY >= 6) {
            fyStart = `${currentYearForFY}-07-01`;
            fyEnd = `${currentYearForFY + 1}-06-30`;
          } else {
            fyStart = `${currentYearForFY - 1}-07-01`;
            fyEnd = `${currentYearForFY}-06-30`;
          }
          achievementResult = await client.query(
            `SELECT i.xcitem as category, COALESCE(SUM(v.xqty), 0) as achievement FROM opord o JOIN opidtview v ON o.xordernum = v.xordernum JOIN caitem i ON v.xitem = i.xitem WHERE o.zid = $1 AND o.xdate >= $2 AND o.xdate <= $3 GROUP BY i.xcitem`,
            [businessId, fyStart, fyEnd],
          );
        }
      }

      deps.logger.info("dashboard achievement result", { businessId, targetEmpnums, xempnum, rows: achievementResult.rows });

      const achievementMap = new Map<string, number>();
      for (const row of achievementResult.rows) {
        achievementMap.set(row.category || 'Uncategorized', Number(row.achievement));
      }

      const salesData = Array.from(targetMap.entries()).map(([category, target]) => {
        const achievement = achievementMap.get(category) || 0;
        const percentage = target > 0 ? ((achievement / target) * 100).toFixed(2) : 0;
        return {
          category,
          target,
          achievement,
          percentage,
        };
      }).sort((a, b) => b.achievement - a.achievement);

      return deps.json({
        period: period,
        data: salesData,
      });
    } finally {
      client.release();
    }
  }

  if (path === "/api/dashboard/collections" && req.method === "GET") {
    const businessId = Number(url.searchParams.get("businessId"));
    const period = url.searchParams.get("period") || "monthly";
    if (Number.isNaN(businessId)) return deps.json({ error: "businessId required" }, 400);

    return deps.json({
      period: period,
      collectionTarget: 0,
      collection: 0,
      receivable: 0,
      reserve: 0,
      outstanding: 0,
    });
  }

  return null;
} 