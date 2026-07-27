export function getConfiguredZids(): number[] {
  const ZID_MOLLA_SALT = process.env.ZID_MOLLA_SALT ? Number(process.env.ZID_MOLLA_SALT) : null;
  const ZID_MOLLA_AGRO = process.env.ZID_MOLLA_AGRO ? Number(process.env.ZID_MOLLA_AGRO) : null;
  return [ZID_MOLLA_SALT, ZID_MOLLA_AGRO].filter((z): z is number => z !== null && !Number.isNaN(z));
}
