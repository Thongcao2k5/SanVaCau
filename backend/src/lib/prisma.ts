import { PrismaPg } from "@prisma/adapter-pg";
import { PrismaClient } from "@prisma/client";
import pg from "pg";
import { env } from "../config/env.js";

const pool = new pg.Pool({ connectionString: env.DATABASE_URL, max: 20 });
const adapter = new PrismaPg(pool);

export const prisma = new PrismaClient({ adapter });
