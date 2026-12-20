import "dotenv/config";

export const DEFAULT_TIDB_DATABASE_URL =
  "postgresql://1v6r4sinqtuedpwt.postgres:WqSpiZVBLxVQtxlmJdsi1a6QII-VtW_G@1v6r4sinqtuedpwt.gateway01.us-east-1.prod.aws.pg.tidbcloud.com:5432/sanvacau?sslmode=verify-full";

const DEFAULT_DEV_JWT_SECRET =
  "sanvacau_local_dev_jwt_secret_2026_change_in_prod";

const port = Number(process.env.PORT);
const databaseUrl =
  process.env.DATABASE_URL?.trim() || DEFAULT_TIDB_DATABASE_URL;
const jwtSecret = process.env.JWT_SECRET?.trim() || DEFAULT_DEV_JWT_SECRET;

export const env = {
  NODE_ENV: process.env.NODE_ENV ?? "development",
  PORT: Number.isFinite(port) && port > 0 ? port : 3000,
  DATABASE_URL: databaseUrl,
  JWT_SECRET: jwtSecret,
} as const;
