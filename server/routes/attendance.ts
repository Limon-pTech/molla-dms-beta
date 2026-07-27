import type { PoolClient } from "pg";
import type { RouteDeps } from "./index.js";

async function resolveEmpnumFromEmail(client: PoolClient, email: string, zid: number): Promise<string> {
  const r = await client.query(
    `SELECT h.xempnum FROM hrmst h INNER JOIN zxusers u ON u.zemail = h.xemail AND u.zid = h.zid WHERE u.zemail = $1 AND u.zid = $2 AND u.zactive = '1' LIMIT 1`,
    [email, zid],
  );
  return String((r.rows[0] as { xempnum?: string })?.xempnum ?? "");
}

type EmployeeShift = {
  xshift: string;
  xdesc: string;
  xtssch: string;
  xtssch2: string;
};

function formatShiftTime(val: string | Date | undefined): string {
  if (!val) return "00:00:00";
  if (val instanceof Date) return val.toTimeString().split(" ")[0];
  const s = String(val);
  if (s.includes(" ")) return s.split(" ")[1]?.substring(0, 8) ?? s;
  return s.length >= 8 ? s.substring(0, 8) : s;
}

async function resolveEmployeeShift(client: PoolClient, xempnum: string, zid: number): Promise<EmployeeShift | null> {
  const r = await client.query(
    `SELECT p.xshift, d.xdesc, d.xtssch, d.xtssch2 FROM premp p LEFT JOIN pratdt d ON d.zid = p.zid AND d.xshift = p.xshift WHERE p.zid = $1 AND p.xempnum = $2 LIMIT 1`,
    [zid, xempnum],
  );
  const row = r.rows[0] as { xshift?: string; xdesc?: string; xtssch?: string | Date; xtssch2?: string | Date } | undefined;
  if (!row?.xshift) return null;
  return {
    xshift: String(row.xshift),
    xdesc: String(row.xdesc ?? ""),
    xtssch: formatShiftTime(row.xtssch),
    xtssch2: formatShiftTime(row.xtssch2),
  };
}

