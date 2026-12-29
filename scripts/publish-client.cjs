// Only expose the Amplify publishable key. Never export the process environment.
const fs = require("node:fs");
const key = process.env.AMPLIFY_BACKEND_PUBLISHABLE_KEY;
if (!key || key.length > 4096 || /\s/.test(key))
  throw Error("No publishable key");
fs.writeFileSync("site/client.json", JSON.stringify({ publishableKey: key }));
