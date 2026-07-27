import type {
  Pool,
  PoolClient,
  QueryResult,
  QueryArrayResult,
  QueryConfig,
} from "pg";

type AnyQueryResult = QueryResult | QueryArrayResult;

function extractParams(args: any[] | undefined): unknown[] | undefined {
  return Array.isArray(args?.[0]) ? args[0] : undefined;
}

export function wrapPoolWithQueryLogger(
  pool: Pool,
  logQuery: (sql: string, params?: unknown[]) => void,
): Pool {
  const wrappedConnect = async (): Promise<PoolClient> => {
    const client = await pool.connect();
    const originalQuery = client.query.bind(client);

    const loggedQuery: PoolClient["query"] = async (
      textOrConfig: string | QueryConfig,
      ...args: any[]
    ): Promise<AnyQueryResult> => {
      const sql = typeof textOrConfig === "string" ? textOrConfig : textOrConfig.text;
      logQuery(sql, extractParams(args));
      const result = await originalQuery(textOrConfig as any, ...args);
      return result as AnyQueryResult;
    };

    return {
      ...client,
      query: loggedQuery,
    } as unknown as PoolClient;
  };

  const originalPoolQuery = pool.query.bind(pool);
  const loggedPoolQuery: Pool["query"] = async (
    textOrConfig: string | QueryConfig,
    ...args: any[]
  ): Promise<AnyQueryResult> => {
    const sql = typeof textOrConfig === "string" ? textOrConfig : textOrConfig.text;
    logQuery(sql, extractParams(args));
    const result = await originalPoolQuery(textOrConfig as any, ...args);
    return result as AnyQueryResult;
  };

  return {
    ...pool,
    connect: wrappedConnect,
    query: loggedPoolQuery,
  } as unknown as Pool;
}
