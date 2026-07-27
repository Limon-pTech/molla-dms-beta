import { Pool } from "pg";

const pool = new Pool({
  host: "127.0.0.1",
  port: 5432,
  database: "da_mstril",
  user: "dmsuser",
  password: "dmsuserpwd",
});

async function main() {
  const client = await pool.connect();
  try {
    const res = await client.query(`
      SELECT column_name 
      FROM information_schema.columns
      WHERE table_schema = current_schema() AND table_name = 'opcounterdt'
    `);
    console.log("Columns in opcounterdt:", res.rows.map(r => r.column_name));
    
    // Check if there are any rows in opcounter to see the amount column
    const res2 = await client.query(`SELECT * FROM opcounter LIMIT 1`);
    console.log("Sample opcounter:", res2.rows);

  } catch (e) {
    console.error(e);
  } finally {
    client.release();
    pool.end();
  }
}

main();
