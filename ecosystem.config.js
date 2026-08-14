module.exports = {
  apps: [
    {
      name: "gdcageApp",
      cwd: "/root/GDApp/gdcageApp",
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