export async function attendance(deps: RouteDeps, req: Request, url: URL, path: string, startTime: number): Promise<Response | null> {
  if (path === "/api/attendance/employee-shift" && req.method === "GET") {
    const businessId = Number(url.searchParams.get("businessId"));
    const email = url.searchParams.get("email") ?? "";
    if (Number.isNaN(businessId)) return deps.json({ error: "businessId required" }, 400);
    if (!email) return deps.json({ error: "email required" }, 400);

    const client = await deps.pool.connect();
    try {
      const xempnum = await resolveEmpnumFromEmail(client, email, businessId);
      if (!xempnum) {
        return deps.json({ error: "employee not found in hrmst for user email" }, 404);
      }
      const shift = await resolveEmployeeShift(client, xempnum, businessId);
      if (!shift) {
        return deps.json({ error: "no shift assigned in premp for employee" }, 404);
      }
      return deps.json(shift);
    } finally {
      client.release();
    }
  }

  if (path === "/api/attendance/setup" && req.method === "GET") {
    const businessId = Number(url.searchParams.get("businessId"));
    const email = url.searchParams.get("email") ?? "";
    if (Number.isNaN(businessId)) return deps.json({ error: "businessId required" }, 400);

    const client = await deps.pool.connect();
    try {
      let xempnum = url.searchParams.get("xempnum") ?? "";
      if (!xempnum && email) {
        xempnum = await resolveEmpnumFromEmail(client, email, businessId);
      }

      const r = await client.query(
        `SELECT xstr01, xstr02, xstr03, xvalue01, xvalue02, xvalue03, zactive FROM hrrematdset WHERE zid = $1 AND zactive = '1'`,
        [businessId],
      );

      const rows = r.rows.map((row: { xstr01: string | null; xstr02: string | null; xstr03: string | null; xvalue01: string | number | null; xvalue02: string | number | null; xvalue03: string | number | null }) => {
        const xstr01 = String(row.xstr01 ?? "");
        const isEmployee = xempnum !== "" && xstr01 === xempnum;
        return {
          xstr01,
          xstr02: row.xstr02 ?? "",
          xstr03: row.xstr03 ?? "",
          lat: Number(row.xvalue01),
          lon: Number(row.xvalue02),
          radius: Number(row.xvalue03),
          setup_type: isEmployee ? "employee" : "location",
        };
      });

      rows.sort((a, b) => {
        if (a.setup_type === "employee" && b.setup_type !== "employee") return -1;
        if (a.setup_type !== "employee" && b.setup_type === "employee") return 1;
        return 0;
      });

      return deps.json(rows);
    } finally {
      client.release();
    }
  }

  if (path === "/api/attendance/list" && req.method === "GET") {
    const businessId = Number(url.searchParams.get("businessId"));
    const email = url.searchParams.get("email") ?? "";
    if (Number.isNaN(businessId)) return deps.json({ error: "businessId required" }, 400);

    const client = await deps.pool.connect();
    try {
      let xempnum = url.searchParams.get("xempnum") ?? "";
      if (!xempnum && email) {
        xempnum = await resolveEmpnumFromEmail(client, email, businessId);
      }

      const params: (number | string)[] = [businessId];
      let empClause = "";
      if (xempnum) {
        empClause = "AND p.xempnum = $2";
        params.push(xempnum);
      }

      const r = await client.query(
        `SELECT p.xdate, p.xshift, p.xintime, p.xouttime, p.xatdstat, p.xempnum, p.ztime, p.xrem, p.xlitime, p.xlotime FROM pratd p WHERE p.zid = $1 AND p.xdate = CURRENT_DATE ${empClause} ORDER BY p.ztime DESC LIMIT 50`,
        params,
      );
      return deps.json(
        r.rows.map((row: { xdate: Date | string; xshift: string | null; xintime: Date | string | null; xouttime: Date | string | null; xatdstat: string | null; xempnum: string | null; ztime: Date | string | null; xrem: string | null; xlitime: Date | string | null; xlotime: Date | string | null }) => ({
          xdate: row.xdate instanceof Date ? row.xdate.toISOString().split("T")[0] : row.xdate,
          xshift: row.xshift ?? "",
          xintime: row.xintime instanceof Date ? row.xintime.toTimeString().split(" ")[0] : String(row.xintime ?? ""),
          xouttime: row.xouttime instanceof Date ? row.xouttime.toTimeString().split(" ")[0] : String(row.xouttime ?? ""),
          xatdstat: row.xatdstat ?? "",
          xempnum: row.xempnum ?? "",
          xrem: row.xrem ?? "",
          xlitime: row.xlitime instanceof Date ? row.xlitime.toISOString() : String(row.xlitime ?? ""),
          xlotime: row.xlotime instanceof Date ? row.xlotime.toISOString() : String(row.xlotime ?? ""),
          ztime: row.ztime instanceof Date ? row.ztime.toISOString() : row.ztime,
        })),
      );
    } finally {
      client.release();
    }
  }

  if (path === "/api/attendance/check-in" && req.method === "POST") {
    const body = await deps.readJson(req);
    const { xemail, zid, latitude, longitude, xempnum: bodyEmpnum } = body;

    if (!zid) {
      return deps.json({ error: "missing required fields" }, 400);
    }

    const client = await deps.pool.connect();
    try {
      let xempnum = typeof bodyEmpnum === "string" ? bodyEmpnum : "";
      if (!xempnum && typeof xemail === "string" && xemail) {
        xempnum = await resolveEmpnumFromEmail(client, xemail, Number(zid));
      }
      if (!xempnum) {
        return deps.json({ error: "employee not found in hrmst for user email" }, 400);
      }

      const employeeShift = await resolveEmployeeShift(client, xempnum, Number(zid));
      if (!employeeShift) {
        return deps.json({ error: "no shift assigned in premp for employee" }, 400);
      }
      const xshift = employeeShift.xshift;

      const setupResult = await client.query(
        `SELECT xstr01, xvalue01, xvalue02, xvalue03 FROM hrrematdset WHERE zid = $1 AND zactive = '1'`,
        [Number(zid)],
      );

      const setups = setupResult.rows as Array<{
        xstr01: string;
        xvalue01: string | number;
        xvalue02: string | number;
        xvalue03: string | number;
      }>;

      if (setups.length > 0) {
        if (latitude == null || longitude == null) {
          return deps.json({ error: "location required for attendance check-in" }, 400);
        }

        const lat = Number(latitude);
        const lon = Number(longitude);
        const employeeSetups = setups.filter((s) => String(s.xstr01 ?? "") === xempnum);
        const locationSetups = setups.filter((s) => String(s.xstr01 ?? "") !== xempnum);
        const orderedSetups = [...employeeSetups, ...locationSetups];

        const haversineMeters = (lat1: number, lon1: number, lat2: number, lon2: number) => {
          const R = 6371000;
          const toRad = (d: number) => (d * Math.PI) / 180;
          const dLat = toRad(lat2 - lat1);
          const dLon = toRad(lon2 - lon1);
          const a =
            Math.sin(dLat / 2) ** 2 +
            Math.cos(toRad(lat1)) * Math.cos(toRad(lat2)) * Math.sin(dLon / 2) ** 2;
          return R * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
        };

        const inRange = orderedSetups.some((s) => {
          const setupLat = Number(s.xvalue01);
          const setupLon = Number(s.xvalue02);
          const radius = Number(s.xvalue03);
          if (Number.isNaN(setupLat) || Number.isNaN(setupLon) || Number.isNaN(radius)) return false;
          return haversineMeters(lat, lon, setupLat, setupLon) <= radius;
        });

        if (!inRange) {
          return deps.json({ error: "you are not within the allowed attendance location" }, 403);
        }
      }

      const now = new Date();
      const xdate = now.toISOString().split("T")[0];
      const xyear = now.getFullYear();
      const xper = now.getMonth() + 1;
      const xday = now.getDate();
      const xintime = now.toTimeString().split(" ")[0];

      const xtssch = employeeShift.xtssch;
      const xtssch2 = employeeShift.xtssch2;
      const xlitime = `${xdate} ${xtssch}`;
      const xlotime = `${xdate} ${xtssch2}`;

      const xcodeResult = await client.query(
        `SELECT xprops FROM xcodes WHERE zid = $1 AND xtype = 'Shift' AND xcode = $2 LIMIT 1`,
        [Number(zid), xshift],
      );

      const xpropsRow = xcodeResult.rows[0] as { xprops?: string } | undefined;
      const xpropsValue = String(xpropsRow?.xprops ?? "");
      let shiftInTime = "00:00:00";

      if (xpropsValue) {
        const match = xpropsValue.match(/In_Time=(\d{1,2}:\d{2}:\d{2})/);
        if (match) {
          shiftInTime = match[1];
        }
      }

      const [inH, inM, inS] = xintime.split(":").map(Number);
      const [schH, schM, schS] = shiftInTime.split(":").map(Number);
      const inSeconds = inH * 3600 + inM * 60 + inS;
      const schSeconds = schH * 3600 + schM * 60 + (schS ?? 0);

      if (inSeconds < schSeconds) {
        return deps.json({ error: `check-in time ${xintime} is earlier than allowed shift start time ${shiftInTime}` }, 400);
      }

      const [schH2, schM2, schS2] = xtssch.split(":").map(Number);
      const schSeconds2 = schH2 * 3600 + schM2 * 60 + (schS2 ?? 0);
      const xatdstat = inSeconds > schSeconds2 ? "Late" : "Present";

      await client.query(
        `INSERT INTO pratd (ztime, zutime, zid, xyear, xper, xday, xdate, xshift, xempnum, xintime, xouttime, xlotime, xlitime, xatdstat, xpflag, zemail, xemail, xrem, xhours, xcappaid, xmaxpay, xfdate, xrow, xamount, xotflag, xsearchlen, xpfflag, xstatus, xrecommendedby, xapprovedby, xdumatdstat, xplace, xadd1, xadd2, xan1, xan2) VALUES (CURRENT_TIMESTAMP, CURRENT_TIMESTAMP, $1, $2, $3, $4, $5, $6, $7, $8, '00:00:00', $9, $10, $11, '', $12, '', 'Mobile Attendance', '0.000', '0.00', '0.00', '2999-12-31', '1', 0, '', 0, '', '', '', '', '', '', '', '', '', '')`,
        [
          Number(zid),
          xyear,
          xper,
          xday,
          xdate,
          xshift,
          xempnum,
          xintime,
          xlotime,
          xlitime,
          xatdstat,
          xemail ?? "",
        ],
      );

      deps.logger.info("Attendance check-in recorded", { xempnum, zid, xshift, xatdstat, xdate });
      return deps.json({ ok: true, xatdstat, xintime, xdate, xshift });
    } catch (e) {
      deps.logger.error("Failed to record attendance", { error: deps.errMessage(e), zid });
      throw e;
    } finally {
      client.release();
    }
  }

  if (path === "/api/attendance/check-out" && req.method === "POST") {
    const body = await deps.readJson(req);
    const { xemail, zid, latitude, longitude, xempnum: bodyEmpnum } = body;

    if (!zid) {
      return deps.json({ error: "missing required fields" }, 400);
    }

    const client = await deps.pool.connect();
    try {
      let xempnum = typeof bodyEmpnum === "string" ? bodyEmpnum : "";
      if (!xempnum && typeof xemail === "string" && xemail) {
        xempnum = await resolveEmpnumFromEmail(client, xemail, Number(zid));
      }
      if (!xempnum) {
        return deps.json({ error: "employee not found in hrmst for user email" }, 400);
      }

      const employeeShift = await resolveEmployeeShift(client, xempnum, Number(zid));
      if (!employeeShift) {
        return deps.json({ error: "no shift assigned in premp for employee" }, 400);
      }
      const xshift = employeeShift.xshift;

      const setupResult = await client.query(
        `SELECT xstr01, xvalue01, xvalue02, xvalue03 FROM hrrematdset WHERE zid = $1 AND zactive = '1'`,
        [Number(zid)],
      );

      const setups = setupResult.rows as Array<{
        xstr01: string;
        xvalue01: string | number;
        xvalue02: string | number;
        xvalue03: string | number;
      }>;

      if (setups.length > 0) {
        if (latitude == null || longitude == null) {
          return deps.json({ error: "location required for attendance check-out" }, 400);
        }

        const lat = Number(latitude);
        const lon = Number(longitude);
        const employeeSetups = setups.filter((s) => String(s.xstr01 ?? "") === xempnum);
        const locationSetups = setups.filter((s) => String(s.xstr01 ?? "") !== xempnum);
        const orderedSetups = [...employeeSetups, ...locationSetups];

        const haversineMeters = (lat1: number, lon1: number, lat2: number, lon2: number) => {
          const R = 6371000;
          const toRad = (d: number) => (d * Math.PI) / 180;
          const dLat = toRad(lat2 - lat1);
          const dLon = toRad(lon2 - lon1);
          const a =
            Math.sin(dLat / 2) ** 2 +
            Math.cos(toRad(lat1)) * Math.cos(toRad(lat2)) * Math.sin(dLon / 2) ** 2;
          return R * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
        };

        const inRange = orderedSetups.some((s) => {
          const setupLat = Number(s.xvalue01);
          const setupLon = Number(s.xvalue02);
          const radius = Number(s.xvalue03);
          if (Number.isNaN(setupLat) || Number.isNaN(setupLon) || Number.isNaN(radius)) return false;
          return haversineMeters(lat, lon, setupLat, setupLon) <= radius;
        });

        if (!inRange) {
          return deps.json({ error: "you are not within the allowed attendance location" }, 403);
        }
      }

      const now = new Date();
      const xdate = now.toISOString().split("T")[0];
      const xouttime = now.toTimeString().split(" ")[0];

      const existing = await client.query(
        `SELECT xintime, xouttime FROM pratd WHERE zid = $1 AND xempnum = $2 AND xdate = $3 LIMIT 1`,
        [Number(zid), xempnum, xdate],
      );

      if (existing.rows.length === 0) {
        return deps.json({ error: "no check-in record found for today" }, 404);
      }

      const currentOutTime = String(existing.rows[0].xouttime ?? "");
      if (currentOutTime !== "00:00:00" && currentOutTime !== "") {
        return deps.json({ error: "already checked out for today" }, 409);
      }

      await client.query(
        `UPDATE pratd SET xouttime = $1, zutime = CURRENT_TIMESTAMP WHERE zid = $2 AND xempnum = $3 AND xdate = $4`,
        [xouttime, Number(zid), xempnum, xdate],
      );

      deps.logger.info("Attendance check-out recorded", { xempnum, zid, xshift, xdate, xouttime });
      return deps.json({ ok: true, xouttime, xdate, xshift });
    } catch (e) {
      deps.logger.error("Failed to record check-out", { error: deps.errMessage(e), zid });
      throw e;
    } finally {
      client.release();
    }
  }

  return null;
}


