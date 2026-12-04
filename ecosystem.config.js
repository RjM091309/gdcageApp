const path = require("path");

// PM2: serves the built web app (build/web, see the deploy recipe) with serve_web.py on port 4100.
module.exports = {
  apps: [
    {
      name: "gdcageApp",
      cwd: path.resolve(__dirname),
      script: "serve_web.py",
      interpreter: "python3",
      autorestart: true,
      watch: false,
      max_restarts: 10,
      min_uptime: "5s",
      env: {
        PORT: 4100,
      },
    },
  ],
};
