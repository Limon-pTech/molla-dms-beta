import type { RouteDeps } from "./index.js";
import { getConfiguredZids } from "../utils/config.js";

export async function collection(deps: RouteDeps, req: Request, url: URL, path: string, startTime: number): Promise<Response | null> {
  const ALLOWED_ZIDS = getConfiguredZids();
  const FALLBACK_ZIDS = [650219, 650221];
  const effectiveZids = ALLOWED_ZIDS.length > 0 ? ALLOWED_ZIDS : FALLBACK_ZIDS;

  const ZID_NAME_MAP: Record<number, string> = {};
  if (effectiveZids.includes(650219)) ZID_NAME_MAP[650219] = "Salt";
  if (effectiveZids.includes(650221)) ZID_NAME_MAP[650221] = "Agro";

  if (path === "/api/collection/customers" && req.method === "GET") {
    const client = await deps.pool.connect();
    try {
      const r = await client.query(
        `SELECT DISTINCT xcus, xorg as name FROM cacus WHERE zid = ANY($1::int[]) AND xcus IS NOT NULL AND xcus::text <> '' AND xgcus = 'Dealer' ORDER BY xorg`,
        [effectiveZids],
      );
      return deps.json(
        r.rows.map((row) => ({
          xcus: row.xcus,
          name: row.name ?? '',
        }))
      );
    } finally {
      client.release();
    }
  }

  if (path === "/api/dealers" && req.method === "GET") {
    const businessId = Number(url.searchParams.get("businessId"));
    const zids = Number.isNaN(businessId) ? effectiveZids : Array.from(new Set([...effectiveZids, businessId]));
    const client = await deps.pool.connect();
    try {
      const r = await client.query(
        `SELECT DISTINCT xcus, xorg as name FROM cacus WHERE zid = ANY($1::int[]) AND xcus IS NOT NULL AND xcus::text <> '' AND xgcus = 'Dealer' ORDER BY xorg`,
        [zids],
      );
      return deps.json(
        r.rows.map((row) => ({
          xcus: row.xcus,
          name: row.name ?? '',
        }))
      );
    } finally {
      client.release();
    }
  }

  if (path === "/api/collection/banks" && req.method === "GET") {
    const client = await deps.pool.connect();
    try {
      const r = await client.query(
        `SELECT zid, xbankacc, xbank, xacc1 as xpayact, xbranch FROM cabank WHERE zid = ANY($1::int[]) AND xactive = '1' ORDER BY xbank`,
        [effectiveZids],
      );
      return deps.json(
        r.rows.map((row) => ({
          zid: row.zid,
          xbankacc: row.xbankacc,
          xbank: row.xbank,
          xpayact: row.xpayact,
          xbranch: row.xbranch ?? '',
        }))
      );
    } finally {
      client.release();
    }
  }

  if (path === "/api/collection/unpaid-invoices" && req.method === "GET") {
    const xcus = url.searchParams.get("xcus");
    if (!xcus) return deps.json({ error: "xcus required" }, 400);

    const client = await deps.pool.connect();
    try {
      const invoicesRes = await client.query(
        `SELECT i.zid, i.xinvnum, i.xdate, i.xstatus, i.xordernum,
                COALESCE((SELECT SUM(dt.xtotamt) FROM saopinvdt dt WHERE dt.xinvnum = i.xinvnum AND dt.zid = i.zid), 0) as invoice_amount
         FROM saopinv i
         WHERE i.xcus = $1 AND i.zid = ANY($2::int[])
         ORDER BY i.xdate ASC, i.xinvnum ASC`,
        [xcus, effectiveZids],
      );

      const paymentsRes = await client.query(
        `SELECT zid, COALESCE(SUM(xprime), 0) as total_paid
         FROM opcusrec
         WHERE xcus = $1 AND zid = ANY($2::int[]) AND xstatus IN ('Submitted', 'Confirmed')
         GROUP BY zid`,
        [xcus, effectiveZids],
      );

      const paymentsMap = new Map<number, number>();
      paymentsRes.rows.forEach((row) => {
        paymentsMap.set(Number(row.zid), Number(row.total_paid));
      });

      const unpaidInvoices: any[] = [];
      const invoicesByZid: Record<number, any[]> = {};
      effectiveZids.forEach((zid) => { invoicesByZid[zid] = []; });

      invoicesRes.rows.forEach((row) => {
        const zid = Number(row.zid);
        if (invoicesByZid[zid]) {
          invoicesByZid[zid].push({
            xinvnum: row.xinvnum,
            xdate: row.xdate instanceof Date ? row.xdate.toISOString().split("T")[0] : row.xdate,
            xstatus: row.xstatus,
            xordernum: row.xordernum,
            invoice_amount: Number(row.invoice_amount),
            unpaid_amount: Number(row.invoice_amount),
          });
        }
      });

      effectiveZids.forEach((zid) => {
        let paidRemaining = paymentsMap.get(zid) || 0;
        const list = invoicesByZid[zid];
        list.forEach((inv) => {
          const allocated = Math.min(paidRemaining, inv.invoice_amount);
          paidRemaining -= allocated;
          inv.unpaid_amount = inv.invoice_amount - allocated;
          if (inv.unpaid_amount > 0.005) {
            unpaidInvoices.push({
              zid,
              businessName: ZID_NAME_MAP[zid] ?? `Org-${zid}`,
              xinvnum: inv.xinvnum,
              xdate: inv.xdate,
              xstatus: inv.xstatus,
              xordernum: inv.xordernum,
              invoice_amount: inv.invoice_amount,
              unpaid_amount: inv.unpaid_amount,
            });
          }
        });
      });

      return deps.json(unpaidInvoices);
    } finally {
      client.release();
    }
  }

  if (path === "/api/collection/submit" && req.method === "POST") {
    const body = await deps.readJson(req);
    const { xcus, xdate, xtype, xbank, xbranch, xcheque, xinfo, xemail, collections } = body;
    if (!xcus || !xdate || !xtype || !Array.isArray(collections) || collections.length === 0) {
      return deps.json({ error: "missing fields" }, 400);
    }

    const client = await deps.pool.connect();
    try {
      await client.query("BEGIN");

      const emailStr = (xemail ?? '').toString();

      let xsrid: string | null = null;
      const zidsToSearch = Array.from(new Set([650219, 650221, ...effectiveZids]));
      for (const zid of zidsToSearch) {
        const empRes = await client.query(
          `SELECT xempnum FROM hrmst WHERE zid = $1 AND xemail = $2 LIMIT 1`,
          [zid, emailStr],
        );
        if (empRes.rows[0]?.xempnum) {
          xsrid = empRes.rows[0].xempnum;
          break;
        }
      }

      const createdReceipts = [];

      for (const col of collections as { zid: number; amount: number; markedInvoices: string[] }[]) {
        const zid = Number(col.zid);
        const amount = Number(col.amount);
        if (amount <= 0) continue;

        const recResult = await client.query(
          `SELECT COALESCE(MAX(CAST(SUBSTRING(xrecnum FROM '[0-9]+$') AS INTEGER)), 0) + 1 as next_num FROM opcusrec WHERE zid = $1 AND xrecnum LIKE 'REC-%'`,
          [zid],
        );
        const nextNum = (recResult.rows[0] as { next_num: number }).next_num;
        const xrecnum = `REC-${String(nextNum).padStart(6, '0')}`;

        let xpayact = "210900";
        if (xtype === "Bank") {
          const bankQuery = await client.query(
            `SELECT xacc1 FROM cabank WHERE zid = $1 AND xbankacc = $2 LIMIT 1`,
            [zid, xbank],
          );
          if (bankQuery.rows.length > 0) {
            xpayact = bankQuery.rows[0].xacc1 ?? "114200";
          } else {
            xpayact = "114200";
          }
        }

        const invoiceDetails = col.markedInvoices && col.markedInvoices.length > 0
          ? `Paid Invoices: ${col.markedInvoices.join(", ")}`
          : "";
        const combinedInfo = [invoiceDetails, xinfo].filter(Boolean).join(". ");

        await client.query(
          `INSERT INTO opcusrec (
            xrecnum, xdate, xtype, xcus, xordernum, xtypepay, xbank, xpayact,
            xprime, xbranch, xcheque, xinfo, xemail2, xdateapp, xempnum, xincharge,
            xlevel5, xlevel4, xlevel3, xlevel2, xcur, xexch, xstatus, xdatecon,
            xvoucher, xemail, xemail1, ztime, zid
          ) values (
            $1, $2, $3, $4, '', '', $5, $6, $7, $8, $9, $10, '',
            '2999-12-31', $13, '', '', '', '', '', 'BDT', 1.0, 'Submitted', $2, '', $11, '',
            CURRENT_TIMESTAMP, $12
          )`,
          [
            xrecnum,
            xdate,
            xtype,
            xcus,
            xtype === "Bank" ? xbank : "",
            xpayact,
            amount.toString(),
            xtype === "Bank" ? (xbranch ?? "") : "",
            xtype === "Bank" ? (xcheque ?? "") : "",
            combinedInfo,
            xemail ?? "",
            zid,
            xsrid ?? '',
          ],
        );

        createdReceipts.push({ zid, xrecnum, amount });
      }

      await client.query("COMMIT");
      deps.logger.info("Collection entries submitted", { xcus, receipts: createdReceipts });
      return deps.json({ ok: true, receipts: createdReceipts });
    } catch (e) {
      await client.query("ROLLBACK");
      deps.logger.error("Failed to submit collection", { error: deps.errMessage(e), xcus });
      throw e;
    } finally {
      client.release();
    }
  }

  if (path === "/api/dealer-collection/submit" && req.method === "POST") {
    const body = await deps.readJson(req);
    const {
      xdate,
      xtype,
      xcus,
      xbank,
      xpayact,
      xprime,
      xinfo,
      xemail,
      zid,
      xrecfrom,
      xstatus,
      xcur,
      xexch,
      xdatecon,
      xdateapp,
    } = body;
    if (!xdate || !xtype || !xcus || !zid || xprime == null) {
      return deps.json({ error: "missing required fields" }, 400);
    }

    const client = await deps.pool.connect();
    try {
      await client.query("BEGIN");

      const emailStr = (xemail ?? '').toString();

      let xsrid: string | null = null;
      const zidsToSearch = Array.from(new Set([650219, 650221, ...effectiveZids]));
      for (const searchZid of zidsToSearch) {
        const empRes = await client.query(
          `SELECT xempnum FROM hrmst WHERE zid = $1 AND xemail = $2 LIMIT 1`,
          [searchZid, emailStr],
        );
        if (empRes.rows[0]?.xempnum) {
          xsrid = empRes.rows[0].xempnum;
          break;
        }
      }

      const recResult = await client.query(
        `SELECT COALESCE(MAX(CAST(SUBSTRING(xrecnum FROM '[0-9]+$') AS INTEGER)), 0) + 1 as next_num FROM opcusrec WHERE zid = $1 AND xrecnum LIKE 'REC-%'`,
        [Number(zid)],
      );
      const nextNum = (recResult.rows[0] as { next_num: number }).next_num;
      const xrecnum = `REC-${String(nextNum).padStart(6, '0')}`;

      await client.query(
        `INSERT INTO opcusrec (
          xrecnum, xdate, xtype, xcus, xordernum, xtypepay, xbank, xpayact,
          xprime, xbranch, xcheque, xinfo, xemail2, xdateapp, xempnum, xincharge,
          xlevel5, xlevel4, xlevel3, xlevel2, xcur, xexch, xstatus, xdatecon,
          xvoucher, xemail, xemail1, ztime, zid, xrecfrom
        ) values (
          $1, $2, $3, $4, '', '', $5, $6, $7, '', '', $8, '', $9, $10, '',
          '', '', '', '', $11, $12, $13, $14, '', $15, '', CURRENT_TIMESTAMP, $16, $17
        )`,
        [
          xrecnum,
          xdate,
          xtype,
          xcus,
          xtype === "Bank" ? (xbank ?? "") : "",
          xpayact ?? "210900",
          xprime.toString(),
          xinfo ?? "",
          xdateapp ?? "2999-12-31",
          xsrid ?? '',
          xcur ?? "BDT",
          xexch ?? 1.0,
          xstatus ?? "Submitted",
          xdatecon ?? xdate,
          xemail ?? "support@progenytech.com",
          Number(zid),
          xrecfrom ?? "Mobile App",
        ],
      );

      await client.query("COMMIT");
      deps.logger.info("Dealer collection submitted", { xrecnum, xcus, zid, xtype, xprime });
      return deps.json({ ok: true, xrecnum });
    } catch (e) {
      await client.query("ROLLBACK");
      deps.logger.error("Failed to submit dealer collection", { error: deps.errMessage(e), xcus });
      throw e;
    } finally {
      client.release();
    }
  }

  if (path === "/api/dealer-collection/list" && req.method === "GET") {
    const zidParam = url.searchParams.get("zid");
    const client = await deps.pool.connect();
    try {
      const zidClause = zidParam ? "AND r.zid = $1" : "";
      const params = zidParam ? [Number(zidParam)] : [];
      const r = await client.query(
        `SELECT r.xrecnum, r.xdate, r.xtype, r.xcus, r.xbank, r.xpayact, r.xprime, r.xstatus, r.zid, r.ztime,
                c.xorg as customer_name
         FROM opcusrec r
         LEFT JOIN cacus c ON r.xcus = c.xcus AND r.zid = c.zid
         WHERE r.xrecfrom = 'Mobile App' ${zidClause}
         ORDER BY r.ztime DESC
         LIMIT 200`,
        params,
      );
      return deps.json(
        r.rows.map((row) => ({
          xrecnum: row.xrecnum,
          xdate: row.xdate instanceof Date ? row.xdate.toISOString().split("T")[0] : row.xdate,
          xtype: row.xtype,
          xcus: row.xcus,
          customer_name: row.customer_name ?? '',
          xbank: row.xbank ?? '',
          xpayact: row.xpayact ?? '',
          xprime: Number(row.xprime),
          xstatus: row.xstatus ?? '',
          zid: Number(row.zid),
          ztime: row.ztime instanceof Date ? row.ztime.toISOString() : row.ztime,
        }))
      );
    } finally {
      client.release();
    }
  }

  if (path === "/api/dealer-collection/detail" && req.method === "GET") {
    const zidParam = url.searchParams.get("zid");
    const xrecnum = url.searchParams.get("xrecnum");
    if (!zidParam || !xrecnum) {
      return deps.json({ error: "zid and xrecnum required" }, 400);
    }

    const client = await deps.pool.connect();
    try {
      const r = await client.query(
        `SELECT r.xrecnum, r.xdate, r.xtype, r.xcus, r.xbank, r.xpayact,
                r.xprime, r.xstatus, r.zid, r.xinfo, r.xcur, r.xexch,
                r.xdatecon, r.xrecfrom, r.ztime,
                c.xorg as customer_name
         FROM opcusrec r
         LEFT JOIN cacus c ON r.xcus = c.xcus AND r.zid = c.zid
         WHERE r.zid = $1 AND r.xrecnum = $2
         LIMIT 1`,
        [Number(zidParam), xrecnum],
      );
      if (r.rows.length === 0) {
        return deps.json([]);
      }
      const row = r.rows[0];
      return deps.json({
        xrecnum: row.xrecnum,
        xdate: row.xdate instanceof Date ? row.xdate.toISOString().split("T")[0] : row.xdate,
        xtype: row.xtype,
        xcus: row.xcus,
        customer_name: row.customer_name ?? '',
        xbank: row.xbank ?? '',
        xpayact: row.xpayact ?? '',
        xprime: Number(row.xprime) || 0,
        xstatus: row.xstatus ?? '',
        zid: Number(row.zid),
        xinfo: row.xinfo ?? '',
        xcur: row.xcur ?? 'BDT',
        xexch: Number(row.xexch) || 1,
        xdatecon: row.xdatecon instanceof Date ? row.xdatecon.toISOString().split("T")[0] : row.xdatecon,
        xrecfrom: row.xrecfrom ?? '',
        ztime: row.ztime instanceof Date ? row.ztime.toISOString() : row.ztime,
      });
    } finally {
      client.release();
    }
  }

  if (path === "/api/dealer-stock-status" && req.method === "GET") {
    const businessId = Number(url.searchParams.get("businessId"));
    const xwh = url.searchParams.get("xwh");
    const xitemFrom = (url.searchParams.get("xitemFrom") ?? "0").trim();
    const xitemTo = (url.searchParams.get("xitemTo") ?? "ZZZZ").trim();
    if (Number.isNaN(businessId) || !xwh) {
      return deps.json({ error: "businessId and xwh required" }, 400);
    }

    const zids = Array.from(new Set([...effectiveZids, businessId]));
    const client = await deps.pool.connect();
    try {
      const r = await client.query(
        `SELECT xwh, xorg, xitem, xdesc, xqtyalc as xqtyavail, xunitalt, conv_qty, xunitstk FROM (
           SELECT zid, xwh, xorg, xitem, xdesc, xqtyalc, xunitalt, conv_qty, xunitstk FROM (
             SELECT zid, xwh, xorg, xitem, xdesc, xqtyalc, xunitalt, conv_qty, xunitstk FROM (
               SELECT zid, xwh, xorg, xitem, MAX(xloc) as xloc, SUM(xqty) as xqty, SUM(xqtyalc) as xqtyalc, SUM(xval) as xval, MAX(xdesc) as xdesc, MAX(xstdprice) as xstdprice, ROUND(SUM(xqty)*MAX(xstdprice),2) as xsummrp, MAX(xconv) as xconv, ROUND(SUM(xqty)/MAX(xconv),2) as conv_qty, xunitstk, xunitalt FROM (
                 SELECT im.zid, im.xwh, cu.xorg, im.xitem, im.xitemext, im.xbatch, MAX(im.xloc) as xloc, SUM(im.xqty*im.xsign) as xqty, (SUM(im.xqty*im.xsign)+CASE WHEN im.xsign=-1 THEN SUM(im.xqtyalc*im.xsign) ELSE 0 END) as xqtyalc, SUM(im.xval*im.xsign) as xval, MAX(c.xdesc) as xdesc, MAX(xstdprice) as xstdprice, MAX(c.xconv) as xconv, c.xunitstk, c.xunitalt
                 FROM imtrncus im
                 LEFT JOIN caitem c ON im.zid=c.zid AND im.xitem=c.xitem
                 LEFT JOIN cacus cu ON im.zid = cu.zid AND im.xwh = cu.xcus
                 WHERE im.zid = ANY($1::int[])
                 GROUP BY im.zid, im.xwh, cu.xorg, im.xitem, im.xitemext, im.xbatch, im.xsign, c.xunitstk, c.xunitalt
               ) tbl
               WHERE zid = $2 AND xitem >= $3 AND xitem <= $4 AND xwh = $5
               GROUP BY zid, xwh, xorg, xitem, xitemext, xunitstk, xunitalt
             ) tx
             WHERE zid = $2
             LIMIT 50
           ) q
         ) final`,
        [zids, businessId, xitemFrom, xitemTo, xwh],
      );
      return deps.json(
        r.rows.map((row) => ({
          xwh: row.xwh,
          xorg: row.xorg,
          xitem: row.xitem,
          xdesc: row.xdesc ?? '',
          xqtyavail: Number(row.xqtyavail) || 0,
          xunitalt: row.xunitalt ?? '',
          conv_qty: Number(row.conv_qty) || 0,
          xunitstk: row.xunitstk ?? '',
        }))
      );
    } finally {
      client.release();
    }
  }

  return null;
}

