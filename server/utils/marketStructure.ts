import type { PoolClient } from "pg";

export async function getMarketStructureEmpnums(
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
