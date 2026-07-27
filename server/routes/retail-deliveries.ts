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

export async function retailDeliveries(deps: RouteDeps, req: Request, url: URL, path: string, startTime: number): Promise<Response | null> {
  if (path === "/api/retail-deliveries" && req.method === "GET") {
    const businessId = Number(url.searchParams.get("businessId"));
    if (Number.isNaN(businessId)) return deps.json({ error: "businessId required" }, 400);
    const client = await deps.pool.connect();
    try {
      const columns = await getTableColumns(client, "opcounter");
      const idColumn = pickFirstExisting(columns, ["xordernum", "xcounternum", "xcounter", "xtransnum", "xvoucher", "xdocnum", "xnumber", "xrow"]);
      const cusColumn = pickFirstExisting(columns, ["xcus", "xcuscode"]);
      const dateColumn = pickFirstExisting(columns, ["xdate", "ztime"]);
      const statusColumn = pickFirstExisting(columns, ["xstatus", "zactive"]);
      const amountColumn = pickFirstExisting(columns, ["xamount", "xtotamt", "xlineamt"]);

      if (!idColumn || !cusColumn) return deps.json([]);
      if (!columns.has("zid")) return deps.json([]);

      const dtColumns = await getTableColumns(client, "opcounterdt");
      const dtIdColumn = pickFirstExisting(dtColumns, ["xcounternum", "xcounter", "xordernum", "xtransnum", "xvoucher", "xdocnum", "xnumber", "xrow"]);
      const dtTotalColumn = pickFirstExisting(dtColumns, ["xtotamt", "xlineamt", "xamount", "xamt", "xval"]);
      const dtQtyColumn = pickFirstExisting(dtColumns, ["xqty"]);
      const dtRateColumn = pickFirstExisting(dtColumns, ["xrate", "xprice"]);
      const dtHasZid = dtColumns.has("zid");

      const selectDate = dateColumn ? `c.${dateColumn} as xdate` : "NULL as xdate";
      const selectStatus = statusColumn ? `c.${statusColumn} as xstatus` : "'' as xstatus";
      const selectStr01 = columns.has("xstr01") ? `c.xstr01 as xstr01` : "'' as xstr01";
      const dtWhere = dtHasZid
        ? `dt.zid = c.zid AND dt.${dtIdColumn} = c.${idColumn}`
        : `dt.${dtIdColumn} = c.${idColumn}`;
      let selectAmount = "0 as total_amount";
      if (dtIdColumn && dtTotalColumn) {
        if (dtQtyColumn && dtRateColumn) {
          selectAmount = `COALESCE(NULLIF((SELECT SUM(dt.${dtTotalColumn}) FROM opcounterdt dt WHERE ${dtWhere}), 0), (SELECT SUM(dt.${dtQtyColumn} * dt.${dtRateColumn}) FROM opcounterdt dt WHERE ${dtWhere}), 0) as total_amount`;
        } else {
          selectAmount = `COALESCE((SELECT SUM(dt.${dtTotalColumn}) FROM opcounterdt dt WHERE ${dtWhere}), 0) as total_amount`;
        }
      } else if (amountColumn) {
        selectAmount = `c.${amountColumn} as total_amount`;
      }

      const r = await client.query(
        `SELECT c.zid, c.${idColumn} as xcounternum, c.${cusColumn} as xcus, cu.xorg as customer_name, ${selectDate}, ${selectStatus}, ${selectStr01}, ${selectAmount} FROM opcounter c LEFT JOIN cacus cu ON c.zid = cu.zid AND c.${cusColumn} = cu.xcus WHERE c.zid = $1 ORDER BY ${dateColumn ? `c.${dateColumn}` : "c.zid"} DESC`,
        [businessId],
      );
      return deps.json(
        r.rows.map((row) => ({
          zid: row.zid,
          xcounternum: row.xcounternum,
          xcus: row.xcus,
          customer_name: row.customer_name ?? '',
          xdate: row.xdate instanceof Date ? row.xdate.toISOString().split('T')[0] : row.xdate,
          xstatus: row.xstatus ?? '',
          xstr01: row.xstr01 ?? '',
          total_amount: row.total_amount,
        })),
      );
    } finally {
      client.release();
    }
  }

  if (path === "/api/retail-deliveries/detail" && req.method === "GET") {
    const businessId = Number(url.searchParams.get("businessId"));
    const xcounternum = url.searchParams.get("xcounternum");
    if (Number.isNaN(businessId)) return deps.json({ error: "businessId required" }, 400);
    if (!xcounternum) return deps.json({ error: "xcounternum required" }, 400);
    const client = await deps.pool.connect();
    try {
      const dtColumns = await getTableColumns(client, "opcounterdt");
      const headerRefColumn = pickFirstExisting(dtColumns, ["xcounternum", "xcounter", "xordernum", "xtransnum", "xvoucher", "xdocnum", "xnumber", "xrow"]);
      const itemColumn = pickFirstExisting(dtColumns, ["xitem"]);
      const qtyColumn = pickFirstExisting(dtColumns, ["xqty"]);
      const rateColumn = pickFirstExisting(dtColumns, ["xrate", "xprice"]);
      const totalColumn = pickFirstExisting(dtColumns, ["xtotamt", "xlineamt", "xamount", "xamt", "xval"]);
      const rowColumn = pickFirstExisting(dtColumns, ["xroword", "xrow", "row"]);
      const whColumn = pickFirstExisting(dtColumns, ["xwh", "wh"]);

      if (!headerRefColumn || !itemColumn) {
        return deps.json([]);
      }

      const itemColumns = await getTableColumns(client, "caitem");
      const descColumn = pickFirstExisting(itemColumns, ["xdesc", "xlongdesc", "description"]);
      const unitColumn = pickFirstExisting(itemColumns, ["xunitalt", "xunitstk", "xunit", "unit"]);

      const selectDesc = descColumn ? `i.${descColumn} as xdesc` : "'' as xdesc";
      const selectUnit = unitColumn ? `i.${unitColumn} as xunitsel` : "'' as xunitsel";
      const selectQty = qtyColumn ? `d.${qtyColumn} as xqty` : "0 as xqty";
      const selectRate = rateColumn ? `d.${rateColumn} as xrate` : "0 as xrate";
      const selectTotal = totalColumn ? `d.${totalColumn} as xtotamt` : "0 as xtotamt";
      const selectRow = rowColumn ? `d.${rowColumn} as xrow` : "0 as xrow";
      const selectWh = whColumn ? `d.${whColumn} as xwh` : "'' as xwh";

      const hasZidDt = dtColumns.has("zid");
      const q = hasZidDt
        ? `SELECT d.${headerRefColumn} as xcounternum, d.${itemColumn} as xitem, ${selectQty}, ${selectRate}, ${selectTotal}, ${selectDesc}, ${selectUnit}, ${selectRow}, ${selectWh} FROM opcounterdt d LEFT JOIN caitem i ON d.zid = i.zid AND d.${itemColumn} = i.xitem WHERE d.zid = $1 AND d.${headerRefColumn} = $2 ORDER BY d.${itemColumn}`
        : `SELECT d.${headerRefColumn} as xcounternum, d.${itemColumn} as xitem, ${selectQty}, ${selectRate}, ${selectTotal}, ${selectDesc}, ${selectUnit}, ${selectRow}, ${selectWh} FROM opcounterdt d LEFT JOIN caitem i ON d.${itemColumn} = i.xitem WHERE d.${headerRefColumn} = $1 ORDER BY d.${itemColumn}`;
      const params = hasZidDt ? [businessId, xcounternum] : [xcounternum];
      const r = await client.query(q, params);

      return deps.json(
        r.rows.map((row) => ({
          xcounternum: row.xcounternum,
          xrow: row.xrow,
          xitem: row.xitem,
          xwh: row.xwh,
          xqty: row.xqty,
          xrate: row.xrate,
          xtotamt: row.xtotamt,
          xdesc: row.xdesc ?? '',
          xunitsel: row.xunitsel ?? '',
        })),
      );
    } finally {
      client.release();
    }
  }

  if (path === "/api/retail-deliveries/allocate" && req.method === "POST") {
    const body = await deps.readJson(req);
    const { businessId, xwh, xitem, qty, value, xdocnum, xdocrow, xparty } = body;
    if (businessId == null || !xwh || !xitem || qty == null || value == null || !xdocnum || xdocrow == null || !xparty) {
      return deps.json({ error: "missing fields" }, 400);
    }

    const client = await deps.pool.connect();
    try {
      const q = `Insert into imtrncus (ztime, zid, xwh, xitem, xitemext, xbatch, xdate, xyear, xper, xsign, xqty, xqtyalc, xqtyalt, xval, xdoctype, xdocnum, xdocrow, xparty, xloc, xtypedim, xstr07) values (CURRENT_TIMESTAMP, $1, $2, $3, '', '', CURRENT_DATE, EXTRACT(YEAR FROM CURRENT_DATE), EXTRACT(MONTH FROM CURRENT_DATE), -1, 0, $4, 0, $5, 'Retail Sales', $6, $7, $8, '', 'Extension', '') ON CONFLICT (zid, xitem, xitemext, xbatch, xsign, xdoctype, xdocnum, xdocrow) DO NOTHING`;
      await client.query(q, [businessId, xwh, xitem, qty, value, xdocnum, xdocrow, xparty]);

      deps.logger.info("Stock allocated", { businessId, xdocnum, xitem, qty });
      return deps.json({ ok: true });
    } catch (e) {
      deps.logger.error("Failed to allocate stock", { error: deps.errMessage(e), businessId, xdocnum });
      throw e;
    } finally {
      client.release();
    }
  }

  if (path === "/api/retail-deliveries/pick-all" && req.method === "POST") {
    const body = await deps.readJson(req);
    const { businessId, xcounternum, xparty, items } = body;
    if (businessId == null || !xcounternum || !xparty || !Array.isArray(items)) {
      return deps.json({ error: "missing fields" }, 400);
    }

    const client = await deps.pool.connect();
    try {
      await client.query("BEGIN");
      for (const item of items) {
        const { xwh, xitem, qty } = item;
        const qStock = `select qtystk from (select zid, sum(xqty*xsign) as qtystk from (select *, case when xsign=-1 then xqtyalc else 0 end as xqtyalcnew from imtrncus where zid=$1) t where zid = $1 and xwh=$2 and xitem=$3 and xitemext='' and xbatch='' group by zid) tbl`;
        const rStock = await client.query(qStock, [businessId, xwh, xitem]);
        const stock = rStock.rows.length > 0 ? Number(rStock.rows[0].qtystk) : 0;
        if (stock < qty) {
          await client.query("ROLLBACK");
          return deps.json({ error: `Insufficient stock for item ${xitem}. Available: ${stock}, Required: ${qty}` }, 400);
        }
      }
      for (const item of items) {
        const { xwh, xitem, qty, value, xdocrow } = item;
        const qAlloc = `Insert into imtrncus (ztime, zid, xwh, xitem, xitemext, xbatch, xdate, xyear, xper, xsign, xqty, xqtyalc, xqtyalt, xval, xdoctype, xdocnum, xdocrow, xparty, xloc, xtypedim, xstr07) values (CURRENT_TIMESTAMP, $1, $2, $3, '', '', CURRENT_DATE, EXTRACT(YEAR FROM CURRENT_DATE), EXTRACT(MONTH FROM CURRENT_DATE), -1, 0, $4, 0, $5, 'Retail Sales', $6, $7, $8, '', 'Extension', '') ON CONFLICT (zid, xitem, xitemext, xbatch, xsign, xdoctype, xdocnum, xdocrow) DO NOTHING`;
        await client.query(qAlloc, [businessId, xwh, xitem, qty, value, xcounternum, xdocrow, xparty]);
      }

      const columns = await getTableColumns(client, "opcounter");
      const idColumn = pickFirstExisting(columns, ["xordernum", "xcounternum", "xcounter", "xtransnum", "xvoucher", "xdocnum", "xnumber", "xrow"]);
      if (idColumn) {
        const hasZid = columns.has("zid");
        const setParts: string[] = [];
        if (columns.has("xstr01")) setParts.push("xstr01 = 'Picked'");
        if (columns.has("xstatus")) setParts.push("xstatus = ''");
        setParts.push("zutime = CURRENT_TIMESTAMP");
        const qUpdate = hasZid
          ? `UPDATE opcounter SET ${setParts.join(", ")} WHERE zid = $1 AND ${idColumn} = $2`
          : `UPDATE opcounter SET ${setParts.join(", ")} WHERE ${idColumn} = $1`;
        const params = hasZid ? [businessId, xcounternum] : [xcounternum];
        await client.query(qUpdate, params);
      }

      await client.query("COMMIT");
      deps.logger.info("Pick all successful", { businessId, xcounternum });
      return deps.json({ ok: true });
    } catch (e) {
      await client.query("ROLLBACK");
      deps.logger.error("Failed to pick all", { error: deps.errMessage(e), businessId, xcounternum });
      throw e;
    } finally {
      client.release();
    }
  }

  if (path === "/api/retail-deliveries/confirm" && req.method === "POST") {
    const body = await deps.readJson(req);
    const { businessId, xcounternum, xwh } = body;
    if (businessId == null || !xcounternum) {
      return deps.json({ error: "missing fields" }, 400);
    }

    const client = await deps.pool.connect();
    try {
      await client.query("BEGIN");

      const columns = await getTableColumns(client, "opcounter");
      const idColumn = pickFirstExisting(columns, ["xordernum", "xcounternum", "xcounter", "xtransnum", "xvoucher", "xdocnum", "xnumber", "xrow"]);
      if (idColumn) {
        const hasZid = columns.has("zid");
        const setParts: string[] = [];
        if (columns.has("xstr01")) setParts.push("xstr01 = 'Confirmed'");
        if (columns.has("xstatus")) setParts.push("xstatus = ''");
        setParts.push("zutime = CURRENT_TIMESTAMP");
        const qUpdate = hasZid
          ? `UPDATE opcounter SET ${setParts.join(", ")} WHERE zid = $1 AND ${idColumn} = $2`
          : `UPDATE opcounter SET ${setParts.join(", ")} WHERE ${idColumn} = $1`;
        const params = hasZid ? [businessId, xcounternum] : [xcounternum];
        await client.query(qUpdate, params);
      }

      if (xwh) {
        await client.query(
          `UPDATE imtrncus SET xqty = xqtyalc, xqtyalc = 0 WHERE zid = $1 AND xwh = $2 AND xdoctype = 'Retail Sales' AND xdocnum = $3`,
          [businessId, xwh, xcounternum],
        );
      } else {
        await client.query(
          `UPDATE imtrncus SET xqty = xqtyalc, xqtyalc = 0 WHERE zid = $1 AND xdoctype = 'Retail Sales' AND xdocnum = $2`,
          [businessId, xcounternum],
        );
      }

      await client.query("COMMIT");
      deps.logger.info("Retail delivery confirmed", { businessId, xcounternum });
      return deps.json({ ok: true });
    } catch (e) {
      await client.query("ROLLBACK");
      deps.logger.error("Failed to confirm retail delivery", { error: deps.errMessage(e), businessId, xcounternum });
      throw e;
    } finally {
      client.release();
    }
  }

  if (path === "/api/retail-deliveries/invoice" && req.method === "POST") {
    const body = await deps.readJson(req);
    const { businessId, xcounternum, xcus } = body;
    if (businessId == null || !xcounternum || !xcus) {
      return deps.json({ error: "businessId, xcounternum, xcus required" }, 400);
    }

    const client = await deps.pool.connect();
    try {
      await client.query("BEGIN");

      const invResult = await client.query(
        `SELECT COALESCE(MAX(CAST(SUBSTRING(xinvnum FROM 5) AS INTEGER)), 0) + 1 as next_num FROM saopinv WHERE zid = $1 AND xinvnum LIKE 'SINV%'`,
        [businessId],
      );
      const nextNum = (invResult.rows[0] as { next_num: number }).next_num;
      const xinvnum = `SINV${String(nextNum).padStart(6, '0')}`;

      const dtColumns = await getTableColumns(client, "opcounterdt");
      const headerRefColumn = pickFirstExisting(dtColumns, ["xcounternum", "xcounter", "xordernum", "xtransnum", "xvoucher", "xdocnum", "xnumber", "xrow"]);
      const itemColumn = pickFirstExisting(dtColumns, ["xitem"]);
      const qtyColumn = pickFirstExisting(dtColumns, ["xqty"]);
      const rateColumn = pickFirstExisting(dtColumns, ["xrate", "xprice"]);
      const totalColumn = pickFirstExisting(dtColumns, ["xtotamt", "xlineamt", "xamount", "xamt", "xval"]);
      const rowColumn = pickFirstExisting(dtColumns, ["xroword", "xrow", "row"]);

      if (!headerRefColumn || !itemColumn) {
        await client.query("ROLLBACK");
        return deps.json({ error: "opcounterdt schema missing required columns" }, 400);
      }

      const hasZidDt = dtColumns.has("zid");
      const dtQuery = hasZidDt
        ? `SELECT d.${itemColumn} as xitem, ${qtyColumn ? `d.${qtyColumn}` : "0"} as xqty, ${rateColumn ? `d.${rateColumn}` : "0"} as xrate, ${totalColumn ? `d.${totalColumn}` : "0"} as xtotamt, ${rowColumn ? `d.${rowColumn}` : "0"} as xrow FROM opcounterdt d WHERE d.zid = $1 AND d.${headerRefColumn} = $2`
        : `SELECT d.${itemColumn} as xitem, ${qtyColumn ? `d.${qtyColumn}` : "0"} as xqty, ${rateColumn ? `d.${rateColumn}` : "0"} as xrate, ${totalColumn ? `d.${totalColumn}` : "0"} as xtotamt, ${rowColumn ? `d.${rowColumn}` : "0"} as xrow FROM opcounterdt d WHERE d.${headerRefColumn} = $1`;
      const dtParams = hasZidDt ? [businessId, xcounternum] : [xcounternum];
      const dtRes = await client.query(dtQuery, dtParams);

      if (dtRes.rows.length === 0) {
        await client.query("ROLLBACK");
        return deps.json({ error: "no line items found for order" }, 400);
      }

      await client.query(
        `INSERT INTO saopinv (ztime, zid, xcus, xinvnum, xordernum, xdate, xcusret, xdatenext, xdateeff, xdateexp, xstatus, xemail, xstr03, xstr04, xstr05, xint01, xint02, xint03, xint04, xint05, xvalue01, xvalue02, xvalue03, xvalue04, xvalue05, xapprovedby, xdateapd) VALUES (CURRENT_TIMESTAMP, $1, $2, $3, $4, CURRENT_DATE, '', '2999-12-31', '2999-12-31', '2999-12-31', 'Empty', '', '', '', '', 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, '', '2999-12-31')`,
        [businessId, xcus, xinvnum, xcounternum],
      );

      let rowNum = 1;
      for (const row of dtRes.rows) {
        const xitem = row.xitem?.toString() ?? '';
        const xqty = Number(row.xqty) || 0;
        const xrate = Number(row.xrate) || 0;
        const xlineamt = xqty * xrate;
        const xtotaftdisc = xlineamt;
        const xtaxrate = 0;
        const xtaxamt = 0;

        await client.query(
          `INSERT INTO saopinvdt (ztime, zid, xcus, xinvnum, xordernum, xrowinv, xdate, xcusret, xname, xjob, xitem, xqty, xrate, xlineamt, xdiscamt, xtotaftdisc, xtaxrate, xtaxamt, xtotamt, xdatenext, xdateeff, xdateexp, xstatus, xemail, xstr03, xstr04, xstr05, xint01, xint02, xint03, xint04, xint05, xvalue01, xvalue02, xvalue03, xvalue04, xvalue05, xapprovedby, xdateapd) VALUES (CURRENT_TIMESTAMP, $1, $2, $3, $4, $5, CURRENT_DATE, '', 'Counter Sale Parts', 'Counter Sales', $6, $7, $8, $9, 0, $10, $11, $12, $13, '2999-12-31', '2999-12-31', '2999-12-31', '', '', '', '', '', 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, '', '2999-12-31')`,
          [businessId, xcus, xinvnum, xcounternum, rowNum++, xitem, xqty, xrate, xlineamt, xtotaftdisc, xtaxrate, xtaxamt, xtotaftdisc],
        );
      }

      await client.query(
        `UPDATE saopinv SET xstatus = 'Invoiced' WHERE zid = $1 AND xordernum = $2 AND xinvnum = $3`,
        [businessId, xcounternum, xinvnum],
      );

      const opColumns = await getTableColumns(client, "opcounter");
      const opIdColumn = pickFirstExisting(opColumns, ["xordernum", "xcounternum", "xcounter", "xtransnum", "xvoucher", "xdocnum", "xnumber", "xrow"]);
      if (opIdColumn) {
        const hasZid = opColumns.has("zid");
        const setParts: string[] = [];
        if (opColumns.has("xstatus")) setParts.push("xstatus = 'Invoiced'");
        setParts.push("zutime = CURRENT_TIMESTAMP");
        const qUpdate = hasZid
          ? `UPDATE opcounter SET ${setParts.join(", ")} WHERE zid = $1 AND ${opIdColumn} = $2`
          : `UPDATE opcounter SET ${setParts.join(", ")} WHERE ${opIdColumn} = $1`;
        const params = hasZid ? [businessId, xcounternum] : [xcounternum];
        await client.query(qUpdate, params);
      }

      await client.query("COMMIT");
      deps.logger.info("Retail delivery invoiced", { businessId, xcounternum, xinvnum });
      return deps.json({ ok: true, xinvnum });
    } catch (e) {
      await client.query("ROLLBACK");
      deps.logger.error("Failed to invoice retail delivery", { error: deps.errMessage(e), businessId, xcounternum });
      throw e;
    } finally {
      client.release();
    }
  }

  return null;
}
