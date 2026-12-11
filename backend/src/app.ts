import Fastify from "fastify";
import cors from "@fastify/cors";
import rateLimit from "@fastify/rate-limit";
import fastifyStatic from "@fastify/static";
import swagger from "@fastify/swagger";
import swaggerUi from "@fastify/swagger-ui";
import { randomUUID } from "node:crypto";
import { ZodError } from "zod";
import { existsSync } from "node:fs";
import { join, dirname } from "node:path";
import { fileURLToPath } from "node:url";
import { config } from "./config.js";
import { isHttpError } from "./errors.js";
import catalogRoutes from "./routes/catalog.js";
import bookingRoutes from "./routes/booking.js";
import accountRoutes from "./routes/account.js";
import adminRoutes from "./routes/admin.js";

const HERE = dirname(fileURLToPath(import.meta.url));
const ROOT = join(HERE, "..");

export async function buildApp() {
  const app = Fastify({
    logger: {
      level: process.env.LOG_LEVEL ?? "info",
      transport: process.env.NODE_ENV === "production" ? undefined : { target: "pino-pretty", options: { translateTime: "SYS:HH:MM:ss" } },
    },
    genReqId: (req) => (req.headers["x-request-id"] as string) ?? randomUUID(),
    trustProxy: false,
  });

  await app.register(cors, { origin: ["http://127.0.0.1:5173", "http://localhost:5173"], credentials: false });
  await app.register(rateLimit, { max: 120, timeWindow: "1 minute" });

  await app.register(swagger, {
    openapi: {
      info: {
        title: "ADO-FINAL API",
        description: "API REST de venta de boletos sobre PostgreSQL 18. Documentación generada desde el servidor.",
        version: config.version,
      },
      servers: [{ url: `http://${config.host}:${config.port}` }],
      tags: [
        { name: "catálogo", description: "Terminales, rutas, corridas, asientos y tarifas" },
        { name: "venta", description: "Reservaciones, pagos, boletos y cancelaciones" },
        { name: "cuenta", description: "Clientes, monedero y facturación simulada" },
        { name: "admin", description: "Reportes, catálogo de tablas y consola SQL de solo lectura" },
      ],
    },
  });
  await app.register(swaggerUi, { routePrefix: "/docs" });

  // Autenticación por API key opcional (si ADO_API_KEY está definida).
  app.addHook("onRequest", async (req) => {
    if (!config.apiKey) return;
    if (req.method === "GET" || req.url === "/api/health") return;
    const key = req.headers["x-api-key"];
    if (key !== config.apiKey) {
      const err: any = new Error("API key inválida o ausente");
      err.statusCode = 401;
      err.code = "NO_AUTORIZADO";
      throw err;
    }
  });

  app.setErrorHandler((error, req, reply) => {
    const reqId = req.id;
    if (isHttpError(error)) {
      req.log.warn({ reqId, code: error.code }, error.message);
      return reply.code(error.status).send({ error: { code: error.code, message: error.message, details: error.details, request_id: reqId } });
    }
    if (error instanceof ZodError) {
      return reply.code(400).send({
        error: {
          code: "VALIDACION",
          message: "Parámetros inválidos",
          details: error.issues.map((i) => ({ campo: i.path.join("."), mensaje: i.message })),
          request_id: reqId,
        },
      });
    }
    const anyErr = error as any;
    if (anyErr.statusCode === 400 || anyErr.validation) {
      return reply.code(400).send({ error: { code: "VALIDACION", message: anyErr.message, request_id: reqId } });
    }
    if (anyErr.statusCode === 401) {
      return reply.code(401).send({ error: { code: anyErr.code ?? "NO_AUTORIZADO", message: anyErr.message, request_id: reqId } });
    }
    // Errores de PostgreSQL con SQLSTATE: se traducen a códigos estables.
    const sqlState: string | undefined = anyErr.code;
    const map: Record<string, [number, string]> = {
      "23505": [409, "DUPLICADO"],
      "23503": [409, "REFERENCIA_INVALIDA"],
      "23514": [422, "RESTRICCION_VIOLADA"],
      "23P01": [409, "TRASLAPE"],
      "22001": [422, "VALOR_DEMASIADO_LARGO"],
    };
    if (sqlState && map[sqlState]) {
      const [status, code] = map[sqlState];
      req.log.warn({ reqId, sqlState, detail: anyErr.detail }, "constraint violation");
      return reply.code(status).send({
        error: { code, message: anyErr.detail ?? anyErr.message, sqlstate: sqlState, request_id: reqId },
      });
    }
    req.log.error({ reqId, err: anyErr }, "error no controlado");
    return reply.code(500).send({ error: { code: "INTERNO", message: "Error interno del servidor", request_id: reqId } });
  });

  await app.register(catalogRoutes);
  await app.register(bookingRoutes);
  await app.register(accountRoutes);
  await app.register(adminRoutes);

  const publicDir = join(ROOT, "public");
  if (existsSync(publicDir)) {
    await app.register(fastifyStatic, { root: publicDir, prefix: "/" });
  }
  const webDir = join(ROOT, "web");
  if (existsSync(webDir)) {
    await app.register(fastifyStatic, { root: webDir, prefix: "/app/", decorateReply: false });
    app.get("/", async (_req, reply) => reply.redirect("/app/"));
  }

  return app;
}
