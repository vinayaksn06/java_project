const fs = require("node:fs");
const path = require("node:path");

const root = path.resolve(__dirname, "..");
const output = path.join(root, "www");
const configPath = path.join(root, ".env");

function readEnvFile(filePath) {
  if (!fs.existsSync(filePath)) return {};
  return Object.fromEntries(
    fs.readFileSync(filePath, "utf8")
      .split(/\r?\n/)
      .map(line => line.trim())
      .filter(line => line && !line.startsWith("#") && line.includes("="))
      .map(line => {
        const separator = line.indexOf("=");
        return [line.slice(0, separator).trim(), line.slice(separator + 1).trim().replace(/^["']|["']$/g, "")];
      })
  );
}

const fileEnv = readEnvFile(configPath);
const url = process.env.SUPABASE_URL || fileEnv.SUPABASE_URL || "";
const anonKey = process.env.SUPABASE_ANON_KEY || fileEnv.SUPABASE_ANON_KEY || "";

if (Boolean(url) !== Boolean(anonKey)) {
  throw new Error("Set both SUPABASE_URL and SUPABASE_ANON_KEY, or leave both empty for demo mode.");
}
if (process.env.REQUIRE_SUPABASE_CONFIG === "true" && (!url || !anonKey)) {
  throw new Error("CI requires SUPABASE_URL and SUPABASE_ANON_KEY to be configured.");
}

fs.rmSync(output, { recursive: true, force: true });
fs.mkdirSync(output, { recursive: true });
fs.copyFileSync(path.join(root, "index.html"), path.join(output, "index.html"));
fs.writeFileSync(
  path.join(output, "supabase-config.js"),
  `window.GOOD_GOODS_SUPABASE = ${JSON.stringify({ url, anonKey })};\n`,
  "utf8"
);
console.log(`Web assets prepared in ${path.relative(root, output)} (${url ? "Supabase configured" : "demo mode"}).`);
