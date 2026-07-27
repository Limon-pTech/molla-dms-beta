import { Pool } from "pg";

const pool = new Pool({
  host: process.env.PGHOST || "127.0.0.1",
  port: Number(process.env.PGPORT || 5432),
  database: process.env.PGDATABASE || "da_mstril",
  user: process.env.PGUSER || "dmsuser",
  password: process.env.PGPASSWORD || "dmsuserpwd",
});

async function main() {
  try {
  await pool.query("ALTER TABLE opord_temp ADD COLUMN IF NOT EXISTS xtype VARCHAR(50);");
  await pool.query("ALTER TABLE opord_temp ADD COLUMN IF NOT EXISTS xmastime TIMESTAMP;");
  await pool.query("ALTER TABLE opord_temp ADD COLUMN IF NOT EXISTS xmaetime TIMESTAMP;");
  await pool.query("ALTER TABLE opvisit ADD COLUMN IF NOT EXISTS xtype VARCHAR(50);");
  await pool.query("ALTER TABLE ertrndt ADD COLUMN IF NOT EXISTS xstr06 VARCHAR(50);");
  console.log("Columns added successfully!");
  } catch (e) {
    console.error("Error:", e);
  } finally {
    await pool.end();
  }
}

main();
