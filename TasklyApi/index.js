require("dotenv").config();
const express = require("express");
const cors = require("cors");
const bcrypt = require("bcrypt");
const jwt = require("jsonwebtoken");
const { Pool } = require("pg");

const app = express();

/**
 * 1) Validaciones al arrancar (evita errores raros después)
 */
if (!process.env.DATABASE_URL) {
  console.error("❌ Falta DATABASE_URL en el .env");
  process.exit(1);
}
if (!process.env.JWT_SECRET) {
  console.error("❌ Falta JWT_SECRET en el .env");
  process.exit(1);
}

/**
 * 2) CORS (Flutter web corre en http://localhost:PUERTO)
 * - Para desarrollo: permitir cualquier localhost.
 * - En producción: debes poner el dominio exacto.
 */
app.use(
  cors({
    origin: (origin, cb) => {
      // Permite llamadas sin origin (ej: Postman/curl)
      if (!origin) return cb(null, true);

      // Permitir localhost con cualquier puerto (dev)
      if (/^http:\/\/localhost:\d+$/.test(origin)) return cb(null, true);

      // Si quieres permitir también 127.0.0.1
      if (/^http:\/\/127\.0\.0\.1:\d+$/.test(origin)) return cb(null, true);

      return cb(new Error("CORS: origin no permitido: " + origin));
    },
    methods: ["GET", "POST", "PUT", "DELETE", "OPTIONS"],
    allowedHeaders: ["Content-Type", "Authorization"],
    credentials: true,
  })
);

app.use(express.json());

/**
 * 3) DB Pool + test de conexión
 */
const pool = new Pool({
  connectionString: process.env.DATABASE_URL,
  // ssl: { rejectUnauthorized: false }, // solo si luego lo subes a servicios tipo Render/Heroku
});

(async () => {
  try {
    await pool.query("SELECT 1");
    console.log("✅ Conectado a PostgreSQL");
  } catch (e) {
    console.error("❌ No se pudo conectar a PostgreSQL:", e.message);
    process.exit(1);
  }
})();

/**
 * 4) Middleware Auth (Bearer token)
 */
function auth(req, res, next) {
  const header = req.headers.authorization || "";
  const token = header.startsWith("Bearer ") ? header.slice(7) : null;

  if (!token) return res.status(401).json({ error: "Falta token (Bearer)." });

  try {
    const payload = jwt.verify(token, process.env.JWT_SECRET);
    req.user = payload; // { sub, email, iat, exp }
    next();
  } catch (e) {
    return res.status(401).json({ error: "Token inválido o expirado." });
  }
}

/**
 * 5) Health (incluye DB)
 */
app.get("/health", async (_, res) => {
  try {
    await pool.query("SELECT 1");
    res.json({ ok: true, db: true });
  } catch (e) {
    res.status(500).json({ ok: false, db: false });
  }
});

/**
 * 6) Registro
 */
app.post("/auth/register", async (req, res) => {
  try {
    const email = String(req.body.email || "").toLowerCase().trim();
    const password = String(req.body.password || "");

    if (!email || !password || password.length < 6) {
      return res
        .status(400)
        .json({ error: "Email y password (>=6) requeridos." });
    }

    const password_hash = await bcrypt.hash(password, 10);

    const result = await pool.query(
      "INSERT INTO users(email, password_hash) VALUES($1,$2) RETURNING id, email",
      [email, password_hash]
    );

    return res.status(201).json({ user: result.rows[0] });
  } catch (e) {
    // Código estándar de Postgres para unique violation
    if (e && e.code === "23505") {
      return res.status(409).json({ error: "Ese email ya existe." });
    }
    console.error(e);
    return res.status(500).json({ error: "Error registrando usuario." });
  }
});

/**
 * 7) Login
 */
app.post("/auth/login", async (req, res) => {
  try {
    const email = String(req.body.email || "").toLowerCase().trim();
    const password = String(req.body.password || "");

    if (!email || !password) {
      return res.status(400).json({ error: "Faltan datos." });
    }

    const result = await pool.query(
      "SELECT id, email, password_hash FROM users WHERE email=$1",
      [email]
    );

    if (result.rowCount === 0) {
      return res.status(401).json({ error: "Credenciales inválidas." });
    }

    const user = result.rows[0];
    const ok = await bcrypt.compare(password, user.password_hash);
    if (!ok) return res.status(401).json({ error: "Credenciales inválidas." });

    const token = jwt.sign(
      { sub: user.id, email: user.email },
      process.env.JWT_SECRET,
      { expiresIn: "7d" }
    );

    return res.json({ token, user: { id: user.id, email: user.email } });
  } catch (e) {
    console.error(e);
    return res.status(500).json({ error: "Error en login." });
  }
});

/**
 * 8) Endpoint para probar token desde Flutter
 */
app.get("/auth/me", auth, async (req, res) => {
  // req.user trae sub y email
  return res.json({ ok: true, user: req.user });
});

app.get("/", (_, res) =>
  res.send("API Taskly OK. Usa /health, /auth/register, /auth/login, /auth/me")
);

const PORT = process.env.PORT || 3000;

app.listen(PORT, "0.0.0.0", () => {
  console.log(`API corriendo en http://0.0.0.0:${PORT}`);
});
