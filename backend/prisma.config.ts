import "dotenv/config";
import { defineConfig } from "prisma/config";

const DEFAULT_TIDB_DATABASE_URL =
  "postgresql://1v6r4sinqtuedpwt.postgres:WqSpiZVBLxVQtxlmJdsi1a6QII-VtW_G@1v6r4sinqtuedpwt.gateway01.us-east-1.prod.aws.pg.tidbcloud.com:5432/sanvacau?sslmode=verify-full";

export default defineConfig({
  schema: "prisma/schema.prisma",
  migrations: {
    path: "prisma/migrations",
    seed: "tsx src/database/seeds/seed.ts",
  },
  datasource: {
    url: process.env.DATABASE_URL?.trim() || DEFAULT_TIDB_DATABASE_URL,
  },
});
